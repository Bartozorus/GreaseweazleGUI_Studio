# ============================== FONCTIONS : ECRITURE ===========================

function Get-WarmMinutesText([double]$wm) {
    # Duree du prechauffage dans les textes des cases : « 5 min », sinon minutes et secondes (« 2 min 30 s »)
    if ($wm -eq [math]::Floor($wm)) { return "$([int]$wm) min" }
    return (Format-CalDuration (60 * $wm))
}

function Update-SlowUi {
    # Ecriture lente : champ --precomp de la tete 1 actif, le premier champ devient celui de la tete 0
    $on = $chkWSlow.Checked
    $txtWPrecomp1.Enabled = $on; $lblWPrecomp1.Enabled = $on
    $chkWPrecomp.Text = if ($on) { (T 'Précomp. tête 0 (--precomp) :') } else { (T 'Précompensation (--precomp) :') }
    # Prechauffages (12.8, D6) : avant l ecriture lente (case inactive sans ecriture lente) et avant une calibration
    # complete, duree commune (reglage warmMinutes, variable CalWarmupMinutes) ; cases inactives a 0 min. Champ de la duree
    # recopie de la variable sous la garde des liaisons, sans changer le reglage
    $wm = [double]$script:CalWarmupMinutes
    $mt = Get-WarmMinutesText $wm
    $chkWWarm.Text = if ($wm -gt 0) { (T "Préchauffer le lecteur avant l'écriture lente ({0} au plus de lecture sans écriture)") -f "$mt" } else { (T "Préchauffer le lecteur avant l'écriture lente (désactivé : durée du préchauffage à 0)") }
    $chkWWarm.Enabled = ($on -and $wm -gt 0)
    $chkWCalWarm.Text = if ($wm -gt 0) { (T "Préchauffer le lecteur avant la calibration complète ({0} au plus de lecture sans écriture)") -f "$mt" } else { (T "Préchauffer le lecteur avant la calibration complète (désactivé : durée du préchauffage à 0)") }
    $chkWCalWarm.Enabled = ($wm -gt 0)
    $sv = $script:SettingSync; $script:SettingSync = $true
    try {
        $nv = [decimal][math]::Max(0.0, [math]::Min(30.0, $wm))
        if ($numWWarmMin.Value -ne $nv) { $numWWarmMin.Value = $nv }
        # 12.7 point 5 : mesure de la disquette, ecriture lente seulement. 12.8 (D5) : liste au « Test rapide » : la
        # disquette est mesuree (ecriture rapide ou lente, quel que soit le point de depart, memes exclusions partout :
        # Get-LevelWriteSkip) : case cochee et verrouillee, le reglage levelBeforeWrite est garde pour les autres modes
        $quick = ($cmbWCalMode.SelectedIndex -eq 2)
        $show = if ($quick) { $true } else { [bool](Get-Setting 'levelBeforeWrite') }
        if ($chkWLevel.Checked -ne $show) { $chkWLevel.Checked = $show }
    } finally { $script:SettingSync = $sv }
    # 12.10 (relecture de la RC) : texte, etat actif et infobulle de la case de la mesure, etat de la liste « Mesure : » :
    # Update-WLevelUi, d apres l effet du lecteur cible sur l ecriture et la mesure que ferait Start-LevelBeforeWrite
    Update-WLevelUi
}

function Update-WLevelUi {
    # 12.10 (relecture de la RC) : case « Mesurer la disquette » (texte, etat actif, infobulle) et liste « Mesure : » (etat
    # actif), d apres les decisions de l ecriture : effet du lecteur cible sur l ecriture de l onglet (Get-TargetWriteInfo,
    # celui de Start-WriteTabWrite et de Start-PresetWrite, qui ne mesurent pas une ecriture pour un lecteur cible) et
    # mesure que ferait Start-LevelBeforeWrite (Get-LevelBeforeWriteKind : mesure complete d une ecriture lente au « Test
    # rapide »). Appels : Update-SlowUi, sortie d Update-PrecompForImage (image, format, profil, lecteur cible), case
    # --precomp (520). Lecteur cible sans effet (profil Manuel, --precomp decoche, flux ecrit tel quel, FM, GCR) : case
    # ordinaire, infobulle qui le dit (texte du journal de Start-ImageWrite) ; ecriture refusee pour le lecteur cible :
    # infobulle qui le dit. Avant : d apres le seul choix (Get-TargetDrive) : case verrouillee et courbe croisee annoncee
    # dans ces cas, texte du « Test rapide » sans exception pour le lecteur cible, rien de refait au changement de
    # profil, de case --precomp ou d image. Avant l affichage de la fenetre : aucun acces au fichier (racine reseau
    # possible), comme Update-CurveButton ; WLevelTip : infobulle d origine, gardee par 520
    if (-not $chkWLevel -or -not $chkWSlow -or -not $cmbWCalMode) { return }
    $on = [bool]$chkWSlow.Checked
    $quick = ($cmbWCalMode.SelectedIndex -eq 2)
    $p = if ($script:UiReady) { [string]$txtWFile.Text } else { '' }
    $tw = Get-TargetWriteInfo $p ([string]$cmbWFmt.Text) $on
    # 12.11 (rc2) : $ta, lecteur cible qui empeche la mesure : avec effet et sans courbe propre du lecteur qui ecrit (Xfer
    # faux : courbe croisee telle quelle) ; avec elle (Xfer), case et liste comme pour le meme lecteur, infobulle qui dit
    # que la disquette est mesuree par le lecteur qui ecrit puis le facteur par cylindre de la calibration croisee applique
    $ta = ([bool]$tw.Applies -and -not [bool]$tw.Xfer)
    # 12.8 (S3) : mesure complete choisie : duree de la case retiree (celle de la liste fait foi). 12.8.1 (spec-1281 § D.1) :
    # mesure sur l image a ecrire (defaut) : texte propre
    $lm = [string](Get-Setting 'levelBeforeWriteMode')
    $full = ($lm -eq 'complete')
    $lk = Get-LevelBeforeWriteKind $(if ($on) { 'slow' } else { 'fast' }) $false $false
    # 12.11 (lot LN-b) : un lecteur enregistre en jeu (lecteur qui ecrit ou lecteur cible) : texte court, sans les deux
    # lecteurs (avec un nom, le texte a deux lecteurs depasserait la case) ; l infobulle les nomme
    $chkWLevel.Text = if ($quick -and $ta -and ($tw.ViewWhy -or $script:DriveReg.Count -gt 0) -and ($tw.ViewWhy -or (Test-DriveRegistered ([string]$tw.Tgt)) -or (Test-DriveRegistered ([string]$tw.Src)))) { (T "Mesurer la disquette avant l'écriture : toujours en « Test rapide », sauf pour un lecteur cible") } elseif ($quick -and $ta) { (T "Mesurer la disquette avant l'écriture : toujours en « Test rapide », sauf pour le lecteur cible {0} (sans courbe du lecteur {1})") -f "$($tw.Tgt)", "$($tw.Src)" } elseif ($quick -and $lk -eq 'complete') { (T "Mesurer la disquette avant l'écriture : toujours en « Test rapide » (mesure complète de cette disquette en écriture lente)") } elseif ($quick) { (T "Mesurer la disquette avant l'écriture : toujours en « Test rapide » (niveau de précompensation et état de la surface)") } elseif ($lm -eq 'content') { (T "Mesurer la disquette avant l'écriture lente : précompensation mesurée sur l'image (environ 12 min)") } elseif ($full) { (T "Mesurer la disquette avant l'écriture lente : précompensation et état de la surface") } else { (T "Mesurer la disquette avant l'écriture lente : niveau de précompensation et état de la surface (environ 1 min)") }
    $chkWLevel.Enabled = ($on -and -not $quick -and -not $ta)
    # 12.8 (S3) : liste du mode de la mesure (rapide ou complete) : active en ecriture lente quand la disquette est mesuree
    # (case cochee, ou verrouillee au « Test rapide »)
    if ($cmbWLevelMode) { $cmbWLevelMode.Enabled = ($on -and $chkWLevel.Checked -and -not $ta); $lblWLevelMode.Enabled = $cmbWLevelMode.Enabled }
    if ($script:WLevelTip) {
        $tt = if ($ta -and $tw.Block) { (T "Mesure de la disquette non disponible pour un lecteur cible : elle relirait avec le lecteur {0}, pas avec le lecteur cible {1}. Écriture refusée : {2}") -f "$($tw.Src)", "$($tw.Tgt)", "$($tw.Block)" }
              elseif ($ta -and $tw.ViewWhy) { (T "Mesure de la disquette non disponible pour le lecteur cible {0} : {1}. L'image est écrite avec la courbe croisée telle quelle, sans le facteur par cylindre.") -f "$($tw.Tgt)", "$($tw.ViewWhy)" }
              elseif ($ta) { (T "Mesure de la disquette non disponible pour le lecteur cible {1} : pas de courbe propre du lecteur {0} pour cette famille, à laquelle la calibration croisée rapporte son facteur. L'image est écrite avec la courbe croisée telle quelle.") -f "$($tw.Src)", "$($tw.Tgt)" }
              elseif ($tw.Xfer) { ((T "Écriture pour le lecteur cible {1} : la disquette est mesurée par le lecteur {0}, celui qui écrit, comme pour une écriture ordinaire ; le facteur de la calibration croisée {0} → {1} est ensuite appliqué à la courbe de cette disquette, cylindre par cylindre.") -f "$($tw.Src)", "$($tw.Tgt)") + "`n" + [string]$script:WLevelTip }
              elseif ($tw.Tgt -and $tw.Why) { ((T "Lecteur cible {0} sans effet sur cette écriture : {1}.") -f "$($tw.Tgt)", "$($tw.Why)") + "`n" + [string]$script:WLevelTip }
              else { [string]$script:WLevelTip }
        # 12.11 (version finale, R12) : infobulle gardee, que la ligne « Ce qui va se passer » fait preceder du conseil du
        # facteur de la marque disperse (Update-WLevelSpreadTip, 145, appelee par Update-WritePlanUi ci-dessous)
        $script:WLevelTipCur = $tt
        $tip.SetToolTip($chkWLevel, $tt)
    }
    # 12.11 (L10) : ligne « Ce qui va se passer » (Update-WritePlanUi, 145) : memes appels que la case de la mesure (image,
    # format, profil et courbes, ecriture lente, liste « Calibration precomp », case --precomp, lecteurs, reglages)
    if ($lblWPlan) { Update-WritePlanUi }
}

# Options "comment ecrire" de l ecriture ; la calibration les reprend sans --format ni --diskdefs (Get-CalibDriveArgs, motif HFE)
function Get-WriteFormatArgs {
    $a = @()
    if ($chkWReverse.Checked)    { $a += '--reverse' }
    if ($chkWHard.Checked)       { $a += '--hard-sectors' }
    if ($chkWTG43.Checked)       { $a += '--gen-tg43' }
    if ($cmbWFmt.Text -and $cmbWFmt.Text -ne '(auto)')      { $a += "--format=$($cmbWFmt.Text)" }
    if ($cmbWDensel.Text -ne '(non)') { $a += "--densel=$($cmbWDensel.Text)" }
    if ($txtWFakeIdx.Text.Trim())     { $a += "--fake-index=$($txtWFakeIdx.Text.Trim())" }
    if ($txtWDiskdefs.Text.Trim())    { $a += "--diskdefs=`"$($txtWDiskdefs.Text.Trim())`"" }
    return $a
}

# --- Decisions de l ecriture (12.11, L10) -------------------------------
# Extraites de Start-ImageWrite sans changement de comportement : Start-ImageWrite les appelle, puis ecrit les memes lignes
# de journal et ouvre les memes fenetres, dans le meme ordre ; la ligne « Ce qui va se passer » (Get-WritePlan, 145) tire
# ses segments des memes fonctions. Aucune ligne de journal, aucune fenetre ici.

function Get-WriteHeads([string]$img, [string]$userTs, [bool]$slow, [bool]$eraseEmpty) {
    # Tetes ecrites : @{ Heads ; Err ; OneFace }. Ecriture rapide : 0 et 1 (gw ecrit les tetes du format). Ecriture lente :
    # tetes du champ Pistes (Get-TSpecHeads) ; sans h= explicite, faces de l image (gw part des pistes du format et h=1
    # ajouterait la tete 1 d un format simple face, D64, IMG simple face, IPF une face : avec --erase-empty, toute la face
    # 1 serait effacee). OneFace : image a une seule face (ligne de journal). Err : texte du refus (fenetre de
    # Start-ImageWrite) : aucune tete choisie par le champ Pistes, ou faces de l image inconnues avec « Effacer les pistes
    # vides »
    # 12.11 (L10, revue J) : Gw, tetes que gw ecrit, pour la ligne « Ce qui va se passer » : ecriture rapide, tetes du
    # champ Pistes (h=0 : tete 0 seule ; image a une face gardee apres une ecriture rapide de la Bibliotheque,
    # Get-FaceSafeWrite) ; Heads reste @(0, 1) en ecriture rapide (pistes de l effacement, Get-WriteEraseKeys)
    $r = @{ Heads = @(0, 1); Err = ''; OneFace = $false; Gw = @(0, 1) }
    if (-not $slow) { $r.Gw = Get-TSpecHeads $userTs; return $r }
    $heads = Get-TSpecHeads $userTs
    if ($heads.Count -eq 0) {
        $r.Heads = $heads; $r.Err = (T 'Écriture lente : le champ Pistes ne sélectionne ni la tête 0 ni la tête 1.'); return $r
    }
    if (-not [regex]::IsMatch(":$userTs", ':\s*h\s*=')) {
        $imgSet = Get-ImageTrackSet $img
        if ($null -ne $imgSet) {
            $present = @{}
            foreach ($k in @($imgSet.Keys)) { $present[[int](($k -split '\.')[1])] = $true }
            $heads = @(@(0, 1) | Where-Object { $present.ContainsKey($_) })
            if ($heads.Count -eq 1) { $r.OneFace = $true }
        } elseif ($eraseEmpty) {
            $r.Heads = $heads
            # 12.11 (L12a) : champ Pistes et case « Effacer les pistes vides » dans les options avancees (lot L9) : le refus le dit.
            # Relecture de L12a : emplacement en tete de la consigne, lisible dans les trois lignes de « Ce qui va se passer »
            $r.Err = (T "Écriture lente : nombre de faces de l'image inconnu ({0}).`nDans les options avancées, indiquer les têtes dans le champ Pistes (h=0-1 : double face, h=0 : simple face)`nou décocher « Effacer les pistes vides » : la tête 1 d'un format simple face serait effacée.") -f "$([System.IO.Path]::GetFileName($img))"
            return $r
        }
    }
    $r.Heads = $heads; $r.Gw = $heads
    return $r
}

function Get-WriteErasePlan([string]$img, [string]$fmt, [string]$userTs, [int[]]$heads, [bool]$on) {
    # Effacement avant l ecriture (case « Effacer avant d ecrire », $on) : @{ Mode ; Check ; EraseKeys ; Hd ; Note ; Fb }.
    # Hd : Test-ImageHighDensity ; Check : effacement des reecritures du controle (Get-EraseMode, selon la densite et les
    # options de lecteur seules). Mode : 'none' (case decochee), 'hfreq' (double densite : effacement haute frequence des
    # pistes EraseKeys, Get-WriteEraseKeys, memes elements du champ Pistes), 'pre' (--pre-erase : haute densite, secteurs
    # durs, TG43, --densel, ou pistes de l image inconnues). Note, ligne de journal du repli : 'keys' (pistes inconnues),
    # 'scp' (flux SCP de densite inconnue), 'fb' (options de lecteur, texte Fb de Get-EraseFallbackNote). Cle EraseKeys et
    # non Keys : $r.Keys rendrait les cles de la table
    $r = @{ Mode = 'none'; Check = ''; EraseKeys = $null; Hd = $false; Note = ''; Fb = '' }
    $r.Hd = Test-ImageHighDensity $img $fmt
    $r.Check = Get-EraseMode $r.Hd
    if ($on -and $r.Check -eq 'hfreq') {
        $r.EraseKeys = Get-WriteEraseKeys $img $fmt $userTs ([int[]]$heads)
        if ($null -eq $r.EraseKeys) { $r.Mode = 'pre'; $r.Note = 'keys' } else { $r.Mode = 'hfreq' }
    } elseif ($on) {
        $r.Mode = 'pre'
        if (Test-ScpDensityUnknown $img) { $r.Note = 'scp' }
        elseif (-not $r.Hd) { $fb = Get-EraseFallbackNote; if ($fb) { $r.Note = 'fb'; $r.Fb = $fb } }
    }
    return $r
}

function Get-WriteSpecPlan([string]$img, [string]$fmt, [bool]$slow, $ie) {
    # Profils --precomp transmis (champs de l onglet, case --precomp cochee) : @{ P0 ; P1 ; Flux ; NonMfm ; Nt }, avant la
    # mise a l echelle par le facteur ($ie : Get-ImageEncoding de l image).
    #  - 12.8 (S3-FLUX, decision 2 du 21/10/2026) : image flux ecrite sans --format : gw l ecrit telle quelle et n applique
    #    --precomp qu aux pistes MasterTrack (Test-RawFluxWrite) : --precomp n est plus transmis, ligne de journal (Flux).
    #  - 12.10 (lot 1, B1) : image FM, GCR ou a codage propre : la precompensation de gw (regle du MFM sans type=) et la
    #    courbe du lecteur ne valent que pour le MFM : --precomp n est plus transmis en profil Auto ou force (decision
    #    B-D1), ligne de journal (NonMfm) ; profil Manuel : champ transmis tel quel, avertissement s il ne precise pas
    #    type= (Nt : profils sans type=)
    $r = @{ P0 = $null; P1 = $null; Flux = $false; NonMfm = $false; Nt = @() }
    $pc0 = if ($chkWPrecomp.Checked -and $txtWPrecomp.Text.Trim()) { $txtWPrecomp.Text.Trim() } else { $null }
    $pc1 = if ($chkWPrecomp.Checked -and $txtWPrecomp1.Text.Trim()) { $txtWPrecomp1.Text.Trim() } else { $null }
    if (($pc0 -or $pc1) -and (Test-RawFluxWrite $img $fmt)) { $r.Flux = $true; $pc0 = $null; $pc1 = $null }
    if (($pc0 -or $pc1) -and $ie.NonMfm) {
        if ($cmbWProfile.SelectedIndex -eq 3) {
            $r.Nt = @(@($(if ($slow) { @($pc0, $pc1) } else { @($pc0) })) | Where-Object { $_ -and $_ -notmatch '(^|:)\s*type\s*=' } | Select-Object -Unique)
        } else { $r.NonMfm = $true; $pc0 = $null; $pc1 = $null }
    }
    $r.P0 = $pc0; $r.P1 = $pc1
    return $r
}

function Get-WriteHeadSpecs([string]$userTs, $p0, $p1) {
    # Profil de chaque tete logique d une ecriture lente (0, 1 -> profil ou $null) : les profils $p0 et $p1 sont ceux des
    # tetes physiques (calibration) ; hswap dans le champ Pistes : la tete logique h est ecrite par la tete 1 - h
    $swap = (Get-TSpecExtras $userTs) -match '(^|:)\s*hswap\s*(:|$)'
    $m = @{}
    foreach ($h in 0, 1) { $phys = if ($swap) { 1 - $h } else { $h }; $m[$h] = if ($phys -eq 0) { $p0 } else { $p1 } }
    return $m
}

function Get-WriteCheckPlan([string]$img, [string]$fmt, [bool]$slow, $heads, $headRaw, $p0Raw, [bool]$forced) {
    # Controle de toutes les pistes apres l ecriture : @{ Post ; Forced ; ByCurve ; Blocker }. Demande par la case
    # « Controler toutes les pistes » ou impose : $forced (courbe adaptee par la calibration rapide qui precede, drapeau
    # LevelPostForce) ou, 12.8 (FIX1C, constat 3, G1), profil ecrit qui est la courbe adaptee d une calibration rapide
    # (Test-LevelAdaptedSpec sur les profils non mis a l echelle : $headRaw par tete en ecriture lente, $p0Raw sinon ;
    # ByCurve, ligne de journal). Blocker : raison pour laquelle l analyse de flux ne s applique pas (Get-WriteCheckBlocker),
    # ecriture sans controle
    $r = @{ Post = $false; Forced = [bool]$forced; ByCurve = $false; Blocker = $null }
    if (-not $r.Forced) {
        $wsp = if ($slow) { @($heads | ForEach-Object { $headRaw[$_] }) } else { @($p0Raw) }
        if (Test-LevelAdaptedSpec ([string[]]@($wsp | Where-Object { $_ }))) { $r.Forced = $true; $r.ByCurve = $true }
    }
    $r.Post = ([bool]$chkWPostCheck.Checked -or $r.Forced)
    $r.Blocker = if ($r.Post) { Get-WriteCheckBlocker $img $fmt } else { $null }
    return $r
}

function Get-WriteContentPlan([string]$img, [bool]$slow, $cp, [string]$eraseCheck, [string]$userTs, $opts) {
    # 12.12 rc9 : la verification du contenu par l application remplace-t-elle celle de gw pour cette ecriture ?
    # @{ On ; N (pistes de l image retenues par le champ Pistes) ; Sure (celles ou la comparaison decide) }. On :
    # ecriture lente, controle de toutes les pistes applique ($cp, Get-WriteCheckPlan : demande ou impose, sans raison
    # qui l empeche), module d analyse SCP present, comparaison applicable (Test-ContentRefApplies, 170 : double
    # densite d apres $eraseCheck, effacement des reecritures du controle ; options $opts de l ecriture ; champ
    # Pistes), aucune comparaison en defaut pendant la seance (Test-ContentOff) et toutes les pistes ecrites sures
    # (Get-ContentSureKeys). Decision seule : aucun journal, aucune fenetre ; lit l image (resultats gardes, 150)
    $r = @{ On = $false; N = 0; Sure = 0 }
    if (-not $slow -or -not $cp -or -not [bool]$cp.Post -or $cp.Blocker -or -not $script:ScpStatsOk) { return $r }
    if (-not (Test-ContentRefApplies $img $eraseCheck $opts $userTs) -or (Test-ContentOff $img)) { return $r }
    $set = Get-ImageTrackSet $img
    if ($null -eq $set -or $set.Count -eq 0) { return $r }
    $sel = Get-TSpecSelection $userTs
    if (@($sel.Heads).Count -eq 0) { $sel.Heads = @(0, 1) }
    $sure = Get-ContentSureKeys $img $opts
    foreach ($k in @($set.Keys)) {
        if (-not (Test-TSpecKey $sel $k)) { continue }
        $r.N++
        if ($sure.ContainsKey([string]$k)) { $r.Sure++ }
    }
    $r.On = ($r.N -gt 0 -and $r.Sure -eq $r.N)
    return $r
}

function Get-WriteVerifyPlan($cp = $null, $ctp = $null) {
    # Verification de gw pendant l ecriture de l image : @{ ByCheck ; NoVerify ; Retries ; Passes ; Args }.
    # 12.12 rc9 (decision de l utilisateur du 29/11/2026) : ByCheck : la verification du contenu par l application
    # remplace celle de gw pour cette ecriture ($ctp, Get-WriteContentPlan : ecriture lente en double densite avec le
    # controle de toutes les pistes, dont toutes les pistes ecrites sont « sures ») : le controle compare chaque piste
    # relue a l image et reecrit celles qui different, la verification de gw ferait double emploi : --no-verify, et pas
    # de --retries (gw ne reecrit une piste que sur un echec de sa verification), pour l ecriture comme pour les
    # reecritures du controle (Rep.Base, 170 ; rc10 : celles d une piste dont le contenu differe aussi). Sinon (ecriture rapide, haute densite, restauration, controle non
    # demande ou non applicable, image dont une piste n est pas sure, comparaison en defaut pendant la seance) : case
    # « Sans verification » et champ « Essais », comme en 12.10 (--no-verify si elle est cochee, --retries toujours).
    # Sans $ctp (onglet sans image, ecriture refusee) : case et champ seuls. Args : options de gw write, a leur place de
    # la 12.10 (apres --erase-empty). Passes : passes de reecriture du controle (textes). $cp (Get-WriteCheckPlan) :
    # garde pour les appelants, lu par Get-WriteContentPlan. Seule decision : Start-ImageWrite, la ligne « Ce qui va se
    # passer » (Get-WritePlan, 145), l etat et l infobulle de la case (Update-WVerifyUi, 145) et le journal la lisent.
    # Historique : 12.11 rc3, --no-verify des que le controle s appliquait (R9) ; rc4, retire : le controle ne jugeait
    # que la qualite du signal, sans comparer le contenu
    $by = [bool]($ctp -and $ctp.On)
    $r = @{ ByCheck = $by; NoVerify = ($by -or [bool]$chkWNoVerify.Checked); Retries = [int]$numWRetries.Value; Passes = [int]$numWRepair.Value; Args = @() }
    if ($r.NoVerify) { $r.Args += '--no-verify' }
    if (-not $by) { $r.Args += "--retries=$($numWRetries.Value)" }
    return $r
}

function Get-WriteZonePlan([bool]$xfer, $cp, [int]$passes) {
    # 12.11 rc7 (R16) : correction par zones au controle apres une ecriture pour un lecteur cible (Find-WriteZones, 170) :
    # @{ On ; Asked }. Asked : case « Corriger les zones ecartees de l attendu (lecteur cible) » des options avancees. On :
    # demandee, ecriture pour un lecteur cible avec le facteur par cylindre ($xfer : asymetrie attendue connue au controle),
    # controle de toutes les pistes applique ($cp, Get-WriteCheckPlan : demande ou impose, sans raison qui l empeche) et
    # 2 passes de reecriture au moins (une zone non acceptee doit pouvoir etre reecrite avec sa courbe d origine). Seule
    # decision : Start-ImageWrite (Rep.ZoneFix) et la ligne « Ce qui va se passer » (Get-WritePlan, 145) la lisent
    $r = @{ On = $false; Asked = [bool]$chkWZones.Checked }
    if ($r.Asked -and $xfer -and $cp -and [bool]$cp.Post -and -not $cp.Blocker -and $passes -ge 2) { $r.On = $true }
    return $r
}

function Get-WriteHeadFixPlan([bool]$xfer, $cp, [int]$passes) {
    # 12.13 : correction d une tete entiere au controle apres une ecriture pour un lecteur cible (Get-WriteHeadZones,
    # 170) : @{ On ; Asked }. Asked : reglage targetHeadFix (page « Parametres », actif par defaut). On : memes conditions
    # que la correction par zones (Get-WriteZonePlan) : ecriture pour un lecteur cible avec le facteur par cylindre,
    # controle de toutes les pistes applique, 2 passes de reecriture au moins (une correction reprise doit pouvoir etre
    # reecrite avec la courbe d origine). Le facteur non mesure d une tete (rc6 : ou mesure par la marge seulement) et son
    # ecart se decident au controle.
    # Start-ImageWrite (Rep.HeadFix) et la ligne « Ce qui va se passer » (Get-WritePlan, 145) la lisent
    $r = @{ On = $false; Asked = [bool](Get-Setting 'targetHeadFix') }
    if ($r.Asked -and $xfer -and $cp -and [bool]$cp.Post -and -not $cp.Blocker -and $passes -ge 2) { $r.On = $true }
    return $r
}

function Get-WriteVerifyText($vp, [string]$kind) {
    # Textes tires de la decision de Get-WriteVerifyPlan. 'seg' : segment de la ligne « Ce qui va se passer » ; 'log' :
    # ligne de journal de l ecriture ('' quand la case et le champ decident seuls) ; 'tip', 'tipn' : infobulles de la
    # case « Sans verification » et du champ « Essais » (textes de 520 quand ils decident). 12.12 rc9 : ByCheck, la
    # verification du contenu par l application remplace celle de gw
    if ($kind -eq 'seg') {
        if ($vp.ByCheck) { return (T "contenu vérifié par l'application") }
        if ($vp.NoVerify) { return (T 'sans vérification gw') }
        if ([int]$vp.Retries -gt 0) { return ((T 'vérification gw, {0} essai(s) au plus') -f "$($vp.Retries)") }
        return (T 'vérification gw, sans nouvel essai')
    }
    if ($kind -eq 'log') {
        if ($vp.ByCheck) { return (T "Vérification du contenu par l'application : chaque piste relue par le contrôle est comparée à l'image ; une piste différente est réécrite, puis relue et comparée de nouveau ; encore différente après la dernière passe, elle est déclarée illisible. gw ne vérifie pas l'écriture (--no-verify) : sa vérification, qui réessaie jusqu'à une lecture réussie, accepterait une piste qui ne se relit pas de façon fiable.") }
        return ''
    }
    if ($kind -eq 'tipn') {
        if ($vp.ByCheck) { return (T "Sans objet pour cette écriture : gw ne vérifie pas, le contrôle réécrit lui-même les pistes dont le contenu diffère de l'image.") }
        return (T '--retries : nombre de réécritures d''une piste dont la vérification échoue.')
    }
    if ($vp.ByCheck) { return (T "Sans objet pour cette écriture : le contrôle de toutes les pistes compare le contenu de chaque piste à l'image et réécrit celles qui diffèrent.") }
    return (T '--no-verify : DÉCONSEILLÉ. Supprime la relecture de contrôle de chaque piste.')
}

function Start-ImageWrite([switch]$NoWarmup) {
    if ($null -ne $script:UiMarks) { Add-UiMark (T "préparation de l'écriture") }
    # Ecriture de l image avec les parametres de l onglet (bouton ECRIRE, ecriture rapide ou lente, fin de calibration automatique)
    # Ecriture lente : prechauffage du lecteur avant la premiere ecriture (Start-WriteWarmup, chaine d ecriture prete) ;
    # NoWarmup : prechauffage passe a la demande de l utilisateur pendant la calibration qui precede
    # 12.8 (lot 1c, G1) : courbe adaptee a cette disquette par la calibration rapide qui precede : controle apres ecriture
    # impose, meme case decochee (drapeau lu une fois)
    $postForce = [bool]$script:LevelPostForce; $script:LevelPostForce = $false
    # 12.8.1 (spec-1281 § A.10) : facteur mesure sur l image par la mesure qui precede (Complete-ContentMeasure, 276), lu
    # une fois, comme LevelPostForce : il ne vaut que pour cette ecriture
    $wfNext = $script:WriteFactorNext; $script:WriteFactorNext = $null
    if (-not (Test-Path -LiteralPath $txtWFile.Text)) {
        [void](Show-AppMessage (T 'Fichier image introuvable.') (T 'Erreur') 'OK' 'Warning'); return
    }
    # 12.16 : image de 0 octet (lecture interrompue) : refusee avant tout effacement ; gw ecrirait un ADF vide comme une disquette
    # pleine de zeros. Get-Content : un lien symbolique a une taille de 0, l image qu il designe n est pas vide
    $fz = Get-Item -LiteralPath $txtWFile.Text -Force -ErrorAction SilentlyContinue
    if ($fz -and -not $fz.PSIsContainer -and [long]$fz.Length -eq 0 -and $null -eq (Get-Content -LiteralPath $txtWFile.Text -TotalCount 1 -ErrorAction SilentlyContinue)) {
        [void](Show-AppMessage ((T "Le fichier image « {0} » est vide (0 octet), après une lecture interrompue par exemple. Rien n'est écrit : choisissez une autre image.") -f $fz.Name) (T 'Erreur') 'OK' 'Warning'); return
    }
    if ($script:GwProc -and -not $script:GwProc.HasExited) { return }
    # 12.10 : ecriture pour un lecteur cible (liste « Lecteur cible » de l onglet) refusee sans courbe croisee de la famille
    # (Test-TargetWriteAllowed : journal et fenetre) ; $tgtDrive : lecteur cible dont les courbes croisees sont ecrites ('' :
    # meme lecteur, ou lecteur cible sans effet sur cette ecriture, Get-TargetWriteInfo : ligne de journal)
    if (-not (Test-TargetWriteAllowed $txtWFile.Text $cmbWFmt.Text ([bool]$chkWSlow.Checked))) { return }
    # 12.11 (lot LN-b) : avec des lecteurs enregistres, lecteur branche confirme s il y a lieu et ligne « Lecteur qui
    # ecrit » au journal (Confirm-DriveIdentity, 112) ; refus : rien n est ecrit
    if ($script:DriveReg.Count -gt 0 -and -not (Confirm-DriveIdentity -Write)) { return }
    $tw = Get-TargetWriteInfo $txtWFile.Text $cmbWFmt.Text ([bool]$chkWSlow.Checked)
    $tgtDrive = if ($tw.Applies) { [string]$tw.Tgt } else { '' }
    if ($tw.Tgt -and -not $tw.Applies -and $tw.Why) { Append-Log ((T "Lecteur cible {0} sans effet sur cette écriture : {1}.") -f "$($tw.Tgt)", "$($tw.Why)") }
    # Image flux a plusieurs tours : pistes dont le contenu change d un tour a l autre (bits faibles d une protection),
    # que gw ne reproduit pas (il n ecrit que le premier tour) : avertissement, confirmation, pas de reecriture au controle
    $script:ImageUnstable = $null; $script:ImageSrcWeak = $null; $script:ImageNoJudge = $null; $script:ImageScpFailed = $false; $script:ImageSrcOver = $null; $script:ImageSrcJit = $null
    if (-not $script:Restore -and $script:ScpStatsOk -and [System.IO.Path]::GetExtension($txtWFile.Text).ToLower() -eq '.scp') {
        # Analyse (quelques secondes pour un flux complet) mise en cache par fichier, taille et date. 12.8.2 (decision du
        # 27/10/2026) : $ov, pistes deja hors norme par leurs erreurs (Test-SrcOverErr), ni reecrites ni comptees au controle
        # 12.15 rc3 : $jk, pistes deja au-dela du jitter « bon » dans l image (cle -> jitter en ns, Get-SrcLimitNoRewrite, 170)
        $uk = @{}; $ck = @{}; $nj = @{}; $ov = @{}; $jk = @{}; $failed = $false
        $fi = Get-Item -LiteralPath $txtWFile.Text
        $ckey = "$($fi.FullName)|$($fi.Length)|$($fi.LastWriteTimeUtc.Ticks)"
        if ($script:ScpWeakCache -and $script:ScpWeakCache.Key -eq $ckey -and $null -ne $script:ScpWeakCache.Over -and $null -ne $script:ScpWeakCache.Jit) { $uk = $script:ScpWeakCache.Weak.Clone(); $ck = $script:ScpWeakCache.Crit.Clone(); $nj = $script:ScpWeakCache.NoJudge.Clone(); $ov = $script:ScpWeakCache.Over.Clone(); $jk = $script:ScpWeakCache.Jit.Clone(); $failed = [bool]$script:ScpWeakCache.Failed }
        else {
            $oldTxt = $stOp.Text; $stOp.Text = (T "Analyse de l'image flux..."); $status.Refresh()
            $form.Cursor = [System.Windows.Forms.Cursors]::WaitCursor
            try {
                $ts = Read-ScpFile $txtWFile.Text
                foreach ($tn in @($ts.Keys)) {
                    $m = Get-TrackMetrics $ts[$tn]
                    $key = "$([math]::Floor([int]$tn / 2)).$([int]$tn % 2)"
                    # Image jugee aux seuils Standard, comme un original en restauration
                    # 12.15 rc2 (C4b) : stabilite jugee StabJ (Get-TrackMetrics, 190)
                    $lv = if ($m.Bad) { 2 } else { Get-HealthLevel $m.Ooc $m.Dr $(if ($null -ne $m.StabJ) { $m.StabJ } else { $m.Stab }) $m.J $script:JitterStdOk $script:JitterStdWatch }
                    if ($m.Weak) { $uk[$key] = $true } elseif ($lv -ge 2) { $ck[$key] = $true }
                    elseif (Test-SrcOverErr $m) { $ov[$key] = $true }
                    # Courte zone instable (raccord ou protection) ou stabilite non mesurable (un seul tour, densite) : une
                    # zone instable relue sur la copie n y sera pas jugee
                    elseif ($m.ShortUnstable -or $m.Blocks -eq 0) { $nj[$key] = $true }
                    if ($lv -lt 2 -and -not $m.Weak -and -not $ov.ContainsKey($key) -and [double]$m.J -ge $script:JitterStdOk) { $jk[$key] = [double]$m.J }
                }
                $script:ScpWeakCache = @{ Key = $ckey; Weak = $uk.Clone(); Crit = $ck.Clone(); NoJudge = $nj.Clone(); Over = $ov.Clone(); Jit = $jk.Clone(); Failed = $false }
            } catch { $failed = $true } finally { $form.Cursor = [System.Windows.Forms.Cursors]::Default; $stOp.Text = $oldTxt }
        }
        if ($uk.Count -gt 0) {
            $lst = Format-TrackList (Sort-TrackKeys @($uk.Keys))
            # 12.15 (etape 12p) : champ Pistes qui les ecarte toutes : aucune n est ecrite, la question n a pas d objet
            $ukOut = Test-TSpecExcludesAll ([string]$txtWTracks.Text) @($uk.Keys)
            if ($ukOut) { Append-Log ((T "Image flux : {0} piste(s) changent d'un tour à l'autre ({1}) : bits faibles d'une protection contre la copie probable. Le champ Pistes (« {2} ») les écarte toutes : elles ne sont pas écrites.") -f "$($uk.Count)", "$lst", "$($txtWTracks.Text.Trim())") }
            else { Append-Log ((T "Image flux : {0} piste(s) changent d'un tour à l'autre ({1}) : bits faibles d'une protection contre la copie probable. gw n'en écrit que le premier tour : la protection risque de ne pas fonctionner sur la disquette écrite. Ces pistes ne sont pas réécrites par le contrôle.") -f "$($uk.Count)", "$lst") }
            # 12.8 (D3) : confirmation par frmConfirm, case qui nomme le lecteur
            $cq = @{ Title = (T 'Protection contre la copie'); Heading = (T 'Image protégée contre la copie'); Level = 'warn'; Picto = 'forbid'
                     Text = ((T "L'image {0} contient {1} piste(s) dont le contenu change d'un tour à l'autre ({2}) : bits faibles d'une protection contre la copie probable.`n`ngw n'écrit que le premier tour de chaque piste : ces bits seront figés et la protection risque de ne pas fonctionner sur la disquette écrite. N'écrivez jamais cette image sur une disquette d'origine.") -f "$([System.IO.Path]::GetFileName($txtWFile.Text))", "$($uk.Count)", "$lst")
                     Check = ((T "La disquette du lecteur {0} n'est pas une disquette d'origine") -f "$($cmbDrive.Text)"); GoText = (T 'Écrire quand même'); GoGlyph = 'Save' }
            if (-not $ukOut -and -not (Show-AppConfirm @cq)) { Append-Log (T 'Écriture annulée : image protégée non écrite.'); return }
        }
        if ($ck.Count -gt 0) {
            Append-Log ((T "Image flux : {0} piste(s) déjà critique(s) ou illisible(s) dans l'image ({1}) : piste non formatée, protection ou défaut de l'original. gw en écrit le premier tour tel quel : ces pistes ne sont ni réécrites ni comptées par le contrôle.") -f "$($ck.Count)", "$(Format-TrackList (Sort-TrackKeys @($ck.Keys)))")
        }
        $ign = @{}
        foreach ($k in @(@($uk.Keys) + @($ck.Keys) + @($ov.Keys))) { $ign[[string]$k] = $true }
        if ($ign.Count -gt 0) { $script:ImageUnstable = $ign }
        $script:ImageSrcWeak = $uk; $script:ImageNoJudge = $nj; $script:ImageScpFailed = $failed; $script:ImageSrcOver = $ov
        $script:ImageSrcJit = Get-WriteSrcJitter ([string]$txtWFile.Text) ([string]$cmbWFmt.Text) $jk
    }
    $slow = $chkWSlow.Checked
    $userTs = $txtWTracks.Text.Trim()
    $script:WriteSel = $(if ($userTs -match '(^|:)\s*[ch]\s*=') { $userTs } else { '' })      # 12.16 : lu si gw doit etre arrete (Get-GwWriteStopText, 110)
    # 12.11 (L10) : tetes ecrites et refus decides par Get-WriteHeads, dont la ligne « Ce qui va se passer » tire aussi son
    # segment ; memes fenetres et ligne de journal, dans le meme ordre
    $wh = Get-WriteHeads $txtWFile.Text $userTs ([bool]$slow) ([bool]$chkWEraseEmpty.Checked)
    if ($wh.Err) { [void](Show-AppMessage $wh.Err (T 'Erreur') 'OK' 'Warning'); return }
    $heads = $wh.Heads
    if ($wh.OneFace) { Append-Log ((T "Écriture lente : image à une seule face, seule la tête {0} est écrite.") -f "$($heads[0])") }
    # 12.8.2 : case « Effacer avant d ecrire » (150, Get-EraseMode). Disquette double densite : effacement haute frequence
    # des pistes ecrites par l operation (Get-WriteEraseKeys, memes elements du champ Pistes), commandes gw erase --hfreq en
    # tete de la file WriteQueue, avant la premiere ecriture (apres le prechauffage de l ecriture lente), puis ecriture
    # sans --pre-erase ; pistes inconnues : pre-effacement, comme avant. Haute densite, flux SCP de densite inconnue,
    # secteurs durs, TG43, --densel : --pre-erase, comme en 12.8.1. Case decochee : aucun effacement.
    # Revue 12.8.2 : $em, effacement de l ecriture (repli 'pre' si ses pistes sont inconnues) ; $emCheck, effacement des
    # reecritures du controle apres ecriture (New-WriteCheck) : selon la densite et les options de lecteur seules, les
    # pistes faibles etant toujours connues. EraseLog : pistes effacees et ecrites par l operation (Read-GwOutput), pour
    # signaler celles qui restent effacees apres un arret (Fail-Restore). 12.11 (L10) : effacement decide par
    # Get-WriteErasePlan (Mode, Check, EraseKeys), dont la ligne « Ce qui va se passer » tire aussi son segment ; memes
    # lignes de journal, dans le meme ordre
    $ep = Get-WriteErasePlan $txtWFile.Text $cmbWFmt.Text $userTs ([int[]]$heads) ([bool]$chkWPreErase.Checked)
    $emCheck = $ep.Check
    $em = $ep.Mode
    $eraseKeys = $ep.EraseKeys; $eraseCmds = @(); $script:EraseLog = $null; $script:ErasePass = $null
    if ($em -eq 'hfreq') {
        $eraseCmds = New-HfreqEraseCmds $eraseKeys (Get-TSpecExtras $userTs)
        if (@($eraseCmds).Count -gt 0) { $script:EraseLog = @{ Owner = 'write'; Round = 0; Erased = @{}; Written = @{} } }
    } elseif ($ep.Note -eq 'keys') {
        Append-Log ((T "Effacement avant l'écriture : pistes de l'image {0} inconnues, l'effacement haute fréquence ne peut pas les viser : pré-effacement de chaque piste (--pre-erase), comme avant.") -f "$([System.IO.Path]::GetFileName($txtWFile.Text))")
    } elseif ($ep.Note -eq 'scp') {
        Append-Log ((T "Effacement avant l'écriture : densité du flux {0} inconnue (module d'analyse SCP indisponible) : pré-effacement de chaque piste (--pre-erase), comme avant.") -f "$([System.IO.Path]::GetFileName($txtWFile.Text))")
    } elseif ($ep.Note -eq 'fb') { Append-Log $ep.Fb }
    # $base : toutes les options sauf --tracks et l image (reprises telles quelles par les reecritures ciblees) ;
    # en ecriture lente, sans --precomp : chaque tete a sa commande et sa valeur. 12.11 rc4 : --no-verify et --retries
    # ajoutes plus bas, a la meme place (Get-WriteVerifyPlan : case « Sans verification » et champ « Essais »)
    $base = @('write') + (Get-CommonArgs)
    if ($chkWPreErase.Checked -and $em -ne 'hfreq') { $base += '--pre-erase' }
    if ($chkWEraseEmpty.Checked) { $base += '--erase-empty' }
    # Mode Auto, image haute densite (format choisi apres l image, par exemple) : champs attendus de la branche haute densite
    # d Update-PrecompForImage (12.7 : famille hd calibrable : sa courbe, sinon le profil d origine haute densite ; haute
    # densite non calibrable : profil d origine de sa famille, jamais une courbe double densite) ; format revenu en double
    # densite apres coup : profil calibre de nouveau. 12.10 (lot 1, B1) : sauf image FM, GCR ou a codage propre
    # (Get-ImageEncoding), ecrite sans --precomp ci-dessous
    $ie = Get-ImageEncoding $txtWFile.Text $cmbWFmt.Text
    if ($cmbWProfile.SelectedIndex -eq 0 -and $chkWPrecomp.Checked -and -not $ie.NonMfm) {
        if (Get-HighDensityReason $txtWFile.Text $cmbWFmt.Text) {
            $hf = Get-HdCalibFamily $txtWFile.Text $cmbWFmt.Text
            if ($hf) { $af = Get-HdAutoFields $hf ([bool]$chkWSlow.Checked); $e0 = $af.P0; $e1 = $af.P1 }
            else { $e0 = if ((Get-ImageFamily $txtWFile.Text $cmbWFmt.Text) -eq 'long') { $script:PrecompLongDefault } else { $script:PrecompStdDefault }; $e1 = $e0 }
            if ($txtWPrecomp.Text.Trim() -ne $e0 -or $txtWPrecomp1.Text.Trim() -ne $e1) { Update-PrecompForImage $txtWFile.Text }
        } elseif ($script:WProfileHd) { Update-PrecompForImage $txtWFile.Text }
    }
    # 12.10 : ecriture pour un lecteur cible : champs --precomp attendus, ceux des courbes croisees (Set-PrecompFields : par
    # tete en ecriture lente si elles sont a jour, sinon la commune pour les deux tetes) ; champs differents (courbe adaptee
    # d une calibration rapide, champ modifie a la main, case « Ecriture lente » changee depuis) : profil de l image recalcule
    # 12.11 (rc2) : lecteur cible avec la courbe propre du lecteur qui ecrit (Xfer) : profils D de cette disquette lus avant
    # que les courbes croisees reviennent dans les champs (Get-TargetDFields : mesure qui precede, sinon courbe propre)
    $td = if ($tgtDrive -and $tw.Xfer) { Get-TargetDFields $tw ([bool]$chkWSlow.Checked) } else { $null }
    $tc = @($tw.Curves)
    # 12.15 rc2 (C3) : garde a double sens. Profil Auto, --precomp coche, codage MFM : champs remplis pour un autre couple
    # de lecteurs (lecteur qui ecrit, lecteur cible) que celui de cette ecriture (Get-PrecompFieldsOwnerChange, 220 : par
    # exemple des courbes croisees restees dans les champs pour une ecriture du lecteur pour lui-meme) : profil de l image
    # recalcule, une ligne de journal. Meme couple, ou proprietaire inconnu (configuration relue, valeurs par defaut) : garde
    # de la 12.15 rc1 ci-dessous (vers le lecteur cible), puis proprietaire pose. Cas ordinaires : aucun recalcul de plus
    $pAuto = ($cmbWProfile.SelectedIndex -eq 0 -and $chkWPrecomp.Checked -and -not $ie.NonMfm)
    $pfo = if ($pAuto) { Get-PrecompFieldsOwnerChange } else { $null }
    if ($pfo) {
        Update-PrecompForImage $txtWFile.Text
        Append-Log (Get-PrecompOwnerLogText $pfo)
    } elseif ($tgtDrive -and $tc.Count -gt 0) {
        if ($txtWPrecomp.Text.Trim() -ne [string]$tc[0].Spec -or ($slow -and $txtWPrecomp1.Text.Trim() -ne [string]$tc[$tc.Count - 1].Spec)) { Update-PrecompForImage $txtWFile.Text }
    }
    if ($pAuto -and -not ($script:PrecompFieldsOwner -and $script:PrecompFieldsOwner.Known)) { Set-PrecompFieldsOwner }
    # 12.11 (L10) : profils --precomp transmis decides par Get-WriteSpecPlan (flux ecrit tel quel, FM, GCR, profil Manuel),
    # dont la ligne « Ce qui va se passer » tire aussi le controle impose ; memes lignes de journal, dans le meme ordre
    $sp = Get-WriteSpecPlan $txtWFile.Text $cmbWFmt.Text ([bool]$slow) $ie
    # 12.15 rc3 : flux regularise demande (Restore.Regular) : ligne ecrite apres la preparation du fichier, qui seule dit si
    # des pistes l ont ete (plus bas)
    $regAsk = [bool]($script:Restore -and $script:Restore.Regular)
    if ($sp.Flux -and -not $regAsk) { Append-Log ((T "Image flux {0} écrite telle quelle (sans --format) : gw n'applique pas la précompensation à un flux, --precomp n'est pas transmis.") -f "$([System.IO.Path]::GetFileName($txtWFile.Text))") }
    $nt = @($sp.Nt)
    if ($nt.Count -gt 0) { Append-Log ((T "Profil manuel sur une image en codage {0} : --precomp {1} est transmis tel quel ; sans type=fm ou type=gcr, gw y applique la règle du MFM.") -f "$($ie.Name)", "$($nt -join ' / ')") }
    if ($sp.NonMfm) { Append-Log ((T "Image {0} en codage {1} ({2}) : écrite sans précompensation, --precomp n'est pas transmis. La précompensation de gw et la courbe du lecteur ne valent que pour le MFM.") -f "$([System.IO.Path]::GetFileName($txtWFile.Text))", "$($ie.Name)", "$($ie.Src)") }
    $pc0 = $sp.P0; $pc1 = $sp.P1
    # 12.15 rc2 (A1, A5, B4) : fichier ecrit d une copie de flux SCP (Invoke-FluxWritePrep) : $wImg, ecrit par gw et repris
    # par les reecritures du controle (Rep.WriteImage) ; l original reste l image de l onglet, la reference du controle et
    # celle de la restauration. Autre image, reglages decoches, options exclues : $wImg = l image, commandes de la rc1
    $wImg = [string]$txtWFile.Text; $script:FluxWrite = $null; $script:WriteSplice = $null
    if ([System.IO.Path]::GetExtension($wImg).ToLower() -eq '.scp') { $wImg = Invoke-FluxWritePrep $wImg ([string]$cmbWFmt.Text) (@($base) + @(Get-WriteFormatArgs)) $userTs }
    # Cloture de l etape 5 (B4) : flux regularise demande (Restore.Regular, Start-RestoreWrite, 300) mais non fait par
    # Invoke-FluxWritePrep (famille autre que standard, aucune piste regularisee, erreur) : Restore.Regular faux, pour
    # la ligne du facteur (Get-WriteFactorPlan, B3b) et le rapport : le fichier ecrit est brut
    # 12.15 rc3 : RegNo ('none'), lu par le rapport (Write-RestoreReport), et une ligne de journal
    if ($script:Restore -and $script:Restore.Regular -and -not ($script:FluxWrite -and $script:FluxWrite.Regular)) { $script:Restore.Regular = $false; $script:Restore.RegNo = 'none'; Append-Log (T "Restauration : aucune piste régularisée : le flux est écrit tel quel, sans précompensation.") }
    if ($regAsk -and $sp.Flux) {
        $fxn = [System.IO.Path]::GetFileName($txtWFile.Text)
        if (-not $script:Restore.Regular) { Append-Log ((T "Image flux {0} écrite telle quelle (sans --format) : gw n'applique pas la précompensation à un flux, --precomp n'est pas transmis.") -f "$fxn") }
        elseif ($script:FluxWrite.Prec) { Append-Log ((T "Image flux {0} : gw n'applique pas la précompensation à un flux, --precomp n'est pas transmis ; l'application l'a mise elle-même dans les pistes régularisées.") -f "$fxn") }
        else { Append-Log ((T "Image flux {0} : gw n'applique pas la précompensation à un flux, --precomp n'est pas transmis.") -f "$fxn") }
    }
    if ($script:Restore -and $script:Restore.Read -and $script:Restore.Read.Splice) { Update-RestoreSpliceWarn $script:Restore }
    # 12.8.1 (spec-1281 § A.10, decisions du 25/10/2026) : facteur de precompensation de cette ecriture
    # (Get-WriteFactorPlan : k mesure sur l image, sinon k du lecteur ; 12.10 : facteur 1 pour un lecteur cible), applique aux
    # profils des champs --precomp par ConvertTo-ScaledSpec (facteur 1 : profils identiques a l octet a ceux de la v12.8) ;
    # ecriture lente : champs des tetes physiques, donc avant le hswap ; rapide : facteur moyen des deux tetes sur le profil
    # commun. Lignes de journal avant « Ecriture lente : ... » (format inchange, profils mis a l echelle). Profils non mis a
    # l echelle gardes pour Test-LevelAdaptedSpec (compares aux enregistrements de la calibration rapide)
    $pc0Raw = $pc0; $pc1Raw = $pc1
    $wf = Get-WriteFactorPlan $txtWFile.Text $cmbWFmt.Text $slow $wfNext
    $xp = $null
    if ($td) {
        # 12.11 (rc2, spec-facteur-croise) : ecriture pour le lecteur cible : courbe de cette disquette (D, mise a l echelle par
        # le facteur comme pour le meme lecteur) x facteur par cylindre de la calibration croisee (Get-TargetTransferPlan) ;
        # profils non mis a l echelle : ceux de D (controle impose par une courbe adaptee, comme pour le meme lecteur)
        $xp = Get-TargetTransferPlan $tw $wf $td ([bool]$slow)
        $pc0Raw = $td.P0; $pc1Raw = $td.P1
        $pc0 = $xp.P0; $pc1 = $xp.P1
    } elseif ($wf.Apply) {
        if ($slow) {
            if ($pc0) { $pc0 = ConvertTo-ScaledSpec $pc0 $wf.F0 $wf.Hard }
            if ($pc1) { $pc1 = ConvertTo-ScaledSpec $pc1 $wf.F1 $wf.Hard }
        } elseif ($pc0) { $pc0 = ConvertTo-ScaledSpec $pc0 $wf.FMean $wf.Hard }
    }
    foreach ($wl in @($wf.Lines)) { Append-Log $wl }
    if ($xp) { Append-Log $xp.Line; if ($wf.Hint) { Append-Log $wf.Hint } }
    # 12.14 : precompensation adaptee a la longueur de chaque piste d une image IPF (Get-TrackLenWrite, 142 ; reglage
    # trackLenFix de la page « Parametres ») : appliquee en dernier aux profils des tetes physiques, apres le facteur de
    # la disquette, la courbe pour le lecteur cible et son recalage ; une ligne de journal, avant la premiere passe
    # d ecriture. Les reecritures du controle et des zones partent de ces profils (Rep.Base, Rep.HeadPrecomp, 170).
    # Hors champ ou reglage decoche : $tl $null, profils inchanges. Une erreur n arrete jamais l ecriture
    $tl = $null
    try { $tl = Get-TrackLenWrite ([string]$txtWFile.Text) ([string]$cmbWFmt.Text) ([bool]$slow) $userTs $heads $pc0 $pc1 $tw $tgtDrive $wf $xp $ie @{ 0 = $pc0Raw; 1 = $pc1Raw } }
    catch { $tl = $null; Append-Log ((T 'Précompensation selon la longueur des pistes non appliquée : {0}') -f "$($_.Exception.Message)") }
    if ($tl) { $pc0 = $tl.P0; $pc1 = $tl.P1; if ($tl.Line) { Append-Log $tl.Line }; if ($tl.Values) { Append-Log $tl.Values } }   # 12.15 rc2 (C4c) : Values, valeur par piste
    # 12.8 (FIX1C, constat 3, G1) : controle impose aussi quand un profil ecrit est la courbe adaptee d une calibration
    # rapide (bouton Calibrer au test rapide, puis ECRIRE sans nouvelle mesure), meme case decochee. 12.11 (L10) : controle
    # decide par Get-WriteCheckPlan (Post, ByCurve, Blocker), dont la ligne « Ce qui va se passer » tire aussi son segment.
    # 12.11 rc4 : decide ici, avant la fin de $base (sans journal : ses lignes restent plus bas, a leur place). Verification
    # de gw (Get-WriteVerifyPlan). 12.12 rc9 : remplacee par la verification du contenu de l application quand toutes
    # les pistes ecrites sont sures (Get-WriteContentPlan, sur les options de l ecriture : $base et celles du format)
    $headPcRaw = if ($slow) { Get-WriteHeadSpecs $userTs $pc0Raw $pc1Raw } else { $null }
    $cp = Get-WriteCheckPlan $txtWFile.Text $cmbWFmt.Text ([bool]$slow) $heads $headPcRaw $pc0Raw ([bool]$postForce)
    # 12.15 rc3 : table par motif (Get-PatternPlan, 143 ; reglage patternTable, decoche : aucun effet) : pistes ecrites par un
    # flux prepare, que gw ne verifie pas : le controle du contenu decide pour elles ; les pistes ecrites depuis l image
    # gardent la verification de gw ($ctp.On faux). WriteSplice : fin d ecriture dite par gw pour chaque piste du flux (110)
    $pp = Get-PatternPlan ([string]$txtWFile.Text) ([bool]$slow) $tw $tgtDrive $xp $tl $cp $heads $userTs (@($base) + @(Get-WriteFormatArgs)) ([string]$emCheck) $wf
    if ($pp.Text) { Append-Log $pp.Text }
    if ($pp.More) { Append-Log $pp.More }
    $ctp = Get-WriteContentPlan ([string]$txtWFile.Text) ([bool]$slow) $cp ([string]$emCheck) $userTs (@($base) + @(Get-WriteFormatArgs))
    if ($pp.On) { $ctp.On = $false; $script:WriteSplice = @{} }
    $vp = Get-WriteVerifyPlan $cp $ctp
    $base += $vp.Args
    if (-not $slow -and $pc0) { $base += '--precomp'; $base += $pc0 }
    $base += Get-WriteFormatArgs
    $a = $base
    if ($userTs)      { $a += "--tracks=$userTs" }
    $a += "`"$wImg`""
    $headPc = $null
    $script:WriteQueue.Clear()
    # 12.8.2 : effacement haute frequence en tete de la file (Invoke-WriteQueueNext), avant toute ecriture. Revue 12.8.2 :
    # ecriture lente sur une disquette identique a l original (restauration, « Ecraser quand meme ») : chaque tete est
    # effacee juste avant son ecriture (un arret de gw n expose que la tete en cours ; Fail-Restore cite les pistes restees
    # effacees)
    $perHead = ($slow -and $script:Restore -and $script:Restore.OnOriginal -and @($eraseCmds).Count -gt 0)
    # 12.15 : ecriture lente (« Soignee ») : N effacements complets et successifs, les memes commandes mises N fois dans la
    # file (Get-WriteErasePasses, 150 : reglage eraseHfreqPasses ; 1 en ecriture rapide et en restauration ; 1 passe :
    # file et journal de la 12.14). 12.15 rc3 : les Plain premieres passes (Get-ErasePassSplit, 150) sont des effacements
    # simples, memes commandes sans --hfreq, les suivantes haute frequence ; aucune passe simple sous PlainEraseMinPasses
    # (040). ErasePass : ligne « passe k sur N » au lancement de chaque passe (Invoke-WriteQueueNext, 160) ;
    # arret et echec d une passe : ceux d un effacement (file videe, 600). EraseLog, pistes de la ligne de journal et
    # memoire du lecteur cible : celles d une passe
    $np = if ($perHead) { 1 } else { [int](Get-WriteErasePasses ([bool]$slow)) }
    $nPlain = if ($np -gt 1) { [int](Get-ErasePassSplit $np).Plain } else { 0 }
    # 12.15 rc3, regle A (reglage hardErase ; Get-HardErasePlan, 150) : pistes difficiles seules : Pre effacements simples avant
    # les passes du reglage, Post effacements haute frequence apres elles, memes commandes et memes options de lecteur ; aucune
    # hors du champ ou sans piste difficile : file inchangee. ErasePass.Hard : suivi de ces passes (Invoke-WriteQueueNext, 160)
    $he = Get-HardErasePlan ([string]$txtWFile.Text) ([string]$cmbWFmt.Text) ([bool]$slow) ([string]$em) $np $eraseKeys $tw
    $hardCmds = @()
    if (@($he.Keys).Count -gt 0) { $hardCmds = New-HfreqEraseCmds $he.Keys (Get-TSpecExtras $userTs) }
    if (@($hardCmds).Count -gt 0) { $hardPlain = ConvertTo-PlainEraseCmds $hardCmds; for ($p = 1; $p -le [int]$he.Pre; $p++) { foreach ($ec in $hardPlain) { $script:WriteQueue.Enqueue([string[]]$ec) } } }
    if ($nPlain -gt 0) { $plainCmds = ConvertTo-PlainEraseCmds $eraseCmds; for ($p = 1; $p -le $nPlain; $p++) { foreach ($ec in $plainCmds) { $script:WriteQueue.Enqueue([string[]]$ec) } } }
    if (-not $perHead) { for ($p = $nPlain + 1; $p -le $np; $p++) { foreach ($ec in $eraseCmds) { $script:WriteQueue.Enqueue([string[]]$ec) } } }
    if (@($hardCmds).Count -gt 0) { for ($p = 1; $p -le [int]$he.Post; $p++) { foreach ($ec in $hardCmds) { $script:WriteQueue.Enqueue([string[]]$ec) } } }
    if (@($eraseCmds).Count -gt 0) {
        if ($np -gt 1) {
            $script:ErasePass = @{ N = $np; Per = @($eraseCmds).Count; Done = 0; Plain = $nPlain }
            if ($nPlain -gt 0) { Append-Log ((T "Effacement avant l'écriture (disquette double densité, lecteur {0}) : pistes {1}, en {2} passes, {3} en effacement simple puis {4} en effacement haute fréquence, puis écriture sans pré-effacement.") -f "$($cmbDrive.Text)", (Format-EraseTracks $eraseCmds), "$np", "$nPlain", "$($np - $nPlain)") }
            else { Append-Log ((T "Effacement haute fréquence avant l'écriture (disquette double densité, lecteur {0}) : pistes {1}, en {2} passes, puis écriture sans pré-effacement.") -f "$($cmbDrive.Text)", (Format-EraseTracks $eraseCmds), "$np") }
        }
        else { Append-Log ((T "Effacement haute fréquence avant l'écriture (disquette double densité, lecteur {0}) : pistes {1}, puis écriture sans pré-effacement.") -f "$($cmbDrive.Text)", (Format-EraseTracks $eraseCmds)) }
        if ($perHead) { Append-Log (T "Écriture sur une disquette identique à l'original : chaque tête est effacée juste avant son écriture.") }
        if (@($hardCmds).Count -gt 0) {
            if (-not $script:ErasePass) { $script:ErasePass = @{ N = $np; Per = @($eraseCmds).Count; Done = 0; Plain = $nPlain } }
            $script:ErasePass.Hard = @{ Keys = @($he.Keys); Pre = [int]$he.Pre; Post = [int]$he.Post; Per = @($hardCmds).Count; Seen = 0; In = '' }
        }
    }
    if ($slow) {
        # Ecriture lente : tete 0 sur tout le disque, puis tete 1 (gw applique --precomp par cylindre seulement).
        # Les champs correspondent aux tetes physiques (calibration) ; hswap : la tete logique h est ecrite par la tete 1 - h
        # (12.11, L10 : Get-WriteHeadSpecs)
        $headPc = Get-WriteHeadSpecs $userTs $pc0 $pc1
        $nCmd = 0   # commandes gw write d une ecriture avec la table par motif
        foreach ($h in $heads) {
            if ($perHead) {
                $hk = @(@($eraseKeys) | Where-Object { ([string]$_ -split '\.')[1] -eq "$h" })
                foreach ($ec in (New-HfreqEraseCmds $hk (Get-TSpecExtras $userTs))) { $script:WriteQueue.Enqueue([string[]]$ec) }
            }
            $cmd = @($base); if ($headPc[$h]) { $cmd += '--precomp'; $cmd += $headPc[$h] }
            if ($pp.On) {
                # 12.15 rc3 : cylindres ecrits depuis l image, puis cylindres du flux prepare (sans --precomp : deja dans le flux)
                $pcy = Get-PatternCyls $pp $h $userTs
                if ($pcy.Direct) { $nCmd++; $script:WriteQueue.Enqueue([string[]]($cmd + @("--tracks=c=$($pcy.Direct):h=$h", "`"$wImg`""))) }
                if ($pcy.Flux) { $nCmd++; $script:WriteQueue.Enqueue([string[]](@($base) + @("--tracks=c=$($pcy.Flux):h=$h", "`"$($pp.File)`""))) }
                continue
            }
            $script:WriteQueue.Enqueue([string[]]($cmd + @("--tracks=$(Set-TSpecHead $userTs $h)", "`"$wImg`"")))
        }
        $none = (T 'aucune')
        # 12.15 rc3 : precompensation deja dans les pistes regularisees : « aucune » ne vaut que pour gw
        if ($regAsk -and $script:Restore.Regular -and $script:FluxWrite.Prec) { $none = (T 'aucune transmise à gw (déjà mise dans les pistes régularisées)') }
        Append-Log ((T "Écriture lente : {0} commande(s) gw write, tête 0 puis tête 1 ; precomp tête 0 : {1} ; tête 1 : {2}") -f "$(if ($pp.On) { $nCmd } else { $heads.Count })", "$(if ($headPc[0]) { $headPc[0] } else { $none })", "$(if ($headPc[1]) { $headPc[1] } else { $none })")
    }
    # Prechauffage de l ecriture lente (Start-WriteWarmup) : un cylindre sur 10 des pistes ecrites, tetes ecrites
    $warmTs = if ($slow) { Get-WriteWarmupTSpec $userTs ([int[]]$heads) $txtWFile.Text } else { $null }
    # Controle impose par une courbe adaptee ($cp, decide plus haut) : la ligne de journal est celle de Complete-LevelCalib,
    # ecrite ici quand le drapeau n a pas ete pose
    if ($cp.ByCurve) { $postForce = $true; Append-Log (T 'Contrôle après écriture imposé : courbe adaptée à cette disquette.') }
    $post = [bool]$cp.Post
    $blocker = $cp.Blocker
    if ($blocker) {
        Append-Log ((T "Contrôle de toutes les pistes non applicable ({0}) : l'analyse de flux est calibrée pour le MFM double densité. Écriture sans contrôle.") -f "$blocker")
    }
    # 12.12 rc9 : verification du contenu par l application a la place de celle de gw : une ligne de journal
    $vl = Get-WriteVerifyText $vp 'log'
    if ($vl) { Append-Log $vl }
    # 12.11 rc8 (R17) : ecriture pour un lecteur cible avec le facteur par cylindre ($xp) : memoire de l ecriture en attente
    # (New-TargetWriteMemory, 172), gardee a sa fin (controle : Complete-WriteCheck, 170 ; sans controle : derniere commande
    # gw write, Update-TargetWriteMemoryGw) pour un recalage sur la relecture par le lecteur cible ; aucune sinon. Une erreur
    # de la memoire n arrete jamais l ecriture (une ligne de journal, pas de memoire). Relecture de la rc8 : memoire de
    # l ecriture precedente pour la meme paire retiree des le lancement (Set-TargetWritePending, 172)
    $script:TargetWritePending = $null
    if ($tgtDrive -and $xp) {
        try {
            # 12.14 : pistes dont la precompensation a ete adaptee a leur longueur (Mix) gardees avec la memoire, et courbe
            # de chaque tete telle qu elle est ecrite (profils adaptes : $headPc en ecriture lente, $pc0 en ecriture rapide)
            $twm = New-TargetWriteMemory $tw $wf $xp $xp.Recal ([bool]$slow) $userTs ([string]$txtWFile.Text) $heads ([bool]($post -and -not $blocker)) (@($eraseKeys | Where-Object { $_ }).Count) $(if ($tl) { $tl.Mix } else { $null }) $(if ($pp.On) { $pp } else { $null })
            if ($tl -and $tl.Plan -and $tl.Plan.On) { foreach ($lk in @($twm.H.Keys)) { $ws = if ($slow) { $headPc[[int]$lk] } else { $pc0 }; if ($ws) { $twm.H[$lk].W = [string]$ws } } }
            Set-TargetWritePending $twm
        }
        catch { $script:TargetWritePending = $null; Append-Log ((T 'Écriture pour le lecteur cible {0} non gardée en mémoire : {1}') -f "$tgtDrive", "$($_.Exception.Message)") }
    }
    # 12.11 (L11) : barre de l onglet pendant l ecriture et son controle (Start-WriteProgress, 160) : plan des commandes de
    # l ecriture (file : effacements, ecritures par tete ; ou ecriture rapide), pose avant le lancement de la premiere ;
    # affichage seulement, file et commandes inchangees
    $wpCmds = @($script:WriteQueue.ToArray()); if (-not $slow) { $wpCmds += ,$a }
    Start-WriteProgress $wpCmds ([bool]($post -and -not $blocker))
    if ($post -and -not $blocker) {
        # Options de lecteur reprises par les relectures de controle (gw read les accepte toutes)
        $readOpts = @(Get-DriveReadArgs)
        New-WriteCheck $base $txtWFile.Text $userTs ([int]$numWRepair.Value) $readOpts $headPc $emCheck
        if ($pp.On) { $script:Rep.Pat = New-PatternRep $pp }   # 12.15 rc3 : pistes du flux prepare, a verifier par le controle
        $script:Rep.HardErase = [bool](Test-HardErase ([bool]$slow) ([string]$em))   # 12.15 rc3, regle B : effacement renforce avant une reecriture (170)
        $script:Rep.WriteImage = $wImg                     # 12.15 rc2 (A1) : fichier des reecritures du controle (170)
        # 12.15 (etape 12p) : image ecrite telle quelle avec des points de fin d ecriture : leurs fenetres, ecartees du constat du
        # contenu (Add-ContentCheck, 170) ; restauration : Set-RestoreRepRules (300)
        if (-not $script:Restore -and $script:FluxWrite -and $script:FluxWrite.Win) { $script:Rep.SpliceWin = $script:FluxWrite.Win }
        $script:Rep.ByContent = [bool]$vp.ByCheck          # 12.12 rc9 : ecriture sans la verification de gw (170)
        # 12.10 : ecriture pour un lecteur cible : le controle relit avec le lecteur qui a ecrit (pas de relecture par la
        # cible) ; reecritures gardees (les pistes faibles pour la source le sont tres probablement pour la cible) ; verdict
        # complete par Complete-WriteCheck (170)
        if ($tgtDrive) { $script:Rep.Target = $tgtDrive; $script:Rep.TargetSrc = [string]$cmbDrive.Text; Append-Log ((T "Contrôle après écriture pour le lecteur cible {0} : relecture par le lecteur {1}, pas par le lecteur cible ; les pistes faibles pour le lecteur {1} sont réécrites (elles le sont très probablement aussi pour le lecteur {0}).") -f "$tgtDrive", "$($cmbDrive.Text)") }
        # 12.11 rc4 (R10) : ecriture pour le lecteur cible avec le facteur par cylindre ($xp) : le lecteur qui ecrit relira
        # une disquette ecrite expres au-dessus (ou au-dessous) de son propre besoin. Exces par cylindre memorise avec le
        # controle (courbe ecrite - D, Get-TargetTransferSpec), par tete relue : celles des commandes d ecriture, hswap
        # compris (Get-WriteHeadSpecs ; ecriture rapide : meme courbe pour les deux). Le resultat du controle en tire
        # l asymetrie attendue de chaque piste (Show-WriteCheckTable, 170). Courbe croisee telle quelle (sans $xp) : D n est
        # pas connue, rien n est memorise et le controle juge l asymetrie mesuree, comme avant
        if ($tgtDrive -and $xp) {
            $script:Rep.AsymExcess = Get-WriteHeadSpecs $userTs $xp.T[0].Excess $xp.T[1].Excess
            # 12.14 : pistes dont la precompensation a ete adaptee a leur longueur : exces calcule avec la valeur ecrite et
            # le besoin de leur longueur, lu avant Rep.AsymExcess (Get-RepAsymExcess, 170 ; Get-TrackLenAsymExcess, 142)
            if ($tl -and $tl.Asym -and $tl.Asym.Count -gt 0) { $script:Rep.AsymMix = $tl.Asym }
            if ($pp.On) { $script:Rep.Pat.Mix = $script:Rep.AsymMix; $script:Rep.AsymMix = Get-PatternAsymMix $script:Rep.AsymMix $pp }   # 12.15 rc3 : aucune asymetrie attendue
            # 12.11 rc7 (R16) : gain de l asymetrie attendue par tete relue (hswap compris, comme l exces) : 2 x pente de
            # l asymetrie relue de la mesure dont le facteur est applique ($wf.SRel, Get-WriteFactorPlan), sinon le repli
            # (Get-AsymExpGain, 190) ; une ligne de journal. Correction par zones decidee par Get-WriteZonePlan (Rep.ZoneFix,
            # lue par Find-WriteZones, 170)
            $gp = @{}; foreach ($ph in 0, 1) { $gp[$ph] = Get-AsymExpGain $(if ($null -ne $wf.SRel[$ph]) { 2 * [double]$wf.SRel[$ph] } else { [double]::NaN }) }
            $script:Rep.AsymGain = Get-WriteHeadSpecs $userTs $gp[0] $gp[1]
            # 12.15 rc2 (C4a) : origine de la pente de chaque tete (Get-AsymGainSrc, 170), et non plus « mesuree ou non »
            Append-Log (Get-AsymGainText $script:Rep.AsymGain $(Get-WriteHeadSpecs $userTs (Get-AsymGainSrc $wf 0) (Get-AsymGainSrc $wf 1)))
            $script:Rep.ZoneFix = [bool](Get-WriteZonePlan $true $cp ([int]$numWRepair.Value)).On
            # Relecture rc7 : borne de la courbe decalee sur une zone (Get-WriteZoneSpec, 170) : celle de la courbe ecrite
            # ($wf.Hard, borne de precompensation en place, Get-TargetTransferPlan)
            $script:Rep.ZoneHard = [int]$wf.Hard
            # 12.11 (version finale) : origine du facteur de la disquette et consigne de mesure, decidees maintenant, pour le
            # conseil des zones qui couvrent presque toute une tete (Get-TargetZoneAdvice, 172 ; Get-WriteZoneHeadAdvice,
            # 170). Consigne seulement : une erreur ici la laisse vide, l ecriture et ses zones n en dependent pas
            # 12.13 : correction d une tete entiere (Get-WriteHeadFixPlan ; Find-WriteZones, 170) : origine du facteur de la
            # disquette par tete relue (Rep.HeadSrc : KSrc de Get-TargetZoneAdvice) ; origine inconnue (erreur ici) : aucune
            # correction d une tete entiere (Get-WriteHeadZones)
            # 12.13 rc6 : methode du facteur mesure par tete relue (Rep.HeadBy : KBy de Get-TargetZoneAdvice ; 'marge' : la
            # correction d une tete entiere est possible aussi pour une tete d origine 'mesure')
            $script:Rep.HeadFix = [bool](Get-WriteHeadFixPlan $true $cp ([int]$numWRepair.Value)).On
            # 12.15 rc3 : la table change expres l asymetrie que ces corrections reglent
            if ($pp.On -and ($script:Rep.ZoneFix -or $script:Rep.HeadFix)) {
                $script:Rep.ZoneFix = $false; $script:Rep.HeadFix = $false
                Append-Log ((T "Corrections des zones et d'une tête entière suspendues pour cette écriture : la table par motif modifie l'asymétrie que lit le lecteur {0}.") -f "$tgtDrive")
            }
            if ($script:Rep.ZoneFix -or $script:Rep.HeadFix) { try { $script:Rep.ZoneAdvice = Get-TargetZoneAdvice $wf ([bool]$slow) $userTs ([string]$txtWFile.Text) } catch { $script:Rep.ZoneAdvice = $null } }
            $script:Rep.HeadSrc = $(if ($script:Rep.ZoneAdvice) { $script:Rep.ZoneAdvice.KSrc } else { $null })
            $script:Rep.HeadBy = $(if ($script:Rep.ZoneAdvice) { $script:Rep.ZoneAdvice.KBy } else { $null })
            # 12.15 rc3 (P5) : facteur de la disquette par tete relue (hswap compris ; ecriture rapide : moyenne des deux
            # tetes), lu avec son origine par la regle WriteZoneNoLower (Test-WriteZoneNoLower, 170), inactive par defaut
            $script:Rep.HeadK = Get-WriteHeadSpecs $userTs (Get-TargetRecalK $wf 0 ([bool]$slow)) (Get-TargetRecalK $wf 1 ([bool]$slow))
        }
        if ($script:ImageUnstable) { $script:Rep.Ignore = $script:ImageUnstable }
        $script:Rep.SrcWeak = $script:ImageSrcWeak; $script:Rep.NoJudge = $script:ImageNoJudge; $script:Rep.SrcOver = $script:ImageSrcOver; $script:Rep.SrcJit = $script:ImageSrcJit
        # 12.13 rc7 : image IPF : pistes de densite non standard (protection contre la copie) non jugees par le controle
        # (Set-WriteIpfIgnore, 170) ; une erreur ici laisse le controle comme avant
        try { $null = Set-WriteIpfIgnore $script:Rep ([string]$txtWFile.Text) } catch { }
        # SCP non analyse (module absent, restauration : voir Start-RestoreWrite) ou analyse en echec : rien n est juge
        if ([System.IO.Path]::GetExtension($txtWFile.Text).ToLower() -eq '.scp' -and ($script:ImageScpFailed -or ((-not $script:Restore) -and $null -eq $script:ImageNoJudge))) { $script:Rep.UnstDefect = $false }
        # 12.12 rc9 : flux de reference de l image lance des maintenant (gw convert, sans materiel) : il est pret bien
        # avant le controle. Une erreur ici n arrete jamais l ecriture : sans comparaison lancee, une ecriture sans la
        # verification de gw finit sur un verdict d erreur (Get-ContentVerdict, 170)
        try { Start-ContentRef $script:Rep } catch { $script:Rep.Content = $null }
        $script:Chain.Clear()
        # File WriteQueue : effacement haute frequence (12.8.2), puis en ecriture lente une ecriture par tete
        for ($i = 0; $i -lt $script:WriteQueue.Count; $i++) { $script:Chain.Enqueue({ Invoke-WriteQueueNext }) }
        if (-not $slow) { $script:WriteArgs = $a; $wStep = { Start-Gw $script:WriteArgs }; $script:Chain.Enqueue($wStep); if ($script:EraseLog) { $script:EraseLog.Step = $wStep } }   # Step (etape 12q) : ecriture encore attendue (Get-WriteStopEraseText, 170)
        $script:Chain.Enqueue({ Start-WriteCheck })
        if ($slow) { Start-WriteWarmup $warmTs ([bool]$NoWarmup) } else { Invoke-NextChainStep }
    } elseif ($slow) {
        $script:Chain.Clear()
        for ($i = 0; $i -lt $script:WriteQueue.Count; $i++) { $script:Chain.Enqueue({ Invoke-WriteQueueNext }) }
        if ($script:Restore) { $script:Chain.Enqueue({ Invoke-RestoreNext }) }   # restauration sans controle complet
        Start-WriteWarmup $warmTs ([bool]$NoWarmup)
    } elseif ($script:WriteQueue.Count -gt 0) {
        # 12.8.2 : ecriture rapide precedee de l effacement haute frequence (file WriteQueue), puis la restauration ;
        # etapes deja en attente gardees apres l ecriture, comme sans effacement
        $rest = if ($script:Restore) { @() } else { @($script:Chain.ToArray()) }
        $script:Chain.Clear()
        for ($i = 0; $i -lt $script:WriteQueue.Count; $i++) { $script:Chain.Enqueue({ Invoke-WriteQueueNext }) }
        $script:WriteArgs = $a; $wStep = { Start-Gw $script:WriteArgs }; $script:Chain.Enqueue($wStep)
        if ($script:EraseLog) { $script:EraseLog.Step = $wStep }                 # etape 12q : ecriture encore attendue (Get-WriteStopEraseText, 170)
        if ($script:Restore) { $script:Chain.Enqueue({ Invoke-RestoreNext }) }
        foreach ($s in $rest) { $script:Chain.Enqueue($s) }
        Invoke-NextChainStep
    } else {
        if ($script:Restore) { $script:Chain.Clear(); $script:Chain.Enqueue({ Invoke-RestoreNext }) }
        Start-Gw $a
    }
}

function Get-CalibState([string]$fam, [bool]$heads, [int]$nCyl = 0) {
    # Etat de la calibration utilisee par l ecriture rapide (courbe commune) ou lente (courbes par tete) :
    #  'ok'      : mesuree sur le motif de test (Method = 'motif') et, par tete, au moins aussi recente que la courbe
    #              commune : sinon Get-FamilyCurves applique la courbe commune aux deux tetes ;
    #  'content' : courbe anterieure au motif, mesuree sur le contenu d une image (biaisee) : refaite ;
    #  'stale'   : courbes par tete anterieures a la calibration commune ;
    #  'short'   : courbe plus courte que l image de nCyl cylindres (> 0) de plus de 4 cylindres (seuil de Get-LevelRef) :
    #              gw appliquerait la valeur de son dernier cylindre a tous les suivants ; refaite. Une courbe plus longue
    #              couvre l image (memes cylindres physiques) : conservee ;
    #  'none'    : absente ou incomplete.
    $keys = @(if ($heads) { "${fam}_h0", "${fam}_h1" } else { $fam })
    $missing = $false
    foreach ($k in $keys) {
        $cv = $script:PrecompCurves[$k]
        if (-not $cv) { $missing = $true } elseif ($cv.Method -ne 'motif') { return 'content' }
    }
    if ($missing) { return 'none' }
    if ($heads -and -not (Test-HeadCurvesCurrent $fam)) { return 'stale' }
    if ($nCyl -gt 0) { foreach ($k in $keys) { if (@($script:PrecompCurves[$k].Values).Count -lt $nCyl - 4) { return 'short' } } }
    return 'ok'
}

function Test-CalibCurrent([string]$fam, [bool]$heads) {
    # Calibration utilisable telle quelle par l ecriture rapide ou lente (voir Get-CalibState)
    return ((Get-CalibState $fam $heads) -eq 'ok')
}

function Set-WritePreset([string]$mode, [string]$path, [string]$source = '', [switch]$Quiet, [switch]$NoSummary) {
    # Parametres d une ecriture rapide ou lente : image entiere, profil Auto, effacement avant l ecriture (case « Effacer
    # avant d ecrire » ; 12.8.2 : haute frequence en double densite, pre-effacement en haute densite), effacement des
    # pistes vides, verification gw, 10 essais, precomp transmise. Rapide : une commande pour les deux tetes, sans controle complet.
    # Lente : tete 0 puis tete 1 (profils par tete), controle de toutes les pistes, 3 passes de reecriture, verification gw
    # gardee (12.11 rc4 : R9 retire ; 12.12 rc9 : remplacee par celle du contenu quand elle s applique, Get-WriteVerifyPlan,
    # ce que dit la ligne de journal). Les options
    # de lecteur (flippy, densel, fake index, diskdefs, secteurs durs, TG43) decrivent le materiel : conservees, comme
    # les elements step, h0.off, h1.off et hswap du champ Pistes (seuls c= et h= sont retires : image entiere).
    # Format : ADF -> amiga.amigados, ou amiga.amigados_hd d apres la taille ; image secteur brute (IMG, IMA, ST, DSK
    # sans signature CPC) : format conserve si la meme source (fichier, ou entree d archive : deux ZIP peuvent extraire
    # le meme nom) est deja celle de l onglet Ecriture, sinon (auto) et Start-PresetWrite demande de le choisir ;
    # autres images : (auto), gw deduit le format.
    # 12.12 rc9 : Quiet, carte choisie dans la page « Ecrire » (Set-WrMode, 147) : memes reglages, sans ligne de journal
    # (le lancement les rejoue avec elles)
    # 12.15 rc2 (B3a) : NoSummary, restauration (Start-RestoreWrite, 300) : sans la ligne de resume de l ecriture lente,
    # dont les 3 passes de reecriture et les 10 essais ne sont pas ceux de la restauration (RestoreRules, 580 : ses valeurs
    # sont dites par la ligne du plan de la restauration) ; les autres lignes restent. (D8-i) : resume de l ecriture lente
    # suivi du nombre de passes de l effacement (Get-WriteErasePasses, 150) ; 12.15 rc3 : et de leur partage
    # (Get-ErasePassSplit, 150) quand il y a des passes simples
    if (-not $source) { $source = $path }
    $same = ($txtWFile.Text -eq $path -and $script:PresetSource -eq $source)
    $txtWFile.Text = $path; $script:PresetSource = $source
    # 12.10 (relecture de la RC) : format pose sous la garde des liaisons : gestionnaires de la liste (520) sans effet,
    # l appelant recalcule le profil (Start-LibWrite, Start-RestoreWrite : Update-PrecompForImage) : plus de calcul du au
    # format (avant, la meme image reprise avec un autre format etait calculee une fois de plus : ligne « Profil precomp » en
    # double au journal) ; le profil et la case « Ecriture lente », poses plus bas hors de la garde, gardent leurs liaisons
    # (un calcul chacun quand ils changent, comme en 12.9)
    $sv = $script:SettingSync; $script:SettingSync = $true
    try {
        if ($path -match '\.adf$') { $cmbWFmt.SelectedItem = $(if (Test-AdfHd $path) { 'amiga.amigados_hd' } else { 'amiga.amigados' }) }
        elseif (-not ($same -and (Test-NeedsFormat $path))) { $cmbWFmt.SelectedIndex = 0 }
    } finally { $script:SettingSync = $sv }
    $cmbWProfile.SelectedIndex = 0
    # Faces de l image : effacement des pistes vides et h= d une image a une face (Get-FaceSafeWrite). 12.10 (lot 1,
    # E9-image, constat I-3) : calcul sorti dans Get-ImageFaces et Get-FaceSafeWrite, repris pour l image gardee a la fin
    # d une operation de la Bibliotheque (12.10 ; rc8 : l onglet garde tout le prereglage)
    $extras = Get-TSpecExtras $txtWTracks.Text
    $fc = Get-ImageFaces $path
    $fw = Get-FaceSafeWrite $fc ($mode -eq 'slow') $extras $true
    $chkWPreErase.Checked = $true; $chkWEraseEmpty.Checked = $fw.Empty; $chkWNoVerify.Checked = $false
    $numWRetries.Value = 10; $chkWPrecomp.Checked = $true
    $txtWTracks.Text = $fw.Tracks
    $chkWSlow.Checked = ($mode -eq 'slow')
    if ($mode -eq 'slow') {
        $chkWPostCheck.Checked = $true; $numWRepair.Value = 3
        if (-not $Quiet -and -not $NoSummary) {
            $np = [int](Get-WriteErasePasses $true); $es = Get-ErasePassSplit $np
            $et = if ($es.Plain -gt 0) { (T 'Effacement (double densité) en {0} passes : {1} en effacement simple, puis {2} en effacement haute fréquence.') -f "$np", "$($es.Plain)", "$($es.Hf)" } elseif ($np -gt 1) { (T 'Effacement haute fréquence (double densité) en {0} passes.') -f "$np" } else { (T 'Effacement haute fréquence (double densité) en 1 passe.') }
            $sl = if ($es.Plain -gt 0) { (T "Écriture lente : image entière, profil Auto, effacement avant l'écriture (simple puis haute fréquence en double densité, pré-effacement en haute densité), effacement des pistes vides, tête 0 puis tête 1, contrôle de toutes les pistes, 3 passes de réécriture ; vérification du contenu par l'application quand elle s'applique, sinon vérification gw, 10 essais.") } else { (T "Écriture lente : image entière, profil Auto, effacement avant l'écriture (haute fréquence en double densité, pré-effacement en haute densité), effacement des pistes vides, tête 0 puis tête 1, contrôle de toutes les pistes, 3 passes de réécriture ; vérification du contenu par l'application quand elle s'applique, sinon vérification gw, 10 essais.") }
            Append-Log ($sl + ' ' + $et)
        }
    } else {
        $chkWPostCheck.Checked = $false
        if (-not $Quiet) { Append-Log (T "Écriture rapide : image entière, profil Auto, effacement avant l'écriture (haute fréquence en double densité, pré-effacement en haute densité), effacement des pistes vides, vérification gw, 10 essais, les deux têtes ensemble, sans contrôle complet des pistes.") }
        if (-not $Quiet) { if ($null -ne $fw.Head) { Append-Log ((T "Image à une seule face : seule la tête {0} est écrite (h={0} dans Pistes).") -f "$($fw.Head)") } }
    }
    if (-not $Quiet) { if ($fc.Unknown) { Append-Log (T "Nombre de faces de l'image inconnu : effacement des pistes vides désactivé (seules les pistes présentes dans l'image sont écrites).") } }
    if (-not $Quiet) { if ($extras) { Append-Log ((T "Champ Pistes : éléments de lecteur conservés ({0}).") -f $extras.TrimStart(':')) } }
}

function Get-FaceSafeWrite($faces, [bool]$slow, [string]$extras, [bool]$empty) {
    # 12.10 (lot 1, E9-image, constat I-3) : reglages de securite des faces d une image (faces : Get-ImageFaces), communs a
    # Set-WritePreset (et, de la 12.10 a la rc7, a l image gardee apres la Bibliotheque). Faces inconnues -> pas d effacement
    # des pistes vides, qui effacerait la face 1 d une image simple face (gw n ecrit alors que les pistes presentes) ; une
    # seule face en ecriture rapide -> h= de cette face dans Pistes (en lente, Start-ImageWrite n ecrit deja que les faces
    # de l image). extras : elements de lecteur du champ Pistes (Get-TSpecExtras) ; empty : effacement voulu sinon.
    # Renvoie @{ Tracks : champ Pistes ; Empty : effacement des pistes vides ; Head : tete de h= pose, $null sinon }
    $r = @{ Tracks = "$extras".TrimStart(':'); Empty = ($empty -and -not $faces.Unknown); Head = $null }
    if (-not $slow -and $null -ne $faces.OneHead) { $r.Head = $faces.OneHead; $r.Tracks = "h=$($faces.OneHead)" + "$extras" }
    return $r
}

# --- Surcharge d operation (12.8, D4) -------------------------------------------
# Une ecriture depuis la Bibliotheque applique son prereglage aux controles de l onglet Ecriture (Set-WritePreset).
# 12.8 a 12.12 rc7 : le temps de l operation seulement ; l etat d avant (Save-WriteTabState) etait retabli a sa fin, sauf
# l image quand elle avait ete ecrite (12.10, E9).
# 12.12 rc8 : plus rien n est retabli (retablir obligeait a tout regler de nouveau pour reprendre une ecriture en
# echec). A la fin d une operation de la Bibliotheque, reussie, en echec, arretee ou refusee, l onglet Ecriture garde
# l image et les reglages appliques, et la configuration les enregistre : reprendre l ecriture ne demande plus de tout
# regler de nouveau. La surcharge ne sert plus qu a suivre l operation (Started, Written, Stopped, Refused) pour l avis
# de fin (Show-LibEndNotice). Image d une archive ZIP : gardee aussi, son fichier extrait a desormais un dossier propre a
# l archive (Expand-ZipEntry, 130), qu une autre archive ne remplace plus.
# La restauration (Kind 'restore', 12.8, lot 2) garde sa surcharge temporaire : seule Close-Restore la termine, et
# l onglet Ecriture est retabli.

function Enter-OpOverride([string]$kind) {
    # Surcharge deja active (operation precedente non terminee) : l etat d origine est garde
    # Finalisation 12.10 : Refused, ecriture pour un lecteur cible refusee pendant l operation (Test-TargetWriteAllowed),
    # pour l avis de fin de la Bibliotheque (Show-LibEndNotice)
    # 12.16 : Check0, Prog0 : bilan de controle et issue d ecriture d avant l operation (Show-LibEndNotice ne dit que les siens) ;
    # Hang : ecriture arretee par le surveillant (Test-GwHangEnd, 110), @{ Track ; Cal (ecriture d essai) ; Sel (champ Pistes) }
    if ($script:OpOverride) { $script:OpOverride.Stopped = $false; $script:OpOverride.Refused = $false; $script:OpOverride.EraseStop = ''; $script:OpOverride.Hang = $null; $script:OpOverride.Check0 = $script:LastCheck; $script:OpOverride.Prog0 = $script:WriteProgLast; return }
    $script:OpOverride = @{ Kind = $kind; Saved = (Save-WriteTabState); Started = $false; Written = $false; Stopped = $false; Refused = $false; Hang = $null; Check0 = $script:LastCheck; Prog0 = $script:WriteProgLast }
}

function Exit-OpOverride([switch]$Keep) {
    # Fin de la surcharge. Bibliotheque (12.12 rc8) : rien n est retabli, l onglet Ecriture garde l image et les reglages
    # de l operation ; avis de fin et configuration enregistree. Restauration : onglet Ecriture retabli (reglages retablis
    # sans ligne de journal, comme en 12.7), configuration enregistree. Keep : fin sans avis ni enregistrement (image
    # secteur dont le format est a choisir dans l onglet Ecriture, comme en 12.7)
    $o = $script:OpOverride
    if (-not $o) { return }
    $script:OpOverride = $null
    # 12.12 rc9 : issue d une operation de la Bibliotheque, pour l ecran de fin de la page « Ecrire » (Get-WrResult, 147)
    # 12.16 : ou un fichier que Studio prepare pour elle (Prep, Set-LibImageWritten)
    if ($o.Kind -eq 'library') { $script:LibOpLast = @{ Written = [bool]($o.Written -or $o.Prep); Stopped = [bool]$o.Stopped; Refused = [bool]$o.Refused; EraseStop = [string]$o.EraseStop; Hang = $o.Hang } }
    # Etape 12p : image ecrite : l onglet garde les reglages de cette ecriture, ceux d avant la page « Ecrire » sont oublies (147)
    if ($o.Kind -eq 'library' -and $o.Written) { $script:WrTabKeep = $null }
    # Etape 12r : rien d ecrit : l avis dit que l onglet garde les reglages de l operation : « Sur mesure » ou la fermeture rend les anciens
    elseif ($o.Kind -eq 'library' -and $script:WrTabKeep) { $script:WrTabKeep.Hold = $true }
    if ($Keep) { return }
    if ($o.Kind -eq 'library') { Show-LibEndNotice $o } else { Restore-WriteTabState $o.Saved }
    [void](Save-Config)
}

function Save-LibKeepImg {
    # 12.10 (lot 1, E9-image) : apres Set-WritePreset (Start-LibWrite) : image de l operation de la Bibliotheque, memorisee
    # dans la surcharge pour savoir si elle a ete ecrite (Set-LibImageWritten, avis de fin)
    $o = $script:OpOverride
    if (-not $o -or $o.Kind -ne 'library') { return }
    $o.KeepImg = @{ File = $txtWFile.Text; Fmt = $cmbWFmt.Text; Source = $script:PresetSource }
}

function Set-LibImageWritten([string[]]$gwArgs) {
    # 12.10 (lot 1, R1-corrections-revue, constat d) : Start-Gw, avant le lancement : commande gw write de l image memorisee
    # de l operation de la Bibliotheque (Save-LibKeepImg ; le motif de calibration et la mesure s ecrivent depuis TempDir)
    # -> Written. Renvoie la cle que cette commande a posee, pour la retirer si gw ne demarre pas ; '' sinon
    # 12.16 : Prep, commande gw write d un fichier que Studio prepare pour cette image : copie d un flux SCP avec ses points de
    # fin d ecriture (FluxWrite, Invoke-FluxWritePrep) ou flux de la table par motif (PatternPlan, 143) : ecrite elle aussi pour
    # l avis de fin et l ecran de fin. Cle a part : les reglages rendus a l onglet (Exit-OpOverride, WrTabKeep) suivent
    # Written seul, comme avant
    $o = $script:OpOverride
    if (-not $o -or $o.Kind -ne 'library' -or $o.Written -or -not $o.KeepImg) { return '' }
    if ($gwArgs.Count -eq 0 -or $gwArgs[0] -ne 'write') { return '' }
    if ($gwArgs -contains "`"$($o.KeepImg.File)`"") { $o.Written = $true; return 'Written' }
    if ($o.Prep) { return '' }
    $fw = $script:FluxWrite; $pp = $script:PatternPlan
    if (($fw -and $fw.Path -and [string]$fw.Src -eq [string]$o.KeepImg.File -and $gwArgs -contains "`"$($fw.Path)`"") -or
        ($pp -and $pp.File -and $gwArgs -contains "`"$($pp.File)`"")) { $o.Prep = $true; return 'Prep' }
    return ''
}

function Get-WriteModeText($s) {
    # 12.10 (lot 1, E9-image) : mode d ecriture d un etat de l onglet Ecriture (Save-WriteTabState), pour l avis de fin de
    # la Bibliotheque
    $t = if ($s.Slow) { (T 'écriture lente') } else { (T 'écriture rapide') }
    if ($s.Post) { $t += (T ', contrôle de toutes les pistes') }
    return $t
}

function Show-LibEndNotice($o) {
    # Fin d une operation de la Bibliotheque : terminee ; arretee (Stopped : bouton Arreter) ; refusee (Refused : ecriture
    # pour un lecteur cible sans courbe croisee, Test-TargetWriteAllowed) ; rien d ecrit (Written faux : calibration
    # annulee, image introuvable). 12.12 rc8 : l onglet Ecriture garde l image et les reglages que l operation a
    # appliques : la ligne de journal et l avis a cote du bouton ECRIRE (Set-WTabNotice) le disent, et comment reprendre
    # apres un arret
    $img = if ("$($txtWFile.Text)".Trim()) { [System.IO.Path]::GetFileName("$($txtWFile.Text)") } else { (T '(aucune image)') }
    $md = Get-WriteModeText @{ Slow = [bool]$chkWSlow.Checked; Post = [bool]$chkWPostCheck.Checked }
    if ($o.Refused) {
        Append-Log ((T "Bibliothèque : écriture refusée. L'onglet Écriture garde l'image et les réglages de l'opération : {0}, {1}.") -f "$img", "$md")
        Set-WTabNotice ((T "Bibliothèque : écriture refusée. L'onglet Écriture garde l'image {0} et les réglages de l'opération ({1}).") -f "$img", "$md")
    } elseif ($o.Stopped -and $o.EraseStop) {
        # Etape 12r : arret pendant l effacement (540, Get-WriteStopEraseText) : rien n est ecrit
        Append-Log ((T "Bibliothèque : opération arrêtée. L'onglet Écriture garde l'image et les réglages de l'opération : {0}, {1}. {2} Pour reprendre, cliquez sur ÉCRIRE LA DISQUETTE dans l'onglet Écriture, ou relancez l'écriture depuis la Bibliothèque.") -f "$img", "$md", "$($o.EraseStop)")
        Set-WTabNotice ((T "Image {0}. {1} Pour reprendre : ÉCRIRE LA DISQUETTE, réglages de l'opération gardés.") -f "$img", "$($o.EraseStop)")
    } elseif ($o.Stopped) {
        Append-Log ((T "Bibliothèque : opération arrêtée. L'onglet Écriture garde l'image et les réglages de l'opération : {0}, {1}. L'écriture de {0} n'est peut-être pas complète : pour la reprendre, cliquez sur ÉCRIRE LA DISQUETTE dans l'onglet Écriture, ou relancez-la depuis la Bibliothèque.") -f "$img", "$md")
        Set-WTabNotice ((T "Bibliothèque arrêtée : l'image {0} n'est peut-être pas entièrement écrite. Pour reprendre : ÉCRIRE LA DISQUETTE, les réglages de l'opération sont gardés ({1}).") -f "$img", "$md")
    } elseif ($o.Hang) {
        # 12.16 : ecriture arretee par le surveillant. Hang.Cal, et non Written : gw ecrit parfois un fichier derive de l image
        $ht = [string]$o.Hang.Track
        if ($o.Hang.Cal) {
            Append-Log ((T "Bibliothèque : opération interrompue, gw ne répondait plus pendant l'écriture d'essai de la piste {2}. L'image n'a pas été écrite. L'onglet Écriture garde l'image et les réglages de l'opération : {0}, {1}.") -f "$img", "$md", $ht)
            Set-WTabNotice ((T "Calibration interrompue à la piste {1} : l'image {0} n'a pas été écrite. Réglages de l'opération gardés.") -f "$img", $ht)
        } else {
            $do = $(if ($o.Hang.Sel) { (T "Relancez cette écriture avec le même champ Pistes (« {0} ») ; n'écrivez pas les autres pistes.") -f [string]$o.Hang.Sel } else { (T "Réécrivez l'image en entier.") })
            Append-Log ((T "Bibliothèque : opération interrompue, gw ne répondait plus pendant l'écriture de la piste {2}. La disquette n'est pas utilisable en l'état. {3} L'onglet Écriture garde l'image et les réglages de l'opération : {0}, {1}.") -f "$img", "$md", $ht, $do)
            Set-WTabNotice ((T "Écriture interrompue à la piste {1} : la disquette n'est pas utilisable en l'état. Pour réécrire l'image {0} : ÉCRIRE LA DISQUETTE, réglages de l'opération gardés.") -f "$img", $ht)
        }
    } elseif (-not ($o.Written -or $o.Prep) -or $script:GwWrProtFirst) {      # 12.16 : Prep ; ou disquette protegee, refusee des la premiere commande (110)
        Append-Log ((T "Bibliothèque : rien n'a été écrit. L'onglet Écriture garde l'image et les réglages de l'opération : {0}, {1}.") -f "$img", "$md")
        Set-WTabNotice ((T "Bibliothèque : rien n'a été écrit. L'onglet Écriture garde l'image {0} et les réglages de l'opération ({1}).") -f "$img", "$md")
    } else {
        # 12.16 : resultat dit seulement s il est certain : bilan rendu par un controle de cette operation (Get-CheckKind, 147) ;
        # sans bilan, issue de l ecriture (Wrote, celle de l ecran de fin) ; sinon le texte d avant. Le minuteur donne l avis juste
        # avant de finir la barre de l ecriture (600) : elle est finie ici, l application est au repos (sans effet si elle l est deja)
        $k = ''; $fail = $false
        if ($script:LastCheck -and -not [object]::ReferenceEquals($script:LastCheck, $o.Check0)) { $k = [string](Get-CheckKind $script:LastCheck) }
        else {
            Complete-WriteProgress
            if ($script:WriteProgLast -and -not [object]::ReferenceEquals($script:WriteProgLast, $o.Prog0)) { $fail = -not $script:WriteProgLast.Wrote }
        }
        $res = switch -CaseSensitive ($k) { 'ok' { (T 'écriture réussie') } 'watch' { (T 'écriture à vérifier') } 'redo' { (T 'écriture à refaire') } default { '' } }
        if ($res) {
            Append-Log ((T "Bibliothèque : opération terminée, {2}. L'onglet Écriture garde l'image et les réglages de l'opération : {0}, {1}.") -f "$img", "$md", "$res")
            Set-WTabNotice ((T "Bibliothèque terminée, {2} : l'onglet Écriture garde l'image {0} et les réglages de l'opération ({1}).") -f "$img", "$md", "$res")
        } elseif ($fail) {
            Append-Log ((T "Bibliothèque : l'écriture a échoué, elle est à refaire. L'onglet Écriture garde l'image et les réglages de l'opération : {0}, {1}.") -f "$img", "$md")
            Set-WTabNotice ((T "Bibliothèque : l'écriture a échoué, elle est à refaire. L'onglet Écriture garde l'image {0} et les réglages de l'opération ({1}).") -f "$img", "$md")
        } else {
            Append-Log ((T "Bibliothèque : opération terminée. L'onglet Écriture garde l'image et les réglages de l'opération : {0}, {1}.") -f "$img", "$md")
            Set-WTabNotice ((T "Bibliothèque terminée : l'onglet Écriture garde l'image {0} et les réglages de l'opération ({1}).") -f "$img", "$md")
        }
    }
}

function Set-WTabNotice([string]$text) {
    # 12.8 (FIX-PISTES) : avis dans le libelle a cote du bouton ECRIRE (lblWProfileInfo), a l encre du niveau warn de
    # frmConfirm, coupe par des points de suspension (texte complet en infobulle) ; libelle rendu a son style des qu il
    # prend un autre texte (TextChanged : profil d une autre image, calibration...)
    $script:WTabNotice = $text
    $lblWProfileInfo.AutoEllipsis = $true
    $lblWProfileInfo.ForeColor = [System.Drawing.Color]::FromArgb(138, 74, 0)
    $lblWProfileInfo.Text = $text
}

function Clear-WTabNotice {
    if (-not $script:WTabNotice -or $lblWProfileInfo.Text -eq $script:WTabNotice) { return }
    $script:WTabNotice = $null
    # 12.10 (relecture des captures) : points de suspension gardes (520 : tout texte de plus de deux lignes), encre grise
    $lblWProfileInfo.ForeColor = [System.Drawing.Color]::DimGray
}

function Update-WProfileTip {
    # 12.10 (relecture des captures) : texte complet du libelle du profil en infobulle quand il depasse ses deux lignes,
    # aucune infobulle sinon (texte, avis de la Bibliotheque ou largeur changes : 520). L infobulle propre d un Label a
    # points de suspension ne vient pas ici : sa mesure est bornee a la taille du libelle (40 px de haut au plus) ; hauteur
    # mesuree ici a la largeur du libelle, sans borne. 12.11 (L9) : trois lignes, 58 px de haut
    $h = $lblWProfileInfo.GetPreferredSize((New-Object System.Drawing.Size($lblWProfileInfo.Width, 0))).Height
    $tip.SetToolTip($lblWProfileInfo, $(if ($h -gt $lblWProfileInfo.Height) { [string]$lblWProfileInfo.Text } else { '' }))
}

function Update-WCalTip {
    # 12.10 (relecture de la RC) : texte complet du libelle de calibration de l onglet Ecriture ($lblWCal, 520 : une ligne a
    # largeur fixe, points de suspension) en infobulle quand il depasse la largeur du libelle (marge de l icone du verdict
    # comprise), aucune infobulle sinon ; appelee au changement de texte, de taille, de police et de marge (520)
    $tip.SetToolTip($lblWCal, $(if ($lblWCal.PreferredWidth -gt $lblWCal.Width) { [string]$lblWCal.Text } else { '' }))
}

function Get-WProfileText {
    # 12.8 (FIX-PISTES-2) : texte du profil de lblWProfileInfo pour les copies d etat des calibrations (Get-CalibSnapshot,
    # champs d avant une calibration rapide) ; $null quand le libelle porte l avis de fin de la Bibliotheque
    # (Set-WTabNotice) : apres un refus, Update-PrecompForImage pose le texte du profil, l avis n est pas repris
    if ($script:WTabNotice -and $lblWProfileInfo.Text -eq $script:WTabNotice) { return $null }
    return $lblWProfileInfo.Text
}

function Test-OpIdle {
    # Rien ne tourne (gw, etapes, calibration, calibration B, controle, prechauffage, detection, restauration ; la mesure
    # continue de l onglet Qualite n est pas une suite de l operation) et aucune fenetre modale n est ouverte
    if ($script:GwProc -or $script:Cal -or $script:CalRedo -or $script:LevelFieldsPending) { return $false }
    if (@('', 'quality') -notcontains (Get-AppBusy)) { return $false }
    return (@([System.Windows.Forms.Application]::OpenForms | Where-Object { $_.Modal -and $_.Visible -and -not [object]::ReferenceEquals($_, $form) }).Count -eq 0)
}

function Update-OpOverride([bool]$gwDone) {
    # Minuteur principal : fin de l operation surchargee. Verifiee juste apres le traitement de la fin d une commande gw
    # (gwDone), ou a tout autre tick si la fenetre principale peut recevoir le focus (aucune boite de message ouverte)
    $o = $script:OpOverride
    if (-not $o -or -not $o.Started) { return }
    if (-not (Test-OpIdle)) { return }
    if (-not $gwDone -and -not $form.CanFocus) { return }
    Exit-OpOverride
}

function Set-OpOverrideConfig($cfg) {
    # Save-Config pendant une operation surchargee : reglages de l onglet Ecriture d avant l operation
    # 12.12 rc8 : Bibliotheque : la configuration enregistre l onglet tel qu il est, pendant l operation comme apres (le
    # prereglage n est plus temporaire) ; seule la restauration enregistre encore l etat d avant
    $o = $script:OpOverride; $s = $o.Saved; $w = $cfg['write']
    if ($o.Kind -eq 'library') { return }
    $w['file'] = [string]$s.File; $w['format'] = [string]$s.Fmt; $w['preErase'] = [bool]$s.Pre; $w['eraseEmpty'] = [bool]$s.Empty
    $w['noVerify'] = [bool]$s.NoVer; $w['retries'] = [int]$s.Retries; $w['precompOn'] = [bool]$s.Precomp; $w['precomp'] = [string]$s.P0
    $w['precomp1'] = [string]$s.P1; $w['tracks'] = [string]$s.Tracks; $w['postCheck'] = [bool]$s.Post; $w['repairMax'] = [int]$s.Repair
    $w['slowWrite'] = [bool]$s.Slow; $w['calMode'] = [int][math]::Max(0, [int]$s.CalMode)
    $codes = $script:SettingDefs['precompProfile'].Codes
    $pc = $codes[[math]::Max(0, [math]::Min($codes.Count - 1, [int]$s.Profile))]
    $w['precompProfileCode'] = $pc; $w['precompProfile'] = Get-SettingText 'precompProfile' $pc
}

function Start-PresetWrite([string]$mode, [switch]$NoCalib, [switch]$LevelOnly) {
    # Calibration automatique si elle manque pour la famille de l image (commune en rapide, par tete en lente), puis
    # ecriture. Ecriture directe, sans calibration automatique : flux ecrit tel quel (sans --format, gw ne lui applique
    # pas la precompensation), image haute densite (12.7 : famille hd calibrable : sa courbe si elle existe, sinon le
    # profil d origine haute densite, jamais de calibration automatique), secteurs durs ou lecteur 8 pouces, densite non
    # etablie (conteneur a geometrie libre : IMD, TD0, D88, D64... ; IPF ou HFE dont la cellule sort des plages
    # mesurables), module d analyse SCP indisponible. NoCalib (restauration) : la calibration existante est conservee,
    # jamais refaite.
    $img = $txtWFile.Text
    if (-not $img -or -not (Test-Path -LiteralPath $img)) {
        [void](Show-AppMessage (T 'Fichier image introuvable.') (T 'Erreur') 'OK' 'Warning'); return
    }
    # 12.16 : image de 0 octet : refusee avant toute calibration ou mesure (Start-ImageWrite)
    $fz = Get-Item -LiteralPath $img -Force -ErrorAction SilentlyContinue
    if ($fz -and -not $fz.PSIsContainer -and [long]$fz.Length -eq 0 -and $null -eq (Get-Content -LiteralPath $img -TotalCount 1 -ErrorAction SilentlyContinue)) {
        [void](Show-AppMessage ((T "Le fichier image « {0} » est vide (0 octet), après une lecture interrompue par exemple. Rien n'est écrit : choisissez une autre image.") -f $fz.Name) (T 'Erreur') 'OK' 'Warning'); return
    }
    $ext = [System.IO.Path]::GetExtension($img).ToLower()
    $fmt = $cmbWFmt.Text
    $explicit = ($fmt -and $fmt -ne '(auto)')
    if ((Test-NeedsFormat $img) -and -not $explicit) {
        # Avant toute calibration : gw refuserait l ecriture apres coup (« Sector image requires a disk format »)
        [void](Show-AppMessage ((T "Image secteur sans géométrie ({0}) : gw exige le format.`nChoisir le format dans l'onglet Écriture, puis relancer l'écriture.") -f "$ext") (T 'Format requis') 'OK' 'Warning'); return
    }
    # 12.10 (relecture de l etape 3) : lecteur cible choisi (Get-TargetWriteInfo) ; ecriture refusee (haute densite, aucune
    # courbe croisee de la famille, courbes croisees par tete en ecriture rapide) : refus de Start-ImageWrite
    # (Test-TargetWriteAllowed) avant toute ligne de calibration ou de mesure (avant : la branche haute densite disait la
    # calibration appliquee, puis l ecriture etait refusee)
    $tw = Get-TargetWriteInfo $img $fmt ($mode -eq 'slow')
    if ($tw.Block) { Start-ImageWrite; return }
    if (@('.scp', '.raw', '.kf', '.a2r', '.ctr') -contains $ext) {
        # 12.8 (S3-FLUX, decision 2) : aucune mesure avant l ecriture d une image flux ; ligne de journal quand une mesure
        # aurait ete faite pour une image calibrable (test rapide, ou case « Mesurer la disquette » en ecriture lente) ;
        # restauration : ligne de Start-RestoreWrite
        if (-not $script:Restore -and ($cmbWCalMode.SelectedIndex -eq 2 -or (Test-WriteLevelWanted $mode))) { Write-FluxLevelSkip $img $fmt }
        Start-ImageWrite; return
    }
    # 12.10 (lot 1, B1) : image FM, GCR ou a codage propre (Get-ImageEncoding : format, extension ou en-tete, HFE FM
    # compris) : ni calibration ni mesure, elles ne mesurent que le MFM ; Start-ImageWrite ne transmet pas --precomp
    if (Test-NonMfmWrite $img $fmt) { Write-NonMfmSkip $img $fmt; Start-ImageWrite; return }
    $hd = Get-HighDensityReason $img $fmt
    if ($hd) {
        # 12.7 : haute densite calibrable (hd) : courbe de la famille appliquee par le mode Auto si elle existe, profil
        # d origine sinon ; jamais de calibration automatique ni de test rapide avant l ecriture (bareme haute densite
        # provisoire). Haute densite non calibrable : comme en 12.6.
        $hf = Get-HdCalibFamily $img $fmt
        if (-not $hf) { Append-Log ((T "Image haute densité ({0}) : pas de calibration automatique, écriture avec le profil courant.") -f "$hd"); Start-ImageWrite; return }
        $heads = ($mode -eq 'slow')
        $kind = if ($heads) { (T 'par tête') } else { (T 'commune') }
        $nc = (Get-CalibCylinders $img $fmt).NCyl
        $nc = if ($null -eq $nc) { 80 } else { [math]::Max(2, [math]::Min(84, [int]$nc)) }
        $st = Get-CalibState $hf $heads $nc
        $k0 = if ($heads) { "${hf}_h0" } else { $hf }
        $af = Get-HdAutoFields $hf $heads
        $pt = if ($af.P0 -eq $af.P1) { $af.P0 } else { (T "tête 0 : {0} ; tête 1 : {1}") -f "$($af.P0)", "$($af.P1)" }
        if ($st -eq 'ok') { Append-Log ((T "Image haute densité ({0}) : calibration {1} de la famille {2} du {3} appliquée par le mode Auto ; jamais de calibration automatique en haute densité.") -f "$hd", "$kind", (Get-CalibFamilyName $hf), "$($script:PrecompCurves[$k0].Date)") }
        else {
            # Ecriture lente sans courbes par tete, courbe commune presente : la courbe commune est ecrite pour les deux tetes
            $hcv = if ($heads) { Get-HdCommonCurve $hf } else { $null }
            $why = switch ($st) { 'stale' { (T 'courbes par tête antérieures à la courbe commune') } 'short' { (T "courbe plus courte que l'image de {0} cylindres") -f "$nc" } default { if ($hcv) { (T "aucune courbe par tête : courbe commune du {0} pour les deux têtes") -f "$($hcv.Date)" } else { (T 'aucune courbe') } } }
            Append-Log ((T "Image haute densité ({0}) : pas de calibration {1} à jour pour la famille {2} ({3}) : écriture avec le profil {4}, sans calibration automatique (jamais en haute densité). Pour calibrer : carte « Calibrer le lecteur » de l'Accueil, ou bouton « Calibrer » de l'onglet Écriture, avec une disquette haute densité sacrifiée.") -f "$hd", "$kind", (Get-CalibFamilyName $hf), "$why", "$pt")
        }
        if (Test-WriteLevelWanted $mode) { Write-LevelHdNote $hf $heads }    # 12.7 point 5 : pas de mesure en haute densite
        Start-ImageWrite; return
    }
    if ($chkWHard.Checked -or $chkWTG43.Checked) { Append-Log (T 'Secteurs durs ou lecteur 8 pouces (TG43) : pas de calibration automatique, écriture avec le profil courant.'); Start-ImageWrite; return }
    # Format gw explicite de la table non calibrable (FM, codage propre, secteurs durs, 360 tr/min, cellule hors plage :
    # Get-FormatCalibInfo, memes regles que la carte Calibration de l Accueil) : pas de calibration automatique ; GCR :
    # ligne « densite non etablie » ci-dessous, inchangee
    $fci = if ($explicit -and $script:GwFormats.Contains($fmt)) { Get-FormatCalibInfo $fmt } else { $null }
    if ($fci -and -not $fci.Cal -and $fmt -notmatch '^(commodore\.15[47]1|mac\.|apple2\.)') { Append-Log ((T "Format {0} non calibrable ({1}) : pas de calibration automatique, écriture avec le profil courant.") -f "$fmt", "$($fci.Why)"); Start-ImageWrite; return }
    $ddKnown =(@('.adf', '.ipf', '.hfe') -contains $ext) -or ($explicit -and $fmt -notmatch '^(commodore\.15[47]1|mac\.|apple2\.)')
    if (-not $ddKnown) { Append-Log ((T "Densité de l'image non établie ({0}, format déduit par gw) : pas de calibration automatique, écriture avec le profil courant.") -f "$ext"); Start-ImageWrite; return }
    $oor = Get-CellOutOfRange $img
    if ($null -ne $oor) { Append-Log ((T "Cellule de l'image hors des plages mesurables ({0} ns ; 900 à 1 100 ns en haute densité, 1 700 à 2 300 ns en double densité) : pas de calibration automatique, écriture avec le profil courant.") -f "$oor"); Start-ImageWrite; return }
    if (-not $script:ScpStatsOk) { Append-Log (T "Module d'analyse SCP indisponible : pas de calibration automatique, écriture avec le profil courant."); Start-ImageWrite; return }
    # 12.10 : lecteur cible choisi, avec effet sur cette ecriture (Get-TargetWriteInfo) : ni calibration automatique, ni test
    # rapide, ni mesure de la disquette (ils reliraient avec le lecteur du bandeau) : ecriture avec la courbe croisee telle
    # quelle (refus : plus haut, $tw)
    # 12.11 (rc2) : seulement sans courbe propre du lecteur qui ecrit (Xfer faux) ; avec elle (Xfer), test rapide et mesure
    # de la disquette comme pour le meme lecteur (lecteur du bandeau seul), jamais de calibration automatique (plus bas)
    if ($tw.Applies -and -not $tw.Xfer -and $tw.ViewWhy) { Append-Log ((T "Écriture pour le lecteur cible {0} : ni calibration automatique ni mesure de la disquette ({1}) ; écriture avec la courbe croisée telle quelle.") -f "$($tw.Tgt)", "$($tw.ViewWhy)"); Start-ImageWrite; return }   # 12.11 rc2.1 (garde)
    if ($tw.Applies -and -not $tw.Xfer) { Append-Log ((T "Écriture pour le lecteur cible {0} : ni calibration automatique ni mesure de la disquette (pas de courbe propre du lecteur {1} pour cette famille) ; écriture avec la courbe croisée telle quelle.") -f "$($tw.Tgt)", "$($cmbDrive.Text)"); Start-ImageWrite; return }
    if ($NoCalib) {
        if ($LevelOnly) {
            # 12.7 point 5 (arbitrage 15) : mesure exclue quand l image ne recouvrirait pas tout le motif. 12.8 (D5) : avec la
            # liste au test rapide aussi (LevelOnly : restauration avec la case cochee ou la liste au test rapide) :
            # cylindres preserves (c= du champ Pistes), image a une seule face, step=
            $sk = Get-LevelWriteSkip $img $fmt $txtWTracks.Text
            if ($sk) { if ($sk.Why) { Append-Log $sk.Why }; Start-ImageWrite; return }
            Start-LevelBeforeWrite $mode -Restore; return
        }
        Start-ImageWrite; return
    }
    # Test rapide : niveau mesure sur la disquette a ecrire, sur la forme de la calibration complete du lecteur. 12.8 (D5) :
    # memes exclusions que le bouton ECRIRE (Get-LevelWriteSkip : une seule face, h= pose par Set-WritePreset ; c=, step=)
    if ($cmbWCalMode.SelectedIndex -eq 2) {
        $sk = Get-LevelWriteSkip $img $fmt $txtWTracks.Text
        if ($sk) { if ($sk.Why) { Append-Log $sk.Why }; Start-ImageWrite; return }
        Start-LevelBeforeWrite $mode; return
    }
    $fam = Get-ImageFamily $img
    $heads = ($mode -eq 'slow')
    # Cylindres de l image, comme la calibration les prendrait (Test-CalibImage) : courbe plus courte refaite ('short')
    $imgCyl = (Get-CalibCylinders $img $fmt).NCyl
    $imgCyl = if ($null -eq $imgCyl) { 80 } else { [math]::Max(2, [math]::Min(84, [int]$imgCyl)) }
    $state = Get-CalibState $fam $heads $imgCyl
    $kind = if ($heads) { (T 'par tête') } else { (T 'commune') }
    if ($state -eq 'ok') {
        # Courbe non convergee gardee apres un « Annuler » : reutilisee, mais signalee
        $nc = @(@($(if ($heads) { @("${fam}_h0", "${fam}_h1") } else { @($fam) })) | Where-Object { $script:PrecompCurves[$_] -and $script:PrecompCurves[$_].Converged -eq $false })
        $kc = @(@($(if ($heads) { @("${fam}_h0", "${fam}_h1") } else { @($fam) })) | Where-Object { $script:PrecompCurves[$_] -and (Get-CurveCalc $script:PrecompCurves[$_]) -ne (Get-CurveCalcRef $script:PrecompCurves[$_]) })
        if ($kc.Count -gt 0) { Append-Log ((T "Calibration {0} de la famille {1} faite avec le calcul {2} : écriture avec cette courbe, conservée à votre demande. Pour la refaire avec le calcul actuel, bouton « Calibrer » de l'onglet Écriture.") -f "$kind", (Get-CalibFamilyName $fam), (Get-CurveCalcText $script:PrecompCurves[$kc[0]] -Plain)) }
        if ($nc.Count -gt 0) { Append-Log ((T "Calibration {0} de la famille {1} non convergée ({2}) : écriture avec cette courbe. Pour la refaire, bouton « Calibrer » de l'onglet Écriture, de préférence en test fin.") -f "$kind", (Get-CalibFamilyName $fam), "$($script:PrecompCurves[$nc[0]].Date)") }
        # 12.7 point 5 : ecriture lente, case « Mesurer la disquette » : niveau et surface mesures sur la disquette a ecrire
        if (Test-WriteLevelWanted $mode) {
            # Arbitrage 15 : pas de mesure si l image ne recouvre pas tout le motif (une face, step= garde par Set-WritePreset)
            $sk = Get-LevelWriteSkip $img $fmt $txtWTracks.Text
            if ($sk) { if ($sk.Why) { Append-Log $sk.Why }; Start-ImageWrite; return }
            Start-LevelBeforeWrite $mode -Measure; return
        }
        Start-ImageWrite; return
    }
    # 12.11 (rc2) : lecteur cible (Xfer) : la calibration automatique ecrirait une nouvelle courbe propre du lecteur qui ecrit
    # (Sp, reference du facteur de la calibration croisee) : jamais ; ecriture avec la courbe propre en place
    if ($tw.Xfer) { Append-Log ((T "Écriture pour le lecteur cible {0} : pas de calibration automatique du lecteur {1} (calibration {2} de la famille {3} absente ou à refaire) ; écriture sans mesure de la disquette, avec la courbe propre du lecteur {1} et le facteur par cylindre de la calibration croisée.") -f "$($tw.Tgt)", "$($cmbDrive.Text)", "$kind", (Get-CalibFamilyName $fam)); Start-ImageWrite; return }
    switch ($state) {
        'content' { Append-Log ((T "La calibration {0} de la famille {1} a été mesurée sur le contenu d'une image, avant le motif de test : elle est refaite.") -f "$kind", (Get-CalibFamilyName $fam)) }
        'stale'   { Append-Log ((T "Courbes par tête de la famille {0} antérieures à la calibration commune : elles sont refaites.") -f (Get-CalibFamilyName $fam)) }
        'short'   {
            $sk = @(if ($heads) { "${fam}_h0", "${fam}_h1" } else { $fam }) | ForEach-Object { @($script:PrecompCurves[$_].Values).Count } | Measure-Object -Minimum
            Append-Log ((T "Calibration {0} de la famille {1} mesurée sur {2} cylindres seulement, image de {3} cylindres : elle est refaite.") -f "$kind", (Get-CalibFamilyName $fam), "$($sk.Minimum)", "$imgCyl")
        }
        default   { Append-Log ((T "Aucune calibration {0} pour la famille {1} : calibration automatique, puis écriture.") -f "$kind", (Get-CalibFamilyName $fam)) }
    }
    $script:AfterCalib = 'write'
    Start-PrecompCalib
    if (-not $script:Cal) { $script:AfterCalib = ''; Append-Log (T 'Écriture annulée : la calibration n''a pas été lancée.') }
}

function Test-WriteLevelWanted([string]$mode) {
    # 12.7 point 5 : mesure de la disquette avant une ecriture lente demandee (case chkWLevel) : ecriture lente, liste
    # « Calibration precomp » au test standard ou au test fin (au test rapide : chemins de la 12.6, inchanges) ; en
    # restauration, liste de l onglet Ecriture d avant la restauration (Restore.Saved, la restauration la met au test fin)
    if ($mode -ne 'slow' -or -not $chkWLevel.Checked) { return $false }
    $cm = if ($script:Restore -and $script:Restore.Saved) { [int]$script:Restore.Saved.CalMode } else { [int]$cmbWCalMode.SelectedIndex }
    return ($cm -ne 2)
}

function Get-WriteLevelKind([string]$img, [string]$fmt) {
    # 12.7 point 5 : image de l onglet Ecriture pour la mesure avant l ecriture lente, memes regles que Start-PresetWrite :
    # 'dd' (calibrable en double densite, calibration rapide possible), 'hd' (haute densite calibrable : pas de
    # calibration rapide, arbitrage 8), '' (non calibrable : flux, image secteur sans format, secteurs durs, TG43, format
    # non calibrable, densite non etablie, cellule hors plage, module d analyse SCP absent)
    $ext = [System.IO.Path]::GetExtension($img).ToLower()
    $explicit = ($fmt -and $fmt -ne '(auto)')
    if (@('.scp', '.raw', '.kf', '.a2r', '.ctr') -contains $ext) { return '' }
    if ((Test-NeedsFormat $img) -and -not $explicit) { return '' }
    if (Test-NonMfmWrite $img $fmt) { return '' }    # 12.10 (lot 1, B1) : FM, GCR ou codage propre (HFE FM compris)
    if (Get-HighDensityReason $img $fmt) { if (Get-HdCalibFamily $img $fmt) { return 'hd' }; return '' }
    if ($chkWHard.Checked -or $chkWTG43.Checked) { return '' }
    $fci = if ($explicit -and $script:GwFormats.Contains($fmt)) { Get-FormatCalibInfo $fmt } else { $null }
    if ($fci -and -not $fci.Cal -and $fmt -notmatch '^(commodore\.15[47]1|mac\.|apple2\.)') { return '' }
    if (-not ((@('.adf', '.ipf', '.hfe') -contains $ext) -or ($explicit -and $fmt -notmatch '^(commodore\.15[47]1|mac\.|apple2\.)'))) { return '' }
    if ($null -ne (Get-CellOutOfRange $img)) { return '' }
    if (-not $script:ScpStatsOk) { return '' }
    return 'dd'
}

function Write-LevelHdNote([string]$hf, [bool]$heads) {
    # 12.7 point 5 : pas de calibration rapide en haute densite (arbitrage 8) : ligne de journal, puis ecriture avec les
    # champs du mode Auto (Get-HdAutoFields : courbes par tete a jour en ecriture lente, sinon courbe commune, sinon
    # profil d origine haute densite)
    $cur = ($heads -and (Test-HeadCurvesCurrent $hf)) -or [bool](Get-HdCommonCurve $hf)
    if ($cur) { Append-Log (T 'Mesure de la disquette non disponible en haute densité : écriture avec la courbe HD du lecteur.') }
    else { Append-Log (T "Mesure de la disquette non disponible en haute densité : écriture avec le profil d'origine.") }
}

function Test-FluxImage([string]$img) {
    # Image flux (SCP, KryoFlux, A2R, CTR) : transitions enregistrees, et non pistes de bits ou secteurs
    return (@('.scp', '.raw', '.kf', '.a2r', '.ctr') -contains [System.IO.Path]::GetExtension("$img").ToLower())
}

function Test-RawFluxWrite([string]$img, [string]$fmt) {
    # 12.8 (S3-FLUX, decision 2 du 21/10/2026) : image flux ecrite sans --format (meme regle que Get-WriteFormatArgs) :
    # gw l ecrit telle quelle et n applique --precomp qu aux pistes MasterTrack (tools/write.py de gw 1.23 : images a
    # cellules ou a secteurs, flux decode par --format) : precompensation ignoree
    return ((Test-FluxImage $img) -and -not ($fmt -and $fmt -ne '(auto)'))
}

function Get-WriteSrcJitter([string]$img, [string]$fmt, $jit) {
    # 12.15 rc3 : jitter des pistes de l image deja au-dela du seuil « bon » ($jit : cle -> ns), que le controle attribue a la
    # source (Rep.SrcJit, Get-SrcLimitNoRewrite, 170) : image flux ecrite telle quelle seulement. Ecrite avec un format, gw la
    # decode et ecrit un flux neuf, sans le jitter de l image : $null
    if (Test-RawFluxWrite $img $fmt) { return $jit }
    return $null
}

# --- 12.15 rc2 (A1, A5, B4) : fichier ecrit d une copie de flux SCP (New-FluxWriteImage, 192) ---------------------------

function Get-FluxWriteDst([string]$img) {
    # Chemin du fichier derive : « <original> - ecriture.scp », a cote de l original lu en restauration, sinon dans le
    # dossier temporaire de l application (l image de l onglet Ecriture n est jamais touchee ni son dossier encombre)
    # Cloture de l etape 5 : nom fixe, quelle que soit la langue de l interface (un seul fichier par original)
    $nm = [System.IO.Path]::GetFileNameWithoutExtension($img) + ' - écriture.scp'
    if ($script:Restore) { return (Join-Path ([System.IO.Path]::GetDirectoryName($img)) $nm) }
    return (Join-Path $script:TempDir $nm)
}

function Test-FluxWriteOpts($opts, [string]$userTs) {
    # Options qui excluent le fichier derive (chemin de la rc1) : celles de gw qui changent le calage ou le sens des tours
    # (--reverse, --hard-sectors, --gen-tg43, --fake-index=, --densel=) et les elements de lecteur du champ Pistes
    # (Get-TSpecExtras : step, hswap, decalages de tete). Rend la premiere trouvee, '' sinon
    foreach ($o in @($opts)) { if ("$o" -match '^--(reverse|hard-sectors|gen-tg43)$' -or "$o" -match '^--(fake-index|densel)=') { return [string]$o } }
    $x = Get-TSpecExtras $userTs
    if ($x) { return $x.TrimStart(':') }
    return ''
}

function Test-RestoreRegularWanted {
    # 12.15 rc2 (B4) : flux regularise par l application : restauration en copie de flux, reglage restoreRegular coche,
    # jamais sur une disquette identique a l original (Restore.OnOriginal)
    $r = $script:Restore
    if (-not $r -or [string]$r.Mode -ne 'flux' -or $r.OnOriginal) { return $false }
    return [bool](Get-Setting 'restoreRegular')
}

function Get-FluxRegularPrec([string]$drive, $plan) {
    # 12.15 rc2 (B4) : precompensation par piste du flux regularise : courbe standard du lecteur qui ecrit
    # (Get-DriveFamilyCurves, 220 : par tete si elles sont a jour, sinon commune), valeur de gw au cylindre (Get-SpecValue),
    # au plus CalHardMaxNs (ScpStats.Regularize la borne encore a 0,15 cellule). $null sans courbe de ce lecteur
    $cvs = Get-DriveFamilyCurves $drive 'std' $true
    if (@($cvs).Count -eq 0) { return $null }
    $out = @{}
    if (-not $plan -or -not $plan.Tracks) { return $out }
    foreach ($k in @($plan.Tracks.Keys)) {
        $cy = [int](([string]$k -split '\.')[0]); $h = [int](([string]$k -split '\.')[1])
        $cv = if (@($cvs).Count -ge 2) { $cvs[$h] } else { $cvs[0] }
        if (-not $cv -or -not $cv.Spec) { continue }
        $out[[string]$k] = [math]::Min([int](Get-SpecValue ([string]$cv.Spec) $cy), [int]$script:CalHardMaxNs)
    }
    return $out
}

function Invoke-FluxWritePrep([string]$img, [string]$fmt, $opts, [string]$userTs) {
    # Fichier ecrit d une copie de flux SCP (Start-ImageWrite), apres les profils : image SCP ecrite telle quelle (sans
    # --format), reglage fluxSplice (FluxSpliceOn) ou flux regularise (Test-RestoreRegularWanted), options compatibles
    # (Test-FluxWriteOpts). Point de fin d ecriture de chaque piste pris sur l original (Get-FluxSplicePlan, 190), fichier
    # derive ecrit par New-FluxWriteImage (192). $script:FluxWrite = @{ Src ; Path ; Splice (bloc WRSP ecrit) ; Points
    # (pistes ecrites avec un point) ; Zeroed (point retire par la garde du flux regularise : fin a l index) ; Regular ;
    # Reg ; Raw (flux regularise : pistes recopiees telles quelles) ; Prec (precompensation d une courbe du lecteur mise dans
    # les pistes regularisees) ; NoFollow (pistes ou gw n a pas suivi le point, Test-FluxWriteGwSplice, 170) }. Rend le chemin que gw ecrit, et
    # que les reecritures du controle reprennent (Rep.WriteImage) : le fichier derive, sinon l original (chemin de la rc1,
    # aucun fichier) : autre image, reglages decoches, options exclues, bloc d extension deja present (image ecrite telle
    # quelle, une ligne), aucun point et aucune piste regularisee, erreur (une ligne : l original est ecrit)
    $script:FluxWrite = $null; $script:WriteSplice = @{}
    if ([System.IO.Path]::GetExtension($img).ToLower() -ne '.scp' -or -not (Test-RawFluxWrite $img $fmt)) { return $img }
    $reg = [bool](Test-RestoreRegularWanted)
    $spl = [bool]$script:FluxSpliceOn
    if (-not $spl -and -not $reg) { return $img }
    if (Test-FluxWriteOpts $opts $userTs) { return $img }
    if (-not $script:ScpStatsOk) { return $img }
    $name = [System.IO.Path]::GetFileName($img)
    $rs = [bool]$script:Restore
    $oldTxt = $stOp.Text
    try {
        $stOp.Text = (T 'Préparation du flux de la copie…'); $status.Refresh()
        $d = [System.IO.File]::ReadAllBytes($img)
        if ($null -ne (Get-ScpExtBlock $d)) {
            Append-Log ((T "Écriture du flux : l'image {0} porte déjà un bloc d'extension (points de fin d'écriture de gw) : elle est écrite telle quelle.") -f "$name")
            return $img
        }
        $plan = Get-FluxSplicePlan $img $d
        $keep = @{}; $prec = @{}; $drv = [string]$cmbDrive.Text; $joinRaw = @()
        if ($reg) {
            $rd = $script:Restore.Read
            if ($rd) { foreach ($h in @($rd.CritKeys, $rd.WeakKeys, $rd.UnstKeys, $rd.NoMeas, $rd.OverKeys, $rd.ZoneKeys, $rd.UnfKeys, $rd.ZoneFail)) { if ($h) { foreach ($k in @($h.Keys)) { $keep[[string]$k] = $true } } } }
            # 12.15 rc3 : piste au raccord du duplicateur (JoinKeys) regularisee : le raccord, cherche a moins de ScpIdxZoneNs
            # de l index, est dans les bouts de tour laisses bruts (FluxRegularKeepNs). Bouts plus courts que cette zone :
            # piste recopiee telle quelle ; $joinRaw : pistes gardees pour ce seul motif
            if ($rd -and $rd.JoinKeys -and [long]$script:FluxRegularKeepNs -lt [long]$script:ScpIdxZoneNs) {
                foreach ($k in @($rd.JoinKeys.Keys)) { if (-not $keep.ContainsKey([string]$k)) { $keep[[string]$k] = $true; $joinRaw += [string]$k } }
            }
            $fam = Get-ImageFamily $img $fmt
            if ($fam -cne 'std') { $reg = $false; Append-Log ((T "Restauration : flux non régularisé : original hors de la double densité standard ({0}).") -f "$fam") }
            else {
                $prec = Get-FluxRegularPrec $drv $plan
                if ($null -eq $prec) { $prec = @{}; Append-Log ((T "Restauration : aucune courbe de précompensation du lecteur {0} : flux régularisé écrit sans précompensation.") -f "$drv") }
            }
        }
        if (-not $spl -and -not $reg) { return $img }
        $dst = Get-FluxWriteDst $img
        $b = New-FluxWriteImage $img $dst $plan $spl $reg $keep $prec $d
        $risk = @(); if ($spl -and $plan) { $risk = Sort-TrackKeys @(@($plan.Risk) + @($b.Zeroed) | Select-Object -Unique) }
        if (-not $b.Ok) {
            if (@('none', 'scp') -notcontains [string]$b.Why) { Append-Log ((T "Écriture du flux : copie avec les points de fin d'écriture non créée ({0}) : l'original est écrit, chaque piste finit à l'index.") -f "$($b.Why)") }
            elseif (-not $rs -and $risk.Count -gt 0) { Append-Log ((T "Écriture du flux : sur {0} piste(s) ({1}), l'index tombe au milieu des données, sans espace vide sûr : leur écriture finira à l'index.") -f "$($risk.Count)", "$(Format-TrackList $risk)") }
            return $img
        }
        $pts = Sort-TrackKeys @($b.Points); $zer = Sort-TrackKeys @($b.Zeroed)
        $wn = $null
        if (-not $rs -and $pts.Count -gt 0) { $wn = Get-ContentSpliceWin $plan; foreach ($k in @($wn.Keys)) { if ($pts -notcontains $k) { $wn.Remove($k) } } }
        $script:FluxWrite = @{ Src = $img; Path = [string]$b.Path; Splice = ($pts.Count -gt 0); Points = @($pts); Zeroed = @($zer); Regular = ($reg -and @($b.Reg).Count -gt 0); Reg = @($b.Reg); NoFollow = @(); Raw = @(); Prec = $false; Win = $wn }
        if ($reg) {
            $raw = Sort-TrackKeys @(@($b.Kept) + @($b.Guard.Keys) | Select-Object -Unique)
            $script:FluxWrite.Raw = @($raw); $script:FluxWrite.Prec = ($prec.Count -gt 0)
            Append-Log ((T "Restauration : flux préparé pour l'écriture : {0} piste(s) régularisée(s) (intervalles ramenés à leur longueur exacte, contenu et vitesse des zones gardés), {1} piste(s) recopiée(s) telles quelles (protection, zones de vitesse non cherchées, zone instable, piste critique, hors norme, non mesurée ou non formatée, garde de la régularisation : {2}).") -f "$(@($b.Reg).Count)", "$($raw.Count)", "$(if ($raw.Count) { Format-TrackList $raw } else { T 'aucune' })")
            if ($joinRaw.Count -gt 0) { Append-Log ((T "Restauration : {0} piste(s) avec un raccord d'écriture près de l'index recopiée(s) telles quelles : les bouts de tour laissés intacts sont plus courts que la zone où ce raccord est cherché ({1}).") -f "$($joinRaw.Count)", "$(Format-TrackList (Sort-TrackKeys $joinRaw))") }
            $ga = Sort-TrackKeys @($b.Guard.Keys | Where-Object { [string]$b.Guard[$_] -ceq 'amb' })
            if ($ga.Count -gt 0) { Append-Log ((T "Restauration : {0} piste(s) recopiée(s) telles quelles : plusieurs intervalles y tombent entre deux longueurs, et leur donner une longueur exacte pourrait changer une protection ({1}).") -f "$($ga.Count)", "$(Format-TrackList $ga)") }
            $gk = Sort-TrackKeys @($b.Guard.Keys | Where-Object { [string]$b.Guard[$_] -cne 'amb' })
            if ($gk.Count -gt 0) { Append-Log ((T "Restauration : {0} piste(s) recopiée(s) telles quelles par une garde de la régularisation (suite des classes ou durée du tour changée, intervalle trop long, cellule hors double densité) : {1}.") -f "$($gk.Count)", "$(Format-TrackList $gk)") }
        }
        if ($pts.Count -gt 0) {
            $us = [double]::MaxValue
            foreach ($k in $pts) { $p = $plan.Tracks[[string]$k]; $x = [double]$p.BeforeSync * [double]$p.Cell / 1000.0; if ($x -lt $us) { $us = $x } }
            if ($rs) { Append-Log ((T "Écriture du flux : fin d'écriture placée dans un espace vide sur {0} piste(s) ({1}), à {2} µs de la synchro suivante au moins. Fichier écrit : {3}. L'original n'est pas modifié.") -f "$($pts.Count)", "$(Format-TrackList $pts)", (Format-UiNum $us '0'), "$($b.Path)") }
            else { Append-Log ((T "Écriture du flux : sur {0} piste(s) ({1}), l'index tombe au milieu des données. La fin de leur écriture est placée dans un espace vide de la piste. Fichier écrit : une copie de l'image avec ce point de fin, dans le dossier temporaire de Studio.") -f "$($pts.Count)", "$(Format-TrackList $pts)") }
        }
        if ($zer.Count -gt 0) { Append-Log ((T "Écriture du flux : sur {0} piste(s) ({1}), le point de fin d'écriture ne retombe pas au même endroit du flux régularisé : leur écriture finira à l'index.") -f "$($zer.Count)", "$(Format-TrackList $zer)") }
        if (-not $rs -and @($plan.Risk).Count -gt 0) { $rk = Sort-TrackKeys @($plan.Risk); Append-Log ((T "Écriture du flux : sur {0} piste(s) ({1}), l'index tombe au milieu des données, sans espace vide sûr : leur écriture finira à l'index.") -f "$($rk.Count)", "$(Format-TrackList $rk)") }
        if ($rs -and -not $pts.Count -and $reg) { Append-Log ((T "Écriture du flux : fichier écrit : {0}. L'original n'est pas modifié.") -f "$($b.Path)") }
        return [string]$b.Path
    } catch {
        $script:FluxWrite = $null
        Append-Log ((T "Écriture du flux : copie avec les points de fin d'écriture non créée ({0}) : l'original est écrit, chaque piste finit à l'index.") -f "$($_.Exception.Message)")
        return $img
    } finally { $stOp.Text = $oldTxt }
}

function Write-FluxLevelSkip([string]$img, [string]$fmt) {
    # 12.8 (S3-FLUX, decision 2) : aucune mesure de la disquette (calibration rapide ou mesure complete) avant l ecriture
    # d une image flux, depuis le bouton ECRIRE et la Bibliotheque (restauration : Start-RestoreWrite) : ligne de journal.
    # Flux decode par --format : gw lui applique la precompensation, mais la mesure ne se fait pas non plus
    $n = [System.IO.Path]::GetFileName("$img")
    if (Test-RawFluxWrite $img $fmt) { Append-Log ((T "Mesure de la disquette avant l'écriture non faite : image flux {0}, écrite telle quelle, à laquelle gw n'applique pas la précompensation (flux sans --format). Écriture sans mesure.") -f "$n") }
    else { Append-Log ((T "Mesure de la disquette avant l'écriture non faite : image flux {0}, décodée par --format={1} ; la disquette n'est pas mesurée avant l'écriture d'une image flux. Écriture sans mesure.") -f "$n", "$fmt") }
}

function Write-NonMfmSkip([string]$img, [string]$fmt) {
    # 12.10 (lot 1, B1) : ni calibration ni mesure de la disquette avant l ecriture d une image FM, GCR ou a codage propre
    # (Start-PresetWrite, bouton ECRIRE) : ligne de journal. Profil Manuel avec --precomp coche : la ligne de Start-ImageWrite
    # (champ transmis tel quel) la remplace, l ecriture n etant pas sans precompensation
    if (Test-ManualPrecomp) { return }
    $ie = Get-ImageEncoding $img $fmt
    Append-Log ((T "Image {0} en codage {1} : pas de calibration (elle ne mesure que le MFM), écriture sans précompensation.") -f "$([System.IO.Path]::GetFileName("$img"))", "$($ie.Name)")
}

function Test-ManualPrecomp {
    # 12.10 (lot 1, revue2, R-6) : profil Manuel avec --precomp coche : Start-ImageWrite transmet le champ tel quel, meme sur
    # une image FM, GCR ou a codage propre. Textes « ecrite sans precompensation » omis dans ce cas (Write-NonMfmSkip,
    # refus de Test-CalibImage, et raisons de Get-FormatCalibInfo qu il demande, parametre manual)
    return ($cmbWProfile.SelectedIndex -eq 3 -and $chkWPrecomp.Checked)
}

function Get-LevelWriteSkip([string]$img, [string]$fmt, [string]$ts) {
    # 12.7 point 5 (arbitrage 15) : mesure de la disquette avant l ecriture lente exclue quand l image ne recouvrirait pas
    # tout le motif. La mesure ecrit le motif sur 4 a 9 cylindres par tete, sur tout le disque et les deux tetes
    # (Start-LevelCalib : c=...:h=0-1), sans le champ Pistes. Renvoie $null (mesure possible) ou @{ Why } : ligne de
    # journal, vide quand Start-ImageWrite refusera l ecriture lente (son message s affiche alors avant toute ecriture du
    # motif). Cas, dans cet ordre :
    #  - champ Pistes avec c=, h= ou step= (step= : pistes physiques que la mesure, sans le pas, ne vise pas) ;
    #  - faces de l image inconnues avec « Effacer les pistes vides », en ecriture lente : refus de Start-ImageWrite (memes
    #    regles, sans h=). 12.8 (lot 2, PRE-BANC § 4) : en ecriture rapide, ce refus n existe pas (gw ecrit toutes les
    #    pistes du format) : faces du format, comme sans la case (12.8 avant ce correctif : mesure sautee sans ligne) ;
    #  - image a une seule face : faces de l image (Get-ImageTrackSet), sinon tetes du format gw d une image secteur.
    # 12.11 (L10) : Code, cas rendu ('tracks', 'faces', 'face'), lu par Get-WriteLevelPlan ; appelants inchanges
    $ts = "$ts".Trim()
    if ($ts -and [regex]::IsMatch(":$ts", ':\s*(c|h|step)\s*=')) { return @{ Code = 'tracks'; Why = ((T "Mesure de la disquette avant l'écriture non faite : le champ Pistes (« {0} ») limite les pistes écrites ; le motif de test resterait sur des cylindres que l'image ne recouvre pas. Écriture sans mesure.") -f "$ts") } }
    $set = Get-ImageTrackSet $img
    if ($null -eq $set) {
        if ($chkWEraseEmpty.Checked -and $chkWSlow.Checked) { return @{ Code = 'faces'; Why = '' } }
        $fe = if ($fmt -and $fmt -ne '(auto)' -and $script:GwFormats.Contains($fmt)) { $script:GwFormats[$fmt] } else { $null }
        $hs = @(if ($fe -and [int]$fe.Heads -eq 1) { 0 } else { 0, 1 })
    } else { $hs = @(@($set.Keys) | ForEach-Object { [int](([string]$_ -split '\.')[1]) } | Sort-Object -Unique) }
    if ($hs.Count -eq 1) { return @{ Code = 'face'; Why = (T "Mesure de la disquette avant l'écriture non faite : image à une seule face ; le motif de test resterait sur l'autre face, que l'image n'écrit pas. Écriture sans mesure.") } }
    return $null
}

function Start-WriteTabWrite {
    # 12.7 point 5 : bouton ECRIRE de l onglet Ecriture. Ecriture lente avec la case « Mesurer la disquette avant
    # l ecriture lente » (Test-WriteLevelWanted), image calibrable en double densite, profil Auto, --precomp coche, image
    # qui recouvre tout le motif (Get-LevelWriteSkip) : niveau et etat de la surface mesures sur la disquette inseree
    # (Start-LevelBeforeWrite -Measure), puis ecriture. Haute densite : ligne de journal, puis ecriture. Sinon :
    # Start-ImageWrite, comme en 12.6 (jamais de calibration automatique depuis ce bouton en test standard ou fin).
    # 12.8 (D5) : liste au « Test rapide » : meme regle que la Bibliotheque, ecriture rapide ou lente : niveau mesure sur
    # la disquette a ecrire (Start-LevelBeforeWrite ; sans reference utilisable : ecriture refusee, jamais de calibration
    # complete depuis ce bouton, validation du 19/10), memes conditions (densite, profil Auto, --precomp, image qui
    # recouvre le motif)
    # 12.8 (FIX-PISTES, essai du 21/10/2026) : champ Pistes qui retire des pistes de l image (c=, h=) : confirmation qui
    # nomme l image et les pistes (Confirm-PartialWrite), avant toute mesure ou ecriture ; le champ reste enregistre dans
    # la configuration, comme en 12.7. FIX-PISTES-2 : aussi pour step= autre que 1 (pas du lecteur par cylindre)
    # 12.10 : lecteur cible choisi (Get-TargetDrive) : ni mesure de la disquette ni calibration rapide (elles reliraient avec
    # le lecteur du bandeau) : ecriture avec la courbe croisee telle quelle ; refusee sans courbe croisee de la famille
    # (Test-TargetWriteAllowed), avant la confirmation d une ecriture partielle
    # 12.11 (L10) : cascade de la mesure decidee par Get-WriteLevelPlan (Kind, Skip), dont la ligne « Ce qui va se passer »
    # tire aussi son segment ; memes lignes de journal, dans le meme ordre, et memes appels
    $img = $txtWFile.Text
    $mode = if ($chkWSlow.Checked) { 'slow' } else { 'fast' }
    $tgt = Get-TargetDrive
    if ($img -and (Test-Path -LiteralPath $img) -and -not ($script:GwProc -and -not $script:GwProc.HasExited)) {
        # 12.16 : image de 0 octet : refusee avant toute mesure de la disquette (Start-ImageWrite)
        $fz = Get-Item -LiteralPath $img -Force -ErrorAction SilentlyContinue
        if ($fz -and -not $fz.PSIsContainer -and [long]$fz.Length -eq 0 -and $null -eq (Get-Content -LiteralPath $img -TotalCount 1 -ErrorAction SilentlyContinue)) {
            [void](Show-AppMessage ((T "Le fichier image « {0} » est vide (0 octet), après une lecture interrompue par exemple. Rien n'est écrit : choisissez une autre image.") -f $fz.Name) (T 'Erreur') 'OK' 'Warning'); return
        }
        if ($tgt -and -not (Test-TargetWriteAllowed $img $cmbWFmt.Text ($mode -eq 'slow'))) { return }
        if (-not (Confirm-PartialWrite $img $cmbWFmt.Text $txtWTracks.Text)) { return }
    }
    $wp = Get-WriteLevelPlan $img $cmbWFmt.Text $mode
    # Lecteur cible sans effet sur cette ecriture (profil Manuel, --precomp decoche, flux, FM, GCR : Get-TargetWriteInfo) :
    # deroule ordinaire, qui ne mesure pas ces ecritures (Start-ImageWrite le dit au journal)
    # 12.11 (rc2) : Skip 'target' : lecteur cible sans courbe propre du lecteur qui ecrit (courbe croisee telle quelle) ;
    # avec elle, mesure comme pour le meme lecteur (Get-WriteLevelPlan)
    if ($wp.Skip -eq 'target') {
        if ($wp.Asked -and $wp.ViewWhy) { Append-Log ((T "Mesure de la disquette avant l'écriture non faite : écriture pour le lecteur cible {0} ({1}). Écriture avec la courbe croisée telle quelle.") -f "$tgt", "$($wp.ViewWhy)") }   # 12.11 rc2.1 (garde)
        elseif ($wp.Asked) { Append-Log ((T "Mesure de la disquette avant l'écriture non faite : écriture pour le lecteur cible {0}, sans courbe propre du lecteur {1} pour cette famille. Écriture avec la courbe croisée telle quelle.") -f "$tgt", "$($cmbDrive.Text)") }
        Start-ImageWrite; return
    }
    if ($wp.Kind -eq 'none' -and -not $wp.Skip) { Start-ImageWrite; return }
    if ($script:GwProc -and -not $script:GwProc.HasExited) { return }
    # 12.8 (S3-FLUX, decision 2 du 21/10/2026) : image flux : jamais de mesure avant l ecriture, ligne de journal
    if ($wp.Skip -eq 'flux') { Write-FluxLevelSkip $img $cmbWFmt.Text; Start-ImageWrite; return }
    # 12.10 (lot 1, B1) : image FM, GCR ou a codage propre : jamais de mesure avant l ecriture, ligne de journal
    if ($wp.Skip -eq 'nonmfm') { Write-NonMfmSkip $img $cmbWFmt.Text; Start-ImageWrite; return }
    if ($wp.Skip -eq 'kind') { Start-ImageWrite; return }
    # Haute densite avant le profil : la mesure n y existe pas, quel que soit le profil ; ligne de la courbe ou du profil
    # d origine seulement quand le mode Auto les applique (profil Auto, --precomp coche)
    if ($wp.Skip -eq 'hd') {
        if ($wp.HdNote) { Write-LevelHdNote $wp.Hf ($mode -eq 'slow') }
        else { Append-Log (T 'Mesure de la disquette non disponible en haute densité.') }
        Start-ImageWrite; return
    }
    # Profil choisi a la main (Manuel, ou profil force) : la mesure decalerait la courbe calibree du profil Auto
    if ($wp.Skip -eq 'profile') { Append-Log ((T "Mesure de la disquette avant l'écriture non faite : profil précomp. « {0} » choisi ; la mesure ne se fait qu'avec le profil Auto.") -f "$($cmbWProfile.Text)"); Start-ImageWrite; return }
    # --precomp decoche : la mesure le cocherait (Set-LevelFields) ; ecriture sans precompensation, comme en 12.6
    if ($wp.Skip -eq 'precomp') { Append-Log (T "Mesure de la disquette avant l'écriture non faite : précompensation désactivée (case --precomp décochée) ; écriture sans précompensation."); Start-ImageWrite; return }
    # Champ Pistes, faces de l image (Get-LevelWriteSkip)
    if ($wp.Skip) { if ($wp.Why) { Append-Log $wp.Why }; Start-ImageWrite; return }
    Start-LevelBeforeWrite $wp.LbMode -Measure:([bool]$wp.LbMeasure)
}

function Get-WriteLevelPlan([string]$img, [string]$fmt, [string]$mode) {
    # 12.11 (L10, extraite de Start-WriteTabWrite sans changement de comportement) : mesure de la disquette avant une
    # ecriture du bouton ECRIRE, decision commune a Start-WriteTabWrite et a la ligne « Ce qui va se passer »
    # (Get-WritePlan, 145) ; aucune ligne de journal, aucune fenetre. Rend @{ Kind ; Skip ; Asked ; Tgt ; Why ; HdNote ; Hf ;
    # LbMode ; LbMeasure } :
    #  - Kind 'quick' (liste « Calibration precomp » au « Test rapide » : Start-LevelBeforeWrite $mode), 'measure' (case
    #    « Mesurer la disquette » en ecriture lente, liste au test standard ou fin : Start-LevelBeforeWrite 'slow' -Measure),
    #    'none' (ecriture sans mesure) ; LbMode et LbMeasure : arguments de Start-LevelBeforeWrite ;
    #  - Skip, mesure demandee (Asked) mais non faite, dans l ordre des tests : 'target' (lecteur cible avec effet ; ligne
    #    de journal seulement si Asked), 'flux', 'nonmfm' (FM, GCR, codage propre), 'kind' (image non calibrable,
    #    Get-WriteLevelKind), 'hd' (HdNote : ligne de la courbe HD, Hf sa famille), 'profile' (profil autre qu Auto),
    #    'precomp' (case --precomp decochee), 'tracks', 'faces' ou 'face' (Get-LevelWriteSkip : Code, Why, ligne de
    #    journal) ; '' avec Kind 'none' : mesure non demandee, ou fichier absent
    $r = @{ Kind = 'none'; Skip = ''; Asked = $false; Tgt = ''; Why = ''; HdNote = $false; Hf = ''; LbMode = $mode; LbMeasure = $false; ViewWhy = '' }
    $quick = ((Get-Setting 'calMode') -eq 'level')
    $r.Asked = [bool]($quick -or (Test-WriteLevelWanted $mode))
    # 12.11 (rc2) : 'target' seulement sans courbe propre du lecteur qui ecrit (Get-TargetWriteInfo : Applies sans Xfer) ;
    # avec elle, la mesure suit les regles du meme lecteur (lecteur qui ecrit seul), puis Start-ImageWrite applique le
    # facteur par cylindre de la calibration croisee
    $tgt = Get-TargetDrive
    if ($tgt) { $ti = Get-TargetWriteInfo $img $fmt ($mode -eq 'slow'); if ($ti.Applies -and -not $ti.Xfer) { $r.Skip = 'target'; $r.Tgt = $tgt; $r.ViewWhy = [string]$ti.ViewWhy; return $r } }
    if (-not $r.Asked -or -not $img -or -not (Test-Path -LiteralPath $img)) { return $r }
    if (Test-FluxImage $img) { $r.Skip = 'flux'; return $r }
    if (Test-NonMfmWrite $img $fmt) { $r.Skip = 'nonmfm'; return $r }
    $k = Get-WriteLevelKind $img $fmt
    if (-not $k) { $r.Skip = 'kind'; return $r }
    $auto = ($cmbWProfile.SelectedIndex -eq 0)
    if ($k -eq 'hd') {
        $r.Skip = 'hd'
        if ($auto -and $chkWPrecomp.Checked) { $r.HdNote = $true; $r.Hf = Get-HdCalibFamily $img $fmt }
        return $r
    }
    if (-not $auto) { $r.Skip = 'profile'; return $r }
    if (-not $chkWPrecomp.Checked) { $r.Skip = 'precomp'; return $r }
    $sk = Get-LevelWriteSkip $img $fmt $txtWTracks.Text
    if ($sk) { $r.Skip = [string]$sk.Code; $r.Why = [string]$sk.Why; return $r }
    if ($quick) { $r.Kind = 'quick'; return $r }
    $r.Kind = 'measure'; $r.LbMode = 'slow'; $r.LbMeasure = $true
    return $r
}

function Confirm-PartialWrite([string]$img, [string]$fmt, [string]$tspec) {
    # 12.8 (FIX-PISTES, essai du 21/10/2026) : bouton ECRIRE avec un champ Pistes qui retire des pistes de l image
    # (Get-WritePartial) : ligne de journal, puis frmConfirm sans case, « Ecrire ces pistes » ou « Fermer » (reponse notee
    # au journal par Show-AppConfirm). La Bibliotheque et la restauration n y passent pas : Set-WritePreset retire c= et h=
    # du champ (h= d une image a une face seulement, qui couvre l image), et la restauration ne pose c= que pour ses
    # cylindres preserves. Renvoie $true quand l ecriture continue.
    # 12.8 (FIX-PISTES-2) : aucune piste de l image dans le champ (Kept 0 : piste vide de l image, cylindres hors de
    # l image) : texte propre, gw n ecrit aucune donnee mais efface ces pistes avec --erase-empty (essai du 21/10/2026 :
    # « T0.0: Erasing Track ») ; step= autre que 1 : texte propre (aucune piste retiree, pas du lecteur par cylindre),
    # seul (titre « Pas du lecteur modifie ») ou apres celui de c= et h=
    $pw = Get-WritePartial $img $fmt $tspec
    if (-not $pw) { return $true }
    $name = [System.IO.Path]::GetFileName($img)
    $logs = @(); $parts = @()
    if ($pw.Partial -and [int]$pw.Kept -eq 0) {
        $er = if ($chkWEraseEmpty.Checked) { ' ' + (T "« Effacer les pistes vides » est cochée : ces pistes de la disquette seront effacées.") } else { '' }
        $logs += ((T "Écriture partielle : aucune piste de {1} dans le champ Pistes ({0}), aucune donnée de l'image ne sera écrite.") -f "$($pw.Spec)", "$name") + $er
        $parts += ((T "Aucune piste de {1} n'est dans le champ Pistes ({0}) : aucune donnée de l'image ne sera écrite.") -f "$($pw.Spec)", "$name") + $er
    } elseif ($pw.Partial) {
        $cnt = if ([int]$pw.Total -ge 0) { (T " ({0} piste(s) sur les {1} de l'image)") -f "$($pw.Kept)", "$($pw.Total)" } else { '' }
        $logs += (T "Écriture partielle : seules les pistes {0} de {1} seront écrites{2} (champ Pistes de l'onglet Écriture).") -f "$($pw.Spec)", "$name", "$cnt"
        $parts += (T "Seules les pistes {0} de {1} seront écrites{2}.") -f "$($pw.Spec)", "$name", "$cnt"
    }
    if ($pw.Step) {
        $logs += (T "Pas du lecteur : {1} sera écrite avec step={0} ({0} pas du lecteur par cylindre au lieu d'un, champ Pistes de l'onglet Écriture).") -f "$($pw.Step)", "$name"
        if ($pw.Partial) { $parts += (T "Le champ Pistes contient aussi step={0} : {0} pas du lecteur par cylindre au lieu d'un.") -f "$($pw.Step)" }
        else { $parts += (T "Le champ Pistes contient step={0} : {1} sera écrite avec {0} pas du lecteur par cylindre au lieu d'un (step=2 sert à écrire une disquette 40 pistes dans un lecteur 80 pistes).") -f "$($pw.Step)", "$name" }
    }
    foreach ($l in $logs) { Append-Log $l }
    if ($pw.Partial) {
        $ttl = (T 'Écriture partielle'); $go = (T 'Écrire ces pistes'); $no = (T "Écriture annulée : écriture partielle non confirmée, rien n'a été écrit.")
        $tail = (T "Le champ Pistes des options avancées de l'onglet Écriture limite l'écriture à ces pistes ; il est gardé d'une session à l'autre. Pour écrire toute l'image, fermez cette fenêtre et videz ce champ.")
    } else {
        $ttl = (T 'Pas du lecteur modifié'); $go = (T 'Écrire avec ce pas'); $no = (T "Écriture annulée : pas du lecteur non confirmé, rien n'a été écrit.")
        $tail = (T "Le champ Pistes des options avancées de l'onglet Écriture est gardé d'une session à l'autre. Pour écrire au pas normal du lecteur, fermez cette fenêtre et retirez step= de ce champ.")
    }
    $cq = @{ Title = $ttl; Heading = $ttl; Level = 'warn'; Picto = 'warn'; Text = ($parts -join ' ') + "`n`n" + $tail; GoText = $go; GoGlyph = 'Save' }
    if (Show-AppConfirm @cq) { return $true }
    Append-Log $no
    return $false
}

# --- Facteur de precompensation et lecteur cible (12.8.1, 12.10) ------
# Courbe ecrite = k_h x courbe, par tete (spec-1281 § A.10, C.3 ; decisions de l utilisateur du 25/10/2026). k_h : mesure
# sur l image qui precede l ecriture (276, $script:WriteFactorNext), sinon k du lecteur : mediane des 3 derniers k* mesures
# pour ce lecteur, cette famille et cette tete (Get-DriveK, 274), garde apres une recalibration du lecteur, 1 sans mesure
# (ecriture de la v12.8). Il s applique a la courbe que la v12.8 aurait ecrite : courbe du lecteur, courbe adaptee d une
# calibration rapide, courbe d une mesure complete ou d une marque. Haute densite, flux, FM, GCR, profil autre qu Auto :
# jamais de facteur. 12.9 (N13) : k du lecteur par marque (marque de la mesure qui precede, sinon derniere marque choisie),
# nommee dans les lignes de journal.
# 12.10 : la correction « lecteur cible » Dk de la 12.8.1 (valeur par tete ajoutee au facteur, champs de l onglet Ecriture,
# bloc targetCorrection de la configuration) est retiree : a sa place, la liste « Lecteur cible » (cmbWTarget, 520) choisit
# le lecteur qui relira la disquette ecrite par le lecteur du bandeau (la source) ; les courbes croisees « source>cible » de
# la calibration croisee (270) sont alors appliquees telles quelles (Set-PrecompFields, 220), sans facteur
# (Get-WriteFactorPlan : le facteur de marque, mesure par la relecture de la source, ne vaut pas pour la cible) ; sans
# courbe croisee pour la famille de l image, l ecriture est refusee (Test-TargetWriteAllowed). Choix memorise par lecteur
# source ($script:TargetDrives, 560 ; write.targetDrive, 120).

function Get-WriteFactorSrcText([string]$drive, [string]$fam, [int]$h, [double]$k, [string]$src, $brand = $null) {
    # Origine du facteur d une tete dans les lignes de journal : mesure sur cette disquette ('mesure'), mesures du lecteur
    # ('lecteur' : derniere, ou mediane des 3 dernieres avec leurs valeurs), aucune mesure ('defaut' : k = 1).
    # 12.9 (N13) : mesures du lecteur pour la marque $brand ($null : derniere marque choisie, Get-DriveK), nommee ; sans
    # mesure de la marque, nombre de mesures d autres marques (jamais empruntees). 12.10 : sans la correction Dk
    $kt = Format-UiNum $k '0.00'
    if ($src -eq 'mesure') { return ((T 'k {0} mesuré sur cette disquette') -f "$kt") }
    # 12.13 : mesure sur l image qui n a determine que l autre tete (Get-ContentOtherHead, 274)
    if ($src -eq 'tete') { return ((T 'k {0} repris de la tête {1}, mesurée sur cette disquette') -f "$kt", "$(1 - $h)") }
    $dr = Get-DriveK $drive $fam $h $brand
    $bn = [string]$dr.Brand; if (-not $bn.Trim()) { $bn = (T '(non précisée)') } else { $bn = $bn.Trim() }
    if ($src -eq 'lecteur') {
        if ([int]$dr.N -ge 2) { return ((T 'k {0}, médiane des {1} dernières mesures du lecteur pour la marque « {2} » ({3})') -f "$kt", "$($dr.N)", "$bn", ((@($dr.Ks) | ForEach-Object { Format-UiNum ([double]$_) '0.00' }) -join (T ' ; '))) }
        $md = if ($dr.Rec -and $dr.Rec.Date) { [string]$dr.Rec.Date } else { '?' }
        return ((T 'k {0} de la dernière mesure du lecteur pour la marque « {1} » (du {2})') -f "$kt", "$bn", "$md")
    }
    # Revue 12.8.2 : mesures de ce lecteur ecartees parce qu elles viennent d un autre calcul (Get-DriveK, Old). 12.9
    # (revue de la phase B, mineur 1) : ecartees seulement par ContentCalc (OldContent) : calcul de la mesure change
    if ([int]$dr.Old -gt 0 -and [int]$dr.OldContent -ge [int]$dr.Old) { return ((T 'k 1 (mesures de ce lecteur faites avant la {0}, calcul de la mesure changé, à refaire pour la marque « {1} »)') -f "$($script:ContentCalc)", "$bn") }
    if ([int]$dr.Old -gt 0) { return (T 'k 1 (mesures de ce lecteur faites avec un autre calcul de calibration, à refaire)') }
    $oth = if ([int]$dr.Other -gt 0) { (T ' ; {0} mesure(s) d''autres marques') -f "$($dr.Other)" } else { '' }
    return ((T 'k 1 (aucune mesure de ce lecteur pour la marque « {0} »{1})') -f "$bn", "$oth")
}

function Get-WriteFactorPlan([string]$img, [string]$fmt, [bool]$slow, $next = $null, [switch]$Peek) {
    # Facteur de precompensation d une ecriture de l onglet Ecriture (Start-ImageWrite), par tete : f_h = k_h, ramene a
    # [0 ; ContentFMax] (Limit-WriteFactor, plafond : 040) ; ecriture rapide : FMean, moyenne des facteurs des deux tetes
    # (decision du 25/10/2026). $next : facteur mesure sur l image ($script:WriteFactorNext), retenu pour le meme lecteur,
    # la meme famille et la meme image seulement. Apply faux, raison Why : fichier absent, profil autre qu Auto, --precomp
    # decoche, image non calibrable en double densite (haute densite, flux, FM, GCR...), famille sans courbe, courbe d un
    # autre lecteur. Lines : lignes de journal, dans l ordre (T-C10 par tete bornee, puis T-C8 ou T-C9 ; sans facteur :
    # facteur du lecteur non applique si k != 1). Hard : borne des profils mis a l echelle (ConvertTo-ScaledSpec : une
    # valeur deja au-dessus, venue d une mesure complete, n est jamais augmentee). Peek : calcul seul, sans les lignes d un
    # facteur non applique (libelle du profil, texte « Ecrire sans mesure » de la confirmation de la mesure sur l image, 276).
    # 12.10 : lecteur cible avec effet sur cette ecriture (Get-TargetWriteInfo : profil Auto ou force, --precomp coche, image
    # MFM a laquelle --precomp est transmis) : facteur 1, jamais applique (Apply faux, Target = cible, Fam, Curves = courbes
    # croisees ecrites) ; lignes « Ecriture pour le lecteur cible ... : courbe croisee ..., facteur 1,00 » et « Facteur de
    # marque non applique » ; sans courbe croisee (ou haute densite) : Why « aucune courbe croisee », Target vide (l ecriture
    # est refusee par Test-TargetWriteAllowed). Lecteur cible sans effet : facteur comme pour le meme lecteur
    # 12.11 (rc2, spec-facteur-croise) : lecteur cible avec la courbe propre du lecteur qui ecrit (Get-TargetWriteInfo, Xfer) :
    # facteur de cette ecriture calcule comme pour le meme lecteur (il entre dans la courbe D de cette disquette, mesure sur
    # l image ou facteur de marque du lecteur qui ecrit), Target et Curves poses, Own = courbes propres ; la ligne du
    # facteur du meme lecteur (« Courbe ecrite = facteur x courbe ») est remplacee par celle de Get-TargetTransferPlan,
    # ecrite par Start-ImageWrite ; SrcText : origine du facteur de chaque tete. Sans courbe propre : courbe croisee telle
    # quelle, facteur 1 et ligne qui le dit (plus de ligne « Facteur de marque non applique »)
    $drive = [string]$cmbDrive.Text
    $hard = [int]$script:CalHardNsUser; if ($hard -le 0) { $hard = [int]$script:CalHardNs }
    $fMax = [double]$script:ContentFMax
    $r = @{ Apply = $false; Why = ''; F0 = 1.0; F1 = 1.0; FMean = 1.0; K = @{ 0 = 1.0; 1 = 1.0 }; Src = @{ 0 = 'defaut'; 1 = 'defaut' }
            Hard = $hard; Fam = ''; Line = ''; Lines = @(); Target = ''; Curves = @(); Own = @(); SrcText = @{}; Hint = ''; SRel = @{ 0 = $null; 1 = $null }; Next = ''
            By = @{ 0 = ''; 1 = '' }; SRelBy = @{ 0 = ''; 1 = '' } }
    # 12.15 rc2 (C4a) : SRelBy, par tete, origine de SRel : 'image' (mesure de cette disquette sur l image), 'tete' (pente
    # de l autre tete de cette mesure), 'lecteur' (pente gardee pour ce lecteur et cette marque, Get-DriveK) ; '' sans
    # pente. Ligne de journal du gain de l asymetrie attendue (Get-AsymGainText, 170)
    # 12.13 rc6 : By, par tete, methode du facteur mesure sur cette disquette par la mesure qui precede ($next.By, 276) :
    # 'asym', 'marge' (facteur d origine 'mesure' seulement), '' sinon (autre tete, marque, defaut, mesure sans By).
    # Correction d une tete entiere au controle d une ecriture pour un lecteur cible (Get-TargetZoneAdvice, Rep.HeadBy)
    # 12.11 rc7 (R16) : SRel, par tete, pente de l asymetrie relue (x 2/cellule) de la mesure dont le facteur est applique,
    # quand ce facteur vient de l asymetrie : mesure sur cette disquette ($next.SRel, 276) ou memoire de la marque
    # (Get-DriveK, SRel) ; $null sinon (facteur par defaut, par la marge, mesure d avant la rc6). Gain de l asymetrie
    # attendue du controle d une ecriture pour un lecteur cible (Start-ImageWrite, Rep.AsymGain)
    # 12.11 (version finale, relecture) : Next, ce qui a precede cette ecriture quand le facteur s applique : 'mesure' (mesure
    # sur l image retenue, $next.K, quel que soit son resultat par tete), 'sans' (« Ecrire sans mesure » choisi dans sa
    # fenetre, $next sans K), '' (aucune) ; consigne de fin d une ecriture pour un lecteur cible (Get-TargetWriteLearnHow, 172)
    $tw = Get-TargetWriteInfo $img $fmt $slow
    if ($tw.Applies) {
        $r.Fam = [string]$tw.Fam
        $tc = @($tw.Curves)
        if ($tc.Count -eq 0) { $r.Why = (T 'aucune courbe croisée {0} → {1}') -f "$drive", "$($tw.Tgt)"; return $r }
        $r.Target = [string]$tw.Tgt; $r.Curves = $tc
        if (-not $tw.Xfer) {
            if ($Peek) { return $r }
            $r.Line = (T "Écriture pour le lecteur cible {0} : {1}, facteur 1,00 ; pas de courbe propre du lecteur {2} pour cette famille : courbe croisée telle quelle.") -f "$($tw.Tgt)", (Get-TargetCurvesText $drive ([string]$tw.Tgt) ([string]$tw.Fam) $tc), "$drive"
            # 12.11 rc2.1 (garde) : courbes propres presentes, mais les courbes chargees ne sont pas les leurs
            if ($tw.ViewWhy) { $r.Line = (T "Écriture pour le lecteur cible {0} : {1}, facteur 1,00 ; {2} : courbe croisée telle quelle, sans le facteur par cylindre.") -f "$($tw.Tgt)", (Get-TargetCurvesText $drive ([string]$tw.Tgt) ([string]$tw.Fam) $tc), "$($tw.ViewWhy)" }
            $r.Lines = @($r.Line)
            return $r
        }
        $r.Own = @($tw.Own)
    }
    $fam = ''
    if (-not $img -or -not (Test-Path -LiteralPath $img)) { $r.Why = (T 'Fichier image introuvable.') }
    elseif ($cmbWProfile.SelectedIndex -ne 0) { $r.Why = (T 'profil précomp. « {0} »') -f "$($cmbWProfile.Text)" }
    elseif (-not $chkWPrecomp.Checked) { $r.Why = (T 'précompensation désactivée') }
    else {
        $kind = Get-WriteLevelKind $img $fmt
        if ($kind -ne 'dd') {
            # 12.15 rc2 (B3b) : image flux ecrite sans --format (copie de flux de la restauration, SCP de l onglet Ecriture) :
            # raison propre, au lieu de « image non calibrable en double densite »
            $r.Why = if (Test-RawFluxWrite $img $fmt) { (T "image flux écrite telle quelle, à laquelle gw n'applique pas la précompensation") } elseif ($kind -eq 'hd' -or (Get-HighDensityReason $img $fmt)) { (T 'image haute densité') } else { (T 'image non calibrable en double densité') }
        } else {
            # Courbes que le mode Auto ecrit (Set-PrecompFields : par tete a jour en ecriture lente, sinon commune) ; tableau
            # protege par Get-FamilyCurves (pas de @() autour de l appel)
            $fam = Get-ImageFamily $img $fmt
            $cvs = Get-FamilyCurves $fam $slow
            $oth = @(@($cvs) | Where-Object { [string]$_.Drive -ne $drive } | ForEach-Object { if ($_.Drive) { [string]$_.Drive } else { '?' } } | Sort-Object -Unique)
            if (@($cvs).Count -eq 0) { $r.Why = (T 'aucune courbe du lecteur') }
            elseif ($oth.Count -gt 0) { $r.Why = (T "courbe d'un autre lecteur ({0})") -f ($oth -join ', ') }
            else { $r.Apply = $true; $r.Fam = $fam }
        }
    }
    # 12.11 rc4 (decision de l utilisateur) : borne de la courbe ecrite d apres la famille : en reglage automatique
    # (CalHardAuto), long track borne comme sa reference (CalHardMaxNs, 470 ns, comme Set-CalibScale) ; sinon
    # CalHardNsUser, comme avant (standard, borne choisie). Meme regle dans la mesure sur l image (276)
    if ([bool]$script:CalHardAuto -and ($fam -eq 'long' -or (-not $fam -and [string]$r.Fam -eq 'long'))) { $hard = [int]$script:CalHardMaxNs; $r.Hard = $hard }
    if (-not $r.Apply) {
        if ($Peek) { return $r }
        if ($img -and (Test-Path -LiteralPath $img)) {
            $fk = Get-ImageFamily $img $fmt
            if (@('std', 'long') -contains $fk) {
                $k0 = [double](Get-DriveK $drive $fk 0).K; $k1 = [double](Get-DriveK $drive $fk 1).K
                if ($k0 -ne 1 -or $k1 -ne 1) { $r.Line = (T 'Facteur mesuré du lecteur {0} (tête 0 × {1}, tête 1 × {2}) non appliqué à cette écriture : {3}.') -f "$drive", (Format-UiNum $k0 '0.00'), (Format-UiNum $k1 '0.00'), "$($r.Why)" }
            }
        }
        # 12.15 rc2 (B3b) : flux regularise par l application (Test-RestoreRegularWanted), qui applique alors la courbe du
        # lecteur (Invoke-FluxWritePrep) : sans la ligne du facteur non applique
        if ($r.Line -and $script:Restore -and $script:Restore.Regular -and (Test-RawFluxWrite $img $fmt)) { $r.Line = '' }
        if ($r.Line) { $r.Lines = @($r.Line) }
        return $r
    }
    $useNext = ($null -ne $next -and [string]$next.Drive -eq $drive -and [string]$next.Fam -eq $fam -and [string]$next.Img -eq $img)
    if ($useNext) { $r.Next = if ($next.K) { 'mesure' } else { 'sans' } }
    # 12.9 (N13) : marque de la mesure ou de la fenetre « Mesure de la disquette » qui precede ($next.Brand), sinon derniere
    # marque choisie (ecritures sans fenetre : rapide, Bibliotheque, restauration, test rapide)
    $brand = if ($useNext -and $null -ne $next.Brand) { [string]$next.Brand } else { [string]$script:LevelBrand }
    $bn = if ($brand.Trim()) { $brand.Trim() } else { (T '(non précisée)') }
    $txt = @{}; $lines = @()
    foreach ($h in 0, 1) {
        $k = $null; $src = 'defaut'
        if ($useNext -and $next.K) {
            $kv = $next.K[$h]; if ($null -eq $kv) { $kv = $next.K["$h"] }
            if ($null -ne $kv) {
                $k = [double]$kv; $sv = $null
                if ($next.Src) { $sv = $next.Src[$h]; if ($null -eq $sv) { $sv = $next.Src["$h"] } }
                $src = if ($sv) { [string]$sv } else { 'mesure' }
                if ($src -ceq 'mesure' -and $next.By) { $bv = $next.By[$h]; if ($null -eq $bv) { $bv = $next.By["$h"] }; if (@('asym', 'marge') -ccontains [string]$bv) { $r.By[$h] = [string]$bv } }
            }
        }
        if ($null -eq $k -or [double]::IsNaN($k) -or [double]::IsInfinity($k)) { $dr = Get-DriveK $drive $fam $h $brand; $k = [double]$dr.K; $src = [string]$dr.Src; $r.By[$h] = '' }
        $sr = $null
        # 12.13 : pente mesuree sur cette disquette par la mesure qui precede, quelle que soit l origine du facteur (elle
        # peut etre gardee sans le determiner : disquette a faible reponse, Test-ContentAsymGainSlope, 274) ; sinon, facteur
        # repris de l autre tete de la meme disquette : pente de cette autre tete (meme disquette, meme reponse a peu
        # pres) ; facteur de la marque : pente memorisee de la marque, comme avant ; sinon gain de repli
        $sb = ''
        if ($useNext -and $next.SRel) { $sr = $next.SRel[$h]; if ($null -eq $sr) { $sr = $next.SRel["$h"] }; if ($null -ne $sr) { $sb = 'image' } }
        if ($null -eq $sr -and $src -eq 'tete' -and $useNext -and $next.SRel) { $sr = $next.SRel[1 - $h]; if ($null -eq $sr) { $sr = $next.SRel["$(1 - $h)"] }; if ($null -ne $sr) { $sb = 'tete' } }
        if ($null -eq $sr -and $src -eq 'lecteur') { $sr = (Get-DriveK $drive $fam $h $brand).SRel; if ($null -ne $sr) { $sb = 'lecteur' } }
        if ($null -ne $sr -and -not [double]::IsNaN([double]$sr) -and -not [double]::IsInfinity([double]$sr) -and [double]$sr -gt 0) { $r.SRel[$h] = [double]$sr; $r.SRelBy[$h] = $sb }
        $lim = Limit-WriteFactor $k $fMax
        if ($lim.Clamped) { $lines += (T 'Facteur de la tête {0} ramené de {1} à {2} (il va de 0 à {3}).') -f "$h", (Format-UiNum $k '0.00'), (Format-UiNum ([double]$lim.F) '0.00'), (Format-UiNum $fMax '0.0#') }
        $r.K[$h] = $k; $r.Src[$h] = $src
        if ($h -eq 0) { $r.F0 = [double]$lim.F } else { $r.F1 = [double]$lim.F }
        $txt[$h] = Get-WriteFactorSrcText $drive $fam $h $k $src $brand
    }
    $r.FMean = [double](Limit-WriteFactor (($r.F0 + $r.F1) / 2) $fMax).F
    $r.Brand = $brand
    $r.SrcText = $txt
    if ($r.Target) {
        # 12.11 (rc2) : lecteur cible : ligne de Get-TargetTransferPlan (Start-ImageWrite) a la place de celle du facteur
    } elseif ($slow) {
        $r.Line = (T "Facteur de précompensation de cette écriture (lecteur {0}, marque « {1} ») : tête 0 × {2} ({3}) ; tête 1 × {4} ({5}). Courbe écrite = facteur × courbe, bornée à 0..{6} ns ; une valeur déjà au-dessus n'est jamais augmentée.") -f "$drive", "$bn", (Format-UiNum $r.F0 '0.00'), "$($txt[0])", (Format-UiNum $r.F1 '0.00'), "$($txt[1])", "$hard"
    } else {
        $r.Line = (T "Facteur de précompensation de cette écriture rapide (lecteur {0}, marque « {1} ») : × {2}, moyenne des deux têtes (tête 0 × {3}, {4} ; tête 1 × {5}, {6}). Courbe écrite = facteur × courbe, bornée à 0..{7} ns ; une valeur déjà au-dessus n'est jamais augmentée.") -f "$drive", "$bn", (Format-UiNum $r.FMean '0.00'), (Format-UiNum $r.F0 '0.00'), "$($txt[0])", (Format-UiNum $r.F1 '0.00'), "$($txt[1])", "$hard"
    }
    if ($r.Line) { $r.Lines = @($lines) + @($r.Line) } else { $r.Lines = @($lines) }
    # Finalisation 12.10 : conseil de mesure de la disquette apres la ligne du facteur (Get-WriteFactorHint) ; jamais pour
    # -Peek (libelle du profil, confirmation de la mesure : ni ligne, ni test de la mesure possible)
    # 12.11 (rc2, relecture m3) : lecteur cible : conseil rendu a part (Hint), ecrit par Start-ImageWrite apres la ligne de
    # Get-TargetTransferPlan, comme il suit la ligne du facteur pour le meme lecteur
    if (-not $Peek) {
        $hint = Get-WriteFactorHint $img $fmt $slow $drive $fam $brand $r.Src
        if ($hint -and $r.Target) { $r.Hint = $hint }
        elseif ($hint) { $r.Lines = @($r.Lines) + @($hint) }
    }
    return $r
}

function Get-WriteFactorHint([string]$img, [string]$fmt, [bool]$slow, [string]$drive, [string]$fam, [string]$brand, $src, [switch]$Spread) {
    # Finalisation 12.10 (analyse long track du 08/11/2026 : le meilleur facteur varie de +/- 0,2 d une disquette a l autre
    # d une meme marque) : ligne de journal qui conseille de mesurer la disquette, rendue a Get-WriteFactorPlan quand le
    # facteur s applique (profil Auto, --precomp coche, double densite, courbe du lecteur, sans lecteur cible), chaine vide
    # sinon :
    #  - facteur tire de la memoire de la marque (Src lecteur : aucune mesure de cette disquette dans cette ecriture), et
    #    mesures listees au journal pour une tete (Get-DriveK : 2 ou 3, arrondies a 0,01 comme au journal) ecartees de 0,2
    #    ou plus ;
    #  - image long track ecrite avec k 1 faute de toute mesure de la marque sur ce lecteur (Src defaut aux deux tetes).
    # Seulement si la mesure sur l image est possible pour cette ecriture et n y est pas deja demandee : ni restauration, ni
    # liste Calibration precomp au Test rapide (mesure au motif, ligne de Start-LevelBeforeWrite), case Mesurer la disquette
    # non cochee pour cette ecriture (Test-WriteLevelWanted), image qui recouvre tout le motif (Get-LevelWriteSkip) et
    # mesurable sur son contenu (Test-ContentMeasurable : MFM double densite, champ Pistes vide, courbe du lecteur assez
    # longue, 20 cylindres) ; gardes du « Test rapide » et de la case cochee revues en version finale (plus bas)
    # 12.11 (version finale, R12) : mesures de la marque dispersees, etendue au-dessus de WriteFactorSpreadMax (040 ; avant :
    # 0,2 ou plus) : par tete dont le facteur vient de la memoire de la marque (Src lecteur), etendue (max - min, mesures
    # arrondies a 0,01 comme au journal) des mesures qui le donnent (Get-DriveK : les 3 dernieres, dont il est la mediane ;
    # une seule mesure : aucune etendue) et leur nombre. Texte par tete en ecriture lente (facteur par tete), plus grande
    # etendue en ecriture rapide (facteur moyen des deux tetes), et consigne de mesurer cette disquette sur l image au lieu
    # d appliquer la mediane. Spread : ce conseil seul (pas celui du long track sans mesure), rendu @{ Line : ligne de
    # journal ; Seg, Short : segment de la ligne « Ce qui va se passer » et sa forme courte } apres les memes gardes, ''
    # sans conseil (Get-WriteFactorAdvice). Texte seulement : aucun facteur ni aucune ecriture ne change
    # 12.11 (version finale, relecture des decisions) : mesure deja demandee seulement quand elle determine le facteur :
    # ecriture lente, case cochee, liste « Mesure » sur l image (Get-LevelBeforeWriteKind 'content'). « Test rapide », case
    # cochee avec la mesure au motif ou complete, ecriture rapide : la mediane de la marque (ou k 1) s applique quand meme
    # (Apply, origine 'lecteur' ou 'defaut') : conseil, avec le geste de mesure de la ligne de fin d une ecriture pour un
    # lecteur cible (memes codes que Get-TargetWriteLearnHow, 172 ; phrase de Get-TargetWriteHowPhrase). Avant : aucun
    # conseil au « Test rapide » ni case cochee, quelle que soit la mesure. Restauration : jamais
    if ($script:Restore) { return '' }
    if ($cmbWCalMode.SelectedIndex -eq 2) { $hc = $(if ($slow) { 'quickslow' } else { 'quickfast' }) }
    elseif (-not $slow) { $hc = 'fast' }
    elseif (-not (Test-WriteLevelWanted 'slow')) { $hc = 'slow' }
    elseif ([string](Get-LevelBeforeWriteKind 'slow' $false $true) -cne 'content') { $hc = 'mode' }
    else { return '' }
    $wide = @()
    foreach ($h in 0, 1) {
        if ([string]$src[$h] -ne 'lecteur') { continue }
        $dr = Get-DriveK $drive $fam $h $brand
        if ([int]$dr.N -lt 2) { continue }
        $ks = @(@($dr.Ks) | ForEach-Object { [math]::Round([double]$_, 2) })
        $sp = [math]::Round([double]($ks | Measure-Object -Maximum).Maximum - [double]($ks | Measure-Object -Minimum).Minimum, 2)
        if ($sp -gt [double]$script:WriteFactorSpreadMax) { $wide += ,@{ H = $h; Sp = $sp; N = [int]$dr.N } }
    }
    $bn = if ($brand.Trim()) { $brand.Trim() } else { (T '(non précisée)') }
    # Relecture de la finalisation : consigne selon l ecriture. Ecriture lente : case Mesurer la disquette decochee (sinon
    # Test-WriteLevelWanted ci-dessus) : la cocher. Ecriture rapide : jamais mesuree, case cochee ou non (Test-WriteLevelWanted
    # rend faux hors ecriture lente) : ecrire en ecriture lente, sans demander de cocher une case peut-etre deja cochee.
    # Version finale : phrase de Get-TargetWriteHowPhrase (172) pour chaque code (memes textes pour 'slow' et 'fast'), et
    # geste court du segment de la ligne « Ce qui va se passer » : en ecriture rapide ou au « Test rapide », la case de la
    # mesure est grisee et son infobulle ne s affiche pas : le segment dit seul le geste possible
    $how = Get-TargetWriteHowPhrase $hc
    $g = switch -CaseSensitive ($hc) {
        'slow' { (T "mesurez plutôt cette disquette sur l'image") }
        'fast' { (T "écrivez plutôt l'image en écriture lente, avec la mesure sur l'image") }
        'mode' { (T "choisissez plutôt la mesure sur l'image") }
        'quickslow' { (T "choisissez plutôt le test standard ou fin, avec la mesure sur l'image") }
        default { (T "écrivez plutôt l'image en écriture lente, au test standard ou fin, avec la mesure sur l'image") }
    }
    $line = ''; $det = ''
    if ($wide.Count -gt 0) {
        if ($slow) { $det = (@($wide | ForEach-Object { (T 'tête {0} : étendue {1} sur {2} mesures') -f "$($_.H)", (Format-UiNum ([double]$_.Sp) '0.00'), "$($_.N)" }) -join (T ' ; ')) }
        else { $w = $wide[0]; foreach ($x in $wide) { if ([double]$x.Sp -gt [double]$w.Sp) { $w = $x } }; $det = (T 'étendue {0} sur {1} mesures') -f (Format-UiNum ([double]$w.Sp) '0.00'), "$($w.N)" }
        $line = (T "Facteur de la marque « {0} » dispersé sur ce lecteur ({1}) : la médiane appliquée peut être loin du facteur de cette disquette ; pour mesurer celle-ci au lieu d'appliquer la médiane, {2}.") -f "$bn", "$det", "$how"
    }
    elseif (-not $Spread -and $fam -eq 'long' -and [string]$src[0] -eq 'defaut' -and [string]$src[1] -eq 'defaut') { $line = (T "Aucun facteur mesuré pour la marque « {0} » sur ce lecteur : en long track, le meilleur facteur s'écarte souvent de 1 ; pour le mesurer, {1}.") -f "$bn", "$how" }
    if (-not $line) { return '' }
    if (Get-LevelWriteSkip $img $fmt $txtWTracks.Text) { return '' }
    try { if (-not (Test-ContentMeasurable $img $fmt).Ok) { return '' } } catch { return '' }
    if ($Spread) { return @{ Line = $line; Seg = ((T 'médiane du facteur de la marque « {0} » appliquée, mesures dispersées ({1}) : {2}') -f "$bn", "$det", "$g"); Short = ((T 'mesures de la marque dispersées : {0}') -f "$g") } }
    return $line
}

function Get-WriteFactorAdvice([string]$img, [string]$fmt, [bool]$slow) {
    # 12.11 (version finale, R12) : conseil du facteur de la marque disperse avant le clic, pour la ligne « Ce qui va se
    # passer » (Get-WritePlan, 145) et l infobulle de la case de la mesure (Update-WLevelSpreadTip, 145) : facteur que
    # recevrait l ecriture du bouton ECRIRE sans mesure sur l image qui la precede (Get-WriteFactorPlan -Peek), puis
    # Get-WriteFactorHint -Spread : memes gardes, memes mesures et meme texte que la ligne de journal de l ecriture.
    # @{ Line ; Seg ; Short }, $null sans conseil ; aucune ligne de journal, aucune fenetre
    $wf = Get-WriteFactorPlan $img $fmt $slow $null -Peek
    if (-not $wf.Apply) { return $null }
    $h = Get-WriteFactorHint $img $fmt $slow ([string]$cmbDrive.Text) ([string]$wf.Fam) ([string]$wf.Brand) $wf.Src -Spread
    if (-not $h) { return $null }
    return $h
}

function Get-WriteFactorNote([string]$path) {
    # Complement du libelle du profil Auto double densite (Update-PrecompForImage, T-C12) : facteur different de 1 que
    # recevrait une ecriture de l onglet (Get-WriteFactorPlan -Peek, ecriture lente ou rapide selon la case) ; vide avec un
    # facteur 1 (libelle de la v12.8) ; 12.10 : vide pour un lecteur cible (facteur 1, la courbe croisee est nommee entre les
    # parentheses du libelle : Get-WProfileSpec, 220)
    $wf = Get-WriteFactorPlan $path $cmbWFmt.Text ([bool]$chkWSlow.Checked) $null -Peek
    # 12.11 (rc2) : lecteur cible : vide aussi quand le facteur entre dans la courbe de cette disquette (Target), la courbe
    # ecrite n etant pas facteur x courbe croisee
    if (-not $wf.Apply -or $wf.Target) { return '' }
    if ($chkWSlow.Checked) {
        if ($wf.F0 -eq 1.0 -and $wf.F1 -eq 1.0) { return '' }
        return ((T " ; facteur appliqué à l'écriture : tête 0 × {0}, tête 1 × {1}") -f (Format-UiNum $wf.F0 '0.00'), (Format-UiNum $wf.F1 '0.00'))
    }
    if ($wf.FMean -eq 1.0) { return '' }
    return ((T " ; facteur appliqué à l'écriture rapide : × {0}, moyenne des deux têtes") -f (Format-UiNum $wf.FMean '0.00'))
}

function Update-WriteFactorNote {
    # Complement du libelle refait apres un changement du facteur (lecteur du bandeau), sans refaire le profil ni les champs
    # --precomp : seulement si le libelle est encore celui qu a pose Update-PrecompForImage
    $n = $script:WFactorNote
    if (-not $n -or [string]$lblWProfileInfo.Text -ne ([string]$n.Base + [string]$n.Note)) { return }
    $x = Get-WriteFactorNote $txtWFile.Text
    if ($x -eq [string]$n.Note) { return }
    $n.Note = $x; $lblWProfileInfo.Text = [string]$n.Base + $x
}

# --- Lecteur cible des ecritures (12.10, conception-croisee § 4) ------

function Get-DriveIds {
    # 12.10 : lecteurs de la liste du bandeau (codes du reglage drive, 040 : A, B, 0 a 3), source unique des lecteurs cibles ;
    # tableau protege par la virgule
    # 12.11 : lecteurs connus : les six connexions (lecteurs non enregistres), puis les lecteurs enregistres, dans l ordre
    # du registre ($script:DriveReg, 040 : noms lus par enumeration, sans fonction du module 112 ; la garde « registre non
    # vide » lit Count, qu aucun nom ne peut masquer : mots reserves de Test-DriveName). Registre vide ou absent : la
    # ligne de la 12.10
    if ($script:DriveReg -and $script:DriveReg.Count -gt 0) { return ,@(@([string[]]$script:SettingDefs['drive'].Codes) + @($script:DriveReg.GetEnumerator() | ForEach-Object { [string]$_.Key })) }
    return ,@([string[]]$script:SettingDefs['drive'].Codes)
}

function Get-TargetDrive([string]$src = '') {
    # 12.10 : lecteur cible des ecritures du lecteur source $src (vide : lecteur du bandeau) : '' sans lecteur cible (meme
    # lecteur), ou si le choix memorise est la source elle-meme ou un lecteur inconnu de la liste du bandeau (Get-DriveIds) ;
    # avant la creation de l etat (520 s execute avant 560) : ''
    if (-not $src) { $src = [string]$cmbDrive.Text }
    if (-not $src -or $null -eq $script:TargetDrives -or -not $script:TargetDrives.ContainsKey($src)) { return '' }
    $t = [string]$script:TargetDrives[$src]
    if (-not $t -or $t -eq $src -or (Get-DriveIds) -notcontains $t) { return '' }
    return $t
}

function Set-TargetDrive([string]$src, [string]$tgt) {
    # 12.10 : lecteur cible des ecritures du lecteur source : $tgt vide, egal a la source ou inconnu : entree retiree (meme
    # lecteur). Rend l ancien choix ('' : meme lecteur). Enregistre par Save-Config (write.targetDrive), comme les reglages
    $old = Get-TargetDrive $src
    if (-not $src) { return $old }
    if ($null -eq $script:TargetDrives) { $script:TargetDrives = @{} }
    if (-not $tgt -or $tgt -eq $src -or (Get-DriveIds) -notcontains $tgt) { [void]$script:TargetDrives.Remove($src) } else { $script:TargetDrives[$src] = $tgt }
    return $old
}

function Get-TargetDriveItems([string]$src) {
    # 12.10 : elements de la liste « Lecteur cible » : « (meme lecteur) », puis les lecteurs du bandeau sauf la source
    # (Get-CrossCalibTargets, 240, tableau protege par la virgule : entre parentheses, pas dans @()) ; tableau protege par
    # la virgule
    return ,@(@((T '(même lecteur)')) + (Get-CrossCalibTargets (Get-DriveIds) $src))
}

function Get-TargetCurves([string]$fam, [bool]$slow, [string]$src = '', [string]$tgt = '') {
    # 12.10 : courbes croisees « source>cible » de la famille appliquees a une ecriture pour le lecteur cible : par tete en
    # ecriture lente si elles sont presentes et au moins aussi recentes que la courbe commune, sinon la courbe commune
    # (Get-DriveFamilyCurves, 220). Courbes rendues une par une dans le pipeline : l appelant les recueille par @() (aucune
    # sans lecteur cible ou sans courbe croisee : tableau vide)
    if (-not $src) { $src = [string]$cmbDrive.Text }
    if (-not $tgt) { $tgt = Get-TargetDrive $src }
    if (-not $tgt) { return }
    $cv = Get-DriveFamilyCurves "$src>$tgt" $fam $slow
    foreach ($c in @($cv)) { if ($c) { $c } }
}

function Get-TargetCurvesText([string]$src, [string]$tgt, [string]$fam, $cvs) {
    # 12.10 : courbes croisees appliquees a une ecriture, dans les lignes de journal : « courbe croisee A → 0 (Standard 2 us,
    # test fin, 01/11/2026 17:49, calcul v12.10) », ou « courbes croisees A → 0 par tete (Standard 2 us, test fin, tete 0 du ...,
    # tete 1 du ..., calcul v12.10) » ; test (champ Test de la courbe) et calcul de la premiere courbe
    $l = @($cvs | Where-Object { $_ })
    if ($l.Count -eq 0) { return ((T 'aucune courbe croisée {0} → {1}') -f "$src", "$tgt") }
    $c0 = $l[0]
    $test = if ([string]$c0.Test -eq 'fine') { (T 'test fin') } else { (T 'test standard') }
    $calc = Get-CurveCalcText $c0 -Plain
    if ($l.Count -ge 2) { return ((T "courbes croisées {0} → {1} par tête ({2}, {3}, tête 0 du {4}, tête 1 du {5}, calcul {6})") -f "$src", "$tgt", (Get-CalibFamilyName $fam), "$test", "$($c0.Date)", "$($l[1].Date)", "$calc") }
    return ((T "courbe croisée {0} → {1} ({2}, {3}, {4}, calcul {5})") -f "$src", "$tgt", (Get-CalibFamilyName $fam), "$test", "$($c0.Date)", "$calc")
}

function Get-WriteImageFamily([string]$img, [string]$fmt) {
    # 12.10 (relecture de la RC, fix2) : famille de calibration d une image ecrite en profil Auto, commune a l ecriture pour
    # un lecteur cible (Get-TargetWriteInfo : courbes croisees ecrites) et au bouton « Courbe » de l onglet Ecriture
    # (Update-CurveButton) : Get-ImageFamily (haute densite calibrable, cellule d un IPF ou d un HFE), puis pour un flux SCP
    # decode par un format, cellule mesuree par Get-ScpCellInfo (module d analyse present) sous le seuil des long tracks,
    # comme Update-PrecompForImage. Lit le fichier (appelants : fichier present, fenetre affichee)
    $f = Get-ImageFamily $img $fmt
    if ($f -eq 'std' -and $script:ScpStatsOk -and [System.IO.Path]::GetExtension($img).ToLower() -eq '.scp') {
        try { $ci = Get-ScpCellInfo $img; if ($ci -and [double]$ci.CellNs -lt $script:PrecompThresholdNs) { $f = 'long' } } catch { }
    }
    return $f
}

function Get-TargetWriteInfo([string]$img, [string]$fmt, [bool]$slow) {
    # 12.10 : lecteur cible d une ecriture de l onglet Ecriture (Start-ImageWrite, Get-WriteFactorPlan, Start-WriteTabWrite,
    # Start-PresetWrite, Get-TargetWriteBlock) : @{ Src (lecteur du bandeau, qui ecrit) ; Tgt (lecteur cible, '' : meme
    # lecteur) ; Applies (courbes croisees ecrites) ; Why (raison d un lecteur cible sans effet) ; Fam ; Curves (courbes
    # croisees appliquees, Get-TargetCurves) ; Block (raison du refus de l ecriture, '' sinon) }. Sans effet : profil Manuel
    # (champ de l utilisateur transmis tel quel), --precomp decoche, fichier absent, image a laquelle --precomp n est pas
    # transmis (flux ecrit tel quel, FM, GCR, codage propre : Start-ImageWrite). Famille : celle du profil force (standard,
    # long track), sinon celle de l image comme le mode Auto (Get-ImageFamily ; flux SCP : cellule mesuree par
    # Get-ScpCellInfo, comme Update-PrecompForImage). Refus : image haute densite en Auto (la calibration croisee n existe
    # qu en double densite), aucune courbe croisee « source>cible » de la famille (par tete a jour en ecriture lente, sinon
    # commune, comme Set-PrecompFields). Relecture de l etape 3 : ecriture rapide avec des courbes croisees par tete
    # seulement (calibration croisee faite avec « Ecriture lente » cochee) : refus qui le dit (avant : « aucune courbe
    # croisee... lancez Calibrer pour un lecteur cible », qu une calibration faite de meme n aurait pas leve). 12.10
    # (relecture de la RC) : BlockKind, nature du refus ('hd', 'head' : courbes par tete seulement, 'none' : aucune courbe
    # croisee ; '' sans refus) : refus annonce en tete du libelle du profil (Get-WTargetHead, 220)
    # 12.11 (rc2, spec-facteur-croise) : Own, courbes propres du lecteur qui ecrit pour la famille (Sp : magasin « source|cle »,
    # memes regles que les courbes croisees, Get-DriveFamilyCurves : par tete a jour en ecriture lente, sinon commune) ;
    # Xfer, courbes croisees et courbe propre presentes : l ecriture suit le chemin du meme lecteur (mesure de la disquette
    # par le lecteur qui ecrit, facteur de marque), puis le facteur par cylindre de la calibration croisee (X/Sp) est
    # applique a la courbe de cette disquette (Get-TargetTransferSpec) ; sans courbe propre : courbe croisee telle quelle,
    # sans mesure (12.11 rc1). Decision unique, lue par l ecriture (Start-ImageWrite, Get-WriteFactorPlan,
    # Start-WriteTabWrite par Get-WriteLevelPlan, Start-PresetWrite), la case de la mesure (Update-WLevelUi) et la ligne
    # « Ce qui va se passer » (Get-WritePlan, 145)
    $src = [string]$cmbDrive.Text
    $r = @{ Src = $src; Tgt = (Get-TargetDrive $src); Applies = $false; Why = ''; Fam = ''; Curves = @(); Block = ''; BlockKind = ''; Own = @(); Xfer = $false; ViewWhy = '' }
    if (-not $r.Tgt) { return $r }
    if ($cmbWProfile.SelectedIndex -eq 3) { $r.Why = (T 'profil Manuel, champ --precomp transmis tel quel'); return $r }
    if (-not $chkWPrecomp.Checked) { $r.Why = (T 'précompensation désactivée'); return $r }
    if (-not $img -or -not (Test-Path -LiteralPath $img)) { return $r }
    # 12.15 rc3 : copie de flux regularisee par l application (Restore.Regular) : elle peut recevoir la courbe du lecteur qui
    # ecrit, jamais la courbe croisee
    if (Test-RawFluxWrite $img $fmt) { $r.Why = $(if ($script:Restore -and $script:Restore.Regular) { (T "une copie de flux n'utilise pas la courbe croisée") } else { (T 'image flux écrite telle quelle, sans précompensation') }); return $r }
    $ie = Get-ImageEncoding $img $fmt
    if ($ie.NonMfm) { $r.Why = (T 'image en codage {0}, écrite sans précompensation') -f "$($ie.Name)"; return $r }
    $r.Applies = $true
    $p = [int]$cmbWProfile.SelectedIndex
    if ($p -eq 1) { $r.Fam = 'std' }
    elseif ($p -eq 2) { $r.Fam = 'long' }
    elseif (Get-HighDensityReason $img $fmt) {
        $r.Block = (T "Écriture pour le lecteur cible {0} impossible en haute densité : la calibration croisée n'existe qu'en double densité (standard, long track). Choisissez « (même lecteur) » dans la liste « Lecteur cible » de l'onglet Écriture, ou le profil Manuel.") -f "$($r.Tgt)"; $r.BlockKind = 'hd'
        return $r
    } else {
        # 12.10 (relecture de la RC, fix2) : famille commune avec le bouton « Courbe » (Update-CurveButton)
        $r.Fam = Get-WriteImageFamily $img $fmt
    }
    $r.Curves = @(Get-TargetCurves $r.Fam $slow $src $r.Tgt)
    if ($r.Curves.Count -eq 0 -and -not $slow -and @(Get-TargetCurves $r.Fam $true $src $r.Tgt).Count -ge 2) { $r.Block = (T "Les courbes croisées {0} → {1} de la famille {2} sont par tête (calibration croisée faite avec « Écriture lente » cochée) : elles ne servent qu'à une écriture lente. Cochez « Écriture lente » dans l'onglet Écriture, ou choisissez « Écriture lente » dans la Bibliothèque ; pour une écriture rapide, relancez « Calibrer pour un lecteur cible… » avec « Écriture lente » décochée (courbe commune).") -f "$src", "$($r.Tgt)", (Get-CalibFamilyName $r.Fam); $r.BlockKind = 'head' }
    elseif ($r.Curves.Count -eq 0) { $r.Block = (T "Aucune courbe croisée {0} → {1} pour la famille {2} : lancez « Calibrer pour un lecteur cible… » (onglet Écriture, lecteur qui écrit {0}, lecteur cible {1}), ou choisissez « (même lecteur) » dans la liste « Lecteur cible ».") -f "$src", "$($r.Tgt)", (Get-CalibFamilyName $r.Fam); $r.BlockKind = 'none' }
    else {
        # Tableau protege par la virgule : pas de @() autour de l appel
        $r.Own = Get-DriveFamilyCurves $src $r.Fam $slow
        $r.Xfer = (@($r.Own).Count -gt 0)
        # 12.11 rc2.1 (garde) : la courbe de cette disquette (D, Get-TargetDFields) part des courbes chargees pour l ecriture
        # « meme lecteur » (vue, $script:PrecompCurves) ; la formule n a de sens que si ce sont les courbes propres du lecteur
        # qui ecrit (Sp, magasin). Vue d un autre lecteur, courbe absente ou de trop, profil non calibre : aucune formule,
        # courbe croisee telle quelle (comme sans courbe propre, rc1), raison dans ViewWhy (journal, case, ligne)
        if ($r.Xfer) {
            foreach ($k in @($r.Fam, "$($r.Fam)_h0", "$($r.Fam)_h1")) {
                $v = $script:PrecompCurves[$k]; $o = Get-DriveCurve $src $k
                if ($null -eq $v -and $null -eq $o) { continue }
                if ($null -ne $v -and $null -ne $o -and ([object]::ReferenceEquals($v, $o) -or ([string]$v.Drive -ceq [string]$o.Drive -and [string]$v.Spec -ceq [string]$o.Spec -and [string]$v.Date -ceq [string]$o.Date))) { continue }
                $r.Xfer = $false; $r.ViewWhy = (T 'les courbes chargées ne sont pas celles du lecteur {0} pour cette famille') -f "$src"
                break
            }
        }
    }
    return $r
}

function Get-TargetTransferSpec([string]$dSpec, [string]$spSpec, [string]$xSpec, [int]$cyls, [int]$cap, [double]$recalNs = 0, [string]$dBase = '', [double]$dF = 1.0, [int]$dHard = 0) {
    # 12.11 (rc2, spec-facteur-croise, regle 4) : courbe ecrite pour le lecteur cible T par le lecteur S, une tete, cylindre
    # par cylindre c de 0 a n - 1 : Sp(c) >= XferMinNs (040) : X(c) x D(c) / Sp(c), le facteur par cylindre de la
    # calibration croisee (X/Sp) applique a la courbe de cette disquette ; sinon (au bord, le besoin propre de S est de
    # quelques ns : un rapport D/Sp y multiplierait le bruit de mesure) : facteur de la disquette repris d un cylindre
    # voisin (rc5, R13, ci-dessous ; en rc2 a rc4 : X(c) + (D(c) - Sp(c)), d ou une marche au seuil). D : profil que S ecrirait pour lui-meme sur cette disquette (Start-ImageWrite : mesure, facteur) ; Sp : courbe
    # propre de S ; X : courbe croisee S -> T. Valeur d un cylindre au-dela de la derniere entree d un profil : celle de la
    # derniere (Get-SpecValue, prolongement de gw). Arrondi au ns (au pair, comme ConvertTo-ScaledSpec), au moins 0, au plus
    # max($cap, X(c), D(c)) : la borne de l ecriture « meme lecteur » de cette disquette (D deja au-dessus, venue d une
    # mesure, et X deja au-dessus ne sont jamais reduites par la borne). n : $cyls,
    # et au moins un cylindre apres la derniere entree des trois profils (au-dela, les trois sont constants). Rend @{ Spec ;
    # Values ; Ratio (cylindre -> X/Sp, la ou Sp >= XferMinNs) ; Borrow ; Pooled ; PoolF ; Added ; Same (D = Sp) }.
    # Regle 5 : courbe ecrite egale a X en chaque cylindre (D = Sp) : Spec est $xSpec, la meme chaine (commandes gw de la rc1)
    # 12.11 rc4 (R10) : Excess, par cylindre, courbe ecrite - D(c) en ns : ce que la piste porte de plus (ou de moins) que
    # ce que S aurait ecrit pour lui-meme sur cette disquette ; memorise avec le controle apres ecriture (Start-ImageWrite,
    # Rep.AsymExcess) pour l asymetrie attendue a la relecture par S (Get-RepAsymExcess, 170). Sans effet sur la courbe
    # 12.11 rc6 (R15) : D > Sp (la disquette demande plus que la courbe propre de S) : courbe ecrite au plus X + (D - Sp),
    # la hausse reportee en ns et non en rapport (Capped : cylindres concernes) ; D = Sp donne toujours X, D <= Sp inchange
    # 12.11 rc8 (R17) : $recalNs, recalage du lecteur cible de cette tete (Get-TargetRecalPlan, 172 ; 0 par defaut : courbe
    # de la rc7, a l octet). Apres l arrondi et la borne de chaque cylindre : oc = arrondi(recalNs), limite a +/-
    # TargetRecalWShare de la valeur du cylindre (valeur nulle : inchangee), puis au moins 0 et au plus max($cap, X(c),
    # D(c)) ; Excess (courbe ecrite - D) et le cas « courbe ecrite = X » calcules ensuite. Recal : oc nominal (ns entiers) ;
    # RecalLimited : cylindres ou la limite de TargetRecalWShare a joue
    # 12.12 : facteur de la disquette pris avant l arrondi au ns. D est le profil $dBase mis a l echelle par $dF
    # (ConvertTo-ScaledSpec, borne $dHard) : D(c) = arrondi(dF x base(c)), et le rapport D(c)/Sp(c) portait cet arrondi
    # (jusqu a 0,5 ns sur un besoin de quelques ns). Avec $dBase, le rapport et la hausse sont calcules sur De(c) =
    # dF x base(c), au plus max(dHard, base(c)), au moins 0, la ou son arrondi est bien D(c) (sinon D(c), comme sans
    # $dBase). La ou la base de D est Sp lui-meme (courbe propre mise a l echelle, base(c) = Sp(c) > 0), De/Sp est le
    # facteur de la disquette sans bruit de mesure : il est applique aussi sous XferMinNs, sans reprise d un voisin
    # (Exact : ces cylindres). Excess reste compte sur D arrondi : ce que le meme lecteur aurait ecrit. Sans $dBase
    # (defaut) : D arrondi, comme en 12.11
    # 12.12 (rc5, relectures par le lecteur cible du 22 au 28/11/2026, decision de l utilisateur) : regle unique des
    # deux cotes de D = Sp. La 12.11 reportait une baisse en rapport (X x D/Sp) et une hausse en ns (X + D - Sp, R15) :
    # relue par le lecteur cible, la courbe ecrite suivait le facteur de la disquette trop fort sous 1 et trop peu
    # au-dessus, erreur de signe oppose selon le facteur qu un recalage constant ne pouvait pas suivre. La courbe
    # ecrite est la moyenne de la part en rapport et de la part en ns : X + (k - 1) x (X + Sp) / 2 pour D = k x Sp.
    # La part en ns ne s ecarte jamais de X plus que la part en rapport (hausse : au plus X + max(0, D - Sp) ; baisse :
    # au moins X + min(0, D - Sp)) : avec X <= Sp, la regle reste le rapport seul. D = Sp donne toujours X. Mixed :
    # cylindres ou les deux parts different (remplace Capped). 12.13 rc4, rc5 : une hausse est ensuite reportee en partie
    # a sa mediane (plus bas ; rc4 : moitie, rc5 : deux tiers)
    # 12.15 rc3 (P3) : Raw, par cylindre, la meme valeur que Values sans aucun arrondi (ni celui de la courbe, ni celui du
    # recalage et de sa limite ; memes bornes) : loi des pistes tres longues (Get-TrackLenWrite, 142). Values, Spec et
    # Excess inchanges
    $last = 0
    foreach ($s in @($dSpec, $spSpec, $xSpec)) {
        foreach ($m in [regex]::Matches([string]$s, '(\d+)\s*=\s*(\d+)')) { if ([int]$m.Groups[1].Value -gt $last) { $last = [int]$m.Groups[1].Value } }
    }
    # 12.11 rc5 (R13) : sous le seuil, X(c) x f, f = D(c')/Sp(c') du cylindre c' le plus proche ou Sp >= XferMinNs (a
    # distance egale, le cylindre superieur) : le facteur de la disquette reste applique, sans marche au seuil (D = k x Sp
    # donne k x X partout) ; aucun tel cylindre : f = somme de D / somme de Sp sur les n cylindres (Pooled, PoolF) ;
    # somme de Sp nulle : X(c) + (D(c) - Sp(c)), l ancien ecart reporte (Added). Borrow : cylindre -> c'
    $n = [math]::Max($cyls, $last + 1)
    $min = [double]$script:XferMinNs
    # Ratio : table simple (une table ordonnee lirait une cle entiere comme un rang)
    $r = @{ Spec = $xSpec; Values = @(); Ratio = @{}; Added = @(); Borrow = @{}; Pooled = @(); PoolF = $null; Same = $true; Excess = @(); Raw = @(); Mixed = @(); Recal = 0; RecalLimited = @(); Exact = @(); Half = @(); HalfNs = $null; HalfHeld = @() }
    $vals = New-Object int[] $n; $exc = New-Object int[] $n; $raw = New-Object double[] $n
    $asX = $true; $added = New-Object System.Collections.Generic.List[int]; $pooled = New-Object System.Collections.Generic.List[int]; $mixed = New-Object System.Collections.Generic.List[int]
    $rcN = [int][math]::Round($recalNs); $rcLim = New-Object System.Collections.Generic.List[int]; $r.Recal = $rcN
    $dA = New-Object double[] $n; $spA = New-Object double[] $n; $xA = New-Object double[] $n; $sumD = 0.0; $sumSp = 0.0; $nOk = 0
    $deA = New-Object double[] $n; $ownA = New-Object bool[] $n; $exact = New-Object System.Collections.Generic.List[int]
    $wA = New-Object double[] $n; $baseSp = [bool]$dBase
    for ($c = 0; $c -lt $n; $c++) {
        $dA[$c] = [double](Get-SpecValue $dSpec $c); $spA[$c] = [double](Get-SpecValue $spSpec $c); $xA[$c] = [double](Get-SpecValue $xSpec $c)
        $deA[$c] = $dA[$c]
        if ($dBase) {
            $bv = [double](Get-SpecValue $dBase $c); if ($bv -ne $spA[$c]) { $baseSp = $false }
            $de = [math]::Max(0.0, [math]::Min($dF * $bv, [math]::Max([double]$dHard, $bv)))
            if ([math]::Round($de) -eq $dA[$c]) { $deA[$c] = $de; $ownA[$c] = ($bv -eq $spA[$c] -and $spA[$c] -gt 0) }
        }
        $sumD += $deA[$c]; $sumSp += $spA[$c]; if ($spA[$c] -ge $min) { $nOk++ }
    }
    for ($c = 0; $c -lt $n; $c++) {
        $d = $dA[$c]; $de = $deA[$c]; $sp = $spA[$c]; $x = $xA[$c]
        if ($de -ne $sp) { $r.Same = $false }
        if ($sp -ge $min) { $w = $x * $de / $sp; $r.Ratio[$c] = $x / $sp }
        elseif ($ownA[$c]) { $w = $x * $de / $sp; $exact.Add($c) }
        elseif ($nOk -gt 0) {
            $cs = -1
            for ($k = 1; $cs -lt 0; $k++) {
                if ($c + $k -lt $n -and $spA[$c + $k] -ge $min) { $cs = $c + $k } elseif ($c - $k -ge 0 -and $spA[$c - $k] -ge $min) { $cs = $c - $k }
            }
            $w = $x * $deA[$cs] / $spA[$cs]; $r.Borrow[$c] = $cs
        }
        elseif ($sumSp -gt 0) { $r.PoolF = $sumD / $sumSp; $w = $x * $r.PoolF; $pooled.Add($c) }
        else { $w = $x + ($de - $sp); $added.Add($c) }
        # 12.12 (rc5) : regle unique. $w est la part en rapport (facteur de la disquette de ce cylindre, repris d un
        # voisin ou moyen sous XferMinNs) ; la part en ns est X + (D - Sp), tenue du meme cote de X que la part en
        # rapport et jamais plus loin de X qu elle : hausse, au plus X + max(0, D - Sp) (aussi quand le facteur repris
        # depasse 1 alors que D = Sp apres arrondi) ; baisse, au moins X + min(0, D - Sp). Courbe ecrite : leur moyenne
        if ($w -gt $x) { $alt = $x + [math]::Max(0.0, $de - $sp); if ($alt -lt $w) { $w = ($w + $alt) / 2; $mixed.Add($c) } }
        elseif ($w -lt $x) { $alt = $x + [math]::Min(0.0, $de - $sp); if ($alt -gt $w) { $w = ($w + $alt) / 2; $mixed.Add($c) } }
        $wA[$c] = $w
    }
    # 12.13 rc4 (relectures par le lecteur cible du 05/12/2026, hors depot : cinq ecritures d une meme image sur une meme
    # disquette, facteur k 1,7 a 1,9 pour le lecteur qui ecrit, voisin de 1 pour le lecteur cible) : au-dessus de X, la
    # hausse de la regle unique suit la courbe (k - 1) x (X + Sp) / 2 et grandit avec elle ; relue par le lecteur cible,
    # la courbe ecrite etait en dents de scie (trop basse au debut de chaque segment de la courbe croisee, trop haute a sa
    # fin, 0,045 d asymetrie sur la tete 1), au bon niveau median. La hausse h(c) = w(c) - X(c) des cylindres ou elle est
    # positive est desormais reportee pour une part XferShapeShare telle quelle et pour le reste a sa mediane :
    # X(c) + mediane + XferShapeShare x (h(c) - mediane) (rc4 : la moitie ; rc5 : un tiers, d apres l essai de la rc4, 040).
    # Seulement quand D est la courbe propre du lecteur qui ecrit multipliee par un seul facteur k > 1 ($dBase = Sp a
    # chaque cylindre, $dF > 1 : mesure sur l image, facteur de marque, facteur repris de l autre tete), le cas de ces
    # essais : la hausse y est positive partout ou X l est. Un D de forme libre (test rapide, mesure complete) peut passer
    # au-dessus de Sp sur une partie des cylindres seulement : la redistribution y creerait une marche ou il croise Sp
    # (revue de la rc4) ; il garde la regle unique. Mediane des hausses positives des cylindres 0 a XferHalfCyls - 1 (80,
    # ceux d une disquette DD, comme Get-TargetRuleShift), au-dela de la derniere entree des courbes la valeur de cette
    # entree (celle que gw ecrit) : ce domaine ne depend ni de la plage de pistes ecrite ni de la longueur des profils.
    # Garde-fous, sans effet sur les courbes de ces essais : ajout au plus XferHalfXShare x X (courbe croisee faible :
    # pas de niveau constant la ou le lecteur cible ne demande presque rien, continuite quand X tend vers 0) ; pas de
    # baisse sous min(regle unique, D) (12.11, revue B1 : jamais sous D la ou X > Sp ; avec X <= Sp, aucune baisse : la
    # mediane des hausses bouge a peine). Hors garde-fous, meme mediane que la regle unique : les recalages appris
    # restent valables (TargetRule inchange). rc4 (moitie) rejouee sur la relecture : ecart-type de l asymetrie relue
    # 0,018 -> 0,009 (tete 1) et -> 0,011 (tete 0) ; essayee le 06/12/2026 : tete 0 au niveau de l ecriture du lecteur
    # cible lui-meme, fin de la tete 1 encore +0,019 ; rc5 (un tiers, 040) rejouee : vers +0,010. Baisse (w < X) et
    # D = Sp inchanges. Half :
    # cylindres en hausse ; HalfNs : la mediane ; HalfHeld : cylindres tenus par un garde-fou
    $hN = [int]$script:XferHalfCyls; $sh = [double]$script:XferShapeShare
    $hs = New-Object System.Collections.Generic.List[double]
    if ($baseSp -and $dF -gt 1) { for ($c = 0; $c -lt $hN; $c++) { $q = [math]::Min($c, $n - 1); $hq = $wA[$q] - $xA[$q]; if ($hq -gt 1e-9) { $hs.Add($hq) } } }
    $half = New-Object System.Collections.Generic.List[int]; $held = New-Object System.Collections.Generic.List[int]
    if ($hs.Count -gt 0) {
        $hm = [double](Get-Median $hs.ToArray())
        for ($c = 0; $c -lt $n; $c++) {
            $hq = $wA[$c] - $xA[$c]
            if (-not ($hq -gt 1e-9)) { continue }
            $wn = $xA[$c] + $hm + $sh * ($hq - $hm)
            $hi = $wA[$c] + [double]$script:XferHalfXShare * $xA[$c]; $lo = [math]::Min($wA[$c], $deA[$c])
            if ($wn -gt $hi) { $wn = $hi; $held.Add($c) } elseif ($wn -lt $lo) { $wn = $lo; $held.Add($c) }
            $wA[$c] = $wn; $half.Add($c)
        }
        $r.HalfNs = $hm
    }
    $r.Half = [int[]]$half.ToArray(); $r.HalfHeld = [int[]]$held.ToArray()
    for ($c = 0; $c -lt $n; $c++) {
        $d = $dA[$c]; $x = $xA[$c]; $w = $wA[$c]
        $vals[$c] = [int][math]::Max(0.0, [math]::Min([math]::Round($w), [math]::Max([double]$cap, [math]::Max($x, $d))))
        $top = [math]::Max([double]$cap, [math]::Max($x, $d)); $rv = [math]::Max(0.0, [math]::Min($w, $top))
        if ($recalNs -ne 0 -and $vals[$c] -gt 0) {
            $rl = [double]$script:TargetRecalWShare * $rv
            $rv = [math]::Max(0.0, [math]::Min($rv + [math]::Max(-$rl, [math]::Min($rl, $recalNs)), $top))
        }
        $raw[$c] = $rv
        # 12.11 rc8 (R17) : recalage du lecteur cible, apres l arrondi et la borne
        if ($rcN -ne 0 -and $vals[$c] -gt 0) {
            $lim = [int][math]::Floor([double]$script:TargetRecalWShare * $vals[$c])
            $oc = [math]::Max(-$lim, [math]::Min($lim, $rcN))
            if ($oc -ne $rcN) { $rcLim.Add($c) }
            $vals[$c] = [int][math]::Max(0.0, [math]::Min([double]($vals[$c] + $oc), [math]::Max([double]$cap, [math]::Max($x, $d))))
        }
        $exc[$c] = $vals[$c] - [int]$d
        if ($vals[$c] -ne [int]$x) { $asX = $false }
    }
    $r.Values = $vals; $r.Raw = $raw; $r.Added = [int[]]$added.ToArray(); $r.Pooled = [int[]]$pooled.ToArray(); $r.Excess = $exc; $r.Mixed = [int[]]$mixed.ToArray(); $r.RecalLimited = [int[]]$rcLim.ToArray(); $r.Exact = [int[]]$exact.ToArray()
    if (-not $asX) { $r.Spec = Build-CurveProfile $vals }
    return $r
}

function Get-TargetTransferSummary($t) {
    # 12.11 (rc2) : resume du facteur par cylindre d une tete (Get-TargetTransferSpec) : @{ Min ; Med ; Max } de X/Sp sur
    # les cylindres ou Sp >= XferMinNs ($null sans eux), Added (cylindres en ecart reporte), Text (journal)
    # 12.11 rc5 (R13) : Text suivi, entre parentheses, des cylindres sous le seuil : facteur du cylindre c' repris (par c'),
    # facteur moyen de la disquette repris (Pooled), ecart reporte en ns (Added)
    $v = @(@($t.Ratio.Values) | ForEach-Object { [double]$_ })
    $s = @{ Min = $null; Med = $null; Max = $null; Added = @($t.Added); Text = '' }
    $mn = "$($script:XferMinNs)"
    $u = @()
    $bw = $t.Borrow
    if ($bw -and $bw.Count) {
        foreach ($src in @(@($bw.Values) | ForEach-Object { [int]$_ } | Sort-Object -Unique)) {
            $cl = [int[]]@(foreach ($k in @($bw.Keys)) { if ([int]$bw[$k] -eq $src) { [int]$k } })
            $u += (T 'c{0} sous {1} ns : facteur du cylindre c{2} repris') -f (Format-CylList $cl), $mn, "$src"
        }
    }
    if (@($t.Pooled).Count) { $u += (T 'c{0} sous {1} ns : facteur moyen de la disquette repris ({2})') -f (Format-CylList ([int[]]@($t.Pooled))), $mn, (Format-UiNum $t.PoolF '0.00') }
    if (@($t.Added).Count) { $u += (T 'c{0} sous {1} ns : écart reporté en ns') -f (Format-CylList ([int[]]@($t.Added))), $mn }
    # 12.12 (rc5) : cylindres ou l ecart de la disquette a la courbe propre est reporte par la regle unique (Mixed)
    # 12.13 rc4, rc5 : cylindres de la hausse reportee en partie a sa mediane (Half) ; Mixed : les autres cylindres
    $mx = [int[]]@(@($t.Mixed) | Where-Object { @($t.Half) -notcontains $_ })
    if ($mx.Count) { $u += (T 'c{0} : écart de la disquette à la courbe du lecteur reporté pour moitié en proportion, pour moitié en ns') -f (Format-CylList $mx) }
    if (@($t.Half).Count) { $u += (T 'c{0} : hausse demandée par la disquette reportée pour un tiers selon le cylindre, pour deux tiers au même niveau sur ces cylindres') -f (Format-CylList ([int[]]@($t.Half))) }
    if (@($t.HalfHeld).Count) { $u += (T 'c{0} : report au même niveau limité sur ces cylindres (courbe croisée faible, proche de celle du lecteur qui écrit ou en dessous)') -f (Format-CylList ([int[]]@($t.HalfHeld))) }
    $tail = if ($u.Count) { ' (' + ($u -join ', ') + ')' } else { '' }
    if ($v.Count -eq 0) { $s.Text = ((T 'aucun cylindre où le besoin propre atteint {0} ns') -f $mn) + $tail; return $s }
    $s.Min = [double]($v | Measure-Object -Minimum).Minimum; $s.Max = [double]($v | Measure-Object -Maximum).Maximum; $s.Med = [double](Get-Median $v)
    $s.Text = ((T 'facteur de {0} à {1}, médiane {2}') -f (Format-UiNum $s.Min '0.00'), (Format-UiNum $s.Max '0.00'), (Format-UiNum $s.Med '0.00')) + $tail
    return $s
}

function Get-TargetDFields($tw, [bool]$slow) {
    # 12.11 (rc2, regle 1) : profils D, avant le facteur, que l ecriture « meme lecteur » du lecteur qui ecrit (S) prendrait
    # pour cette disquette, par tete physique : champ --precomp pose par la mesure de cette disquette qui precede
    # (Set-LevelFields, 260 et 270 : calibration rapide ou mesure complete ; reconnu a l enregistrement de $script:LevelShifts
    # du lecteur S, de la famille et de la tete dont le profil est celui du champ), sinon la courbe propre de S ($tw.Own,
    # Sp). Lu avant que Start-ImageWrite remette les courbes croisees dans les champs ; lu aussi par la ligne « Ce qui va
    # se passer » (controle impose par une courbe adaptee, Get-WriteCheckPlan). Rend @{ P0 ; P1 ; Kind = @{ 0 ; 1 } :
    # 'quick', 'complete' ou 'own' }
    $own = @($tw.Own)
    $f0 = ([string]$txtWPrecomp.Text).Trim()
    $f = @{ 0 = $f0; 1 = $(if ($slow) { ([string]$txtWPrecomp1.Text).Trim() } else { $f0 }) }
    $r = @{ P0 = ''; P1 = ''; Kind = @{ 0 = 'own'; 1 = 'own' } }
    foreach ($h in 0, 1) {
        $p = [string]$own[$(if ($h -eq 0) { 0 } else { $own.Count - 1 })].Spec
        $rec = $null
        if ($f[$h] -and $script:LevelShifts) {
            foreach ($k in @($script:LevelShifts.Keys)) {
                $x = $script:LevelShifts[$k]
                if (-not $x -or [string]$x.Drive -ne [string]$tw.Src -or -not $x.Spec -or ([string]$x.Spec).Trim() -ne $f[$h]) { continue }
                if ([string]$x.RefKey -ne [string]$tw.Fam -and [string]$x.RefKey -notlike "$($tw.Fam)_h*") { continue }
                if ($slow -and $null -ne $x.Head -and [int]$x.Head -ne $h) { continue }
                if (-not $slow -and $null -ne $x.Head) { continue }
                $rec = $x; break
            }
        }
        if ($rec) { $p = $f[$h]; $r.Kind[$h] = $(if ([string]$rec.Model -eq 'mesure') { 'complete' } else { 'quick' }) }
        if ($h -eq 0) { $r.P0 = $p } else { $r.P1 = $p }
    }
    return $r
}

function Get-TargetTransferPlan($tw, $wf, $td, [bool]$slow) {
    if ($null -ne $script:UiMarks) { Add-UiMark (T 'courbe pour le lecteur cible') }
    # 12.11 (rc2) : ecriture pour le lecteur cible avec la courbe propre du lecteur qui ecrit (Get-TargetWriteInfo, Xfer) :
    # profils transmis par tete physique et ligne de journal. D : profils $td (Get-TargetDFields) mis a l echelle par le
    # facteur de cette ecriture comme pour le meme lecteur ($wf, Get-WriteFactorPlan : par tete en ecriture lente, moyenne
    # des deux tetes en ecriture rapide, ConvertTo-ScaledSpec, borne $wf.Hard) ; courbe ecrite : Get-TargetTransferSpec
    # (D, Sp, X), meme borne. Rend @{ P0 ; P1 ; T = @{ 0 ; 1 } (Get-TargetTransferSpec) ; Line ; Recal (Get-TargetRecalPlan, rc8) }
    # 12.15 rc3 : Args = @{ 0 ; 1 }, arguments passes a Get-TargetTransferSpec pour chaque tete, sans le recalage (dose des
    # pistes ecrites avec la table par motif : Get-PatternDose, 143)
    $own = @($tw.Own); $xc = @($tw.Curves); $cap = [int]$wf.Hard
    $d0 = [string]$td.P0; $d1 = [string]$td.P1
    # 12.12 : profils avant le facteur et facteur de chaque tete, pour le rapport calcule avant l arrondi au ns
    # (Get-TargetTransferSpec, $dBase) ; sans facteur applique : rien a transmettre (D = base)
    $b0 = ''; $b1 = ''; $k0 = 1.0; $k1 = 1.0
    if ($wf.Apply) {
        if ($slow) { $b0 = $d0; $b1 = $d1; $k0 = [double]$wf.F0; $k1 = [double]$wf.F1; $d0 = ConvertTo-ScaledSpec $d0 $wf.F0 $wf.Hard; $d1 = ConvertTo-ScaledSpec $d1 $wf.F1 $wf.Hard }
        else { $b0 = $d0; $k0 = [double]$wf.FMean; $d0 = ConvertTo-ScaledSpec $d0 $wf.FMean $wf.Hard; $d1 = $d0 }
    } elseif (-not $slow) { $d1 = $d0 }
    # 12.11 rc8 (R17) : recalage du lecteur cible de chaque tete (Get-TargetRecalPlan, 172 : entree valable pour la courbe
    # croisee employee, facteur k mesure, hors profil Manuel ; ecriture rapide : moyenne des deux tetes), 0 sans lui
    $rc = Get-TargetRecalPlan $tw $wf $xc $slow
    $t0 = Get-TargetTransferSpec $d0 ([string]$own[0].Spec) ([string]$xc[0].Spec) 0 $cap ([double]$rc.O[0]) $b0 $k0 $cap
    $t1 = if ($slow) { Get-TargetTransferSpec $d1 ([string]$own[$own.Count - 1].Spec) ([string]$xc[$xc.Count - 1].Spec) 0 $cap ([double]$rc.O[1]) $b1 $k1 $cap } else { $t0 }
    $r = @{ P0 = $t0.Spec; P1 = $t1.Spec; T = @{ 0 = $t0; 1 = $t1 }; Line = ''; Recal = $rc }
    $r.Args = @{ 0 = @{ D = $d0; Sp = [string]$own[0].Spec; X = [string]$xc[0].Spec; Cap = $cap; Base = $b0; F = $k0; Hard = $cap } }
    $r.Args[1] = if ($slow) { @{ D = $d1; Sp = [string]$own[$own.Count - 1].Spec; X = [string]$xc[$xc.Count - 1].Spec; Cap = $cap; Base = $b1; F = $k1; Hard = $cap } } else { $r.Args[0] }
    # Origine de D : mesure de cette disquette ou courbe propre, facteur de cette ecriture (texte de Get-WriteFactorSrcText)
    $kt = @{ own = (T 'courbe du lecteur'); quick = (T 'calibration rapide de cette disquette'); complete = (T 'mesure complète de cette disquette') }
    $src = [string]$tw.Src; $tgt = [string]$tw.Tgt
    if ($slow) {
        $o = @(foreach ($h in 0, 1) {
            $x = [string]$kt[[string]$td.Kind[$h]]
            if ($wf.Apply) { $x += ' ' + ((T '× {0} ({1})') -f (Format-UiNum $(if ($h -eq 0) { $wf.F0 } else { $wf.F1 }) '0.00'), "$($wf.SrcText[$h])") }
            (T 'tête {0} : {1}') -f "$h", $x
        }) -join ', '
        $sum = @(foreach ($h in 0, 1) { (T 'tête {0} : {1}') -f "$h", (Get-TargetTransferSummary $r.T[$h]).Text }) -join (T ' ; ')
    } else {
        $o = [string]$kt[[string]$td.Kind[0]]
        if ($wf.Apply) { $o += ' ' + ((T '× {0}, moyenne des deux têtes') -f (Format-UiNum $wf.FMean '0.00')) }
        $sum = (Get-TargetTransferSummary $t0).Text
    }
    # 12.11 rc5 (R13) : cylindres sous le seuil dans le resume par tete (Get-TargetTransferSummary), plus de phrase a part
    $r.Line = (T "Écriture pour le lecteur cible {0} : courbe de cette disquette (lecteur {1}, {2}) × facteur par cylindre de la calibration croisée {1} → {0} ({3}) ; {4}") -f "$tgt", "$src", "$o", (Get-TargetCurvesText $src $tgt ([string]$tw.Fam) $xc), "$sum"
    # Relecture m2 : courbe propre de S plus recente que la courbe croisee (S recalibre depuis) : le facteur X/Sp est pris
    # sur la courbe propre courante, note pour interpreter le resultat
    if ((Get-CurveDate $own[0]) -gt (Get-CurveDate $xc[0])) { $r.Line += (T ' ; ') + ((T 'courbe du lecteur {0} postérieure à la calibration croisée {0} → {1}') -f "$src", "$tgt") }
    # 12.11 rc8 (R17) : recalage applique (ou garde sans effet, et pourquoi) ; rien sans recalage en memoire
    if ($rc.Text) { $r.Line += (T ' ; ') + [string]$rc.Text }
    $r.Line += '.'
    if ($rc.BrandText) { $r.Line += ' ' + [string]$rc.BrandText }   # 12.15 rc2 (C5.7) : valeur propre a la marque de la disquette
    return $r
}

function Get-TargetWriteBlock([string]$img, [string]$fmt, [bool]$slow) {
    # 12.10 : raison du refus d une ecriture pour un lecteur cible (Test-TargetWriteAllowed, Start-RestoreWrite), '' quand
    # l ecriture est possible ou que le lecteur cible est sans effet sur elle (Get-TargetWriteInfo)
    return [string](Get-TargetWriteInfo $img $fmt $slow).Block
}

function Test-TargetWriteAllowed([string]$img, [string]$fmt, [bool]$slow) {
    # 12.10 : debut de Start-ImageWrite (bouton ECRIRE, Bibliotheque, restauration, fin d une calibration automatique) :
    # ecriture pour un lecteur cible refusee sans courbe croisee de la famille (Get-TargetWriteBlock) : fenetre
    # (Show-AppMessage, qui ecrit aussi le texte au journal, repondue par le banc), rien n est ecrit. Vrai quand l ecriture
    # continue
    $why = Get-TargetWriteBlock $img $fmt $slow
    if (-not $why) { return $true }
    # Finalisation 12.10 : refus note dans la surcharge d une operation de la Bibliotheque (avis de fin : Show-LibEndNotice)
    if ($script:OpOverride) { $script:OpOverride.Refused = $true }
    [void](Show-AppMessage ((T "Écriture refusée : {0}") -f "$why") (T 'Écriture refusée') 'OK' 'Warning')
    return $false
}

function Set-TargetDriveLayout {
    # 12.10 : positions de la liste « Lecteur cible » sur la ligne de la liste « Mesure : » : libelle 14 px apres la liste,
    # puis la liste, largeur du libelle mesuree dans la police de la fenetre (anglais compris) ; bas de la liste a celui de
    # la liste « Mesure : ». 12.10 (relecture des captures) : bas a 513 px, 3 px au-dessus du bas de l onglet (516 px a la
    # taille par defaut, journal replie) : pas de defilement ; a 517 px, la barre de defilement apparaissait
    if (-not $cmbWTarget -or -not $lblWTarget) { return }
    $x = $cmbWLevelMode.Right + 14
    $lblWTarget.Location = New-Object System.Drawing.Point($x, $lblWLevelMode.Top)
    $x += [System.Windows.Forms.TextRenderer]::MeasureText($lblWTarget.Text, $form.Font).Width + 6
    $cmbWTarget.Location = New-Object System.Drawing.Point($x, $cmbWLevelMode.Top)
}

function Update-TargetDriveUi {
    # 12.10 : liste « Lecteur cible » de l onglet Ecriture : elements (« (meme lecteur) », puis les lecteurs du bandeau sauf
    # celui du bandeau, la source : Get-TargetDriveItems) et choix memorise pour cette source (Get-TargetDrive), sous la
    # garde des liaisons (gestionnaire sans effet), infobulle, positions. Creation de l onglet (520), Load-Config,
    # Set-Defaults, changement de lecteur du bandeau (520, suivi d Update-SlowUi pour la case de la mesure)
    if (-not $cmbWTarget -or -not $lblWTarget) { return }
    $src = [string]$cmbDrive.Text
    $tgt = Get-TargetDrive $src
    $sv = $script:SettingSync; $script:SettingSync = $true
    try {
        $items = [string[]](Get-TargetDriveItems $src)   # tableau protege par la virgule : pas de @() autour de l appel
        $cur = @($cmbWTarget.Items | ForEach-Object { [string]$_ })
        if (($cur -join "`n") -ne ($items -join "`n")) { $cmbWTarget.Items.Clear(); foreach ($it in $items) { [void]$cmbWTarget.Items.Add([string]$it) } }
        $i = 0
        if ($tgt) { $j = [array]::IndexOf([string[]]$items, $tgt); if ($j -gt 0) { $i = $j } }
        if ($cmbWTarget.SelectedIndex -ne $i) { $cmbWTarget.SelectedIndex = $i }
    } finally { $script:SettingSync = $sv }
    # 12.10 (relecture de la RC) : cas sans effet et refus (Get-TargetWriteInfo) dits dans l infobulle ; fix1 : refus de la
    # haute densite en profil Auto seulement (un profil force ecrit avec la courbe croisee de sa famille), codage propre
    # (M2FM, Data General) parmi les cas sans effet, famille du profil force
    # 12.11 (rc2) : texte de l ecriture avec le facteur par cylindre de la calibration croisee (Get-TargetWriteInfo, Xfer)
    # 12.11 finale (relecture de la finition) : courbe de la disquette et facteur de la disquette dits a part (le facteur de
    # marque s applique aussi apres une mesure au motif, Get-WriteFactorPlan ; seule la mesure sur l image le remplace)
    $tt = (T "Lecteur qui relira la disquette écrite par le lecteur {0}, le lecteur choisi.`n« (même lecteur) » : écriture ordinaire, avec la courbe du lecteur {0} et le facteur de marque.`nUn autre lecteur : la courbe de cette disquette (mesurée au motif par le lecteur {0} si cette mesure est demandée, sinon la courbe du lecteur {0}), multipliée par le facteur de la disquette (mesuré sur l'image si cette mesure est demandée, sinon le facteur de marque), est ensuite multipliée, cylindre par cylindre, par le facteur de « Calibrer pour un lecteur cible… » (courbe croisée « {0} → lecteur cible » rapportée à la courbe du lecteur {0}) ; sans courbe du lecteur {0} pour la famille, courbe croisée telle quelle, sans mesure ; sans courbe croisée pour la famille de l'image (ou du profil forcé), l'écriture est refusée. Jamais de calibration automatique ; le lecteur cible n'a pas à être branché ; le contrôle après écriture relit avec le lecteur {0}.`nSans effet sur l'écriture (le journal le dit) avec le profil Manuel, la case --precomp décochée, une image flux écrite telle quelle ou une image FM, GCR ou à codage propre ; écriture refusée en haute densité avec le profil Auto, et en écriture rapide quand les courbes croisées sont par tête seulement.`nLe choix est mémorisé pour le lecteur {0}.") -f "$src"
    $tip.SetToolTip($lblWTarget, $tt); $tip.SetToolTip($cmbWTarget, $tt)
    Set-TargetDriveLayout
    # 12.11 (L9) : libelle « Lecteur qui ecrit » du cadre 2, au-dessus de la liste (Update-WSourceLabel, 145)
    if ($lblWSource) { Update-WSourceLabel }
    if ($chkAlTarget) { Update-AlTargetUi }               # 12.12 rc12 : case « Juger pour le lecteur cible » de l onglet Qualite (195)
}

function Set-TargetDriveFromUi {
    # 12.10 : gestionnaire SelectedIndexChanged de la liste « Lecteur cible » : choix memorise pour le lecteur du bandeau
    # (Set-TargetDrive ; element 0 : meme lecteur), ligne de journal quand il change, case de la mesure (Update-SlowUi) et
    # profil de l image recalcule (Update-PrecompForImage : courbes croisees, ou courbes du lecteur). Rien sous la garde des
    # liaisons (Update-TargetDriveUi)
    if ($script:SettingSync -or -not $cmbWTarget) { return }
    # 12.15 rc2 (C3) : lecteur cible inchange pendant une operation (une ecriture pour lui le lit a chaque passe), comme la
    # liste de la page « Lecteurs » (Set-DrvPageReader, 149) : liste remise au choix memorise
    $b = Get-AppBusy
    if ([bool]$b -and $b -ne 'quality') { Update-TargetDriveUi; return }
    $src = [string]$cmbDrive.Text
    if (-not $src) { return }
    $tgt = if ($cmbWTarget.SelectedIndex -gt 0) { [string]$cmbWTarget.SelectedItem } else { '' }
    $old = Set-TargetDrive $src $tgt
    $new = Get-TargetDrive $src
    if ($new -ne $old) {
        $same = (T '(même lecteur)')
        Append-Log ((T 'Lecteur cible des écritures du lecteur {0} : {1} (avant : {2}).') -f "$src", $(if ($new) { $new } else { $same }), $(if ($old) { $old } else { $same }))
    }
    Update-SlowUi
    Update-PrecompForImage $txtWFile.Text
    if ($chkAlTarget) { Update-AlTargetUi }               # 12.12 rc12 : case « Juger pour le lecteur cible » de l onglet Qualite (195)
}
