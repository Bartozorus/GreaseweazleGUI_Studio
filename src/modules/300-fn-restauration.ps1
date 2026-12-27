# ============================== FONCTIONS : RESTAURATION =======================

function Get-RestoreDefaultDir {
    return (Join-Path ([Environment]::GetFolderPath('MyDocuments')) ('Greaseweazle Studio\' + (T 'Restaurations')))
}

function Get-RestoreFolderLoaded([string]$v) {
    # 12.15 rc2 (D4) : dossier des restaurations relu dans la configuration (Load-Config, 120). Jusqu a la 12.15 rc1, le
    # dossier par defaut resolu etait reecrit dans le champ apres la confirmation, puis enregistre en chemin complet dans
    # la configuration, partagee entre postes a cote de gw.exe (nom du compte Windows, dossier OneDrive). Une telle valeur
    # (egale au dossier par defaut de ce poste, ou de la forme du dossier par defaut d un autre compte :
    # « <lettre>:\Users\<nom>\Documents\Greaseweazle Studio\Restaurations », Documents pouvant etre sous « OneDrive… », ou
    # « ...\Restorations », casse et barre finale indifferentes) est videe : champ vide = dossier par defaut de ce poste,
    # resolu a chaque restauration ; $script:RsDirMigrated posee pour la ligne de journal de la restauration suivante. Un
    # autre dossier, sous-dossier du dossier par defaut compris, est rendu tel quel (12.15 : dossier du meme nom choisi hors
    # de Documents, sur le Bureau par exemple, aussi). Le contenu des dossiers n est jamais touche
    $t = ([string]$v).Trim()
    if (-not $t) { return '' }
    $n = $t.TrimEnd('\', '/')
    $def = ''; try { $def = ([string](Get-RestoreDefaultDir)).TrimEnd('\', '/') } catch { $def = '' }
    if (($def -and [string]::Equals($n, $def, [System.StringComparison]::OrdinalIgnoreCase)) -or $n -match '(?i)^[a-z]:\\Users\\[^\\]+\\(?:OneDrive[^\\]*\\)?Documents\\Greaseweazle Studio\\(?:Restaurations|Restorations)$') {
        $script:RsDirMigrated = $true
        return ''
    }
    return $t
}

function Get-RestoreFormat {
    # 12.8 (D13) : choix de la liste du cadre 1 (reglage restoreFormat, cle restore.formatChoice) : 'auto' (detection du
    # format a la lecture), '' (copie exacte du flux) ou le nom du format. Piege : l index 0 de cmbRsFmt designe la
    # detection automatique, et non plus le flux ($script:RsFluxItem)
    $c = [string](Get-Setting 'restoreFormat')
    if ($c -eq 'flux') { return '' }
    if (-not $c) { return 'auto' }
    return $c
}

function Get-RestoreStem([string]$dir, [string]$name) {
    # Debut commun des chemins de la restauration (« <dossier>\<nom> »), calcule une seule fois par restauration (Start-
    # Restore) ; jamais d ecrasement : suffixe (2), (3)... si une restauration du meme nom existe deja, quel que soit son
    # mode (12.8, FIX2 : rapport, original ou lecture secteur incomplete de toute extension ; avant : original de la meme
    # extension seulement, d ou un rapport ecrase apres une relance D12 ou un autre mode)
    $tails = @(' - ' + (T 'rapport') + '.txt')
    foreach ($e in @('.adf', '.st', '.img', '.scp')) { $tails += @((' - ' + (T 'original') + $e), (' - ' + (T 'lecture secteur incomplète') + $e)) }
    $stem = Join-Path $dir $name; $k = 1
    while (@($tails | Where-Object { Test-Path -LiteralPath ($stem + $_) }).Count -gt 0) { $k++; $stem = (Join-Path $dir $name) + " ($k)" }
    return $stem
}

function Set-RestoreFormat([string]$fmt) {
    # Format de la restauration ($fmt : nom du format, '' : copie exacte du flux), choisi dans la liste ou retenu par la
    # detection (Complete-RestoreDetect) : mode, extension et chemins (Orig, Back, Report, Probe). 12.8 : les chemins se
    # calculent apres la detection, l extension dependant du format ; debut des chemins fixe pour toute la restauration
    # ($r.Stem), la relance D12 ne changeant que l extension
    $r = $script:Restore
    $r.Fmt = $fmt
    $r.Mode = $(if ($fmt) { 'sector' } else { 'flux' })
    $r.Ext = $(if ($fmt) { Get-DecodedExt $fmt } else { '.scp' })
    if (-not $r.Stem) { $r.Stem = Get-RestoreStem $r.Dir $r.Name }
    $stem = $r.Stem
    $r.Orig = ($stem + ' - ' + (T 'original') + $r.Ext); $r.Back = ($stem + ' - ' + (T 'copie relue') + $r.Ext)
    $r.Report = ($stem + ' - ' + (T 'rapport') + '.txt')
    $r.Probe = (Join-Path $script:TempDir ("restore-probe-" + (Get-Date -Format 'yyyyMMdd-HHmmss') + $r.Ext))
}

function Update-RsDrive {
    # 12.8 (D10) : lecteur de la restauration, celui du bandeau (Update-SettingDependents 'drive')
    if (-not $lblRsDrive) { return }
    # 12.11 (lot LN-b) : lecteur enregistre dans le bandeau : texte court, son nom et sa connexion (Get-DriveLabel, 112) :
    # avec un nom, le texte de la 12.10 depasserait les 290 px du libelle
    if ($script:DriveReg.Count -gt 0 -and (Test-DriveRegistered ([string]$cmbDrive.Text))) { $lblRsDrive.Text = (T '{0}  (lecteur choisi)') -f (Get-DriveLabel ([string]$cmbDrive.Text)); return }
    $lblRsDrive.Text = (T "{0}  (lecteur choisi, page « Lecteurs »)") -f "$(Get-Setting 'drive')"
}

function Update-RsFmtFound {
    # 12.8 (D11) : ligne sous la liste du format (Update-SettingDependents 'restoreFormat'). Detection automatique :
    # « Format detecte a la lecture », puis le resultat de la detection (Complete-RestoreDetect), garde jusqu au prochain
    # choix ou a la prochaine restauration ; format choisi ou flux : vide
    if (-not $lblRsFmtFound -or $script:Restore) { return }
    $t = $(if ((Get-RestoreFormat) -eq 'auto') { (T 'Format détecté à la lecture') } else { '' })
    $lblRsFmtFound.Text = $t; $tip.SetToolTip($lblRsFmtFound, $t)      # FIX2 : infobulle d une detection precedente retiree
}

function Get-RsFmtFoundLine($res) {
    # 12.8 (FIX2, A1 § 2.6 et 3.5) : ligne courte du cadre 1 (360 px, une ligne) apres la detection ; le texte complet de la
    # detection reste dans l infobulle, le rapport et le journal. $res : resultat de Select-DiskFormat (Name, Format,
    # Action, Why)
    if ($res.Action -eq 'stop') { return ((T "Arrêt : {0}") -f "$($res.Why)") }
    if ($res.Action -eq 'flux') {
        if ($res.Name) { return ((T "Format détecté : {0}, copie du flux") -f "$($res.Name)") }
        # Sans format reconnu : raison courte en tete (« Format non reconnu », « Piste 0 non formatee »)
        $w = $(if ($res.Why) { [string]$res.Why } else { (T 'format non reconnu') })
        return ((T "{0} : copie du flux") -f ($w.Substring(0, 1).ToUpper() + $w.Substring(1)))
    }
    return ((T "Format détecté : {0} ({1})") -f "$($res.Name)", "$($res.Format)")
}

function Get-RsCalibText {
    # 12.8 (D11) : cadre « 2. Calibration du lecteur » : courbes qu appliquerait la restauration (ecriture tete par tete :
    # par tete si elles sont a jour, sinon la courbe commune, Get-FamilyCurves), double densite (famille std, celle des
    # formats double densite de la liste) puis haute densite (famille hd) : type, date, lecteur, non-convergence
    $parts = @()
    foreach ($fd in @(@('std', (T 'Double densité')), @('hd', (T 'Haute densité')))) {
        $cvs = Get-FamilyCurves $fd[0] $true
        if ($cvs.Count -eq 0) { $parts += ((T "{0} : aucune courbe.") -f $fd[1]); continue }
        $d = @($(if ($cvs.Count -gt 1) { (T 'par tête') } else { (T 'commune aux deux têtes') }))
        $dt = Get-CurveDate $cvs[0]
        if ($dt -gt [datetime]::MinValue) { $d += $dt.ToString('dd/MM/yyyy') }
        if ($cvs[0].Drive) { $d += ((T 'lecteur {0}') -f "$($cvs[0].Drive)") }
        if (@($cvs | Where-Object { $_.Converged -eq $false }).Count -gt 0) { $d += (T 'non convergée') }
        $parts += ((T "{0} : {1}.") -f $fd[1], ($d -join ', '))
    }
    # 12.10 : lecteur cible choisi pour le lecteur du bandeau (Get-TargetDrive) : courbes croisees qu appliquerait l ecriture
    # d une copie secteur double densite (famille std, par tete si elles sont a jour : Get-TargetCurves). 12.10 (relecture
    # de la RC) : phrase en tete du cadre (libelle a points de suspension, 540 : apres les phrases des familles, elle etait
    # cachee : refus annonce ou courbe croisee nommee visibles seulement au survol)
    # 12.10 (relecture de la RC) : phrase d apres la decision de la restauration (Get-RestorePlan, celle de Start-Restore et
    # de Start-RestoreWrite) : format haute densite choisi : refus au lancement ; copie secteur pour le lecteur cible : refus
    # faute de courbe croisee standard (Get-RestoreTargetInfo), sinon courbe croisee nommee ; copie de flux, ecrite telle
    # quelle (lecteur cible sans effet) : aucune phrase. Avant : courbe croisee annoncee quel que soit le format
    $src = [string]$cmbDrive.Text; $tg = Get-TargetDrive $src
    # 12.10 (relecture de la RC, fix1) : les deux refus tires de Kind 'refused' et de sa nature (Ti.BlockKind : 'hd' format
    # haute densite choisi, 'none' aucune courbe croisee standard), comme les regles de la copie (Update-RsRules) et le
    # bouton « Courbe » (Get-RsCurveSet) ; 'target' : copie ecrite avec la courbe croisee, toujours presente
    # 12.10 (relecture de la RC, fix2) : refus faute de courbe croisee standard (BlockKind 'none') : refus de toute la
    # restauration au lancement (Start-Restore, avant la lecture, detection automatique comprise), comme le disent les
    # regles de la copie ; avant : « l ecriture d une copie secteur sera refusee »
    $pl = if ($tg) { Get-RestorePlan $src $tg (Get-RestoreFormat) } else { $null }
    if ($pl -and $pl.Kind -eq 'refused' -and $pl.Ti.BlockKind -eq 'hd') { $parts = @(((T "Lecteur cible {0} : aucune calibration croisée en haute densité, la restauration au format {1} sera refusée.") -f "$tg", "$($pl.Fmt)")) + $parts }
    elseif ($pl -and $pl.Kind -eq 'refused') { $parts = @(((T "Lecteur cible {0} : aucune courbe croisée standard {1} → {0}, la restauration sera refusée au lancement.") -f "$tg", "$src")) + $parts }
    elseif ($pl -and $pl.Kind -eq 'target') {
        $cc = @(Get-TargetCurves 'std' $true $src $tg)
        if ($cc.Count -gt 0) {
            # 12.10 (relecture de la RC) : phrase raccourcie (« commune », « a la place de celle du lecteur ») : entiere dans
            # les trois lignes du cadre (262 x 54 px) ; avec « commune aux deux tetes » et « ecrite a la place de la courbe du
            # lecteur », 139 caracteres en francais, fin « sans calibration. » cachee par les points de suspension
            $dt = Get-CurveDate $cc[0]
            $kd = if ($cc.Count -gt 1) { (T 'par tête') } else { (T 'commune') }
            if ($dt -gt [datetime]::MinValue) { $kd += ', ' + $dt.ToString('dd/MM/yyyy') }
            $parts = @(((T "Lecteur cible {0} : courbe croisée {1} → {0} ({2}), à la place de celle du lecteur {1}, sans calibration.") -f "$tg", "$src", "$kd")) + $parts
        }
    }
    return ($parts -join ' ')
}

function Get-RestoreTargetInfo([string]$drv, [string]$tgt, [string]$fmt) {
    # 12.10 (relecture de l etape 3) : lecteur cible $tgt d une restauration du lecteur $drv au format $fmt (Get-RestoreFormat :
    # auto, vide pour la copie de flux, ou le nom du format), avant la lecture de l original (Start-Restore) : @{ Applies
    # (courbe croisee ecrite : ligne de journal) ; Block (raison du refus, vide sinon) }. Sans effet : pas de lecteur cible,
    # copie de flux (ecrite sans precompensation), format explicite non MFM (FM, GCR : Get-ImageEncoding). Refus : format
    # haute densite explicite (Test-HdFormat : pas de calibration croisee en haute densite) ; copie secteur double densite
    # (famille standard, ecrite tete par tete) sans courbe croisee standard « source>cible » par tete a jour ni commune
    # (Get-TargetCurves, comme Start-RestoreWrite et Get-RsCalibText). Avant : une courbe croisee de n importe quelle
    # famille suffisait (long track seule comprise), et l original etait lu pour un echec a l etape 4. Format detecte a la
    # lecture (auto) : regle de la double densite ; une haute densite detectee echoue a l etape 4 (Start-RestoreWrite).
    # 12.10 (relecture de la RC) : BlockKind, nature du refus ('hd' : format haute densite, 'none' : aucune courbe croisee
    # standard ; '' sans refus), lue par Get-RestorePlan
    $r = @{ Applies = $false; Block = ''; BlockKind = '' }
    if (-not $tgt -or -not $fmt) { return $r }
    if ($fmt -ne 'auto' -and (Get-ImageEncoding '' $fmt).NonMfm) { return $r }
    $r.Applies = $true
    if ($fmt -ne 'auto' -and (Test-HdFormat $fmt)) {
        $r.Block = (T "Restauration refusée : lecteur cible {1} choisi pour le lecteur {0} dans l'onglet Écriture, et format haute densité {2} : la calibration croisée n'existe qu'en double densité. Choisissez « (même lecteur) » dans la liste « Lecteur cible » de l'onglet Écriture.") -f "$drv", "$tgt", "$fmt"; $r.BlockKind = 'hd'
        return $r
    }
    if (@(Get-TargetCurves 'std' $true $drv $tgt).Count -eq 0) {
        $r.Block = (T "Restauration refusée : lecteur cible {1} choisi pour le lecteur {0} dans l'onglet Écriture, sans courbe croisée {0} → {1} pour la famille {2} (copie secteur double densité). Lancez « Calibrer pour un lecteur cible… » (onglet Écriture, lecteur qui écrit {0}, lecteur cible {1}, famille {2}), ou choisissez « (même lecteur) » dans la liste « Lecteur cible ».") -f "$drv", "$tgt", (Get-CalibFamilyName 'std'); $r.BlockKind = 'none'
    }
    return $r
}

function Get-RestorePlan([string]$drv, [string]$tgt, [string]$fmt) {
    # 12.10 (relecture de la RC) : ce que fera la restauration du lecteur $drv au format $fmt (Get-RestoreFormat : auto, vide
    # pour la copie de flux, ou le nom du format) avec le lecteur cible $tgt, d apres les decisions de Start-Restore (refus :
    # Get-RestoreTargetInfo) et de Start-RestoreWrite : @{ Kind ; Ti (Get-RestoreTargetInfo) ; Fmt }. Kind : 'flux' (copie
    # exacte du flux, Set-RestoreFormat '' : ecrite telle quelle par gw, sans precompensation ni verification gw, ni
    # calibration ni mesure, ni comparaison secteur par secteur ; lecteur cible sans effet) ; 'refused' (refus au lancement
    # pour un lecteur cible, Ti.Block : format haute densite choisi ou aucune courbe croisee standard, Ti.BlockKind ; aucune
    # copie possible) ; 'target' (copie secteur avec la courbe croisee, ni calibration ni mesure) ; 'hd' (format haute
    # densite sans lecteur cible : courbe haute densite existante, jamais de calibration ni de mesure, controle des pistes
    # non applicable : Start-PresetWrite, Get-WriteCheckBlocker) ; 'sector' (copie secteur double densite, ou format detecte
    # a la lecture : calibration existante, sinon par tete, mesure de la destination quand c est possible). En derivent : la
    # phrase du lecteur cible du cadre 2 (Get-RsCalibText), la note de son infobulle (Update-RsCalib), les regles de la copie
    # (Update-RsRules) et, avant l ecriture, la ligne « Regles » du rapport (Write-RestoreReport ; apres : $r.Plan, decision
    # de Start-RestoreWrite)
    $ti = Get-RestoreTargetInfo $drv $tgt $fmt
    # 12.10 (relecture de la RC, fix1) : 'refused' pour tout refus de Start-Restore (Ti.Block), nature dans Ti.BlockKind ;
    # avant : refus faute de courbe croisee range sous 'target', regles de la copie qui annoncaient l ecriture avec la
    # courbe croisee a cote du refus annonce par le cadre
    $k = if (-not $fmt) { 'flux' } elseif ($ti.Block) { 'refused' } elseif ($ti.Applies) { 'target' } elseif ($fmt -ne 'auto' -and (Test-HdFormat $fmt)) { 'hd' } else { 'sector' }
    return @{ Kind = $k; Ti = $ti; Fmt = $fmt }
}

function Update-RsCalib {
    # Cadre 2 : resume des courbes et bouton « Courbe » (actif avec au moins une courbe) ; a l entree dans l onglet, a la
    # fin d une restauration et a chaque mise a jour du bouton « Courbe » de l onglet Ecriture (Update-CurveButton : fin
    # de calibration, effacement des calibrations, configuration chargee). 12.10 (relecture de la RC) : aussi au changement
    # du format de la restauration (Update-SettingDependents) ; infobulle et regles de la copie (Update-RsRules) selon le
    # lecteur cible : avec effet sur la restauration (Get-RestoreTargetInfo : copie secteur ecrite avec la courbe croisee
    # telle quelle, Start-RestoreWrite), l infobulle ne dit plus que le lecteur sans courbe est calibre, ce qui n a pas lieu
    # (avant : annonce a cote de « sans calibration », infobulle refaite seulement au changement du texte du cadre)
    if (-not $lblRsCal) { return }
    $t = Get-RsCalibText
    $src = [string]$cmbDrive.Text
    $tt = $t
    # 12.10 (relecture de la RC) : note d apres la decision de la restauration (Get-RestorePlan) : copie secteur double
    # densite ou format detecte, sans lecteur cible : calibration existante, sinon par tete ; format haute densite : jamais
    # de calibration ; copie de flux : ecrite telle quelle, sans ces courbes ; lecteur cible avec effet ou refus : aucune
    # note. Avant : note de la calibration d un lecteur sans courbe pour une copie de flux ou haute densite aussi
    $pk = (Get-RestorePlan $src (Get-TargetDrive $src) (Get-RestoreFormat)).Kind
    $note = if ($pk -eq 'sector') { (T "Une calibration existante n'est jamais refaite par la restauration. Sans courbe, le lecteur est calibré tête par tête en test fin, éventuellement sur une disquette sacrifiée, avant l'écriture de la copie.") }
            elseif ($pk -eq 'hd') { (T "La restauration ne calibre jamais le lecteur en haute densité : la copie est écrite avec la courbe haute densité existante, sinon avec le profil d'origine.") }
            elseif ($pk -eq 'flux' -and [bool](Get-Setting 'restoreRegular')) {
                # 12.15 rc3 : reglage « Regulariser le flux d une copie de flux » coche : courbe du lecteur mise par l application
                if (Test-RegularCurve $src) { (T "Le flux est régularisé (page « Paramètres ») : l'application met elle-même la précompensation de la courbe double densité du lecteur {0} dans les pistes régularisées, jamais dans celles qu'elle recopie telles quelles. Une disquette reconnue comme l'original reçoit le flux tel quel. La restauration ne calibre pas le lecteur et ne mesure pas la destination.") -f "$src" }
                else { (T "Le flux est régularisé (page « Paramètres »), sans précompensation : le lecteur {0} n'a pas de courbe double densité. Une disquette reconnue comme l'original reçoit le flux tel quel. La restauration ne calibre pas le lecteur et ne mesure pas la destination.") -f "$src" }
            }
            elseif ($pk -eq 'flux') { (T "Une copie exacte du flux est écrite telle quelle par gw, sans précompensation : aucune de ces courbes ne s'y applique, et la restauration ne calibre pas le lecteur ni ne mesure la destination.") }
            else { '' }
    if ($note) { $tt += "`n`n" + $note }
    if ($lblRsCal.Text -ne $t) { $lblRsCal.Text = $t }
    if ([string]$tip.GetToolTip($lblRsCal) -ne $tt) { $tip.SetToolTip($lblRsCal, $tt) }
    # 12.15 (etape 9) : cadre a la hauteur du texte (54 px au moins, trois lignes), cadre 3 et bouton de lancement places
    # sous lui ; avant : 54 px fixes, fin du texte cachee des qu un lecteur cible est choisi ou que les noms sont longs
    if ($grpRsCal -and $grpRsDir -and $btnRsStart) {
        $lblRsCal.Height = [math]::Max(54, [int]$lblRsCal.GetPreferredSize((New-Object System.Drawing.Size($lblRsCal.Width, 0))).Height)
        $grpRsCal.Height = $lblRsCal.Bottom + 6
        $grpRsDir.Top = $grpRsCal.Bottom + 4
        $btnRsStart.Top = $grpRsDir.Bottom + 8
    }
    # 12.10 (relecture de la RC) : courbes du bouton (Get-RsCurveSet, celles du clic) : courbe croisee ecrite pour un
    # lecteur cible avec effet ; avant : courbes du lecteur seulement, bouton grise sans elles
    $btnRsCurve.Enabled = (Get-RsCurveSet).Count -gt 0
    Update-RsRules
}

function Get-RsCurveSet {
    # 12.10 (relecture de la RC) : courbes du bouton « Courbe » du cadre 2 (etat actif : Update-RsCalib ; clic : Show-RsCurve) :
    # courbes croisees standard « source>cible » que la restauration ecrit pour un lecteur cible avec effet (Get-RestorePlan
    # 'target' sans refus : Start-RestoreWrite, Get-TargetWriteInfo), sinon courbes du lecteur (par tete si elles sont a
    # jour) de la famille de la copie (voir plus bas). Tableau protege par la virgule (pas de @() autour de l appel). Avant :
    # courbes du lecteur seulement
    $src = [string]$cmbDrive.Text; $tg = Get-TargetDrive $src
    # 12.10 (relecture de la RC, fix2) : decision de la restauration avec ou sans lecteur cible (Get-RestorePlan ; sans
    # lecteur cible : 'flux', 'hd' ou 'sector')
    $pl = Get-RestorePlan $src $tg (Get-RestoreFormat)
    # 12.10 (relecture de la RC, fix1) : aucune courbe quand la restauration n en ecrit aucune : refus pour le lecteur cible
    # (Get-RestorePlan 'refused' : haute densite, aucune courbe croisee) et copie exacte du flux (ecrite telle quelle, sans
    # precompensation) : bouton grise ; avant : courbes du lecteur, que rien n ecrirait
    $pk = [string]$pl.Kind
    # 12.15 rc3 : copie de flux regularisee (reglage restoreRegular) : courbe double densite du lecteur, celle que
    # l application met dans les pistes regularisees (Get-FluxRegularPrec, 140)
    if ($pk -eq 'flux' -and [bool](Get-Setting 'restoreRegular')) { $c = Get-DriveFamilyCurves $src 'std' $true; return ,@($c) }
    if ($pk -eq 'refused' -or $pk -eq 'flux') { return ,@() }
    if ($pk -eq 'target') { return ,@(Get-TargetCurves 'std' $true $src $tg) }
    # 12.10 (relecture de la RC, fix2) : familles de la copie d apres la meme decision : 'hd' (format haute densite choisi) :
    # famille haute densite du format seule (Get-HdCalibFamily ; Start-RestoreWrite : courbe haute densite existante, sinon
    # le profil d origine) ; 'sector' au format double densite choisi : double densite seule (sans courbe, la copie calibre
    # d abord chaque tete) ; format detecte a la lecture ('auto') : double densite, a defaut haute densite. Avant : repli
    # sur l autre famille pour tout format (courbe double densite montree pour une copie haute densite, haute densite pour
    # une copie double densite)
    $hf = Get-HdCalibFamily '' ([string]$pl.Fmt)
    $fams = if ($pk -eq 'hd') { @($hf) } elseif ([string]$pl.Fmt -eq 'auto') { @('std', 'hd') } else { @('std') }
    foreach ($f in $fams) { if (-not $f) { continue }; $c = Get-FamilyCurves $f $true; if ($c.Count -gt 0) { return ,$c } }
    return ,@()
}

function Test-RegularCurve([string]$drv) {
    # 12.15 rc3 : le lecteur $drv a une courbe double densite, que l application met dans les pistes regularisees d une copie
    # de flux (Get-FluxRegularPrec, 140 : memes courbes)
    $c = Get-DriveFamilyCurves $drv 'std' $true
    return (@($c | Where-Object { $_ }).Count -gt 0)
}

function Get-RegularPrecText([string]$drv, [bool]$prec) {
    # 12.15 rc3 : precompensation des pistes regularisees d une copie de flux, membre de phrase commun aux regles de la page,
    # au rapport et a l ecran de fin
    if ($prec) { return ((T "avec la précompensation de la courbe du lecteur {0}") -f "$drv") }
    return ((T "sans précompensation (aucune courbe double densité du lecteur {0})") -f "$drv")
}

function Get-RestoreRegularInfo($r) {
    # 12.15 rc3 : flux reellement regularise par l ecriture de cette restauration (Restore.Regular et FluxWrite du meme
    # original, Invoke-FluxWritePrep, 140) : @{ N (pistes regularisees) ; Raw (recopiees telles quelles) ; Text (Get-RegularPrecText) } ;
    # $null sinon (reglage decoche, rien de regularise, disquette identique a l original, ecriture non atteinte)
    $f = $script:FluxWrite
    if (-not $r -or [string]$r.Mode -ne 'flux' -or -not $r.Regular -or -not $f -or -not $f.Regular -or [string]$f.Src -ne [string]$r.Orig) { return $null }
    return @{ N = @($f.Reg).Count; Raw = @($f.Raw | Where-Object { $_ }).Count; Prec = [bool]$f.Prec; Text = (Get-RegularPrecText ([string]$r.Drive) ([bool]$f.Prec)) }
}

function Show-RsCurve {
    # Bouton « Courbe » du cadre 2 : courbes appliquees par la restauration (Get-RsCurveSet ; 12.10, relecture de la RC :
    # courbe croisee pour un lecteur cible avec effet, fenetre commune Show-CurvesWindow, titre « croisee »)
    $c = Get-RsCurveSet
    if ($c.Count -gt 0) { Show-CurvesWindow $c }
}

function Get-SafeFileName([string]$s) {
    $bad = [System.IO.Path]::GetInvalidFileNameChars()
    $o = -join @($s.ToCharArray() | ForEach-Object { if ($bad -contains $_) { '_' } else { $_ } })
    return $o.Trim().TrimEnd('.')
}

function Update-RsRules {
    # Texte gris des regles de la copie : Set-Defaults ; 12.10 (relecture de la RC) : aussi Update-RsCalib (entree dans
    # l onglet, lecteur du bandeau, lecteur cible ou format de la restauration changes). Lecteur cible avec effet sur la
    # restauration (Get-RestoreTargetInfo, format detecte a la lecture compris) : regles de Start-RestoreWrite pour lui,
    # courbe croisee telle quelle, ni calibration du lecteur ni mesure de la destination ; avant, le texte annoncait la
    # mesure et la calibration du lecteur, que la restauration ne fait pas dans ce cas
    if (-not $lblRsRules) { return }
    $r = $script:RestoreRules
    $src = [string]$cmbDrive.Text; $tg = Get-TargetDrive $src
    # 12.10 (relecture de la RC) : regles d apres la decision de la restauration (Get-RestorePlan, celle de Start-Restore et
    # de Start-RestoreWrite) : lecteur cible avec effet ; copie de flux (ecrite telle quelle par gw, sans precompensation ni
    # verification gw, ni calibration ni mesure, sans comparaison secteur par secteur) ; format haute densite refuse pour un
    # lecteur cible ; format haute densite (jamais de calibration ni de mesure, pre-effacement, controle des pistes non
    # applicable) ; sinon copie secteur double densite. Avant : regles de la copie secteur double densite pour une copie de
    # flux ou haute densite, et ecriture avec la courbe croisee pour un format haute densite refuse
    $pl = Get-RestorePlan $src $tg (Get-RestoreFormat)
    if ($pl.Kind -eq 'target') {
        $t = (T "Règles appliquées à la copie : écriture tête par tête par le lecteur {0} avec la courbe croisée {0} → {1} et, si le lecteur {0} a sa courbe, son facteur de marque, sans calibration ni mesure de la destination, effacement avant l'écriture, vérification par gw, {2} essais par piste, contrôle de toutes les pistes ({3} passes de réécriture au plus), puis relecture par le lecteur {0} et comparaison avec l'original.") -f "$src", "$tg", "$($r.WriteRetries)", "$($r.RepairPasses)"
    } elseif ($pl.Kind -eq 'flux' -and [bool](Get-Setting 'restoreRegular')) {
        # 12.15 rc3 : reglage restoreRegular coche (Test-RestoreRegularWanted, 140) ; pas plus de lignes que les regles de la
        # copie secteur (place sous le texte) : le detail est dans l infobulle du cadre 2 et la description du reglage
        $t = (T "Règles appliquées à la copie : flux régularisé par l'application, {1} ; pistes protégées ou irrégulières recopiées telles quelles ; ni calibration du lecteur ni mesure de la destination ; écriture tête par tête, effacement avant l'écriture, contrôle de toutes les pistes ({0} passes de réécriture au plus), sans vérification par gw ni comparaison secteur par secteur.") -f "$($r.RepairPasses)", (Get-RegularPrecText $src (Test-RegularCurve $src))
    } elseif ($pl.Kind -eq 'flux') {
        $t = (T "Règles appliquées à la copie : copie exacte du flux, écrite telle quelle par gw (ni précompensation, ni vérification par gw), sans calibration du lecteur ni mesure de la destination, écriture tête par tête, effacement avant l'écriture, contrôle de toutes les pistes ({0} passes de réécriture au plus), sans comparaison secteur par secteur avec l'original.") -f "$($r.RepairPasses)"
    } elseif ($pl.Kind -eq 'refused' -and $pl.Ti.BlockKind -eq 'hd') {
        $t = (T "Règles appliquées à la copie : aucune avec le lecteur cible {0}, la restauration au format haute densité {1} sera refusée au lancement (la calibration croisée n'existe qu'en double densité). Choisissez « (même lecteur) » dans la liste « Lecteur cible » de l'onglet Écriture.") -f "$tg", "$($pl.Fmt)"
    } elseif ($pl.Kind -eq 'refused') {
        # 12.10 (relecture de la RC, fix1) : refus faute de courbe croisee standard (Ti.BlockKind 'none', Start-Restore) ;
        # avant : range sous 'target', ecriture avec la courbe croisee annoncee a cote du refus annonce par le cadre
        $t = (T "Règles appliquées à la copie : aucune avec le lecteur cible {0} : sans courbe croisée standard {1} → {0}, la restauration sera refusée au lancement. Lancez « Calibrer pour un lecteur cible… », ou choisissez « (même lecteur) » dans la liste « Lecteur cible » de l'onglet Écriture.") -f "$tg", "$src"
    } elseif ($pl.Kind -eq 'hd') {
        $t = (T "Règles appliquées à la copie : écriture tête par tête avec la courbe haute densité existante du lecteur, sinon le profil d'origine, sans calibration ni mesure de la destination (jamais en haute densité), pré-effacement de chaque piste, vérification par gw, {0} essais par piste, sans contrôle des pistes (non applicable à la haute densité), puis relecture et comparaison avec l'original.") -f "$($r.WriteRetries)"
    } elseif ((Get-LevelBeforeWriteKind 'slow' $true $false) -eq 'complete') {
        # 12.10 (relecture de la RC) : liste « Mesure » de l onglet Ecriture a « complete, au motif » : mesure complete de la
        # destination (Get-LevelBeforeWriteKind, decision de Start-LevelBeforeWrite -Restore : ecriture lente), case « Mesurer
        # la disquette » cochee ou non. Avant : « calibration rapide » annoncee dans ce cas aussi
        $t = (T "Règles appliquées à la copie : disquette de destination mesurée avant l'écriture quand c'est possible (mesure complète de cette disquette, liste « Mesure » de l'onglet Écriture), écriture tête par tête avec la calibration existante du lecteur (calibration par tête si aucune n'existe), effacement avant l'écriture, vérification par gw, {0} essais par piste, contrôle de toutes les pistes ({1} passes de réécriture au plus), puis relecture et comparaison avec l'original.") -f "$($r.WriteRetries)", "$($r.RepairPasses)"
    } else {
        $t = (T "Règles appliquées à la copie : disquette de destination mesurée avant l'écriture quand c'est possible (calibration rapide), écriture tête par tête avec la calibration existante du lecteur (calibration par tête si aucune n'existe), effacement avant l'écriture, vérification par gw, {0} essais par piste, contrôle de toutes les pistes ({1} passes de réécriture au plus), puis relecture et comparaison avec l'original.") -f "$($r.WriteRetries)", "$($r.RepairPasses)"
    }
    if ($lblRsRules.Text -ne $t) { $lblRsRules.Text = $t }
}

function Set-RsStep([int]$i, [string]$state, [string]$detail = '') {
    # 12.8 (lot 3b) : glyphe garde dans le texte (infobulle, rapport) ; l etape est dessinee avec l icone d etat de 16 px
    # (Draw-RsStepLabel, d apres Tag) ; « ! » en Theme.WarnInk (Theme.Warn : 2,75:1 sur blanc, sous le minimum du texte)
    $g = @{ pending = '○'; run = '▶'; ok = '✓'; fail = '✗'; skip = '–'; warn = '!' }[$state]
    $c = @{ pending = $script:Theme.Muted; run = $script:Theme.Accent; ok = $script:Theme.Ok; fail = $script:Theme.Danger; skip = $script:Theme.Muted; warn = $script:Theme.WarnInk }[$state]
    $l = $script:RsStepLabels[$i]
    $l.Tag = $state
    $l.Text = "$g  " + $script:RsStepNames[$i] + $(if ($detail) { "  -  $detail" } else { '' })
    $l.ForeColor = $c
    $l.Invalidate()
    $l.Font = if ($state -eq 'run') { $bold } else { $form.Font }
    $tip.SetToolTip($l, $l.Text)
    if ($script:Restore) {
        $script:Restore.Steps[$i] = @{ State = $state; Detail = $detail }
        if ($state -eq 'run') { $script:Restore.Cur = $i }
    }
}

function Reset-RsSteps {
    for ($i = 0; $i -lt $script:RsStepNames.Count; $i++) { Set-RsStep $i 'pending' }
    $pnlRsWait.Visible = $false; $lblRsResult.Visible = $false; $lblRsNow.Text = ''; $lblRsRules.Visible = $true
}

function Set-RsLock([bool]$lock) {
    # Pendant une restauration : seuls l onglet Restauration et le bouton Arreter restent utilisables ; le lecteur du
    # bandeau, celui de la restauration (12.8, D10), ne change pas
    foreach ($p in $script:AllTabs) { if ($p -ne $tabRs) { $p.Enabled = -not $lock } }
    foreach ($c in @($grpRsSrc, $grpRsCal, $grpRsDir, $btnRsStart, $cmbDrive, $chkExpert)) { $c.Enabled = -not $lock }
    $btnCfgReset.Enabled = -not $lock -and -not ($script:GwProc -and -not $script:GwProc.HasExited)
    $btnCfgSave.Enabled = $btnCfgReset.Enabled
}

function Save-WriteTabState {
    return @{ File = $txtWFile.Text; Fmt = $cmbWFmt.Text; Slow = $chkWSlow.Checked; Pre = $chkWPreErase.Checked; Empty = $chkWEraseEmpty.Checked
              NoVer = $chkWNoVerify.Checked; Retries = $numWRetries.Value; Precomp = $chkWPrecomp.Checked; Post = $chkWPostCheck.Checked
              Repair = $numWRepair.Value; Tracks = $txtWTracks.Text; CalMode = $cmbWCalMode.SelectedIndex; Profile = $cmbWProfile.SelectedIndex
              P0 = $txtWPrecomp.Text; P1 = $txtWPrecomp1.Text; Drive = $cmbDrive.Text; Source = $script:PresetSource }
}

function Restore-WriteTabState($s) {
    # Onglet Ecriture et lecteur remis tels qu avant la restauration (les calibrations obtenues restent enregistrees)
    if (-not $s) { return }
    # 12.10 (relecture de la RC) : format remis sous la garde des liaisons (gestionnaires de la liste, 520, sans effet) :
    # Update-PrecompForImage, plus bas, recalcule avec tous les reglages remis, sans calcul du au format ; la case « Ecriture
    # lente » et le profil, remis apres la garde, gardent leurs liaisons (un calcul chacun quand ils changent, comme en 12.9)
    $txtWFile.Text = $s.File
    $sv = $script:SettingSync; $script:SettingSync = $true
    try { Set-Combo $cmbWFmt $s.Fmt; if ($cmbWFmt.Text -ne $s.Fmt) { $cmbWFmt.Text = $s.Fmt } } finally { $script:SettingSync = $sv }
    $chkWSlow.Checked = $s.Slow; $chkWPreErase.Checked = $s.Pre; $chkWEraseEmpty.Checked = $s.Empty; $chkWNoVerify.Checked = $s.NoVer
    Set-Num $numWRetries $s.Retries; $chkWPrecomp.Checked = $s.Precomp; $chkWPostCheck.Checked = $s.Post; Set-Num $numWRepair $s.Repair
    $txtWTracks.Text = $s.Tracks; $cmbWCalMode.SelectedIndex = $s.CalMode; $cmbWProfile.SelectedIndex = $s.Profile
    $script:PresetSource = $s.Source
    $cmbDrive.SelectedItem = $s.Drive
    Update-PrecompForImage $txtWFile.Text
    if ($cmbWProfile.Text -eq (T 'Manuel')) { $txtWPrecomp.Text = $s.P0; $txtWPrecomp1.Text = $s.P1; Set-PrecompFieldsOwner -Unknown }   # 12.15 rc2 (C3)
    $chkWPrecomp.Checked = $s.Precomp                      # Set-PrecompFields la recoche
}

function Start-Restore {
    if ($script:Restore) { return }
    # 12.8 (D20) : test d occupation unique (Get-AppBusy) ; boites par Show-AppMessage (texte aussi ecrit au journal)
    $busy = Get-AppBusy -Text
    if ($busy) {
        Append-Log ((T "Restauration refusée : opération en cours ({0}).") -f "$busy")
        [void](Show-AppMessage (T 'Une opération est déjà en cours : attendez sa fin ou cliquez sur « Arrêter ».') (T 'Restauration') 'OK' 'Information'); return
    }
    # 12.11 (lot LN-b) : avec des lecteurs enregistres, lecteur branche confirme s il y a lieu (Confirm-DriveIdentity, 112) ;
    # refus : restauration non lancee
    if ($script:DriveReg.Count -gt 0 -and -not (Confirm-DriveIdentity)) { return }
    if (-not (Test-Path -LiteralPath $script:GwExe)) {
        [void](Show-AppMessage ((T "gw.exe introuvable : {0}`n`nPlacez ce script dans le même répertoire que gw.exe.") -f "$($script:GwExe)") (T 'Erreur') 'OK' 'Error'); return
    }
    if (-not $script:ScpStatsOk) {
        [void](Show-AppMessage (T "Restauration impossible : le module d'analyse de flux n'a pas pu être compilé, le contrôle strict des pistes n'est donc pas disponible.") (T 'Restauration') 'OK' 'Warning'); return
    }
    if ($chkWHard.Checked -or $chkWTG43.Checked) {
        [void](Show-AppMessage (T 'Restauration non prise en charge avec « Secteurs durs » ou « TG43 » cochés dans les options avancées de l''onglet Écriture : le contrôle des pistes est calibré pour le MFM double densité.') (T 'Restauration') 'OK' 'Warning'); return
    }
    $fmt = Get-RestoreFormat
    $dir = $txtRsDir.Text.Trim()
    if (-not $dir) { $dir = Get-RestoreDefaultDir }
    if (-not [System.IO.Path]::IsPathRooted($dir)) { $dir = Join-Path $script:AppDir $dir }
    try { $dir = [System.IO.Path]::GetFullPath($dir) } catch { }
    $dirNew = -not [System.IO.Directory]::Exists($dir)      # 12.16 : dossier absent, cree ici : dit au journal
    try { New-Item -ItemType Directory -Force -Path $dir -ErrorAction Stop | Out-Null }
    catch { [void](Show-AppMessage ((T "Dossier de sauvegarde inaccessible : {0}") -f "$($_.Exception.Message)") (T 'Restauration') 'OK' 'Warning'); return }
    if ($dirNew -and [System.IO.Directory]::Exists($dir)) { Append-Log ((T 'Restauration : dossier de sauvegarde créé : {0}') -f "$dir") }
    $name = Get-SafeFileName $txtRsName.Text
    if (-not $name) { $name = (T 'disquette') + ' ' + (Get-Date -Format "yyyy-MM-dd HH'h'mm") }
    # 12.8 (D10) : un seul lecteur, celui du bandeau, fige pour toute la restauration (Set-RsLock verrouille le bandeau)
    $drv = [string]$cmbDrive.Text
    # 12.10 : lecteur cible choisi pour ce lecteur (liste « Lecteur cible » de l onglet Ecriture) : une copie secteur est
    # ecrite avec la courbe croisee de sa famille (Start-RestoreWrite) ; refus avant la lecture de l original quand
    # l ecriture serait refusee (Get-RestoreTargetInfo : haute densite, aucune courbe croisee standard du couple)
    $rtg = Get-TargetDrive $drv
    $rti = Get-RestoreTargetInfo $drv $rtg $fmt
    if ($rti.Block) { [void](Show-AppMessage $rti.Block (T 'Restauration') 'OK' 'Warning'); return }
    $modeTxt = if ($fmt -eq 'auto') { (T 'format détecté à la lecture') } elseif ($fmt) { (T "secteur par secteur, format {0}") -f "$fmt" } elseif ([bool](Get-Setting 'restoreRegular')) { (T "copie du flux, régularisée par l'application, sans comparaison par secteur") } else { (T 'copie exacte du flux, sans précompensation ni comparaison par secteur') }
    $swap = (T "Le lecteur {0} lit l'original, puis vous changez de disquette quand l'application vous le demande.") -f "$drv"
    $msg = ((T "Restauration ({0}).`n`n{1}`n`n1. Insérez maintenant la disquette d'ORIGINE dans le lecteur {2}, de préférence protégée en écriture.`n2. Sa lecture est enregistrée dans :`n   {3}`n3. La disquette de destination sera entièrement effacée puis écrite.`n`nCommencer la lecture ?") -f "$modeTxt", "$swap", "$drv", "$dir")
    # 12.8 (D3) : confirmation par frmConfirm, case qui nomme le lecteur de l original
    $cq = @{ Title = (T 'Restauration'); Heading = (T 'Restaurer une disquette'); Text = $msg; Level = 'info'; Picto = 'data'
             Check = ((T "La disquette d'ORIGINE est dans le lecteur {0}") -f "$drv"); GoText = (T 'Commencer la lecture'); GoGlyph = 'Download' }
    if (-not (Show-AppConfirm @cq)) { return }
    # 12.15 rc2 (D4) : le champ garde ce que l utilisateur a tape ou choisi (avant : chemin resolu reecrit dans le champ,
    # puis enregistre en chemin complet dans la configuration partagee) ; $dir ne sert qu a cette restauration
    if ($script:RsDirMigrated -and -not $txtRsDir.Text.Trim()) { Append-Log ((T "Restauration : dossier des restaurations par défaut de ce poste ({0}) ; le chemin complet n'est plus enregistré dans la configuration partagée.") -f "$dir") }
    $script:RsDirMigrated = $false
    # 12.8 (D4, L1 ecart 8) : reglages de l onglet Ecriture en surcharge d operation, ecrits a leur place dans la
    # configuration pendant la restauration, retablis par Close-Restore ; surcharge precedente terminee d abord
    if ($script:OpOverride) { Exit-OpOverride }
    Enter-OpOverride 'restore'
    # Mode, format, extension et chemins : Set-RestoreFormat, tout de suite pour un format choisi ou le flux, apres la
    # detection en mode automatique (Complete-RestoreDetect)
    $script:Restore = @{
        Mode = ''; Fmt = ''; Ext = ''; Choice = $fmt; Drive = $drv; Name = $name; Dir = $dir; Found = ''; FluxRetry = $false
        Orig = ''; Back = ''; Report = ''; Probe = ''; FakeIndex = $false   # 12.8.2 : FakeIndex, Invoke-RestoreRead
        # FIX2 : debut des chemins fixe des le lancement (Get-RestoreStem) ; FluxWhy : raison courte d une copie de flux
        # decidee par la detection ou par la relance D12 (etape 2 en « ! ») ; FmtName : nom court du format detecte ;
        # SectorRead : lecture secteur incomplete conservee avant une relance D12 (Path, Miss, Extra)
        Stem = (Get-RestoreStem $dir $name); FluxWhy = ''; FmtName = ''; SectorRead = $null
        Stage = 'read'; Waiting = $false; Override = $false; InCall = $false; Idle = (Get-Date); Start = (Get-Date); Cur = 0
        Steps = @{}; Saved = $script:OpOverride.Saved; Read = $null; Cmp = $null; Calib = ''; HD = ''
        CalibUsed = $null; CalibDone = $false; CalSwap = $false; SwapBack = $false
        Target = ''                                       # 12.10 : lecteur cible de l ecriture (Start-RestoreWrite)
        Plan = ''; TgtChoice = $rtg                       # 12.10 (relecture de la RC) : decision de l ecriture (Start-RestoreWrite) et lecteur cible du lancement : ligne « Regles » du rapport
        Finger = $null; OnOriginal = $false; Preserved = @()   # flux : empreinte de l original, ecriture sur l original, cylindres preserves
        Extras = (Get-TSpecExtras $txtWTracks.Text)       # step, hswap, h0.off, h1.off : geometrie du lecteur
    }
    $script:LastCheck = $null
    Reset-RsSteps; Set-RsLock $true
    if (-not (Test-Path -LiteralPath $script:TempDir)) { New-Item -ItemType Directory -Force -Path $script:TempDir | Out-Null }
    Append-Log ''
    Append-Log ((T "=== RESTAURATION : {0} ({1}) ===") -f "$name", "$modeTxt")
    if ($rti.Applies) { Append-Log ((T "Restauration pour le lecteur cible {0} : une copie secteur sera écrite par le lecteur {1} avec la courbe croisée {1} → {0} de sa famille, sans calibration ni mesure de la destination ; le contrôle après écriture relit avec le lecteur {1}.") -f "$rtg", "$drv") }
    if ($fmt -eq 'auto') { $lblRsFmtFound.Text = (T 'Format détecté à la lecture'); $tip.SetToolTip($lblRsFmtFound, $lblRsFmtFound.Text); Start-RestoreDetect; return }
    Set-RestoreFormat $fmt
    Append-Log ((T "Original : lecteur {0} -> {1}") -f "$drv", "$($script:Restore.Orig)")
    Invoke-RestoreRead
}

function Start-RestoreDetect {
    # 12.8 (point 4, D12) : detection automatique du format, phase de l etape 1 (« Lire la disquette d origine ») : les
    # huit etapes et leurs index ne changent pas. Lecture de deux pistes et decodages hors ligne (Invoke-DiskFormatDetect,
    # 185), decision (Select-DiskFormat), puis Complete-RestoreDetection : format retenu, copie exacte du flux (format
    # inconnu en double densite, protection probable : D12) ou arret avant toute ecriture (disquette vierge, format haute
    # densite inconnu). Geometrie du lecteur (step, hswap) comme la lecture complete et la sonde
    $r = $script:Restore
    $r.Stage = 'detect'
    Set-RsStep 0 'run' (T 'identification du format (pistes 0.0 et 0.1)')
    Invoke-DiskFormatDetect 'restore' $r.Extras
}

function Complete-RestoreDetection($res) {
    # Fin de la detection (Complete-DiskFormatDetect) : arret (etape 1, rien n est ecrit, rapport sans chemin d original),
    # copie exacte du flux, ou lecture secteur du format retenu
    $r = $script:Restore
    if (-not $r -or $r.Stage -ne 'detect') { return }
    # FIX2 : ligne courte du cadre 1 (Get-RsFmtFoundLine), texte complet en infobulle ; raison d une copie de flux gardee
    # pour l etape 2 (« ! »)
    $short = Get-RsFmtFoundLine $res
    $r.FmtName = [string]$res.Name
    if ($res.Action -eq 'stop') { $lblRsFmtFound.Text = $short; $tip.SetToolTip($lblRsFmtFound, $res.Text); $r.Found = $res.Text; Fail-Restore 0 $res.Text; return }
    if ($res.Action -eq 'flux') { $r.FluxWhy = [string]$res.Why; Complete-RestoreDetect '' $res.Text $short; return }
    Complete-RestoreDetect $res.Format $res.Text $short
}

function Complete-RestoreDetect([string]$fmt, [string]$found, [string]$short = '') {
    # Fin de la detection, ou relance d office en copie de flux apres une lecture secteur incomplete (D12) : format retenu
    # ($fmt ; '' = copie exacte du flux), texte du rapport et de l infobulle du cadre 1 ($found), ligne courte du cadre 1
    # ($short, a defaut $found), chemins calcules (Set-RestoreFormat), puis lecture complete, comme pour un choix manuel
    $r = $script:Restore
    if (-not $r) { return }
    $r.Stage = 'read'; $r.Found = $found
    Set-RestoreFormat $fmt
    $lblRsFmtFound.Text = $(if ($short) { $short } else { $found })
    $tip.SetToolTip($lblRsFmtFound, $found)
    Append-Log ((T "Original : lecteur {0} -> {1}") -f "$($r.Drive)", "$($r.Orig)")
    Invoke-RestoreRead
}

function Invoke-RestoreRead {
    $r = $script:Restore
    Set-RsStep 0 'run'
    $a = @('read') + (Get-CommonArgs) + @(Get-DriveReadArgs)
    # 12.8.2 : original lu avec un index simule (--fake-index) : zone de l index comptee a l analyse du flux (Read-ScpFile)
    $r.FakeIndex = (@($a | Where-Object { "$_" -match '^--fake-index=' }).Count -gt 0)
    if ($r.Mode -eq 'sector') {
        $a += @("--format=$($r.Fmt)", "--revs=$($script:RestoreRules.ReadRevs)", "--retries=$($script:RestoreRules.ReadRetries)", "--seek-retries=$($script:RestoreRules.SeekRetries)")
    } else {
        $a += "--revs=$($script:RestoreRules.ReadRevs)"
    }
    if ($r.Extras) { $a += "--tracks=$($r.Extras.TrimStart(':'))" }
    $a += "`"$($r.Orig)`""
    $script:RestoreArgs = $a
    $script:GwCapture = New-Object System.Collections.Generic.List[string]
    $script:Chain.Clear()
    $script:Chain.Enqueue({ Start-Gw $script:RestoreArgs })
    $script:Chain.Enqueue({ Invoke-RestoreNext })
    Invoke-NextChainStep
}

function Invoke-RestoreNext {
    $r = $script:Restore
    if (-not $r) { return }
    $r.Idle = Get-Date
    switch ($r.Stage) {
        'read'    { Complete-RestoreRead }
        'probe'   { Complete-RestoreProbe }
        'write'   { Start-RestoreCompare }
        'compare' { Complete-RestoreCompare }
    }
}

function Get-GwSectorSummary($lines) {
    # Bilan d une lecture gw avec format : « T0.0: AmigaDOS (11/11 sectors) from ... » (derniere ligne de la piste),
    # « T0.0: Giving up: 2 sectors missing », « Found 1758 sectors of 1760 (99%) ». 12.8 (FIX2) : « T1.0: Ignoring unexpected
    # sector C:1 H:0 R:10 N:2 » (decodeur IBM a format fixe de gw : secteur valide hors du format, ni compte ni copie,
    # imprime a chaque essai) : Extra, cle « cyl.tete » -> secteurs distincts (C:H:R:N)
    $tracks = @{}; $gaveUp = @{}; $extra = @{}; $found = -1; $total = -1
    foreach ($l in @($lines)) {
        if ($l -match '^T(\d+)\.(\d+)\b[^:]*: Ignoring unexpected sector (C:\d+ H:\d+ R:\d+ N:\d+)') {
            $k = "$([int]$Matches[1]).$([int]$Matches[2])"
            if (-not $extra.ContainsKey($k)) { $extra[$k] = @{} }
            $extra[$k][$Matches[3]] = $true
        }
        elseif ($l -match '^T(\d+)\.(\d+)\b[^:]*: Giving up: (\d+) sectors? missing') { $gaveUp["$($Matches[1]).$($Matches[2])"] = [int]$Matches[3] }
        elseif ($l -match '^T(\d+)\.(\d+)\b[^:]*: .*\((\d+)/(\d+) sectors\)') { $tracks["$($Matches[1]).$($Matches[2])"] = @([int]$Matches[3], [int]$Matches[4]) }
        elseif ($l -match '^Found (\d+) sectors of (\d+)') { $found = [int]$Matches[1]; $total = [int]$Matches[2] }
    }
    $nx = 0; foreach ($k in @($extra.Keys)) { $nx += $extra[$k].Count }
    return @{ Tracks = $tracks; GaveUp = $gaveUp; Found = $found; Total = $total; Extra = $extra; ExtraCount = $nx }
}

function Get-BadSectorBlocks([string]$path) {
    # Blocs de 512 octets remplis par gw du motif « -=[BAD SECTOR]=- » (secteur manquant a la lecture) ; meme test que la
    # comparaison (Get-BadSectorIndexes, 180)
    return ,(Get-BadSectorIndexes ([System.IO.File]::ReadAllBytes($path)))
}

function Get-BlockTracks([int[]]$blocks, [string]$fmt) {
    # Pistes « cyl.tete » des blocs (image double face entrelacee, secteurs par piste du format)
    $spt = Get-SectorsPerTrack $fmt
    $set = @{}
    if ($spt -le 0) { return @() }
    foreach ($b in $blocks) { $t = [math]::Floor($b / $spt); $set["$([math]::Floor($t / 2)).$($t % 2)"] = $true }
    return (Sort-TrackKeys @($set.Keys))         # elements emis un par un : @() chez l appelant reste plat
}

function Complete-RestoreRead {
    $r = $script:Restore
    $lines = @(); if ($script:GwCapture) { $lines = @($script:GwCapture) }
    $script:GwCapture = $null
    if (-not (Test-Path -LiteralPath $r.Orig) -or (Get-Item -LiteralPath $r.Orig).Length -eq 0) {
        Fail-Restore 0 (T 'la lecture n''a produit aucun fichier (disquette absente ou lecteur incorrect ?)'); return
    }
    Set-RsStep 0 'ok' (Split-Path -Leaf $r.Orig)
    Set-RsStep 1 'run'
    if ($r.Mode -eq 'sector') {
        $sum = Get-GwSectorSummary $lines
        $bad = Get-BadSectorBlocks $r.Orig
        $miss = @($sum.GaveUp.Keys) + @(Get-BlockTracks $bad $r.Fmt)
        $miss = Sort-TrackKeys @($miss | Select-Object -Unique)
        # FIX2 : secteurs valides hors du format, ignores par gw (« Ignoring unexpected sector ») : une copie secteur par
        # secteur les perdrait, ils comptent comme des secteurs illisibles
        $nX = [int]$sum.ExtraCount
        $xTk = Sort-TrackKeys @($sum.Extra.Keys)
        $r.Read = @{ Found = $sum.Found; Total = $sum.Total; Bad = $bad.Count; Tracks = $miss; Extra = $nX; ExtraTracks = $xTk }
        if ($sum.Total -le 0) { Fail-Restore 1 (T 'gw n''a imprimé aucun bilan de secteurs : format incorrect, ou disquette illisible ?'); return }
        $nMiss = [math]::Max($bad.Count, $sum.Total - $sum.Found)
        if (($nMiss -gt 0 -or $nX -gt 0) -and $r.Choice -eq 'auto' -and -not $r.FluxRetry -and -not (Test-HdFormat $r.Fmt)) {
            # 12.8 (D12) : detection automatique, double densite : protection contre la copie hors des pistes 0.0 et 0.1
            # probable (ou tetes sales) : relance d office de la lecture en copie exacte du flux, une lecture ne detruisant
            # rien ; le flux est ensuite juge piste par piste comme une copie de flux choisie (tetes sales : pistes
            # critiques, arret avant l ecriture). Haute densite : arret de la 12.7 (copie de flux non controlable).
            # FIX2 : la lecture secteur est gardee sous « <nom> - lecture secteur incomplete.<ext> » et citee au rapport ;
            # secteurs hors du format : meme relance
            $r.FluxRetry = $true
            $all = Sort-TrackKeys @(@($miss) + @($xTk) | Select-Object -Unique)
            if ($nX -gt 0) {
                $t = (T "{0} secteur(s) hors du format {1} ignoré(s) par gw en lecture secteur (pistes {2}), {3} secteur(s) illisible(s) : protection contre la copie ou format étendu probable. Relance automatique de la lecture en copie du flux, sans comparaison par secteur.") -f "$nX", "$($r.Fmt)", "$(Format-TrackList $all)", "$nMiss"
                $r.FluxWhy = (T 'relance : secteurs hors du format')
            } else {
                $t = (T "{0} secteur(s) illisible(s) en lecture secteur (pistes {1}) : protection contre la copie probable, ou têtes sales. Relance automatique de la lecture en copie du flux, sans comparaison par secteur.") -f "$nMiss", "$(Format-TrackList $miss)"
                $r.FluxWhy = (T 'relance après une lecture secteur incomplète')
            }
            Append-Log ((T "Restauration : {0}") -f $t)
            $keep = $r.Stem + ' - ' + (T 'lecture secteur incomplète') + $r.Ext
            try { [System.IO.File]::Move($r.Orig, $keep) } catch { $keep = $r.Orig }
            $r.SectorRead = @{ Path = $keep; Miss = $nMiss; Extra = $nX }
            Append-Log ((T "Restauration : lecture secteur incomplète conservée : {0}") -f $keep)
            Set-RsStep 1 'pending'
            $f = $(if ($r.Found) { $r.Found + ' ' } else { '' }) + $t
            Complete-RestoreDetect '' $f (Get-RsFmtFoundLine @{ Action = 'flux'; Name = $(if ($r.FmtName) { $r.FmtName } else { $r.Fmt }) })
            return
        }
        if ($nMiss -eq 0 -and $nX -gt 0) {
            # FIX2 : choix manuel ou haute densite : arret avant toute ecriture (12.7 : copie sans ces secteurs, reussie)
            $tx = (T "{0} secteur(s) hors du format {1} ignoré(s) par gw (pistes {2}) : une copie secteur par secteur les perdrait (protection contre la copie, ou format étendu probable).") -f "$nX", "$($r.Fmt)", "$(Format-TrackList $xTk)"
            if (-not (Test-HdFormat $r.Fmt)) { $tx += ' ' + (T 'Relancez avec « Copie exacte du flux », ou choisissez le format exact de la disquette.') }
            Fail-Restore 1 $tx
            return
        }
        if ($nMiss -gt 0) {
            # Secteurs illisibles regroupes sur une ou deux pistes : protection contre la copie probable
            $nTk = @($miss).Count
            $fmtMiss = if ($nTk -ge 1 -and $nTk -le 2) { (T "{0} secteur(s) illisible(s), regroupés sur la ou les pistes {1} : c'est souvent une protection contre la copie (secteurs volontairement illisibles), qu'une copie secteur par secteur ne peut pas reproduire. Relancez avec « Copie exacte du flux ».") }
                       else { (T "{0} secteur(s) illisible(s) sur l'original (pistes {1}) : une copie fidèle est impossible. Nettoyez les têtes du lecteur et relancez, ou choisissez « Copie exacte du flux » si la disquette est protégée contre la copie.") }
            Fail-Restore 1 ($fmtMiss -f "$nMiss", "$(Format-TrackList $miss)")
            return
        }
        Set-RsStep 1 'ok' ((T "{0}/{1} secteurs lus") -f "$($sum.Found)", "$($sum.Total)")
        Append-Log ((T "Restauration : original lu en entier, {0}/{1} secteurs.") -f "$($sum.Found)", "$($sum.Total)")
    } else {
        # Flux : qualite piste par piste (MFM double densite) ; la decision revient a l utilisateur au changement de disquette
        if (Test-ScpHighDensity $r.Orig) {
            # Copie de flux HD : ni precompensation, ni verification gw, ni controle des pistes -> rien ne serait verifie
            Fail-Restore 1 (T 'flux haute densité : une copie de flux ne pourrait pas être contrôlée. Choisissez un format haute densité (amiga.amigados_hd, ibm.1440) pour une copie vérifiée secteur par secteur.'); return
        } else {
            # 12.15 : trou du raccord d ecriture d un duplicateur pres de l index non compte sur l ORIGINAL (-IdxJoin, regle
            # de la mesure, 040 ; sans effet avec un index simule, la zone de l index n etant pas posee). Essais materiels de
            # la 12.15 : la copie de flux ecrite par gw reproduit ce raccord (meme position, aucun bloc absent) ; le controle
            # de la copie (170, Read-ScpFile sans -IdxJoin) le compte toujours.
            # Decision de l auteur (lot 2b) : la regle ne reduit jamais la garde d un original. Le raccord n est ecarte que
            # si la piste n a alors plus aucun trou, dans aucun tour lu : une piste au seul raccord devient saine (a
            # surveiller en 12.14), un original aux seuls raccords n est plus refuse. Une piste qui garde un autre trou, meme
            # dans un seul tour, est remise telle que lue sans la regle (Undo-ScpIdxJoinDrop, 190) : memes comptes, meme
            # niveau, memes listes (CritKeys, WeakKeys, UnstKeys, NoMeas, OverKeys, empreinte) qu en 12.14, ses trous hors de
            # la ligne « Restauration : » des trous ecartes. Le niveau d une piste au seul raccord ne peut passer que de « a
            # surveiller » a « saine » : un trou par tour au plus (Get-ScpIdxJoinDrop), donc Dr <= 1 en 12.14, et les autres
            # criteres de Get-HealthLevel ne changent pas
            try { $t = Read-ScpFile $r.Orig -Finger -NoIndexZone:([bool]$r.FakeIndex) -IdxJoin } catch { Fail-Restore 1 ((T "flux illisible : {0}") -f "$($_.Exception.Message)"); return }
            $n = 0; $sane = 0; $watch = 0; $crit = 0; $critKeys = @{}; $weakKeys = @{}; $unstKeys = @{}; $noMeas = @{}; $overKeys = @{}; $jitKeys = @{}; $fp = $null; $maxTn = 0
            $jn = 0; $jt = @(); $jm = 0; $jf = 0   # 12.15 : trous du raccord ecartes, pistes, plus long, plus lointain
            # 12.15 rc2 (A4) : plages du raccord de l original, piste par piste (Post.JoinRef, Get-ScpJoinRef, 190), pour la
            # tolerance du raccord recopie au controle de la copie (Set-RestoreRepRules, Invoke-WriteCheckAnalysis, 170) :
            # piste ni remise par Undo-ScpIdxJoinDrop ni critique, zone de l index jugee, raccord ecarte ou hors classe ecartes
            $joinRef = @{}
            # 12.15 rc2 : niveau de chaque piste (Lv, B6), pistes a zones de cellule decalee (ZoneKeys, B1 : resultat de
            # Get-ScpCellZones, 190) et pistes sans signal au-dela de la geometrie standard (UnfKeys, B3c / D8-b : sous-ensemble
            # de CritKeys, comptees dans $crit pour la garde, a part au bilan). Octets du fichier lus une fois pour les zones
            # Cloture de l etape 2 : NoSigKeys, pistes sans signal (aucune n entre dans un groupe de fin de tete, B6)
            # Cloture de l etape 4 : ZoneOoc, hors classe locaux de l original par piste a zones (Set-RepZoneVerdicts, 170)
            # 12.15 rc3 : ZoneFail, pistes dont les zones n ont pas pu etre cherchees (erreur du calcul ou du fichier, ou calcul
            # sans resultat sur une piste non critique) : jamais regularisees (Invoke-FluxWritePrep, 140), citees au journal
            $lvAll = @{}; $zoneKeys = @{}; $zoneOoc = @{}; $zoneFail = @{}; $unfKeys = @{}; $nosKeys = @{}; $scpD = $null
            if ([int]$script:ScpCzWin -gt 0) { try { $scpD = [System.IO.File]::ReadAllBytes($r.Orig) } catch { $scpD = $null } }
            foreach ($tn in @($t.Keys | Sort-Object)) {
                # Original juge aux seuils Standard (120 / 250 ns), independants du reglage du jitter
                $m = Get-TrackMetrics $t[$tn]; $n++
                # 12.15 (lot 2b) : raccord ecarte et autre trou restant (Dr > 0 : un tour au moins garde un trou) : 12.14
                $undone = $false   # 12.15 rc2 (A4) : Undo-ScpIdxJoinDrop ne retire pas Post.JoinRef
                if ([int]$m.JoinDrop -gt 0 -and [double]$m.Dr -gt 0) { if (Undo-ScpIdxJoinDrop $t[$tn]) { $m = Get-TrackMetrics $t[$tn]; $undone = $true } }
                # 12.15 rc2 (C4b) : stabilite jugee StabJ (Get-TrackMetrics, 190)
                $lv = if ($m.Bad) { 2 } else { Get-HealthLevel $m.Ooc $m.Dr $(if ($null -ne $m.StabJ) { $m.StabJ } else { $m.Stab }) $m.J $script:JitterStdOk $script:JitterStdWatch }
                $key = "$([math]::Floor([int]$tn / 2)).$([int]$tn % 2)"
                # 12.15 rc2 (B1) : zones de cellule decalee d une protection : niveau juge sur les hors classe a la cellule locale
                # des zones et hors des zones (Get-ScpZoneTrackOoc) ; piste a zones jamais « hors norme » (OverKeys) : la copie
                # est jugee par comparaison de ses zones a celles-ci (Set-RestoreRepRules, Set-RepZoneVerdicts, 170). Piste
                # encore critique ainsi : comme avant. Echec du calcul : niveau comme avant, piste dans ZoneFail (12.15 rc3)
                if ($null -ne $scpD -and -not $m.Bad -and -not $m.Weak -and -not $m.NoSignal) {
                    try {
                        $cz = Get-ScpCellZones (Read-ScpTrackFlux $r.Orig ([int]$tn) $scpD) @(foreach ($x in @($t[$tn])) { [double]$x.Cell })
                        if ($cz.Ok -and @($cz.Zones).Count -gt 0) {
                            $sj = $m.Stab; if ($m.ContainsKey('StabJ')) { $sj = $m.StabJ }
                            # Cloture de l etape 2 : jitter juge hors des zones et dans chaque zone a sa cellule locale
                            # (Get-ScpZoneTrackJ, 190), comme les hors classe
                            $zo = Get-ScpZoneTrackOoc $m $cz
                            $lvZ = Get-HealthLevel $zo $m.Dr $sj (Get-ScpZoneTrackJ $m $cz) $script:JitterStdOk $script:JitterStdWatch
                            if ($lvZ -lt 2) { $lv = $lvZ; $zoneKeys[$key] = $cz; $zoneOoc[$key] = [double]$zo }
                        } elseif (-not $cz.Ok -and $lv -lt 2) { $zoneFail[$key] = $true }
                    } catch { $zoneFail[$key] = $true }
                } elseif ($null -eq $scpD -and [int]$script:ScpCzWin -gt 0 -and $lv -lt 2) { $zoneFail[$key] = $true }
                # 12.15 rc2 (B3c / D8-b) : cylindre au-dela de la geometrie standard sans signal : non formate (reste critique)
                if ([int]$script:RestoreStdCyls -gt 0 -and $lv -ge 2 -and $m.NoSignal -and [math]::Floor([int]$tn / 2) -ge [int]$script:RestoreStdCyls) { $unfKeys[$key] = $true }
                if ($m.NoSignal) { $nosKeys[$key] = $true }
                $lvAll[$key] = $lv
                $pj = @($t[$tn])[0].PSObject.Properties['Post']
                if (-not $undone -and $lv -lt 2 -and $pj -and $pj.Value -and $pj.Value.Zone -and $pj.Value.ContainsKey('JoinRef') -and @($pj.Value.JoinRef).Count -gt 0 -and ([int]$m.JoinDrop -gt 0 -or [int]$m.ZoneOoc -gt 0)) { $joinRef[[int]$tn] = $pj.Value.JoinRef }
                if ([int]$tn -gt $maxTn) { $maxTn = [int]$tn }
                if ([int]$m.JoinDrop -gt 0) { $jn += [int]$m.JoinDrop; $jt += $key; if ([int]$m.JoinMaxNs -gt $jm) { $jm = [int]$m.JoinMaxNs }; if ([int]$m.JoinFarNs -gt $jf) { $jf = [int]$m.JoinFarNs } }
                if ($lv -ge 2) { $crit++; $critKeys[$key] = $true } elseif ($lv -ge 1) { $watch++ } else { $sane++ }
                # Zone instable d un tour a l autre : bits faibles d une protection probable, non reproductibles
                if ($m.Weak) { $weakKeys[$key] = $true } elseif ($m.ShortUnstable -and $lv -lt 2) { $unstKeys[$key] = $true }
                elseif ($lv -lt 2 -and $m.Blocks -eq 0) { $noMeas[$key] = $true }
                # 12.8.2 (decision du 27/10/2026) : deja hors norme par ses erreurs (Copylock, defaut d origine), ni critique
                # ni a zone instable : une reecriture ne peut pas la corriger, ignoree au controle de la copie
                if ($lv -lt 2 -and -not $m.Weak -and -not $zoneKeys.ContainsKey($key) -and (Test-SrcOverErr $m)) { $overKeys[$key] = $true }   # 12.15 rc3 (A3) : comparee quand meme a l original (170)
                # 12.15 rc3 : deja au-dela du jitter « bon » sur l original (cle -> jitter en ns) : Get-SrcLimitNoRewrite, 170
                if ($lv -lt 2 -and -not $m.Weak -and -not $zoneKeys.ContainsKey($key) -and -not $overKeys.ContainsKey($key) -and [double]$m.J -ge $script:JitterStdOk) { $jitKeys[$key] = [double]$m.J }
                # Empreinte : piste stable la plus riche en motifs, pour reconnaitre l original dans le lecteur de destination
                $r0 = $t[$tn][0]
                if ($lv -lt 2 -and -not $m.Weak -and $r0.Finger -and $r0.Finger.Count -ge 6 -and (-not $fp -or $r0.Rich -gt $fp.Rich)) {
                    $fp = @{ Tn = [int]$tn; Cyl = [int][math]::Floor([int]$tn / 2); Head = [int]$tn % 2; Fp = [string[]]$r0.Finger; Cell = [double]$r0.Cell; Rich = [int]$r0.Rich }
                }
            }
            if ($n -eq 0) { Fail-Restore 1 (T 'aucune piste dans le flux lu.'); return }
            # 12.15 (etapes 12p, 12q) : critiques d une seule tete, fin de disque mise a part, l autre ayant des pistes saines :
            # disquette simple face, ou une tete sale : refusee aussi quand elles font exactement la moitie des pistes (lecture
            # de 80 cylindres), une face entiere etant illisible ; pas pour une lecture de quelques cylindres (moins de $std pistes)
            $std = [int]$script:RestoreStdCyls; if ($std -le 0) { $std = 1000 }
            $hc = @(@($critKeys.Keys) | Where-Object { [int](([string]$_ -split '\.')[0]) -lt $std } | ForEach-Object { [int](([string]$_ -split '\.')[1]) } | Select-Object -Unique)
            $oneHead = ($hc.Count -eq 1 -and @(@($lvAll.Keys) | Where-Object { [int]$lvAll[$_] -eq 0 -and [int](([string]$_ -split '\.')[1]) -ne $hc[0] -and [int](([string]$_ -split '\.')[0]) -lt $std }).Count -gt 0)
            if ($sane -eq 0 -or $crit * 2 -gt $n -or ($oneHead -and $crit * 2 -eq $n -and $n -ge $std)) {
                # 12.8 (L6-TEXTES) : un seul lecteur depuis le lot 2 : « lecteurs inverses » devient l original laisse dans un
                # autre lecteur que celui du bandeau (le lecteur lu porte alors une autre disquette)
                if ($oneHead) {
                    Fail-Restore 1 ((T "lecture sans données exploitables : {0} piste(s) critique(s) sur {1}, toutes sur la tête {2} (fin du disque mise à part). Disquette simple face, que la restauration ne prend pas en charge, ou tête {2} encrassée ?") -f "$crit", "$n", "$($hc[0])"); return
                }
                Fail-Restore 1 ((T "lecture sans données exploitables : {0} piste(s) critique(s) sur {1}. Disquette vierge, original dans un autre lecteur que le lecteur {2}, ou têtes sales ?") -f "$crit", "$n", "$($r.Drive)"); return
            }
            # Etape 12r : une tete presque muette, l autre bonne : au moins les trois quarts des pistes lues par l une critiques, moins
            # d un quart par l autre, 40 pistes lues au moins par chacune (fin du disque mise a part) : tete ou lecteur en defaut
            # plutot que la disquette. Seuils de prudence, choisis sans mesure. Etape 12s : une face vraiment vide menerait au meme
            # refus a chaque essai : le message le dit et nomme l autre parcours (onglets 530 et 520)
            $hn = @(0, 0); $hk = @(0, 0)
            foreach ($k in @($lvAll.Keys)) { $kc = [int](([string]$k -split '\.')[0]); $kh = [int](([string]$k -split '\.')[1]); if ($kc -lt $std -and $kh -le 1) { $hn[$kh]++; if ($critKeys.ContainsKey($k)) { $hk[$kh]++ } } }
            foreach ($h in 0, 1) {
                $o = 1 - $h
                if ($hn[0] -ge 40 -and $hn[1] -ge 40 -and $hk[$h] * 4 -ge $hn[$h] * 3 -and $hk[$o] * 4 -lt $hn[$o]) {
                    Fail-Restore 1 ((T "lecture sans données exploitables sur la tête {0} : {1} piste(s) critique(s) sur les {2} lues par cette tête, {3} sur {4} par l'autre. Tête {0} encrassée, ou lecteur en défaut ? Nettoyez les têtes, puis relancez la restauration. Cette face est peut-être vide ou non formatée sur l'original : dans ce cas, copiez la disquette par la page « Lecture / Dump » (rubrique « Disquettes », carte « Sauvegarder »), puis par l'onglet « Écriture ».") -f "$h", "$($hk[$h])", "$($hn[$h])", "$($hk[$o])", "$($hn[$o])"); return
                }
            }
            # Pistes deja critiques (cylindres non formates, protection) ou a zone instable (bits faibles) sur l original :
            # ni reecrites ni comptees au controle de la copie, jamais reecrites sur une disquette identique a l original
            # 12.15 rc2 : Crit reste le compte de la garde (non formatees comprises) ; ZoneKeys, ZoneDrive (lecteur qui a lu
            # l original), UnfKeys, Lv (niveau de chaque piste), Edge (Get-RestoreEdgeGroup, plus bas)
            $r.Read = @{ Tracks = $n; Sane = $sane; Watch = $watch; Crit = $crit; CritKeys = $critKeys; WeakKeys = $weakKeys; UnstKeys = $unstKeys; NoMeas = $noMeas; OverKeys = $overKeys; MaxCyl = [int][math]::Floor($maxTn / 2)
                         ZoneKeys = $zoneKeys; ZoneOoc = $zoneOoc; ZoneFail = $zoneFail; ZoneDrive = [string]$r.Drive; UnfKeys = $unfKeys; NoSigKeys = $nosKeys; Lv = $lvAll; Edge = $null
                         JitKeys = $jitKeys; JoinRef = $joinRef; JoinKeys = @{}; Splice = $null }   # 12.15 rc2 (A4, B2, A2)
            foreach ($k in @($jt)) { $r.Read.JoinKeys[[string]$k] = $true }
            $r.Finger = $fp
            # 12.15 rc2 (B3c / D8-b) : pistes non formatees comptees a part des critiques au bilan, cylindres cites
            $nUnf = $unfKeys.Count; $critShow = $crit - $nUnf
            $unfCyl = ''
            if ($nUnf -gt 0) { $uc = @{}; foreach ($k in $unfKeys.Keys) { $uc[[int](([string]$k -split '\.')[0])] = $true }; $unfCyl = Format-CylList @($uc.Keys | Sort-Object) }
            $txt = if ($weakKeys.Count -gt 0 -and $nUnf -gt 0) { (T "{0} pistes : {1} saines, {2} à surveiller, {3} critiques, {4} à zone instable, {5} non formatées (cylindres {6})") -f "$n", "$sane", "$watch", "$critShow", "$($weakKeys.Count)", "$nUnf", "$unfCyl" }
                   elseif ($nUnf -gt 0) { (T "{0} pistes : {1} saines, {2} à surveiller, {3} critiques, {4} non formatées (cylindres {5})") -f "$n", "$sane", "$watch", "$critShow", "$nUnf", "$unfCyl" }
                   elseif ($weakKeys.Count -gt 0) { (T "{0} pistes : {1} saines, {2} à surveiller, {3} critiques, {4} à zone instable") -f "$n", "$sane", "$watch", "$crit", "$($weakKeys.Count)" }
                   else { (T "{0} pistes : {1} saines, {2} à surveiller, {3} critiques") -f "$n", "$sane", "$watch", "$crit" }
            # FIX2 (A1 § 3.5) : copie de flux decidee par la detection automatique ou par la relance D12 : etape en « ! », raison
            # 12.15 rc2 (D8-b) : etape « ok » quand les seules pistes critiques sont non formatees
            $st2 = $(if ($critShow -gt 0 -or $weakKeys.Count -gt 0) { 'warn' } else { 'ok' }); $d2 = $txt
            if ($r.Choice -eq 'auto' -and $r.FluxWhy) { $st2 = 'warn'; $d2 = ((T "copie du flux, {0}") -f "$($r.FluxWhy)") + (T ' ; ') + $txt }
            Set-RsStep 1 $st2 $d2
            Append-Log ((T "Restauration : flux de l'original, {0}.") -f "$txt")
            if ($jn -gt 0) { Append-Log ((T "Restauration : {0}") -f (Get-ScpIdxJoinText $jn $jt $jm $jf)) }   # 12.15 : comme la mesure
            if ($zoneKeys.Count -gt 0) {   # 12.15 rc2 (B1)
                Append-Log ((T "Restauration : {0} piste(s) à zones de vitesse décalée sur l'original ({1}) : protection contre la copie probable. Ces zones seront comparées à celles de la copie ; leurs écarts de vitesse ne sont pas comptés comme erreurs.") -f "$($zoneKeys.Count)", "$(Format-TrackList (Sort-TrackKeys @($zoneKeys.Keys)))")
            }
            if ($zoneFail.Count -gt 0) {   # 12.15 rc3
                Append-Log ((T "Restauration : sur {0} piste(s) ({1}), la recherche de zones de vitesse décalée n'a pas pu être faite : si l'original en a, elles ne seront pas comparées à celles de la copie. Le flux de ces pistes n'est jamais régularisé.") -f "$($zoneFail.Count)", "$(Format-TrackList (Sort-TrackKeys @($zoneFail.Keys)))")
            }
            # 12.15 rc2 (A2) : pistes dont l index tombe dans des donnees (Get-FluxSplicePlan, 190). FluxSpliceOn faux (jusqu a
            # l etape 5) : toutes finissent a l index ; vrai : celles sans point de fin d ecriture. Pistes ignorees au controle
            # (critiques, a zone instable) et non formatees : non citees (jamais comparees) ; 12.15 rc3 (A3) : pistes hors
            # norme citees, comparees elles aussi. SpliceWarn : pistes
            # dites « a verifier » a la fin si la comparaison a travers l index ne les a pas confirmees (Finish-Restore)
            $r.SpliceWarn = @()
            try {
                if ($null -eq $scpD) { $scpD = [System.IO.File]::ReadAllBytes($r.Orig) }
                $r.Read.Splice = Get-FluxSplicePlan $r.Orig $scpD
            } catch { $r.Read.Splice = $null }
            if ($r.Read.Splice) {
                # 12.15 rc2 (etape 5) : annonce, avant l ecriture : reglage fluxSplice coche (FluxSpliceOn), jamais avec un index
                # simule (options exclues du fichier derive, Test-FluxWriteOpts, 140) ; les pistes a verifier sont recalculees
                # sur le fichier reellement ecrit (Update-RestoreSpliceWarn)
                $fc = ([bool]$script:FluxSpliceOn -and -not $r.FakeIndex)
                $rk = if ($fc) { @($r.Read.Splice.Risk) } else { @($r.Read.Splice.Data) }
                $r.SpliceWarn = Sort-TrackKeys @($rk | Where-Object { -not $critKeys.ContainsKey([string]$_) -and -not $weakKeys.ContainsKey([string]$_) })
                if (@($r.SpliceWarn).Count -gt 0) {
                    # 12.15 rc2 (etape 5, reste de l etape 4) : « Le controle les compare a l original » seulement quand la
                    # comparaison aura lieu (Test-RestoreCmpPlanned : memes refus que Test-ContentSpliceApplies, 170)
                    $cpl = $true; try { $cpl = [bool](Test-RestoreCmpPlanned $r) } catch { $cpl = $true }
                    if ($fc -and $cpl) { Append-Log ((T "Restauration : sur {0} piste(s) ({1}), l'index tombe au milieu de données et Studio n'y trouve pas d'espace vide sûr. Leur écriture finira à l'index, comme avant : si la vitesse du lecteur diffère de celle de l'original, ces données peuvent être décalées. Le contrôle les compare à l'original.") -f "$(@($r.SpliceWarn).Count)", "$(Format-TrackList @($r.SpliceWarn))") }
                    elseif ($fc) { Append-Log ((T "Restauration : sur {0} piste(s) ({1}), l'index tombe au milieu de données et Studio n'y trouve pas d'espace vide sûr. Leur écriture finira à l'index, comme avant : si la vitesse du lecteur diffère de celle de l'original, ces données peuvent être décalées. Avec les options choisies, le contrôle ne pourra pas les comparer à l'original.") -f "$(@($r.SpliceWarn).Count)", "$(Format-TrackList @($r.SpliceWarn))") }
                    elseif ($cpl) { Append-Log ((T "Restauration : sur {0} piste(s) ({1}), l'index tombe au milieu de données. Leur écriture finira à l'index : si la vitesse du lecteur diffère de celle de l'original, ces données peuvent être décalées. Le contrôle les compare à l'original.") -f "$(@($r.SpliceWarn).Count)", "$(Format-TrackList @($r.SpliceWarn))") }
                    else { Append-Log ((T "Restauration : sur {0} piste(s) ({1}), l'index tombe au milieu de données. Leur écriture finira à l'index : si la vitesse du lecteur diffère de celle de l'original, ces données peuvent être décalées. Avec les options choisies, le contrôle ne pourra pas les comparer à l'original.") -f "$(@($r.SpliceWarn).Count)", "$(Format-TrackList @($r.SpliceWarn))") }
                }
            }
            if ($weakKeys.Count -gt 0) {
                Append-Log ((T "Restauration : {0} piste(s) non reproductible(s) sur l'original, zone instable d'un tour à l'autre ({1}) : bits faibles d'une protection contre la copie probable, ou défaut localisé. La copie n'en recevra qu'un tour figé : la protection risque de ne pas fonctionner. Ces pistes ne sont jamais réécrites sur une disquette identique à l'original.") -f "$($weakKeys.Count)", "$(Format-TrackList (Sort-TrackKeys @($weakKeys.Keys)))")
            }
            if ($unstKeys.Count -gt 0) {
                Append-Log ((T "Restauration : {0} piste(s) avec une courte zone instable ({1}) : raccord d'écriture ou protection possible. Elles ne seront jamais réécrites sur une disquette identique à l'original.") -f "$($unstKeys.Count)", "$(Format-TrackList (Sort-TrackKeys @($unstKeys.Keys)))")
            }
            if ($fp) { Append-Log ((T "Restauration : empreinte de l'original prise sur la piste {0}.{1} ({2} blocs de référence) : la disquette de destination y sera comparée.") -f "$($fp.Cyl)", "$($fp.Head)", "$($fp.Fp.Count)") }
            else { Append-Log (T "Restauration : aucune piste de l'original ne permet une empreinte fiable : la disquette de destination ne pourra pas être comparée à l'original.") }
            # 12.15 rc2 (B6) : pistes faibles groupees en fin de tete, l autre tete saine : conseil au journal et dans la consigne
            $eg = Get-RestoreEdgeGroup $r
            if ($eg) {
                $r.Read.Edge = $eg
                Append-Log ((T "Restauration : {0}") -f $eg.Text); Append-Log ((T "Restauration : {0}") -f $eg.Advice)
                # Consigne de l attente : la phrase commence le libelle, premiere lettre en capitale (au journal, elle suit
                # « Restauration : »)
                $egT = [string]$eg.Text; if ($egT.Length -gt 0) { $egT = $egT.Substring(0, 1).ToUpper() + $egT.Substring(1) }
                Enter-RestoreWait ($egT + ' ' + $eg.Advice); return
            }
        }
    }
    Enter-RestoreWait ''
}

function Get-RestoreEdgeGroup($r) {
    # 12.15 rc2 (B6) : le lecteur qui lit l original peine sur une zone en fin de disque (essais de la 12.15 : pistes faibles
    # consecutives en fin de tete 1 a la lecture d un original par un lecteur, saines par l autre). Pour chaque tete h : plus
    # longue suite de cylindres consecutifs, parmi les RestoreEdgeSpan derniers cylindres formates (UnfKeys exclues), dont la
    # piste h est a surveiller ou critique (Read.Lv >= 1), sans piste a zones (ZoneKeys), a zone instable (WeakKeys, UnstKeys) :
    # elles relevent d une protection ; ni piste sans signal (NoSigKeys : face ou fin de face jamais formatee, disquette
    # simple face, et non un lecteur qui peine). Retenue si elle compte au moins RestoreEdgeMin cylindres et si l autre tete est saine
    # (niveau 0) sur au moins les deux tiers de ces cylindres (les deux tetes faibles : la disquette plutot que le lecteur).
    # Rend $null ou @{ Head ; Cyls ; Keys ; Two (autre lecteur enregistre sur la page « Lecteurs ») ; Text ; Advice ;
    # Report }. Aucune mesure, aucun blocage : conseil seul. Sans RestoreEdgeMin (fonction chargee sans 040) : $null
    $min = [int]$script:RestoreEdgeMin; $span = [int]$script:RestoreEdgeSpan
    if ($min -le 0 -or $span -le 0 -or -not $r -or -not $r.Read -or -not $r.Read.Lv) { return $null }
    $rd = $r.Read; $lv = $rd.Lv
    $unf = @{}; if ($rd.UnfKeys) { $unf = $rd.UnfKeys }
    $prot = @{}
    foreach ($h in @($rd.ZoneKeys, $rd.WeakKeys, $rd.UnstKeys, $rd.NoSigKeys)) { if ($h) { foreach ($k in @($h.Keys)) { $prot[[string]$k] = $true } } }
    $maxC = -1
    foreach ($k in @($lv.Keys)) { if (-not $unf.ContainsKey($k)) { $c = [int](([string]$k -split '\.')[0]); if ($c -gt $maxC) { $maxC = $c } } }
    if ($maxC -lt 0) { return $null }
    $lo = [math]::Max(0, $maxC - $span + 1)
    $best = $null
    foreach ($h in 0, 1) {
        $o = 1 - $h; $run = @()
        for ($c = $lo; $c -le $maxC + 1; $c++) {
            $k = "$c.$h"
            if ($c -le $maxC -and $lv.ContainsKey($k) -and -not $unf.ContainsKey($k) -and -not $prot.ContainsKey($k) -and [int]$lv[$k] -ge 1) { $run += $c; continue }
            if ($run.Count -ge $min -and ($null -eq $best -or $run.Count -gt @($best.Cyls).Count)) {
                $ok = 0; foreach ($x in $run) { $ko = "$x.$o"; if ($lv.ContainsKey($ko) -and [int]$lv[$ko] -eq 0) { $ok++ } }
                if (3 * $ok -ge 2 * $run.Count) { $best = @{ Head = $h; Cyls = @($run) } }
            }
            $run = @()
        }
    }
    if ($null -eq $best) { return $null }
    $keys = @(foreach ($c in $best.Cyls) { "$c.$($best.Head)" })
    $drv = [string]$r.Drive
    $two = $false
    if ($script:DriveReg) { foreach ($e in @($script:DriveReg.GetEnumerator())) { if ([string]$e.Key -ne $drv -and [string]$e.Value.Conn -ne $drv) { $two = $true } } }
    $tl = Format-TrackList $keys
    $best.Keys = $keys; $best.Two = $two
    $best.Text = (T "les pistes {0} (tête {1}, fin du disque) sont faibles à la lecture alors que l'autre tête est saine sur la plupart des mêmes cylindres : le lecteur {2} peine sur cette zone.") -f "$tl", "$($best.Head)", $drv
    $best.Advice = if ($two) { (T "Relisez l'original avec l'autre lecteur avant d'écrire la copie, ou contrôlez le lecteur {0} avec l'assistant d'alignement (page « Lecteurs »).") -f $drv }
                   else { (T "Contrôlez le lecteur {0} avec l'assistant d'alignement (page « Lecteurs ») avant d'écrire la copie.") -f $drv }
    $best.Report = (T "Fin de tête : pistes faibles groupées en fin de tête {0} : {1}") -f "$($best.Head)", "$tl"
    return $best
}

function Enter-RestoreWait([string]$extra) {
    $r = $script:Restore
    $r.Stage = 'wait'; $r.Waiting = $true
    if (-not $r.WaitStart) { $r.WaitStart = Get-Date }   # 12.15 rc3 : attente du changement de disquette, dite dans la duree du rapport
    Set-RsStep 2 'run'
    # 12.8 (D10) : un seul lecteur, le changement de disquette est toujours demande
    $msg = if ($r.SwapBack) { (T "Calibration terminée. Retirez la disquette sacrifiée du lecteur {0} et insérez la disquette de DESTINATION : tout son contenu sera remplacé. Elle sera de nouveau vérifiée avant l'écriture.") -f "$($r.Drive)" }
           else { (T "Retirez l'ORIGINAL du lecteur {0} et rangez-le. Insérez la disquette de DESTINATION : tout son contenu sera remplacé.") -f "$($r.Drive)" }
    if ($extra) { $msg = $extra + "`n" + $msg }
    if ($r.Mode -eq 'flux' -and $r.Read -and $r.Read.WeakKeys -and $r.Read.WeakKeys.Count -gt 0) { $msg = ((T "PROTECTION PROBABLE : {0} piste(s) de l'original changent d'un tour à l'autre (bits faibles) : une copie ne peut pas les reproduire et risque de ne pas fonctionner.") -f "$($r.Read.WeakKeys.Count)") + "`n" + $msg }
    # 12.15 rc2 (D8-b) : pistes non formatees au-dela de la geometrie standard non citees comme critiques
    $nCr = 0; if ($r.Mode -eq 'flux' -and $r.Read) { $nCr = [int]$r.Read.Crit; if ($r.Read.UnfKeys) { $nCr -= $r.Read.UnfKeys.Count } }
    if ($nCr -gt 0) { $msg = ((T "{0} piste(s) critique(s) dans la lecture : normal pour une protection, sinon nettoyez le lecteur et relancez.") -f "$nCr") + "`n" + $msg }
    $lblRsWait.Text = $msg + ' ' + (T 'Puis cliquez sur « Continuer ».')
    $btnRsForce.Visible = [bool]$r.Override
    # Boutons sous le texte (hauteur variable) ; « Ecraser quand meme » seul sur une seconde ligne
    $y = $lblRsWait.Bottom + 8
    $btnRsGo.Location = New-Object System.Drawing.Point(8, $y)
    $btnRsCancel.Location = New-Object System.Drawing.Point(($btnRsGo.Right + 8), $y)
    $bottom = $btnRsGo.Bottom
    if ($r.Override) { $btnRsForce.Location = New-Object System.Drawing.Point(8, ($btnRsGo.Bottom + 8)); $bottom = $btnRsForce.Bottom }
    $pnlRsWait.Height = $bottom + 8
    $pnlRsWait.Visible = $true; $pnlRsWait.BringToFront(); $lblRsRules.Visible = $false
    $lblRsNow.Text = ''
    Show-Tab $tabRs
    $tabRs.ScrollControlIntoView($pnlRsWait)                 # fenetre basse : l encadre et son bouton Continuer restent visibles
    # 12.10 (verification finale de la RC) : compteur de pistes et barre de progression de la lecture terminee effaces,
    # consigne plus courte (l onglet Restauration est affiche) : a la largeur de la fenetre, le compteur la coupait ;
    # (relecture de la RC9) icone neutre a cote de la consigne, au lieu de la coche de la lecture terminee
    $stTrack.Text = ''; $stBar.Visible = $false; $stOp.Image = $script:StIcons.idle
    $stOp.Text = (T 'Restauration : changez de disquette, puis cliquez sur « Continuer ».')
    Clear-SeqEnd    # 12.11 : la consigne remplace l etat de fin de sequence en attente (calibration terminee juste avant, 110)
    Append-Log ((T "Restauration : en attente de la disquette de destination dans le lecteur {0}.") -f "$($r.Drive)")
    try { [System.Media.SystemSounds]::Exclamation.Play() } catch { }
}

function Get-RestoreKeepCyls {
    # Flux : cylindres portant une piste non reproductible (zone instable, meme courte), deja critique ou deja hors norme
    # par ses erreurs sur l original (12.8.2 : OverKeys, par exemple Copylock), jamais reecrits sur une disquette identique
    # a l original. 12.15 rc2 (B1, cloture de l etape 2) : aussi les pistes a zones de vitesse decalee (ZoneKeys), sorties
    # d OverKeys et de CritKeys par la regle des zones : protection de l original, jamais effacee
    $r = $script:Restore; $set = @{}
    if (-not $r -or $r.Mode -ne 'flux' -or -not $r.Read) { return @() }
    $src = @(@($r.Read.CritKeys.Keys) + @($r.Read.WeakKeys.Keys))
    if ($r.Read.UnstKeys) { $src += @($r.Read.UnstKeys.Keys) }
    if ($r.Read.OverKeys) { $src += @($r.Read.OverKeys.Keys) }
    if ($r.Read.ZoneKeys) { $src += @($r.Read.ZoneKeys.Keys) }
    foreach ($k in $src) { $set[[int](([string]$k -split '\.')[0])] = $true }
    return @($set.Keys | Sort-Object)
}

function Resume-Restore([bool]$force) {
    # 12.8 (D7) : reprise seulement par « Continuer » ou « Ecraser quand meme » ; plus de reprise automatique apres la
    # remise de la destination qui suit une calibration sur disquette sacrifiee (la disquette inseree n est pas connue)
    $r = $script:Restore
    if (-not $r -or -not $r.Waiting) { return }
    if ($script:GwProc -and -not $script:GwProc.HasExited) {
        [void](Show-AppMessage (T 'Une commande gw est encore en cours : attendez sa fin.') (T 'Restauration') 'OK' 'Information'); return
    }
    if ($force) {
        # « Ecraser quand meme » : la disquette inseree a le contenu de l original, c est peut-etre l original lui-meme.
        # Flux : les cylindres non reproductibles ne seront pas reecrits ; secteur : toute protection hors secteurs serait detruite.
        if ($r.Mode -eq 'sector') { $msg = (T "La disquette insérée a le même contenu que l'original : c'est peut-être l'ORIGINAL lui-même.`n`nEn mode secteur, chaque piste est réécrite au format standard : si la disquette porte une protection contre la copie (piste non standard, bits faibles), elle sera définitivement détruite. Pour une disquette protégée, utilisez « Copie exacte du flux ».`n`nÉcraser quand même cette disquette ?") }
        else {
            $keep = @(Get-RestoreKeepCyls)
            # Chaque cylindre a preserver : aucune ecriture possible sans detruire la protection -> refus
            $incF = @(); if ($r.Read) { $incF = @(0..([int]$r.Read.MaxCyl) | Where-Object { $keep -notcontains $_ }) }
            if ($keep.Count -gt 0 -and $incF.Count -eq 0) {
                [void](Show-AppMessage ((T "La disquette insérée a le même contenu que l'original. Chaque cylindre ({0}) porte une piste non reproductible ou critique : aucun cylindre ne peut être réécrit sans détruire la protection. Écriture refusée : insérez une autre disquette.") -f "$(Format-CylList $keep)") (T 'Restauration') 'OK' 'Warning')
                return
            }
            $msg = if ($keep.Count -gt 0) { (T "La disquette insérée a le même contenu que l'original : c'est peut-être l'ORIGINAL lui-même.`n`nLes cylindres qui portent des pistes non reproductibles ou déjà critiques sur l'original ({0}) ne seront pas réécrits : leur protection éventuelle est préservée. Les autres pistes seront effacées puis réécrites à partir de la lecture.`n`nÉcraser quand même cette disquette ?") -f "$(Format-CylList $keep)" }
                   else { (T "La disquette insérée a le même contenu que l'original : c'est peut-être l'ORIGINAL lui-même.`n`nAucune piste non reproductible n'a été détectée : toutes les pistes seront effacées puis réécrites à partir de la lecture.`n`nÉcraser quand même cette disquette ?") }
        }
        # 12.8 (D3) : confirmation par frmConfirm, case qui nomme le lecteur de destination
        $cq = @{ Title = (T 'Restauration'); Heading = (T "C'est peut-être l'ORIGINAL"); Text = $msg; Level = 'danger'; Picto = 'forbid'
                 Check = ((T 'La disquette du lecteur {0} peut être écrasée') -f "$($r.Drive)"); GoText = (T 'Écraser quand même'); GoGlyph = 'Save' }
        if (-not (Show-AppConfirm @cq)) { return }
    } elseif ($r.Mode -eq 'flux' -and -not $r.Finger) {
        # Copie de flux sans empreinte exploitable : aucune sonde possible, confirmation explicite que l original a ete retire
        # (12.8, D3 : frmConfirm, case qui nomme le lecteur de destination)
        $cq = @{ Title = (T 'Restauration'); Heading = (T 'Changement de disquette non vérifiable'); Level = 'warn'; Picto = 'data'
                 Text = (T "Copie de flux : l'application ne peut pas vérifier que la disquette insérée n'est pas l'original.`n`nAvez-vous bien retiré l'ORIGINAL et inséré la disquette de DESTINATION ?")
                 Check = ((T "J'ai retiré l'ORIGINAL et inséré la disquette de DESTINATION dans le lecteur {0}") -f "$($r.Drive)"); GoText = (T 'Écrire la copie'); GoGlyph = 'Save' }
        if (-not (Show-AppConfirm @cq)) { return }
    }
    $r.Waiting = $false; $r.SwapBack = $false; $pnlRsWait.Visible = $false; $r.Idle = Get-Date; $r.Override = $false
    if ($r.WaitStart) { $r.WaitSec = [double]$r.WaitSec + ((Get-Date) - $r.WaitStart).TotalSeconds; $r.WaitStart = $null }
    # 12.8 (F3R-FIX, constat 3) : une disquette jugee differente par la sonde, ou confirmee comme changee, n est plus
    # l original, meme apres un « Ecraser quand meme » sur une disquette precedente (mesure de la destination, cylindres
    # preserves d une copie de flux)
    if (-not $force) { $r.OnOriginal = $false }
    Set-RsStep 2 'ok'
    if (-not $force -and ($r.Mode -eq 'sector' -or $r.Finger)) { Start-RestoreProbe; return }
    if ($force) { $r.OnOriginal = $true; Set-RsStep 3 'warn' (T 'contrôle ignoré à votre demande') }
    else { Set-RsStep 3 'skip' (T "non vérifiable : aucune empreinte exploitable sur l'original") }
    Start-RestoreWrite
}

function Start-RestoreProbe {
    # Lecture du seul cylindre 0 de la disquette inseree (3 tours, 2 essais) : identique a l original -> c est l original
    $r = $script:Restore
    $r.Stage = 'probe'
    Set-RsStep 3 'run'
    Remove-Item -LiteralPath $r.Probe -ErrorAction SilentlyContinue
    if ($r.Mode -eq 'flux') {
        # Flux : lecture de la piste de l empreinte (2 tours), comparee aux blocs de reference de l original
        $f = $r.Finger
        $script:RestoreArgs = @('read') + (Get-CommonArgs) + @(Get-DriveReadArgs) + @("--tracks=c=$($f.Cyl):h=$($f.Head)$($r.Extras)", '--revs=2', "`"$($r.Probe)`"")
    } else {
        $script:RestoreArgs = @('read') + (Get-CommonArgs) + @(Get-DriveReadArgs) + @("--format=$($r.Fmt)", "--tracks=c=0:h=0-1$($r.Extras)", '--revs=3', '--retries=2', "`"$($r.Probe)`"")
    }
    $script:Chain.Clear()
    $script:Chain.Enqueue({ Start-Gw $script:RestoreArgs })
    $script:Chain.Enqueue({ Invoke-RestoreNext })
    Invoke-NextChainStep
}

function Restore-ProbeFailed {
    # Sonde sans resultat (pas de disquette, pas d index) : retour a l attente plutot qu un abandon. 12.16 : Hang, lecture de la
    # sonde arretee par le surveillant (Test-GwHangEnd, 110) : la consigne dit cette cause
    $r = $script:Restore
    $script:Chain.Clear()
    $r.Override = $false
    Set-RsStep 3 'pending'
    $x = (T 'Aucune disquette lisible n''a été détectée dans le lecteur de destination.')
    if ($r.Hang) { $r.Hang = $false; $x = (T "gw ne répondait plus pendant la vérification de la disquette insérée : Studio l'a arrêté. Vérifiez le câble USB, l'alimentation du lecteur et la disquette.") }
    Enter-RestoreWait $x
}

function Complete-RestoreProbe {
    $r = $script:Restore
    if (-not (Test-Path -LiteralPath $r.Probe)) { Restore-ProbeFailed; return }
    if ($r.Mode -eq 'flux') {
        # Empreinte : au moins les trois quarts des blocs de reference retrouves -> memes donnees que l original
        $f = $r.Finger; $fl = $null
        try { $fl = Read-ScpTrackFlux $r.Probe $f.Tn } catch { $fl = $null }
        if (-not $fl -or $fl.Count -eq 0) { Restore-ProbeFailed; return }
        $hit = [ScpStats]::Match($fl, [double]$f.Cell, [string[]]$f.Fp)
        Append-Log ((T "Restauration : empreinte de la piste {0}.{1} retrouvée {2} fois sur {3} sur la disquette insérée.") -f "$($f.Cyl)", "$($f.Head)", "$hit", "$($f.Fp.Count)")
        if ($hit * 4 -ge $f.Fp.Count * 3) {
            Set-RsStep 3 'fail' (T 'la disquette insérée semble être l''original')
            Append-Log ((T "Restauration : la disquette de destination porte les mêmes données que l'original (empreinte de la piste {0}.{1}). Écriture refusée.") -f "$($f.Cyl)", "$($f.Head)")
            $r.Override = $true
            Enter-RestoreWait (T "ATTENTION : la disquette insérée porte les mêmes données que l'original, c'est probablement l'ORIGINAL. Changez de disquette. S'il s'agit d'une ancienne copie à remplacer entièrement, cliquez sur « Annuler », effacez-la (case « Mode expert », onglet Outils, bouton « EFFACER »), puis relancez la restauration. « Écraser quand même » sert à rafraîchir l'original : les cylindres non reproductibles ou critiques ne sont ni réécrits ni contrôlés.")
            return
        }
        Set-RsStep 3 'ok' (T 'ce n''est pas l''original')
        Start-RestoreWrite
        return
    }
    # Cylindre 0, secteur par secteur : un secteur non relu par la sonde (motif BAD SECTOR de gw) ne compte pas ;
    # au moins un secteur lu et tous les secteurs lus identiques a l original -> c est l original (meme abime)
    $a = [System.IO.File]::ReadAllBytes($r.Orig); $p = [System.IO.File]::ReadAllBytes($r.Probe)
    $spt = Get-SectorsPerTrack $r.Fmt
    $n = if ($spt -gt 0) { 2 * $spt * 512 } else { 1024 }
    $n = [math]::Min($n, [math]::Min($a.Length, $p.Length))
    $pat = [System.Text.Encoding]::ASCII.GetBytes('-=[BAD SECTOR]=-')
    $readable = 0; $differ = 0
    for ($s = 0; $s + 512 -le $n; $s += 512) {
        $isBad = $true
        for ($i = 0; $i -lt 512; $i++) { if ($p[$s + $i] -ne $pat[$i % 16]) { $isBad = $false; break } }
        if ($isBad) { continue }
        $readable++
        for ($i = 0; $i -lt 512; $i++) { if ($a[$s + $i] -ne $p[$s + $i]) { $differ++; break } }
    }
    $same = ($readable -gt 0 -and $differ -eq 0)
    if ($same) {
        Set-RsStep 3 'fail' (T 'la disquette insérée semble être l''original')
        Append-Log (T 'Restauration : la disquette de destination contient les mêmes données que l''original sur le cylindre 0. Écriture refusée.')
        $r.Override = $true
        Enter-RestoreWait (T "ATTENTION : la disquette insérée a le même contenu que l'original sur le cylindre 0, c'est probablement l'ORIGINAL. Changez de disquette. S'il s'agit bien d'une copie à remplacer, cliquez sur « Écraser quand même ».")
        return
    }
    Set-RsStep 3 'ok' (T 'ce n''est pas l''original')
    Start-RestoreWrite
}

function Get-RestoreCalibInfo([string]$fam, [int]$nCyl = 0) {
    # Calibration de l ecriture stricte : une calibration existante (par tete si a jour, sinon commune, comme l applique
    # l ecriture lente) n est jamais refaite ; Need seulement si la famille n en a aucune. Notes : reserves a signaler,
    # dont une courbe plus courte que l image de nCyl cylindres (> 0) de plus de 4 cylindres (Get-CalibState 'short')
    $cvs = Get-FamilyCurves $fam $true
    if ($cvs.Count -eq 0) { return @{ Need = $true; Text = (T 'aucune calibration existante'); Notes = @() } }
    $text = if ($cvs.Count -gt 1) { (T 'par tête') } else { (T 'commune aux deux têtes') }
    $notes = New-Object System.Collections.Generic.List[string]
    foreach ($cv in $cvs) {
        $n = @()
        if ($cv.Method -ne 'motif') { $n += (T 'mesurée sur le contenu d''une image, avant le motif de test') }
        if ($cv.Drive -and [string]$cv.Drive -ne $script:Restore.Drive) { $n += ((T "mesurée sur le lecteur {0}") -f "$($cv.Drive)") }
        if ($cv.Converged -eq $false) { $n += (T 'non convergée') }
        if ((Get-CurveCalc $cv) -ne (Get-CurveCalcRef $cv)) { $n += ((T "calcul de calibration {0}") -f (Get-CurveCalcText $cv)) }
        if (Test-CurveAtMax $cv) { $n += ((T "courbe au plafond de {0} ns de son calcul") -f "$(Get-CurveMaxNs $cv)") }
        $vc = @($cv.Values).Count
        if ($nCyl -gt 0 -and $vc -lt $nCyl - 4) { $n += ((T "courbe de {0} cylindres pour une image de {1}") -f "$vc", "$nCyl") }
        foreach ($x in $n) { if (-not $notes.Contains($x)) { $notes.Add($x) } }
    }
    return @{ Need = $false; Text = $text; Notes = $notes.ToArray() }
}

function Get-RestoreSpliceView($r) {
    # 12.15 rc2 (etape 5) : points de fin d ecriture reellement ecrits pour cette restauration : plan de l original
    # (Read.Splice, Get-FluxSplicePlan) restreint aux pistes ecrites avec une valeur WRSP non nulle dans le fichier derive
    # (FluxWrite.Points, Invoke-FluxWritePrep, 140) et suivies par gw (hors FluxWrite.NoFollow). Memes champs que le plan :
    # @{ Tracks ; Points ; Data ; Risk (pistes de Data sans point ecrit : point absent, retire par la garde du flux
    # regularise, ou non suivi par gw) }. $null sans fichier derive portant un bloc WRSP pour cet original (reglage decoche,
    # options exclues, aucun point, echec, ou avant l ecriture) : toutes les pistes de Data finissent a l index
    if (-not $r -or -not $r.Read -or -not $r.Read.Splice) { return $null }
    $fw = $script:FluxWrite
    if (-not $fw -or -not $fw.Splice -or [string]$fw.Src -ne [string]$r.Orig) { return $null }
    $sp = $r.Read.Splice
    $nf = @($fw.NoFollow)
    $pts = @(@($fw.Points) | Where-Object { $nf -notcontains [string]$_ })
    $risk = @(@($sp.Data) | Where-Object { $pts -notcontains [string]$_ })
    return @{ Tracks = $sp.Tracks; Points = $pts; Data = @($sp.Data); Risk = $risk }
}

function Update-RestoreSpliceWarn($r) {
    # 12.15 rc2 (etape 5) : pistes a verifier (SpliceWarn, Finish-Restore) recalculees sur le fichier ecrit : pistes de
    # Data sans point ecrit (Get-RestoreSpliceView), toutes celles de Data sans fichier derive ; pistes ignorees au
    # controle (critiques, a zone instable) jamais citees, comme a la lecture (Complete-RestoreRead) ; 12.15 rc3 (A3) :
    # pistes hors norme citees ; disquette identique a l original (OnOriginal) : pistes des cylindres preserves jamais
    # citees, elles ne sont pas ecrites
    if (-not $r -or -not $r.Read -or -not $r.Read.Splice) { return }
    $v = Get-RestoreSpliceView $r
    $rk = if ($v) { @($v.Risk) } else { @($r.Read.Splice.Data) }
    $rd = $r.Read
    if ($r.OnOriginal) { $rk = @($rk | Where-Object { @($r.Preserved) -notcontains [int](([string]$_ -split '\.')[0]) }) }
    $r.SpliceWarn = Sort-TrackKeys @($rk | Where-Object { -not ($rd.CritKeys -and $rd.CritKeys.ContainsKey([string]$_)) -and -not ($rd.WeakKeys -and $rd.WeakKeys.ContainsKey([string]$_)) })
}

function Test-RestoreCmpPlanned($r, $opts = $null, $userTs = $null) {
    # 12.15 rc2 (etape 5, reste de l etape 4) : a la lecture de l original, le contenu de la copie de flux sera-t-il compare
    # a l original par le controle (Test-ContentSpliceApplies, 170) ? Memes refus, decides avant l ecriture : copie qui
    # n est pas une copie de flux, index simule ($r.FakeIndex), constante ContentCheckOn fausse, options de l ecriture et
    # du lecteur ($opts ; par defaut Get-WriteFormatArgs, 140, et Get-DriveReadArgs, 150 : piste retournee, secteurs durs,
    # TG43, index simule, densite forcee), elements du champ Pistes autres que c= et h= ($userTs ; par defaut $r.Extras).
    # Un flux haute densite est refuse plus tot (Complete-RestoreRead) : effacement 'hfreq' suppose
    if (-not $r -or [string]$r.Mode -cne 'flux' -or $r.FakeIndex) { return $false }
    if ($null -eq $opts) {
        $opts = @()
        try { $opts += @(Get-WriteFormatArgs) } catch { }
        try { $opts += @(Get-DriveReadArgs) } catch { }
    }
    if ($null -eq $userTs) { $userTs = [string]$r.Extras }
    $sv = $script:Restore; $script:Restore = $r
    try { return [bool](Test-ContentSpliceApplies @{ SpliceRef = [string]$r.Orig; EraseMode = 'hfreq'; Base = @($opts); ReadOpts = @(); UserTSpec = [string]$userTs }) }
    finally { $script:Restore = $sv }
}

function Set-RestoreRepRules {
    # Copie de flux : pistes deja critiques ou non reproductibles sur l original ni reecrites ni comptees au controle ;
    # zones instables relues sur la copie (courtes zones, pistes non mesurables de l original) non jugees. 12.8
    # (decision 3) : aussi apres la mesure de la destination (Complete-LevelCalib lance alors l ecriture)
    $r = $script:Restore
    if (-not $r -or -not $script:Rep) { return }
    $script:Rep.Rst = @{ OnOriginal = [bool]$r.OnOriginal }   # 12.15 (etape 12p), toute copie : textes d un controle arrete (170), Restore deja nul
    if ($r.Mode -ne 'flux' -or -not $r.Read) { return }
    # 12.8.2 (decision du 27/10/2026) : aussi les pistes deja hors norme par leurs erreurs (OverKeys, Rep.SrcOver)
    $ov = if ($r.Read.OverKeys) { $r.Read.OverKeys } else { @{} }
    $ign = @{}
    foreach ($k in @(@($r.Read.CritKeys.Keys) + @($r.Read.WeakKeys.Keys) + @($ov.Keys))) { $ign[[string]$k] = $true }
    if ($ign.Count -gt 0) { $script:Rep.Ignore = $ign }
    $script:Rep.SrcWeak = $r.Read.WeakKeys; $script:Rep.SrcOver = $ov
    $script:Rep.Unf = $(if ($r.Read.UnfKeys) { $r.Read.UnfKeys } else { @{} })   # 12.15 rc3 : dites « non formatees », jamais comptees
    $nj = @{}; foreach ($k in @(@($r.Read.UnstKeys.Keys) + @($(if ($r.Read.NoMeas) { $r.Read.NoMeas.Keys } else { @() })))) { $nj[[string]$k] = $true }
    $script:Rep.NoJudge = $nj
    # 12.15 rc3 : pistes deja au-dela du jitter « bon » sur l original, sans les pistes regularisees (Invoke-FluxWritePrep, 140) :
    # leur flux ecrit a des intervalles exacts, il ne porte plus le jitter de l original
    $jk = @{}; $rgK = @(); if ($script:FluxWrite -and $script:FluxWrite.Regular) { $rgK = @($script:FluxWrite.Reg | ForEach-Object { [string]$_ }) }
    if ($r.Read.JitKeys) { foreach ($k in @($r.Read.JitKeys.Keys)) { if ($rgK -notcontains [string]$k) { $jk[[string]$k] = [double]$r.Read.JitKeys[$k] } } }
    $script:Rep.SrcJit = $jk
    # 12.15 rc2 (B1) : pistes a zones de cellule decalee de l original (ZoneKeys : zones mesurees, Get-ScpCellZones), ni
    # ignorees ni « hors norme » : reecrites et jugees, leurs zones comparees a celles de l original (Set-RepZoneVerdicts,
    # 170) ; ZoneSame : original lu et copie relue par le meme lecteur (tolerance ScpCzDiffSame, sinon ScpCzDiffCross)
    if ($r.Read.ZoneKeys -and $r.Read.ZoneKeys.Count -gt 0) {
        $script:Rep.ZoneRef = $r.Read.ZoneKeys; $script:Rep.ZoneSame = ([string]$r.Read.ZoneDrive -eq [string]$r.Drive); $script:Rep.ZoneRes = @{}
        $script:Rep.ZoneOocRef = $r.Read.ZoneOoc   # cloture de l etape 4
    }
    # 12.15 rc2 (A3) : contenu de la copie compare a l original lu (Start-ContentRef, Test-ContentSpliceApplies, 170) ;
    # (A4) : plages du raccord de l original pour la tolerance du raccord recopie, jamais avec un index simule
    $script:Rep.SpliceRef = [string]$r.Orig
    # Cloture de l etape 4 (A3) : pistes ecrites avec un point de fin d ecriture, jamais avec un index simule : fenetre du
    # point ecartee de (a), (b) decide (Get-ContentSpliceWin, Start-ContentRef, Set-ContentVerdicts, 170). 12.15 rc2
    # (etape 5) : points du fichier reellement ecrit (Get-RestoreSpliceView) ; gw qui ne suit pas un point :
    # Test-FluxWriteGwSplice (170) retire sa fenetre
    $script:Rep.SpliceWin = $null
    if ($script:FluxWrite -and -not $r.FakeIndex) { $spv = Get-RestoreSpliceView $r; if ($spv) { $script:Rep.SpliceWin = Get-ContentSpliceWin $spv } }
    $script:Rep.JoinRef = $null
    if ($r.Read.JoinRef -and $r.Read.JoinRef.Count -gt 0 -and -not $r.FakeIndex) { $script:Rep.JoinRef = $r.Read.JoinRef }
}

function Start-RestoreWrite {
    $r = $script:Restore
    $r.Stage = 'write'; $r.Idle = Get-Date
    $script:LastCheck = $null
    $script:EraseLog = $null          # 12.8.2 : seul celui de l ecriture de cette restauration compte (Fail-Restore)
    $script:WriteOpen = ''            # etape 12u : de meme pour la piste en cours d ecriture
    $r.InCall = $true
    try {
        # 12.15 rc2 (B4) : flux regularise par l application (Test-RestoreRegularWanted, 140 ; Invoke-FluxWritePrep). 12.15
        # rc3 : decide avant le premier calcul du profil, dont le libelle va au journal (Update-PrecompForImage, 220) ; RegNo :
        # regularisation demandee mais non faite ('orig' : disquette identique a l original ; 'none' : Start-ImageWrite)
        $r.Regular = $false; $r.RegNo = ''
        if ($r.Mode -eq 'flux') { $r.Regular = [bool](Test-RestoreRegularWanted); if ($r.OnOriginal -and [bool](Get-Setting 'restoreRegular')) { $r.RegNo = 'orig' } }
        # Regles strictes dans l onglet Ecriture (etat d origine remis en fin de restauration)
        # 12.15 rc2 (B3a) : sans la ligne de resume de l ecriture lente (« 3 passes de reecriture ... 10 essais ») : les valeurs
        # de la restauration (RestoreRules, 580) sont dites par la ligne de son plan, plus bas
        Set-WritePreset 'slow' $r.Orig ("restore|" + $r.Orig) -NoSummary
        # 12.10 (relecture de la RC) : format sous la garde des liaisons, profil recalcule plus bas (Update-PrecompForImage)
        if ($r.Mode -eq 'sector') { $sv = $script:SettingSync; $script:SettingSync = $true; try { Set-Combo $cmbWFmt $r.Fmt } finally { $script:SettingSync = $sv } }
        if ($r.Mode -eq 'flux' -and $r.OnOriginal -and $r.Read) {
            # Ecriture sur une disquette identique a l original (« Ecraser quand meme ») : cylindres non reproductibles exclus
            $keep = @(Get-RestoreKeepCyls)
            if ($keep.Count -gt 0) {
                $inc = @(0..([int]$r.Read.MaxCyl) | Where-Object { $keep -notcontains $_ })
                if ($inc.Count -eq 0) {
                    # Garde : jamais d ecriture complete sur l original quand tout est a preserver
                    $r.InCall = $false
                    Fail-Restore 3 (T "aucun cylindre réécrivable sans toucher aux pistes non reproductibles : rien n'a été écrit")
                    return
                }
                if ($inc.Count -gt 0) {
                    $txtWTracks.Text = "c=$(Format-CylList $inc)$($r.Extras)"
                    $r.Preserved = $keep; $r.KeepSpec = "c=$(Format-CylRanges ([int[]]$inc))$($r.Extras)"   # KeepSpec : memes cylindres, en plages, redits par Fail-Restore
                    Append-Log ((T "Restauration : écriture sur une disquette identique à l'original : cylindres {0} non réécrits (pistes non reproductibles, protection préservée).") -f "$(Format-CylList $keep)")
                }
            }
        }
        Set-Num $numWRetries $script:RestoreRules.WriteRetries
        Set-Num $numWRepair $script:RestoreRules.RepairPasses
        $chkWNoVerify.Checked = $false; $chkWPostCheck.Checked = $true; $chkWPrecomp.Checked = $true
        # 12.8 (decision 3 du 21/10/2026) : destination qui n est pas l original (empreinte non retrouvee, cylindre 0
        # different, ou changement de disquette confirme quand il n est pas verifiable) : mesuree avant l ecriture, en copie
        # secteur, quand une calibration existe (ou apres une calibration sur disquette sacrifiee) : calibration rapide
        # (adaptative, avec la marque) ou, selon la liste « Mesure » de l onglet Ecriture (write.levelBeforeWriteMode, S3-FLUX),
        # mesure complete de cette disquette (Start-LevelBeforeWrite) ; une calibration n est jamais refaite. Regles de
        # « Mesurer la disquette avant l ecriture lente » et du test rapide (D5) ; toute mesure non faite a sa ligne de
        # journal. 12.8 avant cette decision : mesure seulement avec le test rapide ou la case « Mesurer la disquette ».
        # 12.8 (S3-FLUX, decision 2 du 21/10/2026) : copie de flux jamais mesuree : gw n applique pas --precomp a un flux
        # brut (Test-RawFluxWrite) ; ligne de journal (F3R : mesure par Get-RestoreFluxLevel, sans effet sur l ecriture)
        $measure = -not $r.OnOriginal
        $r.LevelNote = ''   # 12.8 (F3R-FIX) : raison d une ecriture precedente (autre disquette) oubliee
        $skipFmt = (T "Restauration : disquette de destination non mesurée avant l'écriture : {0}.")
        # 12.15 rc2 (B4) : flux regularise par l application : sa ligne ; 12.15 rc3 : sans courbe du lecteur, la sienne
        if ($r.Mode -eq 'flux' -and $r.RegNo -eq 'orig') { Append-Log (T "Restauration : flux non régularisé : la disquette est reconnue comme l'original.") }
        if ($r.Mode -eq 'flux' -and $r.Regular -and -not (Test-RegularCurve ([string]$r.Drive))) { $measure = $false; Append-Log ((T "Restauration : disquette de destination non mesurée avant l'écriture : copie du flux régularisée par l'application, sans précompensation (aucune courbe double densité du lecteur {0}) ; la mesure ne servirait pas.") -f "$($r.Drive)") }
        elseif ($r.Mode -eq 'flux' -and $r.Regular) { $measure = $false; Append-Log ((T "Restauration : disquette de destination non mesurée avant l'écriture : copie du flux régularisée par l'application, précompensation de la courbe du lecteur {0} ; la mesure ne servirait pas.") -f "$($r.Drive)") }
        elseif ($r.Mode -eq 'flux') { $measure = $false; Append-Log ($skipFmt -f (T "copie exacte du flux, écrite telle quelle par gw, sans précompensation ; la mesure ne servirait pas")) }
        elseif (-not $measure) { $r.LevelNote = (T "elle a le contenu de l'original, écrasée à votre demande : la mesure ne se fait que sur une autre disquette"); Append-Log ($skipFmt -f $r.LevelNote) }
        $cmbWCalMode.SelectedIndex = 1
        Update-PrecompForImage $r.Orig
        $r.SwapBack = $false
        $noCalib = $false
        # 12.10 : lecteur cible avec effet sur cette ecriture (Get-TargetWriteInfo : copie secteur MFM) : courbe croisee
        # telle quelle, ni calibration du lecteur ni mesure de la destination (elles reliraient avec le lecteur de la
        # restauration) ; sans courbe croisee de la famille, ou en haute densite : echec avant toute ecriture
        $tw = Get-TargetWriteInfo $r.Orig $cmbWFmt.Text $true
        $r.Target = if ($tw.Applies) { [string]$tw.Tgt } else { '' }
        if ($r.Target -and $tw.Block) {
            $r.InCall = $false; $r.Plan = 'refused'          # 12.10 (relecture de la RC) : ligne « Regles » du rapport
            # Haute densite (reconnue a la lecture de l original : un format haute densite explicite est refuse des le
            # lancement, Get-RestoreTargetInfo ; famille vide, profil Auto impose par Set-WritePreset) : raison propre a la
            # restauration, sans le profil Manuel que propose celle de l onglet Ecriture et que la restauration n offre pas
            $why = [string]$tw.Block
            $hdT = Get-HighDensityReason $r.Orig $cmbWFmt.Text
            if ($hdT -and -not $tw.Fam) { $why = (T "l'original lu est en haute densité ({0}), et la calibration croisée n'existe qu'en double densité (standard, long track). Choisissez « (même lecteur) » dans la liste « Lecteur cible » de l'onglet Écriture, puis relancez la restauration.") -f "$hdT" }
            Fail-Restore 4 ((T "écriture pour le lecteur cible {0} refusée, rien n'a été écrit : {1}") -f "$($r.Target)", "$why")
            return
        }
        if ($r.Mode -eq 'sector') {
            $r.HD = [string](Get-HighDensityReason $r.Orig $r.Fmt)
            if ($r.HD) {
                if ($measure) { $r.LevelNote = (T "haute densité ({0}), sans calibration rapide") -f "$($r.HD)"; Append-Log ($skipFmt -f $r.LevelNote) }
            } elseif ($r.Target) {
                $noCalib = $true
                if ($measure) { $measure = $false; $r.LevelNote = (T "écriture pour le lecteur cible {0}, la mesure relirait avec le lecteur {1}") -f "$($r.Target)", "$($r.Drive)"; Append-Log ($skipFmt -f $r.LevelNote) }
                Append-Log ((T "Restauration : écriture pour le lecteur cible {0} avec la courbe croisée, le lecteur {1} n'est pas calibré.") -f "$($r.Target)", "$($r.Drive)")
            } else {
                if ($r.CalibDone) { $noCalib = $true }          # calibration faite sur une disquette sacrifiee, destination remise
                else {
                    $rc = (Get-CalibCylinders $r.Orig $r.Fmt).NCyl
                    $ci = Get-RestoreCalibInfo (Get-ImageFamily $r.Orig) $(if ($null -eq $rc) { 80 } else { [math]::Max(2, [math]::Min(84, [int]$rc)) })
                    if ($ci.Need) {
                        $r.Calib = $ci.Text; Append-Log ((T "Restauration : calibration par tête en test fin ({0}).") -f "$($ci.Text)")
                        if ($measure) { Append-Log (T "Restauration : la disquette de destination sera mesurée après la calibration si celle-ci est faite sur une disquette sacrifiée ; faite sur la destination elle-même, la calibration complète en tient lieu.") }
                    }
                    else {
                        $noCalib = $true; $r.CalibUsed = $ci
                        Append-Log ((T "Restauration : calibration existante utilisée ({0}), le lecteur n'est pas recalibré.") -f "$($ci.Text)")
                        if ($ci.Notes.Count -gt 0) { Append-Log ((T "Remarque sur cette calibration : {0}. Pour la refaire, lancez « Calibrer » dans l'onglet Écriture, « Écriture lente » cochée, avant la restauration.") -f "$($ci.Notes -join (T ' ; '))") }
                    }
                }
            }
        }
        # 12.10 (relecture de la RC) : decision de cette ecriture (ligne « Regles » du rapport, Write-RestoreReport ; ligne de
        # journal ci-dessous) : copie de flux, haute densite, lecteur cible avec effet, sinon copie secteur ordinaire. Avant :
        # ligne de la copie secteur double densite pour une copie de flux (sans verification gw, donc sans essais) ou haute
        # densite (sans controle des pistes)
        $r.Plan = if ($r.Mode -ne 'sector') { 'flux' } elseif ($r.HD) { 'hd' } elseif ($r.Target) { 'target' } else { 'sector' }
        if ($r.Plan -eq 'flux') {
            # 12.15 rc3 : flux regularise : ni « exacte » ni « telle quelle »
            $wl = if ($r.Regular) { (T "Restauration : copie du flux écrite tête par tête, contrôle de toutes les pistes ({0} passes au plus).") } else { (T "Restauration : copie exacte du flux écrite tête par tête, telle quelle, contrôle de toutes les pistes ({0} passes au plus).") }
            Append-Log ($wl -f "$($script:RestoreRules.RepairPasses)")
        }
        elseif ($r.Plan -eq 'hd') { Append-Log ((T "Restauration : écriture tête par tête, {0} essais par piste, sans contrôle des pistes (non applicable à la haute densité).") -f "$($script:RestoreRules.WriteRetries)") }
        else { Append-Log ((T "Restauration : écriture tête par tête, {0} essais par piste, contrôle de toutes les pistes ({1} passes au plus).") -f "$($script:RestoreRules.WriteRetries)", "$($script:RestoreRules.RepairPasses)") }
        Start-PresetWrite 'slow' -NoCalib:$noCalib -LevelOnly:($measure -and $noCalib -and $r.Mode -eq 'sector' -and -not $r.HD)
        Set-RestoreRepRules
    } finally { $r.InCall = $false; $r.Idle = Get-Date }
    if (-not $script:Restore) { return }
    if ($script:Cal) { Set-RsStep 4 'run' }
    elseif ($script:GwProc -and -not $script:GwProc.HasExited) {
        if ($r.Mode -ne 'sector') { Set-RsStep 4 'skip' $(if ($r.LevelNote) { (T "niveau non mesuré : {0}") -f "$($r.LevelNote)" } else { (T 'non applicable à une copie de flux') }) }
        elseif ($r.HD) { Set-RsStep 4 'skip' ((T "non applicable : {0}") -f "$($r.HD)") }
        elseif ($r.Target) { Set-RsStep 4 'skip' ((T "écriture pour le lecteur cible {0} : courbe croisée {1} → {0}, ni calibration ni mesure de la destination") -f "$($r.Target)", "$($r.Drive)") }
        elseif ($r.CalibUsed) {
            $d = (T "calibration existante ({0}), pas de recalibration") -f "$($r.CalibUsed.Text)"
            if ($r.CalibUsed.Notes.Count -gt 0) { $d += (T ' ; ') + ($r.CalibUsed.Notes -join (T ' ; ')) }
            if ($r.LevelNote) { $d += (T ' ; ') + ((T "niveau non mesuré : {0}") -f "$($r.LevelNote)") }
            Set-RsStep 4 $(if ($r.CalibUsed.Notes.Count -gt 0 -or $r.LevelNote) { 'warn' } else { 'ok' }) $d
        }
        elseif ($r.CalibDone -and $r.LevelNote) {
            $s4 = $r.Steps[4]
            $d = if ($s4 -and $s4.Detail) { $s4.Detail } else { (T "faite sur une disquette sacrifiée ({0})") -f "$($r.Calib)" }
            Set-RsStep 4 'warn' ($d + (T ' ; ') + ((T "niveau non mesuré : {0}") -f "$($r.LevelNote)"))
        }
        Set-RsStep 5 'run' $(if ($script:WriteWarm) { (T 'préchauffage du lecteur') } else { '' })
    } else {
        Fail-Restore 4 (T 'l''écriture n''a pas démarré (calibration refusée ou annulée ? voir le journal)')
    }
}

function Set-RsCalibDone {
    # Calibration terminee pendant la restauration : convergence des deux courbes par tete, courbe a la borne de son
    # calcul (meme reserve que Get-RestoreCalibInfo a la restauration suivante)
    $r = $script:Restore
    if ($r.Level) { Set-RsStep 4 $r.Level.State $r.Level.Text; return }
    $fam = Get-ImageFamily $r.Orig
    $nc = @(@(0, 1) | Where-Object { $cv = $script:PrecompCurves["${fam}_h$_"]; $cv -and $cv.Converged -eq $false })
    $am = @(@(0, 1) | ForEach-Object { $script:PrecompCurves["${fam}_h$_"] } | Where-Object { Test-CurveAtMax $_ })
    $d = if ($nc.Count -gt 0) { (T 'faite, non convergée sur une tête : voir le journal') }
         elseif ($r.CalSwap) { (T "faite sur une disquette sacrifiée ({0})") -f "$($r.Calib)" }
         elseif ($r.Calib) { (T "faite ({0})") -f "$($r.Calib)" } else { '' }
    if ($am.Count -gt 0) {
        $ct = (T "courbe au plafond de {0} ns de son calcul") -f "$(Get-CurveMaxNs $am[0])"
        $d = if ($d) { $d + (T ' ; ') + $ct } else { $ct }
    }
    Set-RsStep 4 $(if ($nc.Count -gt 0 -or $am.Count -gt 0) { 'warn' } else { 'ok' }) $d
}

function Enter-RestoreSwapBack {
    # Calibration faite sur une disquette sacrifiee : etape terminee, la destination est redemandee puis de nouveau
    # sondee (Resume-Restore -> Start-RestoreProbe) ; l ecriture reprend ensuite sans recalibrer (CalibDone).
    $r = $script:Restore
    $r.CalSwap = $true
    Set-RsCalibDone
    $r.CalibDone = $true; $r.SwapBack = $true
    # 12.8 (D7) : attente de « Continuer », sans compte a rebours ni reprise automatique (12.7 : reprise au bout du delai
    # de l avertissement de calibration)
    Set-RsStep 3 'pending'
    Append-Log (T 'Restauration : calibration terminée sur la disquette sacrifiée.')
    Enter-RestoreWait ''
}

function Update-RestoreProgress {
    # Appele par le timer : etape en cours pendant l ecriture deleguee, ligne d avancement, chien de garde
    $r = $script:Restore
    if (-not $r) { return }
    # 12.15 rc4 : commande qui va etre relancee (GwPortRetry, 110 : effacement qui ne repondait plus ; etape 12p : port perdu
    # aussi) : la restauration n est pas sans suite
    $busy = (($script:GwProc -and -not $script:GwProc.HasExited) -or $script:Chain.Count -gt 0 -or $script:Rep -or $script:Cal -or $script:WriteWarm -or $r.Waiting -or $r.InCall -or $script:GwPortRetry)
    if ($busy) { $r.Idle = Get-Date }
    elseif (((Get-Date) - $r.Idle).TotalSeconds -gt 5) { Stop-Restore (T 'séquence arrêtée sans suite, voir le journal'); return }
    if ($r.Stage -eq 'write') {
        if ($script:Cal) {
            if ($r.Cur -ne 4) { Set-RsStep 4 'run' }
        } elseif ($script:Rep -and $null -ne $script:Rep.Scope) {
            if ($r.Cur -lt 6) {
                if ($r.Steps.ContainsKey(4) -and $r.Steps[4].State -eq 'run') { Set-RsCalibDone }
                Set-RsStep 5 'ok'; Set-RsStep 6 'run'
            }
        } elseif ($script:GwProc -and $r.Cur -lt 5) {
            if ($r.Steps.ContainsKey(4) -and $r.Steps[4].State -eq 'run') { Set-RsCalibDone }
            Set-RsStep 5 'run' $(if ($script:WriteWarm) { (T 'préchauffage du lecteur') } else { '' })
        }
    }
    $now = if ($script:Cal -or $script:WriteWarm) { $lblWCal.Text } elseif ($script:GwProc) { ($stOp.Text + '   ' + $stTrack.Text).Trim() } else { '' }
    if ($lblRsNow.Text -ne $now) { $lblRsNow.Text = $now }
}

function Start-RestoreCompare {
    # Ecriture et controle termines (accroches) : bilan, puis relecture de la copie sans nouvel essai
    $r = $script:Restore
    $chk = $script:LastCheck
    if ($r.Steps.ContainsKey(4) -and $r.Steps[4].State -eq 'run') { Set-RsCalibDone }
    Set-RsStep 5 'ok'
    if ($chk) { Set-RsStep 6 $(if ($chk.Ok) { 'ok' } else { 'fail' }) $chk.Short }
    else { Set-RsStep 6 'skip' (T 'non applicable à ce format') }
    if ($r.Mode -ne 'sector') {
        # Cloture de l etape 4 (A3) : copie de flux : l etape reprend la comparaison du contenu a l original faite par le
        # controle (LastCheck.Cmp, Get-ContentCmpSummary, 170)
        $cm = $null; if ($chk -and $r.Mode -eq 'flux') { $cm = $chk.Cmp }
        if ($cm -and -not $cm.Why) {
            $nc = @{}; foreach ($k in @(@($cm.Done.Keys) + @($cm.Slip.Keys))) { $nc[[string]$k] = $true }
            $nd = @($cm.Diff).Count
            # 12.15 rc3 (etape 12g) : pistes perdues sur la copie (Cmp.Lost) : nommees, en tete (la ligne est coupee a la
            # largeur de la barre), jamais comptees comme comparees, et l etape n est pas reussie
            $lk = @(@($cm.Lost) | Where-Object { $_ } | ForEach-Object { [string]$_ }); foreach ($k in $lk) { $nc.Remove($k) }
            $lt = ''; if ($lk.Count -gt 0) { $lt = ((T 'piste(s) {0} absente(s) ou illisible(s) sur la copie, non comparée(s)') -f "$(Format-TrackList $lk)") }
            $nr = ''; if (@($cm.Near | Where-Object { $_ }).Count -gt 0) { $nr = ((T " (sauf près des endroits irréguliers de l'original sur {0} piste(s), où une différence ne serait pas distinguée)") -f "$(@($cm.Near).Count)") }   # 12.15 rc3
            # Pistes non comparees sans etre perdues (Cmp.Excl, Cmp.Skip) : leur nombre a la suite ; rien quand tout est compare ;
            # non formatees et sans signal de l original hors compte, comme a l ecran de fin (Get-RestoreNotComparedText)
            $hid = @{}; if ($r.Read) { foreach ($h in @($r.Read.UnfKeys, $r.Read.NoSigKeys)) { if ($h) { foreach ($k in @($h.Keys)) { $hid[[string]$k] = $true } } } }
            $nq = @(@(@($cm.Excl.Keys) + @($cm.Skip.Keys)) | Where-Object { $_ } | ForEach-Object { [string]$_ } | Where-Object { -not $cm.Done.ContainsKey($_) -and -not $cm.Slip.ContainsKey($_) -and $lk -notcontains $_ -and -not $hid.ContainsKey($_) } | Select-Object -Unique).Count
            $nt = ''; if ($nq -gt 0) { $nt = ((T ' ; {0} autre(s) piste(s) non comparée(s)') -f "$nq") }
            if ($nd -gt 0) { Set-RsStep 7 'fail' (((T "contenu différent de l'original sur {0} piste(s), {1} comparée(s)") -f "$nd", "$($nc.Count)") + $(if ($lt) { (T ' ; ') + $lt } else { '' }) + $nt) }
            elseif ($lt) { Set-RsStep 7 'fail' ($lt + $(if ($nc.Count -gt 0) { (T ' ; ') + ((T '{0} piste(s) comparée(s), sans différence') -f "$($nc.Count)") + $nr } else { '' }) + $nt) }
            elseif ($nc.Count -gt 0) {
                Set-RsStep 7 'ok' (((T "contenu de {0} piste(s) comparé à l'original, aucune différence") -f "$($nc.Count)") + $nr + $nt)
            }
            else { Set-RsStep 7 'skip' (T "aucune piste comparable à l'original") }
        }
        elseif ($cm) { Set-RsStep 7 'skip' ((T 'comparaison du contenu non faite, {0}') -f "$($cm.Why)") }
        elseif ($r.Mode -eq 'flux') { Set-RsStep 7 'skip' (T 'comparaison du contenu non faite pour cette copie') }
        else { Set-RsStep 7 'skip' (T 'non applicable à une copie de flux') }
        Finish-Restore; return
    }
    $r.Stage = 'compare'
    Set-RsStep 7 'run'
    Remove-Item -LiteralPath $r.Back -ErrorAction SilentlyContinue
    $script:RestoreArgs = @('read') + (Get-CommonArgs) + @(Get-DriveReadArgs) + @("--format=$($r.Fmt)", "--retries=$($script:RestoreRules.FinalRetries)")
    if ($r.Extras) { $script:RestoreArgs += "--tracks=$($r.Extras.TrimStart(':'))" }
    $script:RestoreArgs += "`"$($r.Back)`""
    $script:GwCapture = New-Object System.Collections.Generic.List[string]
    $script:Chain.Clear()
    $script:Chain.Enqueue({ Start-Gw $script:RestoreArgs })
    $script:Chain.Enqueue({ Invoke-RestoreNext })
    Invoke-NextChainStep
}

function Complete-RestoreCompare {
    $r = $script:Restore
    $script:GwCapture = $null
    if (-not (Test-Path -LiteralPath $r.Back)) {
        $r.Cmp = @{ Ok = $false; Text = (T 'relecture de la copie impossible') }
        Set-RsStep 7 'fail' $r.Cmp.Text; Finish-Restore; return
    }
    $a = [System.IO.File]::ReadAllBytes($r.Orig); $b = [System.IO.File]::ReadAllBytes($r.Back)
    if ($script:FastCompare) { $diff = @([GwCompare]::DiffSectors($a, $b, 512)) }
    else {
        $set = New-Object System.Collections.Generic.HashSet[int]
        $n = [Math]::Max($a.Length, $b.Length)
        for ($i = 0; $i -lt $n; $i++) { if ($i -ge $a.Length -or $i -ge $b.Length -or $a[$i] -ne $b[$i]) { [void]$set.Add([int][Math]::Floor($i / 512)) } }
        $diff = @($set | Sort-Object)
    }
    $unread = Get-BadSectorBlocks $r.Back
    $total = [int][math]::Ceiling([math]::Max($a.Length, $b.Length) / 512)
    if ($diff.Count -eq 0) {
        $r.Cmp = @{ Ok = $true; Text = ((T "identique, {0} secteurs") -f "$total") }
        Set-RsStep 7 'ok' $r.Cmp.Text
        Append-Log ((T "Restauration : copie IDENTIQUE à l'original, {0} secteurs relus du premier coup.") -f "$total")
    } else {
        $trk = Get-BlockTracks ([int[]]$diff) $r.Fmt
        $r.Cmp = @{ Ok = $false; Text = ((T "{0} secteur(s) différent(s) sur {1}, dont {2} non relu(s) du premier coup ; pistes {3}") -f "$($diff.Count)", "$total", "$($unread.Count)", "$(Format-TrackList $trk)") }
        Set-RsStep 7 'fail' ((T "{0} secteur(s) différent(s)") -f "$($diff.Count)")
        Append-Log ((T "Restauration : copie DIFFÉRENTE de l'original : {0}.") -f "$($r.Cmp.Text)")
    }
    Finish-Restore
}

function Write-RestoreReport([bool]$ok, [string]$verdict) {
    $r = $script:Restore
    $L = New-Object System.Collections.Generic.List[string]
    $L.Add(((T "Greaseweazle Studio v{0} - rapport de restauration") -f "$($script:VersionLabel)"))
    # 12.15 rc2 (D6) : duree en minutes et secondes (Format-CalDuration, 270), avant les lignes « Fin d'ecriture » (A2)
    # 12.15 rc3 : part passee a attendre le changement de disquette (Restore.WaitSec, Enter-RestoreWait et Resume-Restore ;
    # attente encore ouverte comprise : restauration abandonnee pendant elle)
    $wSec = [double]$r.WaitSec; if ($r.WaitStart) { $wSec += ((Get-Date) - $r.WaitStart).TotalSeconds }
    if ($wSec -ge 1) { $L.Add(((T "Date        : {0}, durée {1} (dont {2} d'attente du changement de disquette)") -f (Get-Date -Format 'dd/MM/yyyy HH:mm'), (Format-CalDuration ((Get-Date) - $r.Start).TotalSeconds), (Format-CalDuration $wSec))) }
    else { $L.Add(((T "Date        : {0}, durée {1}") -f (Get-Date -Format 'dd/MM/yyyy HH:mm'), (Format-CalDuration ((Get-Date) - $r.Start).TotalSeconds))) }
    $L.Add(((T "Disquette   : {0}") -f "$($r.Name)"))
    # 12.15 rc3 : flux regularise : decision de l ecriture (Restore.Regular, faux si rien ne l a ete), avant elle reglage
    # restoreRegular ; $rgi : ce qui a ete fait (Get-RestoreRegularInfo)
    $regR = $false; $rgi = $null
    if ($r.Mode -eq 'flux') { $regR = if ([string]$r.Plan) { [bool]$r.Regular } else { [bool](Get-Setting 'restoreRegular') }; $rgi = Get-RestoreRegularInfo $r }
    $L.Add(((T "Mode        : {0}") -f $(if ($r.Mode -eq 'sector') { (T "secteur par secteur, format {0}") -f "$($r.Fmt)" } elseif ($regR) { (T "copie du flux, régularisée par l'application") } elseif ($r.Mode -eq 'flux') { (T 'copie exacte du flux') } else { (T 'format détecté à la lecture') })))
    # 12.8 : format de la detection automatique ; un seul lecteur (D10)
    if ($r.Choice -eq 'auto' -and $r.Found) { $L.Add(((T "Détection   : {0}") -f "$($r.Found)")) }
    $L.Add(((T "Lecteur     : {0}") -f "$($r.Drive)"))
    if ($r.Orig) { $L.Add(((T "Original lu : {0}") -f "$($r.Orig)")) }
    # FIX2 : lecture secteur incomplete gardee avant la relance D12
    if ($r.SectorRead) { $L.Add(((T "Incomplète  : {0} (lecture secteur, {1} secteur(s) illisible(s), {2} hors du format ; relancée en copie du flux)") -f "$($r.SectorRead.Path)", "$($r.SectorRead.Miss)", "$($r.SectorRead.Extra)")) }
    if ($r.Mode -eq 'sector') { $L.Add(((T "Copie relue : {0}") -f "$($r.Back)")) }
    if ($rgi) { $L.Add(((T "Flux        : régularisé sur {0} piste(s), {2} ; {1} piste(s) recopiée(s) telles quelles.") -f "$($rgi.N)", "$($rgi.Raw)", "$($rgi.Text)")) }
    elseif ($r.Mode -eq 'flux' -and [string]$r.RegNo -eq 'orig') { $L.Add((T "Flux        : non régularisé, la disquette est reconnue comme l'original.")) }
    elseif ($r.Mode -eq 'flux' -and [string]$r.RegNo) { $L.Add((T "Flux        : non régularisé, aucune piste n'a pu l'être (voir le journal).")) }
    if ($r.Read -and $r.Read.WeakKeys -and $r.Read.WeakKeys.Count -gt 0) { $L.Add(((T "Instables   : {0} (zone instable d'un tour à l'autre : protection contre la copie probable, non reproductible)") -f "$(Format-TrackList (Sort-TrackKeys @($r.Read.WeakKeys.Keys)))")) }
    # 12.15 rc2 (B1, B6) : pistes a zones de vitesse decalee, pistes faibles groupees en fin de tete a la lecture
    if ($r.Read -and $r.Read.ZoneKeys -and $r.Read.ZoneKeys.Count -gt 0) { $L.Add(((T "Zones       : {0} (zones de vitesse décalée, protection contre la copie probable : jugées par comparaison à l'original)") -f "$(Format-TrackList (Sort-TrackKeys @($r.Read.ZoneKeys.Keys)))")) }
    if ($r.Read -and $r.Read.Edge) { $L.Add([string]$r.Read.Edge.Report) }
    # 12.15 rc2 (A2) : fin d ecriture des pistes dont l index tombe dans des donnees (Get-FluxSplicePlan, 190) ; ligne
    # apres celle de la duree (D6). Etape 5 : d apres le fichier reellement ecrit (Get-RestoreSpliceView : points ecrits et
    # suivis par gw ; sans fichier derive, toutes les pistes de Data finissent a l index)
    if ($r.Mode -eq 'flux' -and $r.Read -and $r.Read.Splice) {
        $sp = $null; if ($script:FluxWrite) { $sp = Get-RestoreSpliceView $r }
        # Disquette identique a l original : pistes des cylindres preserves, non ecrites, hors de ces lignes
        $prs = @(); if ($r.OnOriginal) { $prs = @($r.Preserved) }
        if ($sp) {
            $pl = Sort-TrackKeys @(@($sp.Points) | Where-Object { @($sp.Data) -contains $_ -and $prs -notcontains [int](([string]$_ -split '\.')[0]) })
            $ri = Sort-TrackKeys @(@($sp.Risk) | Where-Object { $prs -notcontains [int](([string]$_ -split '\.')[0]) })
            $fe = ''
            if ($ri.Count -gt 0) { $fe = ((T "Fin d'écriture : placée dans un espace vide sur {0} piste(s) ({1}) ; à l'index sur {2} piste(s) dont l'index tombe dans des données ({3}).") -f "$($pl.Count)", "$(Format-TrackList $pl)", "$($ri.Count)", "$(Format-TrackList $ri)") }
            elseif ($pl.Count -gt 0) { $fe = ((T "Fin d'écriture : placée dans un espace vide sur {0} piste(s) ({1}).") -f "$($pl.Count)", "$(Format-TrackList $pl)") }
            if ($fe) { $L.Add($fe + (Get-RestoreUncheckedText $r @(@($pl) + @($ri)))) }
        } else {
            $da = Sort-TrackKeys @(@($r.Read.Splice.Data) | Where-Object { $prs -notcontains [int](([string]$_ -split '\.')[0]) })
            if ($da.Count -gt 0) { $L.Add(((T "Fin d'écriture : à l'index sur {0} piste(s) dont l'index tombe dans des données ({1}).") -f "$($da.Count)", "$(Format-TrackList $da)") + (Get-RestoreUncheckedText $r $da)) }
        }
    }
    if ($r.Level) { $L.Add(((T "Niveau      : {0}") -f "$($r.Level.Report)")) }
    if ($r.Preserved -and @($r.Preserved).Count -gt 0) { $L.Add(((T "Préservés   : cylindres {0}, non réécrits sur la disquette identique à l'original") -f "$(Format-CylList @($r.Preserved))")) }
    $rr = $script:RestoreRules
    # 12.10 (relecture de la RC) : ligne « Regles » d apres la decision de cette restauration : celle de l ecriture
    # (Start-RestoreWrite : $r.Plan), sinon, avant l ecriture, celle du lancement refaite avec le format connu a cet instant
    # (Get-RestorePlan, lecteur cible du lancement : detection faite ou relance en copie de flux comprises). Copie de flux :
    # lecture sans nouvel essai, ni precompensation, ni verification gw, ni calibration, ni mesure, ni relecture finale ;
    # lecteur cible : courbe croisee telle quelle, relecture par le lecteur de la restauration ; refus de l ecriture pour le
    # lecteur cible ; haute densite : ni calibration, ni mesure, ni controle des pistes. Avant : regles de la copie secteur
    # double densite sans lecteur cible pour toute restauration
    $pk = [string]$r.Plan
    # 12.10 (relecture de la RC, fix1) : decision refaite avant l ecriture ($pp) : un refus n a pas eu lieu, ligne
    # conditionnelle (« non atteinte », elle serait refusee) d apres sa nature (Ti.BlockKind) ; avant : « refusee, rien n a
    # ete ecrit » pour une restauration arretee plus tot (lecture, changement de disquette)
    $pp = $null
    if (-not $pk) { $pp = Get-RestorePlan ([string]$r.Drive) ([string]$r.TgtChoice) $(if ($r.Mode -eq 'flux') { '' } elseif ($r.Mode -eq 'sector') { [string]$r.Fmt } else { 'auto' }); $pk = [string]$pp.Kind }
    $rtg = if ($r.Target) { [string]$r.Target } else { [string]$r.TgtChoice }
    # 12.15 rc2 (A2, texte 4.e) : contenu de chaque piste compare a celui de l original (ContentCheckOn, 040)
    # Cloture de l etape 4 : seulement quand la comparaison a ete faite (LastCheck.Cmp sans raison d echec)
    $cmpR = [bool]($script:LastCheck -and $script:LastCheck.Cmp -and -not $script:LastCheck.Cmp.Why)
    # 12.15 rc3 : une piste de la copie non comparee (non formatee comprise) : « contenu des pistes comparables »
    $cmpAll = $true
    if ($cmpR) { $cm = $script:LastCheck.Cmp; foreach ($k in @(@($cm.Excl.Keys) + @($cm.Skip.Keys))) { if (-not $cm.Done.ContainsKey([string]$k) -and -not $cm.Slip.ContainsKey([string]$k)) { $cmpAll = $false } }; if (@(@($cm.Lost) | Where-Object { $_ }).Count -gt 0) { $cmpAll = $false } }
    if ($pk -eq 'flux' -and $regR) {
        # 12.15 rc3 : memes trois fins que la copie exacte (comparaison faite sur une partie des pistes, sur toutes, non faite)
        $cx = if ($script:ContentCheckOn -and $cmpR -and -not $cmpAll) { (T "contenu des pistes comparables comparé à celui de l'original, autour de l'index compris ; pas de décodage des secteurs") }
              elseif ($script:ContentCheckOn -and $cmpR) { (T "contenu de chaque piste comparé à celui de l'original, autour de l'index compris ; pas de décodage des secteurs") }
              else { (T 'pas de comparaison secteur par secteur') }
        $hp = if ($rgi) { [bool]$rgi.Prec } else { [bool](Test-RegularCurve ([string]$r.Drive)) }
        $rl = (T "Règles      : lecture {0} tours ; flux régularisé par l'application (intervalles ramenés à leur longueur exacte), {2}, sauf les pistes protégées ou irrégulières, recopiées telles quelles ; ni vérification gw, ni calibration du lecteur, ni mesure de la destination ; écriture tête par tête, effacement avant l'écriture ; contrôle de toutes les pistes, {1} passes de réécriture au plus ; {3}.") -f "$($rr.ReadRevs)", "$($rr.RepairPasses)", (Get-RegularPrecText ([string]$r.Drive) $hp), "$cx"
    }
    elseif ($pk -eq 'flux' -and $script:ContentCheckOn -and $cmpR -and -not $cmpAll) { $rl = (T "Règles      : lecture {0} tours ; copie exacte du flux, écrite telle quelle par gw (ni précompensation, ni vérification gw), sans calibration du lecteur ni mesure de la destination ; écriture tête par tête, effacement avant l'écriture ; contrôle de toutes les pistes, {1} passes de réécriture au plus ; contenu des pistes comparables comparé à celui de l'original, autour de l'index compris ; pas de décodage des secteurs.") -f "$($rr.ReadRevs)", "$($rr.RepairPasses)" }
    elseif ($pk -eq 'flux' -and $script:ContentCheckOn -and $cmpR) { $rl = (T "Règles      : lecture {0} tours ; copie exacte du flux, écrite telle quelle par gw (ni précompensation, ni vérification gw), sans calibration du lecteur ni mesure de la destination ; écriture tête par tête, effacement avant l'écriture ; contrôle de toutes les pistes, {1} passes de réécriture au plus ; contenu de chaque piste comparé à celui de l'original, autour de l'index compris ; pas de décodage des secteurs.") -f "$($rr.ReadRevs)", "$($rr.RepairPasses)" }
    elseif ($pk -eq 'flux') { $rl = (T "Règles      : lecture {0} tours ; copie exacte du flux, écrite telle quelle par gw (ni précompensation, ni vérification gw), sans calibration du lecteur ni mesure de la destination ; écriture tête par tête, effacement avant l'écriture ; contrôle de toutes les pistes, {1} passes de réécriture au plus ; pas de comparaison secteur par secteur.") -f "$($rr.ReadRevs)", "$($rr.RepairPasses)" }
    elseif ($pk -eq 'target') { $rl = (T "Règles      : lecture {0} tours, {1} essais x {2} séries ; écriture tête par tête par le lecteur {5} avec la courbe croisée {5} → {6} et, si le lecteur {5} a sa courbe, son facteur de marque, sans calibration ni mesure de la destination, effacement avant l'écriture, vérification gw, {3} essais par piste ; contrôle de toutes les pistes, {4} passes de réécriture au plus ; relecture finale par le lecteur {5} sans nouvel essai.") -f "$($rr.ReadRevs)", "$($rr.ReadRetries)", "$($rr.SeekRetries + 1)", "$($rr.WriteRetries)", "$($rr.RepairPasses)", "$($r.Drive)", "$rtg" }
    elseif ($pk -eq 'refused' -and $pp -and $pp.Ti.BlockKind -eq 'hd') { $rl = (T "Règles      : lecture {0} tours, {1} essais x {2} séries ; écriture pour le lecteur cible {3} non atteinte (elle serait refusée en haute densité : la calibration croisée n'existe qu'en double densité).") -f "$($rr.ReadRevs)", "$($rr.ReadRetries)", "$($rr.SeekRetries + 1)", "$rtg" }
    elseif ($pk -eq 'refused' -and $pp) { $rl = (T "Règles      : lecture {0} tours, {1} essais x {2} séries ; écriture pour le lecteur cible {3} non atteinte (elle serait refusée sans courbe croisée standard {4} → {3}).") -f "$($rr.ReadRevs)", "$($rr.ReadRetries)", "$($rr.SeekRetries + 1)", "$rtg", "$($r.Drive)" }
    elseif ($pk -eq 'refused') { $rl = (T "Règles      : lecture {0} tours, {1} essais x {2} séries ; écriture pour le lecteur cible {3} refusée, rien n'a été écrit.") -f "$($rr.ReadRevs)", "$($rr.ReadRetries)", "$($rr.SeekRetries + 1)", "$rtg" }
    elseif ($pk -eq 'hd') { $rl = (T "Règles      : lecture {0} tours, {1} essais x {2} séries ; écriture tête par tête avec la courbe haute densité existante du lecteur, sinon le profil d'origine, sans calibration ni mesure de la destination (jamais en haute densité), pré-effacement de chaque piste, vérification gw, {3} essais par piste ; pas de contrôle des pistes (non applicable à la haute densité) ; relecture finale sans nouvel essai.") -f "$($rr.ReadRevs)", "$($rr.ReadRetries)", "$($rr.SeekRetries + 1)", "$($rr.WriteRetries)" }
    # 12.10 (relecture de la RC) : copie secteur, liste « Mesure » a « complete, au motif » : mesure complete de la
    # destination (Get-LevelBeforeWriteKind ; liste figee pendant la restauration, onglets verrouilles : Set-RsLock)
    elseif ((Get-LevelBeforeWriteKind 'slow' $true $false) -eq 'complete') { $rl = (T "Règles      : lecture {0} tours, {1} essais x {2} séries ; destination mesurée avant l'écriture quand c'est possible (mesure complète de cette disquette, liste « Mesure » de l'onglet Écriture) ; écriture tête par tête, calibration existante conservée (calibration par tête en test fin si aucune n'existe), effacement avant l'écriture (haute fréquence en double densité, pré-effacement en haute densité), vérification gw, {3} essais par piste ; contrôle de toutes les pistes, {4} passes de réécriture au plus ; relecture finale sans nouvel essai.") -f "$($rr.ReadRevs)", "$($rr.ReadRetries)", "$($rr.SeekRetries + 1)", "$($rr.WriteRetries)", "$($rr.RepairPasses)" }
    else { $rl = (T "Règles      : lecture {0} tours, {1} essais x {2} séries ; destination mesurée avant l'écriture quand c'est possible (calibration rapide) ; écriture tête par tête, calibration existante conservée (calibration par tête en test fin si aucune n'existe), effacement avant l'écriture (haute fréquence en double densité, pré-effacement en haute densité), vérification gw, {3} essais par piste ; contrôle de toutes les pistes, {4} passes de réécriture au plus ; relecture finale sans nouvel essai.") -f "$($rr.ReadRevs)", "$($rr.ReadRetries)", "$($rr.SeekRetries + 1)", "$($rr.WriteRetries)", "$($rr.RepairPasses)" }
    $L.Add($rl)
    $L.Add('')
    $L.Add((T 'Étapes :'))
    $marks = @{ pending = '[ ]'; run = '[>]'; ok = '[OK]'; fail = '[ECHEC]'; skip = '[-]'; warn = '[!]' }
    for ($i = 0; $i -lt $script:RsStepNames.Count; $i++) {
        $s = if ($r.Steps.ContainsKey($i)) { $r.Steps[$i] } else { @{ State = 'pending'; Detail = '' } }
        $L.Add(("  {0,-7} {1}{2}" -f $marks[$s.State], $script:RsStepNames[$i], $(if ($s.Detail) { (T ' : ') + $s.Detail } else { '' })))
    }
    if ($script:LastCheck) { $L.Add(''); $L.Add($script:LastCheck.Text) }
    $L.Add('')
    $L.Add(((T "Verdict     : {0}") -f "$verdict"))
    # Echec avant la fin de la detection (format pas encore connu) : rapport sous le nom de la restauration, sans ecrasement
    if (-not $r.Report) { $r.Report = $(if ($r.Stem) { $r.Stem } else { Get-RestoreStem $r.Dir $r.Name }) + ' - ' + (T 'rapport') + '.txt' }
    try { [System.IO.File]::WriteAllLines($r.Report, $L, (New-Object System.Text.UTF8Encoding($true))); Append-Log ((T "Rapport     : {0}") -f "$($r.Report)") }
    catch { Append-Log ((T "Rapport non enregistré : {0}") -f "$($_.Exception.Message)") }
}

function Show-RestoreResult([bool]$ok, [string]$text, [string]$icon = '') {
    # 12.8 (lot 3b) : icone d etat de 48 px dans la marge gauche du verdict : h0 reussie, h1 reussie avec reserve, h2 echouee
    $script:RsResultIcon = $(if ($icon) { $icon } elseif ($ok) { 'h0' } else { 'h2' })
    $lblRsResult.Text = $text
    # 12.8 (FIX3) : reussie avec reserve (h1) : teinte « stop » de frmClean et encre Theme.WarnInk (4,84:1), comme l icone h1
    # de la carte et de l onglet Ecriture, et non le vert de la reussite
    $warnRes = ($ok -and $script:RsResultIcon -eq 'h1')
    $lblRsResult.BackColor = if ($warnRes) { [System.Drawing.Color]::FromArgb(253, 243, 228) } elseif ($ok) { [System.Drawing.Color]::FromArgb(222, 244, 228) } else { [System.Drawing.Color]::FromArgb(252, 226, 224) }
    $lblRsResult.ForeColor = if ($warnRes) { $script:Theme.WarnInk } elseif ($ok) { [System.Drawing.Color]::FromArgb(20, 90, 45) } else { [System.Drawing.Color]::FromArgb(140, 30, 25) }
    $pnlRsWait.Visible = $false; $lblRsNow.Text = ''
    $lblRsResult.Visible = $true; $lblRsResult.BringToFront(); $lblRsRules.Visible = $false
    $tabRs.ScrollControlIntoView($lblRsResult)
}

function Get-RestoreUncheckedText($r, $keys) {
    # 12.15 rc2 (etape 5, reste de l etape 4) : fin de la ligne « Fin d ecriture » du rapport : pistes dont l index tombe
    # dans des donnees ($keys) que le controle n a pas comparees a l original a travers l index (LastCheck.Cmp : pas de
    # Slip ; cloture de l etape 5 : meme comparees sur le tour entier, Done, dont la zone de l index est ecartee, comme le
    # compte de l ecran de fin, Finish-Restore ; pistes ignorees, Rep.Ignore, comprises), pistes non formatees et sans signal de
    # l original hors compte. '' quand la comparaison n a pas ete faite (ligne « Regles » qui ne la promet pas) ou quand
    # toutes ont ete comparees
    $c = $null; if ($script:LastCheck) { $c = $script:LastCheck.Cmp }
    if (-not $c -or $c.Why) { return '' }
    $hid = @{}
    if ($r -and $r.Read) { foreach ($h in @($r.Read.UnfKeys, $r.Read.NoSigKeys)) { if ($h) { foreach ($k in @($h.Keys)) { $hid[[string]$k] = $true } } } }
    $nc = Sort-TrackKeys @(@($keys) | ForEach-Object { [string]$_ } | Where-Object { $_ -and -not $hid.ContainsKey($_) -and -not ($c.Slip -and $c.Slip.ContainsKey($_)) } | Select-Object -Unique)
    if (@($nc).Count -eq 0) { return '' }
    return ' ' + ((T "Non contrôlées à travers l'index : {0} de ces piste(s) ({1}), ignorées ou non comparables autour de l'index : le contrôle ne les a pas comparées à l'original à cet endroit.") -f "$(@($nc).Count)", "$(Format-TrackList @($nc))")
}

function Get-RestoreWeakOrigin($r, $weakKeys, $chk = $null) {
    # 12.15 rc2 (B2) : pistes de la copie restees faibles ($weakKeys) alors que l original y etait deja irregulier et que
    # leur contenu est celui de l original : une autre disquette de destination n y changerait probablement rien. Original
    # irregulier : piste a zones de vitesse decalee (ZoneKeys), au raccord du duplicateur (JoinKeys) ou a surveiller (Lv 1).
    # Etape 5 (reste de l etape 4) : branches « hors norme » (OverKeys) et « critique » (Lv >= 2) retirees :
    # ces pistes sont dans Rep.Ignore (Set-RestoreRepRules), donc jamais faibles au controle (Invoke-WriteCheckAnalysis,
    # 170), sauf, 12.15 rc3, une piste hors norme au contenu different, absente ou illisible ; une telle cle passee ici tombe
    # dans Other. Relecture de la rc3 : piste au jitter deja eleve sur l original (JitKeys) mais regularisee (FluxWrite.Reg) :
    # le flux ecrit ne porte plus ce jitter (Set-RestoreRepRules), ni « a surveiller » ni le raccord n excusent plus la
    # copie ; l excuse reste pour ses erreurs seules, ou pour un raccord sans jitter eleve. Contenu confirme a la derniere mesure ($chk, sinon LastCheck) : piste a zones,
    # son verdict de zone (Zones[k].Ok) ; autre piste, (a) et (b) sans bloc different (Cmp.Done, Cmp.Slip). Rend
    # @{ Same (pistes ainsi confirmees) ; Other (les autres) ; Why (cle -> etat de l original, texte) }
    if ($null -eq $chk) { $chk = $script:LastCheck }
    $res = @{ Same = @(); Other = @(); Why = @{} }
    $rd = $null; if ($r) { $rd = $r.Read }
    $cmp = $null; if ($chk) { $cmp = $chk.Cmp }
    $rgK = @(); if ($script:FluxWrite -and $script:FluxWrite.Regular) { $rgK = @($script:FluxWrite.Reg | ForEach-Object { [string]$_ }) }
    foreach ($k0 in @($weakKeys)) {
        $k = [string]$k0
        if (-not $k) { continue }
        $why = ''; $zk = $false
        if ($rd) {
            $rj = [bool]($rgK -contains $k -and $rd.JitKeys -and $rd.JitKeys.ContainsKey($k))
            if ($rd.ZoneKeys -and $rd.ZoneKeys.ContainsKey($k)) { $why = (T 'zones de vitesse décalée'); $zk = $true }
            elseif (-not $rj -and $rd.JoinKeys -and $rd.JoinKeys.ContainsKey($k)) { $why = (T "raccord d'écriture près de l'index") }
            elseif ($chk -and @($chk.SrcLim) -contains $k) { $why = (T 'jitter déjà élevé, limite de la source') }   # 12.15 rc3
            elseif ($rd.Lv -and $rd.Lv.ContainsKey($k) -and [int]$rd.Lv[$k] -eq 1 -and -not ($rd.OverKeys -and $rd.OverKeys.ContainsKey($k)) -and -not $rj) { $why = (T 'à surveiller') }
        }
        $same = $false
        if ($why) {
            if ($zk) { $same = [bool]($chk -and $chk.Zones -and $chk.Zones.ContainsKey($k) -and $chk.Zones[$k].Ok) }
            elseif ($cmp -and -not $cmp.Why) { $same = [bool]($cmp.Done.ContainsKey($k) -and [int]$cmp.Done[$k] -eq 0 -and $cmp.Slip.ContainsKey($k) -and [int]$cmp.Slip[$k] -eq 0) }
        }
        if ($same) { $res.Same += $k; $res.Why[$k] = $why } else { $res.Other += $k }
    }
    return $res
}

function Finish-Restore {
    $r = $script:Restore
    if (-not $r) { return }
    $chk = $script:LastCheck
    $reasons = @()
    # 12.15 rc2 : ordre des verdicts d une copie de flux : echec (contenu different de l original, A3 ; piste encore faible,
    # hors cas B2) > « a verifier » (pistes a risque que la comparaison a travers l index n a pas confirmees, A2 ; pistes
    # faibles au meme contenu que l original deja irregulier, B2 cas A) > « reussie avec reserve » (B1, protection) > reussie
    $cmp = $null; if ($chk -and $r.Mode -eq 'flux') { $cmp = $chk.Cmp }
    $wo = $null; $caseA = $false
    if ($chk -and -not $chk.Ok) {
        if ($r.Mode -eq 'flux' -and $chk.WeakEnd -and @($chk.Weak).Count -gt 0) {
            $wo = Get-RestoreWeakOrigin $r @($chk.Weak) $chk
            if (@($wo.Other).Count -eq 0) { $caseA = $true } else { $reasons += $chk.Short }
        } else { $reasons += $chk.Short }
    }
    if ($wo) { foreach ($k in @($wo.Same)) { Append-Log ((T "Restauration : piste {0} : contenu identique à l'original ; l'original y était déjà irrégulier ({1}).") -f "$k", "$($wo.Why[$k])") } }
    if ($r.Mode -eq 'sector' -and -not ($r.Cmp -and $r.Cmp.Ok)) { $reasons += $(if ($r.Cmp) { $r.Cmp.Text } else { (T 'comparaison non faite') }) }
    $ok = ($reasons.Count -eq 0)
    $unc = @()
    if ($ok -and $r.Mode -eq 'flux' -and @($r.SpliceWarn).Count -gt 0) {
        $unc = Sort-TrackKeys @(@($r.SpliceWarn) | Where-Object { -not ($cmp -and -not $cmp.Why -and $cmp.Slip.ContainsKey([string]$_)) })
    }
    $toCheck = ($ok -and ($caseA -or $unc.Count -gt 0))
    # 12.15 rc3 : un seul etat pour un meme resultat : verdict « a verifier », etape du controle en avertissement (pistes
    # faibles au contenu de l original : Start-RestoreCompare l avait mise en echec) et barre d etat (Close-Restore)
    $r.ToCheck = [bool]$toCheck
    if ($ok -and $caseA) { Set-RsStep 6 'warn' $chk.Short }
    if ($ok) {
        $verdict = (T 'RESTAURATION RÉUSSIE')
        # Pistes instables reellement reecrites (un tour fige) et pistes instables preservees (cylindres non reecrits)
        $pres = @{}; foreach ($c in @($r.Preserved)) { if ($null -ne $c) { $pres[[int]$c] = $true } }
        $weakAll = if ($r.Read -and $r.Read.WeakKeys) { @($r.Read.WeakKeys.Keys) } else { @() }
        $nWeak = @($weakAll | Where-Object { -not $pres.ContainsKey([int](([string]$_ -split '\.')[0])) }).Count
        $nKept = $weakAll.Count - $nWeak
        $nPres = $pres.Count
        if ($nWeak -gt 0 -or $nPres -gt 0) { $verdict += (T ' (avec réserve : protection non reproductible)') }
        # 12.15 rc2 (B1) : pistes a zones de vitesse decalee reproduites (controle : Set-RepZoneVerdicts, 170) : reussie avec
        # reserve, la protection n est pas verifiee. Ordre avec les autres verdicts (contenu, pistes sans point) : etape 4
        $nZone = 0
        if ($chk -and $chk.Zones) { $nZone = @($chk.Zones.Keys | Where-Object { $chk.Zones[$_].Ok }).Count }
        if ($nZone -gt 0 -and $nWeak -eq 0 -and $nPres -eq 0) { $verdict += (T ' (avec réserve : protection reproduite, non vérifiée)') }
        if ($toCheck) { $verdict = (T 'RESTAURATION TERMINÉE, À VÉRIFIER') }
        $detail = if ($r.Mode -eq 'sector' -and -not $chk) { (T 'La copie a été écrite tête par tête et elle est identique à l''original, secteur par secteur. Le contrôle des pistes ne s''applique pas à ce format (haute densité).') }
                  elseif ($r.Mode -eq 'sector') { (T 'La copie a été écrite tête par tête, toutes ses pistes sont saines et elle est identique à l''original, secteur par secteur.') }
                  else { Get-RestoreFluxDetail $r $cmp $wo $caseA $unc $chk }
        if ($nWeak -gt 0) { $detail += ((T " Attention : {0} piste(s) de l'original non reproductible(s) (zone instable, protection contre la copie probable) : la copie n'en a reçu qu'un tour figé et risque de ne pas fonctionner.") -f "$nWeak") }
        if ($nKept -gt 0) { $detail += ((T " {0} piste(s) non reproductible(s) de l'original préservée(s), non réécrite(s) : protection d'origine intacte.") -f "$nKept") }
        if ($nPres -gt 0) { $detail += ((T " Cylindres {0} ni réécrits ni contrôlés (disquette reconnue comme l'original) : s'il s'agissait d'une copie, elle est incomplète ; effacez-la puis relancez la restauration.") -f "$(Format-CylList @($pres.Keys | Sort-Object))") }
        # 12.15 rc2 (etape 5, reste de l etape 4) : copie de flux : le texte de Get-RestoreFluxDetail conseille deja
        # d essayer la copie sur la machine d origine ; conseil dit une seule fois
        if ($nZone -gt 0 -and $r.Mode -eq 'flux') { $detail += ((T " {0} piste(s) à zones de vitesse décalée (protection contre la copie probable) : la copie reproduit ces zones, mesurées par le lecteur {1}. L'application ne peut pas vérifier que la protection fonctionnera.") -f "$nZone", "$($r.Drive)") }
        elseif ($nZone -gt 0) { $detail += ((T " {0} piste(s) à zones de vitesse décalée (protection contre la copie probable) : la copie reproduit ces zones, mesurées par le lecteur {1}. L'application ne peut pas vérifier que la protection fonctionnera : essayez la copie sur la machine d'origine.") -f "$nZone", "$($r.Drive)") }
    } else {
        # 12.15 rc3 : pistes a la limite de la source (LastCheck.SrcLim) : jamais le conseil d une autre disquette
        $lmK = @(); if ($r.Mode -eq 'flux' -and $chk) { $lmK = @(@($chk.SrcLim) | Where-Object { $_ } | ForEach-Object { [string]$_ }) }
        $verdict = (T 'RESTAURATION ÉCHOUÉE') + (T ' : ') + ($reasons -join (T ' ; '))
        $detail = (T 'Essayez une autre disquette de destination ; si le problème persiste, nettoyez les têtes du lecteur. Le détail est dans le rapport.')
        # Cloture de l etape 4 (A3) : echec du seul fait de pistes decalees pres de l index ((b) seule, sans point de fin
        # d ecriture) : une autre disquette n y change rien
        if ($cmp -and -not $cmp.Why -and @($cmp.Diff).Count -gt 0 -and -not ($r.Mode -eq 'sector')) {
            $pts = @(); if ($script:FluxWrite) { $spv = Get-RestoreSpliceView $r; if ($spv) { $pts = @($spv.Points) } }   # 12.15 rc2 (etape 5) : points ecrits
            $sl = @(@($cmp.Diff) | Where-Object { $cmp.Slip.ContainsKey([string]$_) -and [int]$cmp.Slip[[string]$_] -gt 0 -and -not ($cmp.Done.ContainsKey([string]$_) -and [int]$cmp.Done[[string]$_] -gt 0) -and $pts -notcontains [string]$_ })
            $oth = @(@($chk.Weak) | Where-Object { @($cmp.Diff) -notcontains [string]$_ -and $lmK -notcontains [string]$_ })
            if ($sl.Count -eq @($cmp.Diff).Count -and $oth.Count -eq 0) {
                $sls = Sort-TrackKeys $sl
                $detail = ((T "Les données de {0} piste(s) ({1}) sont décalées près de l'index par rapport à l'original : l'écriture y finit à l'index, au milieu des données, et la vitesse du lecteur diffère de celle de l'original. Une autre disquette de destination n'y changerait rien.") -f "$($sls.Count)", "$(Format-TrackList $sls)") + (T ' Le détail est dans le rapport.')
            } elseif ($sl.Count -gt 0) {
                # Cloture de l etape 5 : pistes seulement decalees ET autres pistes differentes ou faibles : chaque raison a
                # sa phrase (le conseil d une autre disquette ne vaut que pour les autres pistes)
                $sls = Sort-TrackKeys $sl
                $rv = Sort-TrackKeys @(@(@($cmp.Diff) | ForEach-Object { [string]$_ } | Where-Object { $sl -notcontains $_ }) + @(@($oth) | ForEach-Object { [string]$_ }) | Select-Object -Unique)
                $detail = ((T "Les données de {0} piste(s) ({1}) sont décalées près de l'index par rapport à l'original : l'écriture y finit à l'index, au milieu des données, et la vitesse du lecteur diffère de celle de l'original. Une autre disquette de destination n'y changerait rien.") -f "$($sls.Count)", "$(Format-TrackList $sls)") + ' ' + ((T "Pistes à revoir : {0} : essayez une autre disquette de destination ; si le problème persiste, nettoyez les têtes du lecteur.") -f "$(Format-TrackList $rv)") + (T ' Le détail est dans le rapport.')
            }
        }
        # 12.15 rc3 : copie ecrite sans point de fin d ecriture parce que le reglage fluxSplice est decoche : pistes au contenu
        # decale ou different dont l ecriture finit dans des donnees alors que le plan de l original (Read.Splice) y avait un
        # espace vide sur : le conseil est de cocher le reglage. Les autres pistes gardent leur phrase. Cloture : piste
        # comparee a travers l index sans ecart (Slip a 0) : sa difference est ailleurs, la fin d ecriture n est pas en cause :
        # avec les pistes a revoir
        $fx = @()
        if ($r.Mode -eq 'flux' -and -not $script:FluxSpliceOn -and -not $r.FakeIndex -and $cmp -and -not $cmp.Why -and $r.Read -and $r.Read.Splice -and -not (Get-RestoreSpliceView $r)) {
            $fx = @(@($cmp.Diff) | ForEach-Object { [string]$_ } | Where-Object { @($r.Read.Splice.Data) -contains $_ -and @($r.Read.Splice.Points) -contains $_ -and -not ($cmp.Slip.ContainsKey($_) -and [int]$cmp.Slip[$_] -eq 0) })
        }
        if ($fx.Count -gt 0) {
            $fxs = Sort-TrackKeys $fx
            $p = @((T "{0} piste(s) ({1}) ont un contenu décalé ou différent de l'original, et leur écriture finit à l'index, au milieu des données. Une autre disquette de destination n'y changerait probablement rien : cochez « Placer la fin de l'écriture d'une copie de flux dans un espace vide » dans la page « Paramètres », puis relancez la restauration.") -f "$($fxs.Count)", "$(Format-TrackList $fxs)")
            $slN = @($sl | ForEach-Object { [string]$_ } | Where-Object { $fx -notcontains $_ })
            if ($slN.Count -gt 0) { $sls = Sort-TrackKeys $slN; $p += ((T "Les données de {0} piste(s) ({1}) sont décalées près de l'index par rapport à l'original : l'écriture y finit à l'index, au milieu des données, et la vitesse du lecteur diffère de celle de l'original. Une autre disquette de destination n'y changerait rien.") -f "$($sls.Count)", "$(Format-TrackList $sls)") }
            $sam = @(); if ($wo) { $sam = @(@($wo.Same) | ForEach-Object { [string]$_ }) }
            if ($sam.Count -gt 0) { $p += ((T "Pistes au même contenu que l'original, déjà irrégulières sur l'original : {0}.") -f "$(Format-TrackList (Sort-TrackKeys $sam))") }
            $rv = @(@(@($cmp.Diff) + @($oth)) | ForEach-Object { [string]$_ } | Where-Object { $_ -and $fx -notcontains $_ -and $slN -notcontains $_ -and $sam -notcontains $_ } | Select-Object -Unique)
            if ($rv.Count -gt 0) { $p += ((T "Pistes à revoir : {0} : essayez une autre disquette de destination ; si le problème persiste, nettoyez les têtes du lecteur.") -f "$(Format-TrackList (Sort-TrackKeys $rv))") }
            $detail = ($p -join ' ') + (T ' Le détail est dans le rapport.')
        }
        # 12.15 rc2 (B2, cas B) : une partie des pistes faibles a le contenu de l original deja irregulier
        elseif ($wo -and @($wo.Same).Count -gt 0) {
            $wsS = Sort-TrackKeys @($wo.Same); $wsO = Sort-TrackKeys @(@($wo.Other) | Where-Object { $lmK -notcontains [string]$_ })
            $detail = ((T "Pistes au même contenu que l'original, déjà irrégulières sur l'original : {0}. Pistes à revoir : {1} : essayez une autre disquette de destination ; si le problème persiste, nettoyez les têtes du lecteur.") -f "$(Format-TrackList $wsS)", "$(Format-TrackList $wsO)") + (T ' Le détail est dans le rapport.')
        }
    }
    if (-not $ok -and $lmK.Count -gt 0) {
        $lmT = (T "{0} piste(s) ({1}) sont à la limite de la source : leur jitter était déjà élevé à la lecture de l'original. Une autre disquette de destination n'y changerait probablement rien ; relire l'original, têtes nettoyées, peut donner une meilleure copie.") -f "$($lmK.Count)", "$(Format-TrackList $lmK)"
        if ($wo -and @(@($wo.Other) | Where-Object { $lmK -notcontains [string]$_ }).Count -eq 0) { $detail = $lmT + (T ' Le détail est dans le rapport.') } else { $detail += ' ' + $lmT }
    }
    # 12.15 rc3 (A3) : echec : pistes non comparees a l original dites aussi (reussie ou a verifier : Get-RestoreFluxDetail)
    if (-not $ok -and $r.Mode -eq 'flux') { $detail += (Get-RestoreNotComparedText $r $chk) }
    # 12.15 rc3 : flux regularise : dit a l ecran de fin, reussite ou echec
    $rgi = if ($r.Mode -eq 'flux') { Get-RestoreRegularInfo $r } else { $null }
    if ($rgi) { $detail += ' ' + ((T "Avant l'écriture, l'application a régularisé {0} piste(s), {2}, et recopié {1} piste(s) telles quelles.") -f "$($rgi.N)", "$($rgi.Raw)", "$($rgi.Text)") }
    Append-Log $verdict
    Write-RestoreReport $ok $verdict
    Show-RestoreResult $ok ($verdict + "`n`n" + $detail) $(if ($ok -and ($toCheck -or $nWeak -gt 0 -or $nPres -gt 0 -or $nZone -gt 0)) { 'h1' } else { '' })
    Close-Restore
}

function Get-RestoreNotComparedText($r, $chk, $skip = @()) {
    # 12.15 rc3 (A3) : ecran de fin d une copie de flux : pistes formatees de l original que le controle n a pas comparees a
    # l original, citees (LastCheck.Cmp : Excl ou Skip, ni Done ni Slip), sans celles de $skip, deja citees ; non formatees et
    # sans signal hors compte. Cloture : pistes hors norme differentes seulement pres des endroits irreguliers de l original
    # (Cmp.Near) : dites avec cette reserve ; comparaison non faite pour toute la copie et pistes hors norme non comptees
    # (LastCheck.Uncmp) : c est la copie entiere qui n est pas comparee. '' : rien a dire
    if (-not $chk) { return '' }
    $cmp = $chk.Cmp; $hid = @{}
    if ($r -and $r.Read) { foreach ($h in @($r.Read.UnfKeys, $r.Read.NoSigKeys)) { if ($h) { foreach ($k in @($h.Keys)) { $hid[[string]$k] = $true } } } }
    foreach ($k in @($skip)) { if ($k) { $hid[[string]$k] = $true } }
    $l = @(); $nr = ''
    if (-not $cmp -or $cmp.Why) {
        if (@($chk.Uncmp | Where-Object { $_ }).Count -eq 0) { return '' }
        return ' ' + (T "Le contenu de la copie n'a pas été comparé à celui de l'original : un décalage n'y serait pas vu.")
    }
    $nk = @(@($cmp.Near) | Where-Object { $_ -and -not $hid.ContainsKey([string]$_) })
    if ($nk.Count -gt 0) { $nr = ' ' + ((T "Sur {0} piste(s) déjà irrégulière(s) sur l'original ({1}), la copie diffère de l'original près des endroits irréguliers de celui-ci : une vraie différence n'y serait pas distinguée. Le reste de ces pistes a le contenu de l'original.") -f "$($nk.Count)", "$(Format-TrackList (Sort-TrackKeys $nk))") }
    $l = @(@(@($cmp.Excl.Keys) + @($cmp.Skip.Keys)) | Where-Object { $_ -and -not $cmp.Done.ContainsKey([string]$_) -and -not $cmp.Slip.ContainsKey([string]$_) })
    $l = @($l | ForEach-Object { [string]$_ } | Where-Object { -not $hid.ContainsKey($_) } | Select-Object -Unique)
    if ($l.Count -eq 0) { return $nr }
    return $nr + ' ' + ((T "{0} piste(s) protégée(s), instable(s) ou sans repère commun n'ont pas pu être comparée(s) à l'original ({1}) : un décalage n'y serait pas vu.") -f "$($l.Count)", "$(Format-TrackList (Sort-TrackKeys $l))")
}

function Get-RestoreNotCountedText($r, $chk, $skip = @()) {
    # 12.15 rc3 (cloture) : ecran de fin d une copie de flux : pistes que le bilan et le rapport ne comptent pas parmi les
    # saines (LastCheck.NotCnt : deja irregulieres sur l original ; Uncmp quand la copie n est pas comparee) et que l ecran ne
    # cite pas encore (celles de $skip, et les non comparees de Get-RestoreNotComparedText) ; non formatees et sans signal
    # hors compte. '' : aucune
    if (-not $chk) { return '' }
    $cmp = $chk.Cmp; $hid = @{}; $l = @($chk.NotCnt)
    if ($r -and $r.Read) { foreach ($h in @($r.Read.UnfKeys, $r.Read.NoSigKeys)) { if ($h) { foreach ($k in @($h.Keys)) { $hid[[string]$k] = $true } } } }
    foreach ($k in @($skip)) { if ($k) { $hid[[string]$k] = $true } }
    if ($cmp -and -not $cmp.Why) { foreach ($k in @(@($cmp.Excl.Keys) + @($cmp.Skip.Keys))) { if ($k -and -not $cmp.Done.ContainsKey([string]$k) -and -not $cmp.Slip.ContainsKey([string]$k)) { $hid[[string]$k] = $true } } }
    else { $l += @($chk.Uncmp) }
    $l = @($l | Where-Object { $_ } | ForEach-Object { [string]$_ } | Where-Object { -not $hid.ContainsKey($_) } | Select-Object -Unique)
    if ($l.Count -eq 0) { return '' }
    return ' ' + ((T "{0} piste(s) déjà irrégulière(s) sur l'original ({1}) : non comptée(s) comme saine(s).") -f "$($l.Count)", "$(Format-TrackList (Sort-TrackKeys $l))")
}

function Get-RestoreFluxDetail($r, $cmp, $wo, [bool]$caseA, $unc, $chk = $null) {
    # 12.15 rc2 (A2, A3, B2) : texte de l ecran de fin d une copie de flux reussie ou « a verifier ». Cas A (B2) : pistes
    # faibles au contenu de l original deja irregulier. Pistes a risque non confirmees ($unc, A2 : 4.g). Sinon, contenu
    # compare a l original ($cmp sans raison d echec : 4.f, nombre de pistes comparees et non comparees dit quand des pistes
    # n ont pas ete comparees, non formatees et sans signal hors compte) ; sans comparaison : texte d avant
    # 12.15 rc3 : pistes non comparees citees (Get-RestoreNotComparedText), pistes non comptees comme saines aussi
    # (Get-RestoreNotCountedText) ; « pistes jugees » quand il y en a
    if ($null -eq $chk) { $chk = @{ Cmp = $cmp } }
    $t = ''; $ncT = (Get-RestoreNotComparedText $r $chk $unc) + (Get-RestoreNotCountedText $r $chk $unc)
    if ($caseA -and $wo) {
        $ws = Sort-TrackKeys @($wo.Same)
        # 12.15 rc3 : d abord ce que la comparaison a vu : pistes comparees sans difference (tour entier, ou seulement autour de
        # l index), sans les pistes differentes, non formatees et sans signal ; aucune (pistes jugees par leurs seules zones
        # de vitesse) : phrase absente
        if ($cmp -and -not $cmp.Why) {
            $no = @{}
            if ($r.Read) { foreach ($h in @($r.Read.UnfKeys, $r.Read.NoSigKeys)) { if ($h) { foreach ($k in @($h.Keys)) { $no[[string]$k] = $true } } } }
            foreach ($k in @(@($cmp.Diff) + @($cmp.Near))) { if ($k) { $no[[string]$k] = $true } }
            foreach ($k in @($cmp.Slip.Keys)) { if ([int]$cmp.Slip[$k] -gt 0) { $no[[string]$k] = $true } }
            $cA = @(@($cmp.Done.Keys) | Where-Object { -not $no.ContainsKey([string]$_) }).Count
            $cB = @(@($cmp.Slip.Keys) | Where-Object { -not $no.ContainsKey([string]$_) -and -not $cmp.Done.ContainsKey([string]$_) }).Count
            if ($cA -gt 0 -and $cB -gt 0) { $t = ((T "Le contenu de la copie est celui de l'original sur les {0} piste(s) comparées sur le tour entier ; {1} autre(s) piste(s), comparée(s) seulement autour de l'index, y ont le contenu de l'original.") -f "$cA", "$cB") + ' ' }
            elseif ($cA -gt 0) { $t = ((T "Le contenu de la copie est celui de l'original sur les {0} piste(s) comparées.") -f "$cA") + ' ' }
            elseif ($cB -gt 0) { $t = ((T "{0} piste(s), comparée(s) seulement autour de l'index, y ont le contenu de l'original.") -f "$cB") + ' ' }
        }
        $t += (T "{0} piste(s) reste(nt) faible(s) ({1}) ; l'original y était déjà irrégulier à la lecture. Une autre disquette de destination n'y changerait probablement rien.") -f "$($ws.Count)", "$(Format-TrackList $ws)"
        # 12.15 rc2 (etape 5, reste de l etape 4) : suivi du texte des pistes a risque ($unc), qui donne le conseil : dit une fois
        if (@($unc).Count -eq 0) { $t += ' ' + (T "Essayez la copie sur la machine d'origine.") }
    }
    if (@($unc).Count -gt 0) {
        $u = if ($script:FluxWrite -and (Get-RestoreSpliceView $r)) { (T "Le flux a été recopié, mais {0} piste(s) ({1}) peuvent être décalées près de l'index : Studio n'a pas pu y placer la fin de l'écriture dans un espace vide. Essayez la copie sur la machine d'origine.") -f "$(@($unc).Count)", "$(Format-TrackList @($unc))" }
             else { (T "Le flux a été recopié, mais {0} piste(s) ({1}) peuvent être décalées près de l'index : l'index y tombe au milieu de données et le contrôle n'a pas pu les comparer à l'original. Essayez la copie sur la machine d'origine.") -f "$(@($unc).Count)", "$(Format-TrackList @($unc))" }
        if ($t) { $t += ' ' + $u } else { $t = $u }
    }
    if ($t) { return ($t + $ncT) }
    if ((-not $cmp -or $cmp.Why) -and $ncT) { return (T "Le flux a été recopié et toutes les pistes jugées de la copie sont saines.") + $ncT + ' ' + (T "Studio ne décode pas les secteurs d'une copie de flux : essayez-la sur la machine d'origine.") }
    if (-not $cmp -or $cmp.Why) { return (T 'Le flux a été recopié et toutes les pistes de la copie sont saines. Sans format, la copie n''est pas comparée secteur par secteur : essayez-la sur la machine d''origine.') }
    $hid = @{}
    if ($r.Read) { foreach ($h in @($r.Read.UnfKeys, $r.Read.NoSigKeys)) { if ($h) { foreach ($k in @($h.Keys)) { $hid[[string]$k] = $true } } } }
    foreach ($k in @($cmp.Near)) { if ($k) { $hid[[string]$k] = $true } }   # 12.15 rc3 : dites a part, avec leur reserve ($ncT)
    # 12.15 rc2 (etape 5, reste de l etape 4, texte 4.f) : pistes comparees seulement a travers l index ((b) sans (a) :
    # pistes a zones de l original, Add-ContentSpliceCheck, 170) dites a part des pistes comparees sur le tour entier
    $nA = @(@($cmp.Done.Keys) | Where-Object { -not $hid.ContainsKey([string]$_) }).Count
    $nB = @(@($cmp.Slip.Keys) | Where-Object { -not $hid.ContainsKey([string]$_) -and -not $cmp.Done.ContainsKey([string]$_) }).Count
    if ($nB -gt 0) {
        # 12.15 rc2 (etape 7, reste de l etape 5) : aucune piste comparee sur le tour entier : phrase sans sa premiere moitie
        if ($nA -eq 0 -and $ncT) { $t = (T "Le flux a été recopié. Toutes les pistes jugées de la copie sont saines ; {0} piste(s), comparée(s) seulement autour de l'index, y ont le contenu de l'original.") -f "$nB" }
        elseif ($ncT) { $t = (T "Le flux a été recopié. Toutes les pistes jugées de la copie sont saines et leur contenu est celui de l'original sur les {0} piste(s) comparées à l'original sur le tour entier ; {1} autre(s) piste(s), comparée(s) seulement autour de l'index, y ont le contenu de l'original.") -f "$nA", "$nB" }
        elseif ($nA -eq 0) { $t = (T "Le flux a été recopié. Toutes les pistes de la copie sont saines ; {0} piste(s), comparée(s) seulement autour de l'index, y ont le contenu de l'original.") -f "$nB" }
        else { $t = (T "Le flux a été recopié. Toutes les pistes de la copie sont saines et leur contenu est celui de l'original sur les {0} piste(s) comparées à l'original sur le tour entier ; {1} autre(s) piste(s), comparée(s) seulement autour de l'index, y ont le contenu de l'original.") -f "$nA", "$nB" }
        return ($t + $ncT + ' ' + (T "Studio ne décode pas les secteurs d'une copie de flux : essayez-la sur la machine d'origine."))
    }
    if ($nA -eq 0 -and $ncT) { return ((T "Le flux a été recopié et toutes les pistes jugées de la copie sont saines.") + $ncT + ' ' + (T "Studio ne décode pas les secteurs d'une copie de flux : essayez-la sur la machine d'origine.")) }
    if (-not $ncT) { return (T "Le flux a été recopié. Toutes les pistes de la copie sont saines et leur contenu est celui de l'original. Studio ne décode pas les secteurs d'une copie de flux : essayez-la sur la machine d'origine.") }
    return (((T "Le flux a été recopié. Toutes les pistes jugées de la copie sont saines et leur contenu est celui de l'original sur les {0} piste(s) comparées à l'original.") -f "$nA") + $ncT + ' ' + (T "Studio ne décode pas les secteurs d'une copie de flux : essayez-la sur la machine d'origine."))
}

function Get-RestoreLostText {
    # Revue 12.8.2 : echec pendant l ecriture sur une disquette identique a l original (« Ecraser quand meme ») : pistes
    # effacees en haute frequence par cette ecriture (EraseLog de Start-ImageWrite, remis a $null par Start-RestoreWrite)
    # et jamais ecrites ensuite : citees au journal et dans le resultat, avec l image lue qui les contient. Relecture de la
    # rc3 : de meme pour une passe de reecriture du controle (Owner 'check', Invoke-WriteCheckAnalysis, 170). Etape 12q : texte
    # partage par Fail-Restore et par l avis d un effacement abandonne (Get-GwHangOrigText, 110) ; il dit aussi de ne pas
    # relancer la restauration, qui relirait des pistes vierges. '' hors de ce cas. A appeler avant l arret de la restauration.
    # Etape 12u : la piste en cours d ecriture a l arret de gw (WriteOpen, Read-GwOutput, 110) est citee aussi, meme sans
    # effacement separe (EraseLog nul) : peut-etre incomplete ; une piste de trop ne coute rien. EraseLog.Written ne change pas :
    # il sert au controle et a la memoire des ecritures
    $r = $script:Restore; $el = $script:EraseLog
    if (-not $r -or -not $r.OnOriginal -or [string]$r.Stage -ne 'write') { return '' }
    if ($script:GwWrProtFirst) { return '' }      # 12.16 : disquette protegee, refusee des la premiere commande : rien n est efface
    $lk = @(); if ($el -and @('write', 'check') -contains [string]$el.Owner) { $lk = @(@($el.Erased.Keys) | Where-Object { -not $el.Written.ContainsKey([string]$_) }) }
    $cut = [string]$script:WriteOpen
    if ($cut -and $lk -notcontains $cut) { $lk += $cut }
    $lost = Sort-TrackKeys $lk
    if (@($lost).Count -eq 0) { return '' }
    # 12.15 (etape 12p) : cylindres preserves (Start-RestoreWrite) : l image entiere les ecraserait ; meme champ Pistes
    # que cette ecriture
    $img = [System.IO.Path]::GetFileName([string]$r.Orig); $prs = @(@($r.Preserved) | Where-Object { $null -ne $_ })
    if ($cut) {
        if ($prs.Count -gt 0) { $t = (T "Pistes de la disquette d'origine effacées et non réécrites, ou en cours d'écriture à l'arrêt de gw : {0}. Leur contenu est dans l'image lue {1}. N'écrivez pas cette image en entier : les cylindres {2}, laissés intacts pour garder la protection, seraient perdus. Pour rétablir ces pistes, choisissez cette image dans l'onglet Écriture, tapez « {3} » dans le champ Pistes de ses options avancées, puis cliquez sur « ÉCRIRE LA DISQUETTE ».") -f "$(Format-TrackList $lost)", $img, "$(Format-CylRanges ([int[]]$prs))", "$($r.KeepSpec)" }
        else { $t = (T "Pistes de la disquette d'origine effacées et non réécrites, ou en cours d'écriture à l'arrêt de gw : {0}. Leur contenu est dans l'image lue {1} : écrivez cette image sur la disquette pour les rétablir.") -f "$(Format-TrackList $lost)", $img }
        return ($t + (T " Ne relancez pas la restauration sur cette disquette : elle relirait des pistes vierges ou incomplètes."))
    }
    if ($prs.Count -gt 0) { $t = (T "Pistes de la disquette d'origine effacées et non réécrites : {0}. Leur contenu est dans l'image lue {1}. N'écrivez pas cette image en entier : les cylindres {2}, laissés intacts pour garder la protection, seraient perdus. Pour rétablir les pistes effacées, choisissez cette image dans l'onglet Écriture, tapez « {3} » dans le champ Pistes de ses options avancées, puis cliquez sur « ÉCRIRE LA DISQUETTE ».") -f "$(Format-TrackList $lost)", $img, "$(Format-CylRanges ([int[]]$prs))", "$($r.KeepSpec)" }
    else { $t = (T "Pistes de la disquette d'origine effacées et non réécrites : {0}. Leur contenu est dans l'image lue {1} : écrivez cette image sur la disquette pour les rétablir.") -f "$(Format-TrackList $lost)", $img }
    return ($t + (T " Ne relancez pas la restauration sur cette disquette : elle relirait des pistes vierges."))
}

function Fail-Restore([int]$step, [string]$why) {
    $r = $script:Restore
    if (-not $r) { return }
    $lostTxt = [string](Get-RestoreLostText)          # avant le changement d etape
    # 12.13 : etape ou la restauration s arrete, pour la note du resultat : avant son ecriture (lecture de l original,
    # attente du changement de disquette et son « Annuler », lecture de controle de la disquette inseree), la disquette
    # de destination n a rien recu, quel que soit le rang de l etape affichee. Revue de la rc1 : sauf apres une calibration
    # faite sur une disquette sacrifiee (CalibDone, pose par Enter-RestoreSwapBack, qui ramene l etape a l attente puis a
    # la lecture de controle) : une disquette a alors ete ecrite, la note ne dit plus que rien ne l a ete
    $noWrite = (($step -le 1 -or @('detect', 'read', 'wait', 'probe') -contains [string]$r.Stage) -and -not $r.CalibDone)
    $r.Stage = 'failed'
    $script:Chain.Clear(); $script:WriteQueue.Clear(); $script:GwCapture = $null; $script:AfterCalib = ''
    if ($script:FmtDetect -and $script:FmtDetect.Owner -eq 'restore') { $script:FmtDetect = $null }   # FIX2 : detection interrompue (erreur gw)
    Stop-WriteWarmup
    if ($step -ge 0) { Set-RsStep $step 'fail' $why }
    $verdict = (T 'RESTAURATION ÉCHOUÉE') + (T ' : ') + $why
    Append-Log $verdict
    if ($lostTxt) { Append-Log $lostTxt }
    Write-RestoreReport $false $verdict
    $note = if ($noWrite) { (T 'Rien n''a été écrit : la disquette de destination n''a pas été touchée.') } else { (T 'Le détail est dans le journal et dans le rapport.') }
    if ($lostTxt) { $note = $lostTxt + "`n`n" + $note }
    Show-RestoreResult $false ($verdict + "`n`n" + $note)
    Close-Restore
}

function Stop-Restore([string]$why) {
    # Abandon (bouton Arreter ou Annuler, erreur gw, operation incomplete, sequence bloquee) ; sans effet hors restauration
    $r = $script:Restore
    if (-not $r) { return }
    Fail-Restore ([int]$r.Cur) $why
}

function Close-Restore {
    $r = $script:Restore
    $script:Restore = $null
    # Reglages de l onglet Ecriture retablis, puis enregistres : fin de la surcharge d operation (12.8, D4)
    if ($r) {
        if ($script:OpOverride) { Exit-OpOverride }
        else { Restore-WriteTabState $r.Saved; [void](Save-Config) }
    }
    Set-RsLock $false
    $pnlRsWait.Visible = $false
    # 12.10 (relecture de la RC8 et de la RC9) : restauration close sans commande gw depuis l attente de la disquette de
    # destination (« Annuler » pendant l attente, « Arreter » y etant inactif ; « Ecraser quand meme » puis echec avant
    # toute commande gw, par exemple fenetre « Calibration precomp » annulee) : la consigne d Enter-RestoreWait, que seule
    # une commande gw remplace (Start-Progress), ne reste pas dans la barre d etat ; etat neutre du demarrage
    if ($r -and ($r.Waiting -or [string]$stOp.Text -eq (T 'Restauration : changez de disquette, puis cliquez sur « Continuer ».'))) { $stOp.Text = (T 'Prêt.'); $stOp.Image = $script:StIcons.idle }
    # 12.11 : autre fin : la barre d etat annoncera le resultat de la restauration une fois l application au repos
    # (Set-SeqEnd, 110), d apres l icone du verdict que Show-RestoreResult vient de poser (h0 reussie, h1 reussie avec
    # reserve ou, 12.15 rc3, terminee a verifier (Restore.ToCheck, Finish-Restore), h2 echouee). Elle gardait « Lecture termine(e) », le compteur et la barre de la derniere relecture. Echec
    # sur une erreur gw ou gw non lance : l etat de la commande reste affiche (Update-SeqEnd, Set-GwLaunchFailedStatus)
    elseif ($r) {
        switch ([string]$script:RsResultIcon) {
            'h0' { Set-SeqEnd (T 'Restauration réussie') 'ok' }
            'h1' { Set-SeqEnd $(if ($r.ToCheck) { (T 'Restauration terminée, à vérifier') } else { (T 'Restauration réussie avec réserve') }) 'idle' }
            'h2' { Set-SeqEnd (T 'Restauration échouée') 'err' }
        }
    }
    Update-RsCalib
}
