# ============================== FONCTIONS : ONGLET ECRITURE ====================
# 12.11 (L9) : onglet Ecriture en trois etapes (cadre « 1. Image a ecrire », cadre « 2. Disquette et lecteur », bouton
# ECRIRE avec le lien et la ligne de ses options avancees), toujours visibles et a la meme place dans les deux vues ; le
# cadre « Options avancees » ($grpWAdv, 520) vient dessous, affiche avec la case « Mode expert » seulement. Une option
# avancee repliee garde sa valeur et son effet : le lien la compte, la ligne a droite du bouton la nomme
# (Get-WriteAdvChanges, seule decision). Controles crees par 520 ; positions « a la suite » posees ici, une fois la
# fenetre construite (600, apres Fit-ControlText) et a chaque changement de « Mode expert »
# 12.11 (L10) : la ligne a droite du bouton devient « Ce qui va se passer » (Get-WritePlan) : lecteur qui ecrit,
# effacement, mesure de la disquette, tetes, controle, lecteur cible, options avancees ; un refus la remplace. Chaque
# segment vient de la fonction qui decide l ecriture (140, 260) ; plan garde en memoire par signature des entrees
# (Get-WritePlanCached) ; coupe qui ne retire que des segments descriptifs (Show-WritePlan)

function Get-WriteAdvDefs {
    # 12.11 (L9) : options avancees de l ecriture, dans l ordre du cadre : @{ Ctl (controle) ; Def (valeur par defaut :
    # case, nombre, rang de la liste ou texte) ; Label (libelle qui la nomme, cle du libelle de 520 ; case : son propre
    # texte) }. Valeurs par defaut de Set-Defaults (120) ; reglages lies (profil, prechauffages et leur duree) : celles de
    # $script:SettingDefs (040). Les champs --precomp n y sont pas : le profil les remplit. Table rendue a l appel : les
    # controles n existent qu apres 520
    $pp = [array]::IndexOf([string[]]$script:SettingDefs['precompProfile'].Codes, [string]$script:SettingDefs['precompProfile'].Def)
    return @(
        @{ Ctl = $chkWEraseEmpty; Def = $true; Label = '' }
        @{ Ctl = $chkWNoVerify; Def = $false; Label = '' }
        @{ Ctl = $numWRetries; Def = 10; Label = (T 'Essais :') }
        @{ Ctl = $numWRepair; Def = 3; Label = (T 'Passes de réécriture :') }
        @{ Ctl = $cmbWProfile; Def = $pp; Label = (T 'Profil précomp. :') }
        @{ Ctl = $chkWPrecomp; Def = $true; Label = '' }
        @{ Ctl = $txtWTracks; Def = ''; Label = (T 'Pistes :') }
        @{ Ctl = $cmbWDensel; Def = 0; Label = (T 'Densel :') }
        @{ Ctl = $txtWFakeIdx; Def = ''; Label = (T 'Fake index :') }
        @{ Ctl = $chkWReverse; Def = $false; Label = '' }
        @{ Ctl = $txtWDiskdefs; Def = ''; Label = (T 'Diskdefs :') }
        @{ Ctl = $chkWHard; Def = $false; Label = '' }
        @{ Ctl = $chkWTG43; Def = $false; Label = '' }
        @{ Ctl = $chkWWarm; Def = [bool]$script:SettingDefs['warmSlowWrite'].Def; Label = '' }
        @{ Ctl = $chkWCalWarm; Def = [bool]$script:SettingDefs['warmFullCalib'].Def; Label = '' }
        @{ Ctl = $numWWarmMin; Def = [double]$script:SettingDefs['warmMinutes'].Def; Label = (T 'Durée du préchauffage :') }
        # 12.11 rc4 (R2) : borne de precompensation, element 0 : automatique (Set-Defaults : Set-PrecompBound $true, 230)
        @{ Ctl = $cmbWBound; Def = 0; Label = (T 'Borne de précompensation :') }
        # 12.11 rc7 (R16) : correction par zones au controle d une ecriture pour un lecteur cible ; 12.12 : decochee par
        # defaut ; 12.13 rc3 : cochee par defaut (decochee, la ligne la nomme « : decochee »)
        @{ Ctl = $chkWZones; Def = $true; Label = '' }
    )
}

function Get-WriteAdvChanges {
    # 12.11 (L9) : options avancees differentes de leur valeur par defaut (Get-WriteAdvDefs), seule decision du compte du
    # lien et des noms de la ligne a droite du bouton ECRIRE (Update-WAdvLink), dans les deux vues : une option repliee
    # s applique quand meme. Rend leurs noms, dans l ordre du cadre : case cochee, son texte ; case decochee, son texte
    # suivi de « : decochee » ; liste, nombre ou champ, son libelle et sa valeur (« Pistes : c=0-39 »). Champs compares
    # sans les espaces des bords, comme Start-ImageWrite et Get-WriteFormatArgs (140) les transmettent. Noms rendus un a un :
    # l appelant les recueille par @()
    $names = @()
    foreach ($d in @(Get-WriteAdvDefs)) {
        $c = $d.Ctl
        if (-not $c) { continue }
        if ($c -is [System.Windows.Forms.CheckBox]) {
            if ([bool]$c.Checked -eq [bool]$d.Def) { continue }
            $n = ([string]$c.Text).TrimEnd(' ', ':')
            $names += $(if ($c.Checked) { $n } else { (T '{0} : décochée') -f $n })
        } elseif ($c -is [System.Windows.Forms.NumericUpDown]) {
            if ([double]$c.Value -eq [double]$d.Def) { continue }
            $v = if ([object]::ReferenceEquals($c, $numWWarmMin)) { Get-WarmMinutesText ([double]$c.Value) } else { [string]$c.Value }
            $names += ('{0} {1}' -f [string]$d.Label, $v)
        } elseif ($c -is [System.Windows.Forms.ComboBox]) {
            # 12.11 rc4 (R2) : liste pas encore remplie (« Borne de precompensation », creee vide par 520 et remplie par
            # Set-Defaults) : rien a compter
            if ($c.Items.Count -eq 0 -or [int]$c.SelectedIndex -eq [int]$d.Def) { continue }
            $names += ('{0} {1}' -f [string]$d.Label, [string]$c.Text)
        } else {
            $v = ([string]$c.Text).Trim()
            if ($v -eq [string]$d.Def) { continue }
            $names += ('{0} {1}' -f [string]$d.Label, $v)
        }
    }
    return $names
}

function Update-WAdvLink([switch]$Typing) {
    # 12.11 (L9) : texte du lien des options avancees : « Masquer les options avancees » quand elles sont affichees (case
    # « Mode expert »), sinon « Options avancees… », avec le compte des options modifiees. Appels : changement d une option
    # avancee (gestionnaires de Register-WAdvCtl), Set-WriteTabLayout. 12.11 (L10) : ligne a droite du bouton ECRIRE par
    # Update-WritePlanUi (« Ce qui va se passer », ou, sans image, les options modifiees nommees, texte du lot L9) ;
    # Typing : frappe dans un champ ou texte d une case change, la phrase deja affichee n est pas recalculee
    if (-not $lnkWAdv -or -not $lblWPlan) { return }
    $ch = @(Get-WriteAdvChanges)
    $lnkWAdv.Text = if ($chkExpert.Checked) { (T 'Masquer les options avancées') } elseif ($ch.Count -gt 0) { (T 'Options avancées : {0} modifiée(s)…') -f "$($ch.Count)" } else { (T 'Options avancées…') }
    Update-WritePlanUi -Typing:$Typing
}

function Update-WPlanTip {
    # 12.11 (L9) : texte complet de la ligne a droite du bouton ECRIRE en infobulle quand il depasse ses trois lignes,
    # aucune infobulle sinon (texte ou taille changes : 520), comme Update-WProfileTip (140). 12.11 (L10) : phrase dont la
    # coupe a retire des segments (Show-WritePlan) : texte complet en infobulle
    $full = [string]$script:WPlanFull
    if ($full -and [string]$lblWPlan.Text -cne $full) { $tip.SetToolTip($lblWPlan, $full); return }
    $h = $lblWPlan.GetPreferredSize((New-Object System.Drawing.Size($lblWPlan.Width, 0))).Height
    $tip.SetToolTip($lblWPlan, $(if ($h -gt $lblWPlan.Height) { [string]$lblWPlan.Text } else { '' }))
}

function Register-WAdvCtl($c) {
    # 12.11 (L9) : gestionnaire ajoute a une option avancee (520) : lien et ligne a jour a chaque changement de sa valeur,
    # et de son texte pour une case (texte de l ecriture lente, duree du prechauffage) ; sans effet sur la valeur. 12.11
    # (L10) : texte d une case (Update-SlowUi, qui finit par Update-WLevelUi) et frappe dans un champ : lien seul tant que
    # la phrase est affichee (Typing) ; champ quitte : phrase recalculee
    if ($c -is [System.Windows.Forms.CheckBox]) { $c.Add_CheckedChanged({ Update-WAdvLink }); $c.Add_TextChanged({ Update-WAdvLink -Typing }) }
    elseif ($c -is [System.Windows.Forms.NumericUpDown]) { $c.Add_ValueChanged({ Update-WAdvLink }) }
    elseif ($c -is [System.Windows.Forms.ComboBox]) { $c.Add_SelectedIndexChanged({ Update-WAdvLink }) }
    elseif ($c -is [System.Windows.Forms.TextBox]) { $c.Add_TextChanged({ Update-WAdvLink -Typing:([bool]$this.Focused) }); $c.Add_Leave({ Update-WritePlanUi }) }
}

function Register-WPlanCtl($c) {
    # 12.11 (L10) : gestionnaire ajoute a un controle de l onglet qui change l ecriture sans passer par Update-WLevelUi
    # (520) : case « Effacer avant d ecrire », case « Controler toutes les pistes », champs --precomp ; frappe dans un champ :
    # phrase recalculee quand il est quitte ; champs remplis par Update-PrecompForImage (WProfileBuilding) : phrase
    # recalculee une fois, par Update-WLevelUi a sa sortie
    if ($c -is [System.Windows.Forms.CheckBox]) { $c.Add_CheckedChanged({ Update-WritePlanUi }) }
    elseif ($c -is [System.Windows.Forms.TextBox]) { $c.Add_TextChanged({ Update-WritePlanUi -Typing:([bool]$this.Focused) }); $c.Add_Leave({ Update-WritePlanUi }) }
}

function Get-WritePlan([switch]$NoPattern) {
    # 12.11 (L10, specification « onglet-ecriture » § 2.5, corrigee par B1 du plan) : ce que ferait le bouton ECRIRE
    # (Start-WriteTabWrite) avec l onglet tel qu il est : @{ Refuse ; Segs }. Refuse : texte d un refus connu, dans l ordre
    # ou le clic les rencontre (fichier image absent ou vide, Start-ImageWrite ; lecteur cible, Get-TargetWriteInfo ; « Test
    # rapide » sans reference, Get-LevelBeforeWritePlan ; tetes, Get-WriteHeads) : il remplace la phrase. Segs : segments
    # @{ T ; Crit }, dans l ordre : lecteur qui ecrit (Get-WriteSourceText), effacement (Get-WriteErasePlan), mesure
    # (Get-WriteLevelPlan puis Get-LevelBeforeWritePlan : texte de la liste « Mesure : » de la mesure faite), tetes
    # (Get-WriteHeads), controle (Get-WriteCheckPlan, sur les profils de Get-WriteSpecPlan et Get-WriteHeadSpecs), lecteur
    # cible (Get-TargetWriteInfo, Get-TargetCurvesText), options avancees (Get-WriteAdvChanges). Crit : mesure refusee
    # (sans mesure, avec sa raison), mesure autre que celle de la liste (repli), controle impose ou non applicable, lecteur
    # cible sans effet : jamais retires par la coupe ; S, leur forme courte (le fait sans sa raison). Aucune ligne de
    # journal, aucune fenetre ; lit l image (appelant : Get-WritePlanCached)
    # 12.11 rc4 (R9) : Verify, decision de la verification de gw (Get-WriteVerifyPlan, 140), et son segment apres celui
    # du controle ; $null avec un refus
    # 12.11 (version finale, R12) : Spread, ligne du facteur de la marque disperse (Get-WriteFactorAdvice, 140), reprise en
    # tete de l infobulle de la case de la mesure (Update-WLevelSpreadTip) ; '' sans conseil ou avec un refus
    $img = [string]$txtWFile.Text; $fmt = [string]$cmbWFmt.Text
    $slow = [bool]$chkWSlow.Checked
    $mode = if ($slow) { 'slow' } else { 'fast' }
    $userTs = ([string]$txtWTracks.Text).Trim()
    # 12.15 rc3 (etape 12j) : Learn, annonce de la mesure par le lecteur cible qui ferait apprendre ou completerait la table par
    # motif (Get-PatternPlanLearn, 143), montree entiere sous la ligne (Update-PatternNotes) ; '' sans objet ; LearnNext (etape
    # 12l) : la meme quand une ecriture vient de finir
    $r = @{ Refuse = ''; Segs = @(); Verify = $null; Spread = ''; Learn = ''; LearnNext = '' }
    $ex = $false; try { $ex = [bool](Test-Path -LiteralPath $img) } catch { }
    if (-not $ex) { $r.Refuse = (T 'Fichier image introuvable.'); return $r }
    # 12.16 : image de 0 octet : meme refus que le clic (Start-WriteTabWrite, 140)
    $fz = Get-Item -LiteralPath $img -Force -ErrorAction SilentlyContinue
    if ($fz -and -not $fz.PSIsContainer -and [long]$fz.Length -eq 0 -and $null -eq (Get-Content -LiteralPath $img -TotalCount 1 -ErrorAction SilentlyContinue)) {
        $r.Refuse = ((T "Le fichier image « {0} » est vide (0 octet), après une lecture interrompue par exemple. Rien n'est écrit : choisissez une autre image.") -f $fz.Name); return $r
    }
    $tw = Get-TargetWriteInfo $img $fmt $slow
    if ($tw.Block) { $r.Refuse = (T "Écriture refusée : {0}") -f "$($tw.Block)"; return $r }
    $wp = Get-WriteLevelPlan $img $fmt $mode
    $lp = $null
    if ($wp.Kind -ne 'none') {
        $lp = Get-LevelBeforeWritePlan ([string]$wp.LbMode) $false ([bool]$wp.LbMeasure)
        if ($lp.Refuse) { $r.Refuse = (T "Écriture refusée : le test rapide n'a pas de référence utilisable pour cette image ({0}).") -f "$($lp.Why)"; return $r }
    }
    $wh = Get-WriteHeads $img $userTs $slow ([bool]$chkWEraseEmpty.Checked)
    if ($wh.Err) { $r.Refuse = ([string]$wh.Err).Replace("`n", ' '); return $r }
    $sg = New-Object System.Collections.ArrayList
    # 12.12 rc10 : chaque segment porte sa cle (K) et, pour une etape qui n aura pas lieu, Skip : le suivi de l ecriture
    # de la page « Ecrire » (147) reprend ces lignes avec l etat de chaque etape
    [void]$sg.Add(@{ T = (Get-WriteSourceText); Crit = $false; K = 'src' })
    # Effacement. 12.11 (L10, revue J) : effacement haute frequence sans piste a effacer (champ Pistes hors des pistes de
    # l image) : aucune commande gw erase ni --pre-erase (Start-ImageWrite, New-HfreqEraseCmds), « sans effacement »
    $ep = Get-WriteErasePlan $img $fmt $userTs ([int[]]@($wh.Heads)) ([bool]$chkWPreErase.Checked)
    # 12.15 : ecriture lente : effacement en N passes (Get-WriteErasePasses, 150), nombre dit quand il depasse 1 ; 12.15 rc3 :
    # et partage entre passes simples et haute frequence (Get-ErasePassSplit, 150) quand il y a des passes simples
    $np = [int](Get-WriteErasePasses $slow); $es = Get-ErasePassSplit $np
    $et = if ($ep.Mode -eq 'hfreq' -and @($ep.EraseKeys).Count -gt 0) { $(if ($es.Plain -gt 0) { (T '{0} effacements des pistes : {1} simples puis {2} haute fréquence') -f "$np", "$($es.Plain)", "$($es.Hf)" } elseif ($np -gt 1) { (T 'effacement haute fréquence des pistes, {0} passes') -f "$np" } else { (T 'effacement haute fréquence des pistes') }) } elseif ($ep.Mode -eq 'pre') { (T 'pré-effacement de chaque piste') } else { (T 'sans effacement') }
    [void]$sg.Add(@{ T = $et; Crit = $false; K = 'erase'; Skip = (-not ($ep.Mode -eq 'hfreq' -and @($ep.EraseKeys).Count -gt 0) -and $ep.Mode -ne 'pre') })
    # 12.15 rc3 : passes ajoutees aux pistes difficiles (Get-HardErasePlan, 150 : celles de Start-ImageWrite), nombre en tout
    $he = Get-HardErasePlan $img $fmt $slow ([string]$ep.Mode) $np $ep.EraseKeys $tw
    if (@($he.Keys).Count -gt 0) { [void]$sg.Add(@{ T = ((T 'effacement renforcé des pistes difficiles ({0}) : {1} simples puis {2} haute fréquence en tout') -f (Format-TrackList $he.Keys), "$([int]$es.Plain + [int]$he.Pre)", "$([int]$es.Hf + [int]$he.Post)"); Crit = $false; K = 'harderase'; Skip = $false }) }
    # Mesure de la disquette : omise quand aucune n est demandee. Forme courte d un segment critique (S, sans sa raison) :
    # employee par la coupe quand les segments critiques ne tiennent pas entiers (Show-WritePlan)
    $mt = ''; $mc = $true; $ms = ''; $nw = ''
    $sk = [string]$wp.Skip
    if ($sk -eq 'target') { if ($wp.Asked) { $nw = (T 'lecteur cible {0}') -f "$($wp.Tgt)" } }
    elseif ($sk -eq 'flux') { $nw = (T 'image flux') }
    elseif ($sk -eq 'nonmfm') { $nw = (T 'image en codage {0}') -f "$((Get-ImageEncoding $img $fmt).Name)" }
    elseif ($sk -eq 'kind') { $nw = (T 'image non calibrable') }
    elseif ($sk -eq 'hd') { $nw = (T 'haute densité') }
    elseif ($sk -eq 'profile') { $nw = (T 'profil « {0} »') -f "$($cmbWProfile.Text)" }
    elseif ($sk -eq 'precomp') { $nw = (T 'précompensation désactivée') }
    elseif ($sk -eq 'tracks') { $nw = (T 'champ Pistes') }
    elseif ($sk -eq 'face') { $nw = (T 'image à une seule face') }
    elseif (-not $sk -and $lp) {
        if ($lp.Kind -eq 'none') { $nw = [string]$lp.Why }
        # 12.12 rc12 : mesure sur l image remplacee par le choix retenu « ecrire sans mesure » (reglage measureAsk, 276)
        elseif ([string]$lp.Kind -eq 'content' -and [string](Get-Setting 'measureAsk') -ceq 'nomeasure') { $nw = (T 'choix retenu dans Paramètres') }
        else {
            $kt = Get-SettingText 'levelBeforeWriteMode' ([string]$lp.Kind)
            if ($lp.Cm -and $lp.Kind -ne 'content') {
                $mt = (T "mesure de la disquette : {0}, au lieu de la mesure sur l'image ({1})") -f "$kt", "$($lp.Cm.Why)"
                $ms = (T "mesure de la disquette : {0}, au lieu de la mesure sur l'image") -f "$kt"
            } else { $mt = (T 'mesure de la disquette : {0}') -f "$kt" }
            $mc = ([string]$lp.Kind -ne [string](Get-Setting 'levelBeforeWriteMode'))
        }
    }
    if ($nw) { $mt = (T 'sans mesure de la disquette ({0})') -f "$nw"; $ms = (T 'sans mesure de la disquette') }
    if ($mt) { [void]$sg.Add(@{ T = $mt; Crit = $mc; S = $ms; K = 'measure'; Skip = [bool]$nw }) }
    # 12.11 (version finale, R12) : facteur de la marque disperse (Get-WriteFactorAdvice, 140 : memes gardes, memes mesures
    # et meme consigne que la ligne de journal de l ecriture) ; segment critique, forme courte sans les valeurs
    $fa = Get-WriteFactorAdvice $img $fmt $slow
    if ($fa) { [void]$sg.Add(@{ T = [string]$fa.Seg; Crit = $true; S = [string]$fa.Short; K = 'factor' }); $r.Spread = [string]$fa.Line }
    # Tetes
    $hs = @($wh.Gw)
    $ht = if ($hs.Count -eq 1) { (T 'écriture de la tête {0} seule') -f "$($hs[0])" } elseif ($hs.Count -ge 2 -and -not $slow) { (T 'écriture des deux têtes ensemble') } elseif ($hs.Count -ge 2) { (T 'écriture tête 0 puis tête 1') } else { '' }
    if ($ht) { [void]$sg.Add(@{ T = $ht; Crit = $false; K = 'heads' }) }
    # Controle : profils transmis par Start-ImageWrite (avant le facteur), pour la courbe adaptee qui l impose ; drapeau
    # de la calibration rapide qui precede (LevelPostForce), lu comme Start-ImageWrite le lit
    $sp = Get-WriteSpecPlan $img $fmt $slow (Get-ImageEncoding $img $fmt)
    # 12.11 (rc2) : lecteur cible avec la courbe propre du lecteur qui ecrit (Xfer) : profils de cette disquette avant le
    # facteur (Get-TargetDFields), ceux que Start-ImageWrite donne au controle
    $p0 = $sp.P0; $p1 = $sp.P1
    if ($tw.Xfer) { $td = Get-TargetDFields $tw $slow; $p0 = $td.P0; $p1 = $td.P1 }
    $hr = if ($slow) { Get-WriteHeadSpecs $userTs $p0 $p1 } else { $null }
    # 12.11 (L10, revue J) : calibration rapide ou mesure complete avant l ecriture (Kind 'quick' ou 'complete') : elle
    # remplace les champs --precomp (Set-LevelFields) et remet le drapeau LevelPostForce (Start-LevelCalib) ; le controle
    # impose se decide apres elle (Complete-LevelCalib, Complete-DiskMeasure), pas d apres les champs actuels
    $fresh = ($lp -and @('quick', 'complete') -contains [string]$lp.Kind)
    $cp = if ($fresh) { Get-WriteCheckPlan $img $fmt $slow $wh.Heads @{ 0 = $null; 1 = $null } $null $false } else { Get-WriteCheckPlan $img $fmt $slow $wh.Heads $hr $p0 ([bool]$script:LevelPostForce) }
    $rep = [int]$numWRepair.Value
    # 12.12 rc11 : segment du controle avec le texte du controle seul (TC) et le nombre de passes de reecriture (Rep) :
    # la page « Ecrire » (Get-WrPlanLines, 147) en fait deux lignes, le controle puis les reecritures
    if ($cp.Blocker) { [void]$sg.Add(@{ T = ((T 'contrôle de toutes les pistes non applicable ({0})') -f "$($cp.Blocker)"); Crit = $true; S = (T 'contrôle de toutes les pistes non applicable'); K = 'check'; Skip = $true }) }
    elseif ($cp.Forced -and -not $chkWPostCheck.Checked) { [void]$sg.Add(@{ T = $(if ($rep -gt 0) { (T 'contrôle de toutes les pistes imposé par la courbe adaptée à cette disquette, {0} passe(s) de réécriture au plus') -f "$rep" } else { (T 'contrôle de toutes les pistes imposé par la courbe adaptée à cette disquette, sans réécriture') }); Crit = $true; S = (T 'contrôle de toutes les pistes imposé'); K = 'check'; TC = (T 'contrôle de toutes les pistes imposé par la courbe adaptée à cette disquette'); Rep = $rep }) }
    elseif ($cp.Post) { [void]$sg.Add(@{ T = $(if ($rep -gt 0) { (T 'contrôle de toutes les pistes, {0} passe(s) de réécriture au plus') -f "$rep" } else { (T 'contrôle de toutes les pistes, sans réécriture') }); Crit = $false; K = 'check'; TC = (T 'contrôle de toutes les pistes'); Rep = $rep }) }
    else { [void]$sg.Add(@{ T = (T 'contrôle complet non demandé'); Crit = $false; K = 'check'; Skip = $true }) }
    # 12.11 rc4 (R9) : verification de gw (Get-WriteVerifyPlan, sur le meme controle $cp : celle de Start-ImageWrite), apres
    # le segment du controle : si la phrase ne tient pas, la coupe le retire avant lui. Plan garde ($r.Verify) : etat et
    # infobulle de la case « Sans verification » et du champ « Essais » (Update-WVerifyUi)
    # 12.12 rc9 : verification du contenu par l application a la place de celle de gw (Get-WriteContentPlan, 140), sur
    # les memes entrees que Start-ImageWrite (effacement du controle, options de l ecriture)
    $wo = @(Get-CommonArgs) + @(Get-WriteFormatArgs)
    $ctp = Get-WriteContentPlan $img $slow $cp ([string]$ep.Check) $userTs $wo
    # 12.15 rc3 : table par motif (Test-PatternLikely, 143 : conditions de Get-PatternPlan connues sans conversion ; reglage
    # patternTable decoche : faux, rien ne change) : comme Start-ImageWrite, la verification de gw reste pour les pistes
    # ecrites depuis l image, et les corrections de zones et de tete sont suspendues (plus bas). NoPattern : le plan de la
    # meme ecriture si la table est ecartee au lancement (Start-WrWrite, 147). Etape 12i : le couple a une table que cette
    # ecriture n emploiera pas : $ptl.Why, sa raison (segment 'patternoff')
    $ptl = $(if ($NoPattern) { @{ On = $false; Why = '' } } else { Get-PatternLikely $img $slow $tw $cp $wh.Heads $userTs $wo ([string]$ep.Check) })
    $pat = [bool]$ptl.On
    if ($pat) { $ctp.On = $false }
    # PatImg (etape 12n) : image que l ecriture convertira, preparee d avance (Update-PatternEarly, 143) ; None (etape 12u) : aucune
    # piste ne peut employer la table, mais le lancement convertit encore l image avant de l ecarter
    if ($pat -or $ptl.None) { $r.PatImg = $img }
    $r.Verify = Get-WriteVerifyPlan $cp $ctp
    # Image flux ecrite telle quelle (Test-RawFluxWrite, 140) : gw ne verifie que les pistes MasterTrack (tools/write.py),
    # jamais un flux brut, quels que soient la case « Sans verification » et le champ « Essais » : la ligne le dit
    $vraw = (-not $r.Verify.NoVerify -and (Test-RawFluxWrite $img $fmt))
    $vseg = if ($vraw -and $script:Restore -and $script:Restore.Regular) { (T 'sans vérification gw (image flux)') } elseif ($vraw) { (T 'sans vérification gw (image flux écrite telle quelle)') } else { Get-WriteVerifyText $r.Verify 'seg' }
    # rc10 : verification faite au controle (contenu compare par l application) ou pendant l ecriture (gw) ; sans objet
    # sans aucune des deux
    if ($pat) { [void]$sg.Add(@{ T = (T "contenu vérifié par l'application pour les pistes écrites avec la table par motif, par gw pour les autres"); Crit = $false; K = 'verify'; Skip = $false; Tie = 'check' }) }
    else { [void]$sg.Add(@{ T = $vseg; Crit = $false; K = 'verify'; Skip = ($vraw -or ([bool]$r.Verify.NoVerify -and -not [bool]$r.Verify.ByCheck)); Tie = $(if ($r.Verify.ByCheck) { 'check' } else { 'heads' }) }) }
    # Lecteur cible : courbes croisees ecrites (texte du journal de Start-ImageWrite), ou sans effet (meme texte). 12.11
    # (rc2) : avec la courbe propre du lecteur qui ecrit (Xfer, Get-TargetWriteInfo) : courbe de cette disquette x facteur
    # par cylindre de la calibration croisee (Get-TargetTransferPlan) ; sans elle, texte de la rc1. Segment critique (la
    # courbe ecrite n est pas celle du lecteur qui ecrit) : jamais retire par la coupe, forme courte sans les lecteurs
    if ($tw.Xfer) { [void]$sg.Add(@{ T = ((T 'pour le lecteur cible {0} : courbe de cette disquette × facteur par cylindre de la calibration croisée {1} → {0}') -f "$($tw.Tgt)", "$($tw.Src)"); Crit = $true; S = ((T 'pour le lecteur cible {0} : facteur par cylindre de la calibration croisée') -f "$($tw.Tgt)"); K = 'target' }) }
    elseif ($tw.Applies -and $tw.ViewWhy) {
        # 12.11 rc2.1 (garde ; relecture : accord de « telle quelle » avec « courbes croisees ... par tete », Get-TargetCurvesText)
        $vt = if (@($tw.Curves | Where-Object { $_ }).Count -ge 2) { (T 'pour le lecteur cible {0} : {1} telles quelles, sans le facteur par cylindre ({2})') } else { (T 'pour le lecteur cible {0} : {1} telle quelle, sans le facteur par cylindre ({2})') }
        [void]$sg.Add(@{ T = ($vt -f "$($tw.Tgt)", (Get-TargetCurvesText ([string]$tw.Src) ([string]$tw.Tgt) ([string]$tw.Fam) $tw.Curves), "$($tw.ViewWhy)"); Crit = $true; S = ((T 'pour le lecteur cible {0} : courbe croisée telle quelle') -f "$($tw.Tgt)"); K = 'target' })
    }
    elseif ($tw.Applies) { [void]$sg.Add(@{ T = ((T 'pour le lecteur cible {0} : {1}') -f "$($tw.Tgt)", (Get-TargetCurvesText ([string]$tw.Src) ([string]$tw.Tgt) ([string]$tw.Fam) $tw.Curves)); Crit = $false; K = 'target' }) }
    elseif ($tw.Tgt -and $tw.Why) {
        $x = (T "Lecteur cible {0} sans effet sur cette écriture : {1}.") -f "$($tw.Tgt)", "$($tw.Why)"
        if ($x.EndsWith('.')) { $x = $x.Substring(0, $x.Length - 1) }
        [void]$sg.Add(@{ T = ($x.Substring(0, 1).ToLower() + $x.Substring(1)); Crit = $true; S = ((T 'lecteur cible {0} sans effet') -f "$($tw.Tgt)"); K = 'target' })
    }
    # 12.15 rc3 : table par motif, apres la precompensation ; sans nombre de pistes (la conversion de l image n est pas faite), et
    # au conditionnel (etape 12u) : la conversion et le tri des pistes peuvent encore l ecarter au lancement
    # Etape 12i : table partielle : tetes ou cylindres sans table nommes (Get-PatternGapText, 143)
    if ($pat) {
        $pgt = [string](Get-PatternGapText ([string]$tw.Src) ([string]$tw.Tgt) ([string]$tw.Fam) $wh.Heads)
        [void]$sg.Add(@{ T = (((T "table par motif pour le lecteur {0}, si des pistes de l'image s'y prêtent") -f "$($tw.Tgt)") + $pgt); Crit = $true; S = $(if ($pgt) { (T 'table par motif incomplète') } else { (T 'table par motif si possible') }); K = 'pattern' })
    }
    elseif ($ptl.Why) { [void]$sg.Add(@{ T = ((T 'table par motif non employée : {0}') -f "$($ptl.Why)"); Crit = $true; S = (T 'table par motif non employée'); K = 'patternoff' }) }
    # 12.11 rc7 (R16) : correction par zones au controle (Get-WriteZonePlan, 140, sur le meme controle $cp : celle de
    # Start-ImageWrite), apres le lecteur cible ; descriptif (retire par la coupe avant les segments critiques)
    # 12.13 : correction d une tete entiere (Get-WriteHeadFixPlan, 140, reglage actif par defaut) : meme ligne, selon ce
    # qui est demande ; elle ne joue que pour une tete dont le facteur de la disquette n est pas mesure (rc6 : ou mesure par
    # la marge seulement), ce que le plan ne sait pas encore (la mesure sur l image precede l ecriture)
    $zOn = [bool](Get-WriteZonePlan ([bool]$tw.Xfer) $cp $rep).On; $hOn = [bool](Get-WriteHeadFixPlan ([bool]$tw.Xfer) $cp $rep).On
    if ($pat) { $zOn = $false; $hOn = $false }   # suspendues pour cette ecriture (Start-ImageWrite, 140)
    if ($zOn -and $hOn) { [void]$sg.Add(@{ T = (T "correction des zones écartées de l'attendu, et d'une tête entière si son facteur n'a pas été mesuré ou seulement par la marge, d'après la relecture par le lecteur qui écrit"); Crit = $false; K = 'zones' }) }
    elseif ($zOn) { [void]$sg.Add(@{ T = (T "correction des zones écartées de l'attendu, d'après la relecture par le lecteur qui écrit"); Crit = $false; K = 'zones' }) }
    elseif ($hOn) { [void]$sg.Add(@{ T = (T "correction d'une tête écartée de l'attendu si son facteur n'a pas été mesuré ou seulement par la marge, d'après la relecture par le lecteur qui écrit"); Crit = $false; K = 'zones' }) }
    # Options avancees modifiees (le lien les compte)
    $ch = @(Get-WriteAdvChanges)
    if ($ch.Count -gt 0) { [void]$sg.Add(@{ T = ((T 'options avancées : {0}') -f ($ch -join ', ')); Crit = $false; K = 'adv' }) }
    $r.Segs = @($sg)
    if (-not $NoPattern) {
        $r.Learn = [string](Get-PatternPlanLearn $img $slow $tw $cp $wh.Heads $userTs $wo ([bool]($mt -and -not $nw -and [string]$lp.Kind -ceq 'content')))
        if ($r.Learn) { $r.LearnNext = [string](Get-PatternPlanLearn $img $slow $tw $cp $wh.Heads $userTs $wo $true -Next) }
    }
    return $r
}

function Get-WritePlanSig {
    # 12.11 (L10) : signature des entrees de Get-WritePlan, cle de la memoire de Get-WritePlanCached : langue ; image, sa
    # taille et sa date (un seul acces au fichier, Get-Item : racine reseau possible) ; format ; lecteur du bandeau et son
    # libelle (Get-DriveLabel : identite et connexion) ; lecteur cible ; cases, listes et champs de l onglet qui changent
    # l ecriture ou la phrase (dont la liste « Calibration precomp » et la liste « Mesure : », par leurs reglages) ; options
    # avancees modifiees ; restauration en cours ; controle impose par la calibration rapide qui precede (LevelPostForce) ;
    # module d analyse SCP ; borne precompMaxNs ; courbes du magasin par
    # lecteur et de la vue du lecteur courant (cle, date, lecteur, methode, nombre de valeurs) ; courbes adaptees des
    # calibrations rapides (cle, modele, profil)
    # 12.14 (relecture du lot A) : reglage trackLenFix : la consigne de mesure de la ligne le lit (Test-ContentMeasurable,
    # 276 : pistes d une autre longueur ecartees de la mesure sur l image)
    # 12.15 : reglage eraseHfreqPasses (passes de l effacement d une ecriture lente, segment de l effacement)
    # 12.15 rc3 : reglage patternTable, date et validite de la table du couple (Get-PatternSig, 143) ; reglage hardErase
    $img = [string]$txtWFile.Text
    $fi = 'absent'
    try { $it = Get-Item -LiteralPath $img -ErrorAction Stop; $fi = "$($it.GetType().Name)|$($it.Length)|$($it.LastWriteTimeUtc.Ticks)" } catch { }
    $cv = New-Object System.Text.StringBuilder
    foreach ($st in @($script:DriveCurves, $script:PrecompCurves)) {
        if ($st) { foreach ($k in @(@($st.Keys) | Sort-Object)) { $c = $st[$k]; if ($c) { [void]$cv.Append("$k=$($c.Date)|$($c.Drive)|$($c.Method)|$(@($c.Values).Count);") } } }
        [void]$cv.Append('#')
    }
    $ls = ''
    if ($script:LevelShifts) { $ls = (@(@($script:LevelShifts.Keys) | Sort-Object | ForEach-Object { $x = $script:LevelShifts[$_]; if ($x) { "$_=$($x.Model)|$($x.Spec)|$(@($x.Values).Count)" } }) -join ';') }
    $rs = if ($script:Restore) { "1|$(if ($script:Restore.Saved) { $script:Restore.Saved.CalMode })" } else { '0' }
    $rs += "|$([bool]$script:LevelPostForce)"
    $rs += "|$(if ($script:ContentOff) { $script:ContentOff.Count } else { 0 })"   # 12.12 rc9 : comparaison du contenu en defaut pendant la seance
    # 12.11 (version finale, R12) : marque choisie et mesures memorisees (facteur de la marque, Get-WriteFactorAdvice, 140)
    $km = New-Object System.Text.StringBuilder
    foreach ($m in @($script:ContentMeasures)) { if ($m) { [void]$km.Append("$($m.Drive)|$($m.Family)|$($m.Head)|$($m.Brand)|$($m.Etat)|$($m.Method)|$($m.K)|$($m.Date)|$($m.ContentCalc)|$($m.Calc);") } }
    $parts = @([string]$script:Lang, $img, $fi, [string]$cmbWFmt.Text, [string]$cmbDrive.Text, (Get-DriveLabel ([string]$cmbDrive.Text)), (Get-TargetDrive),
               "$($chkWSlow.Checked)|$($chkWPreErase.Checked)|$($chkWEraseEmpty.Checked)|$($chkWPostCheck.Checked)|$($numWRepair.Value)|$($chkWLevel.Checked)|$($cmbWCalMode.SelectedIndex)",
               "$($cmbWProfile.SelectedIndex)|$($chkWPrecomp.Checked)|$($chkWHard.Checked)|$($chkWTG43.Checked)", [string]$txtWPrecomp.Text, [string]$txtWPrecomp1.Text, [string]$txtWTracks.Text, [string]$cmbWDensel.Text,
               [string](Get-Setting 'calMode'), [string](Get-Setting 'levelBeforeWriteMode'), [string](Get-Setting 'measureAsk'), [string](Get-Setting 'targetHeadFix'), [string](Get-Setting 'trackLenFix'), [string](Get-Setting 'eraseHfreqPasses'), [string](Get-Setting 'hardErase'), [string](Get-PatternSig), (@(Get-WriteAdvChanges) -join '|'),
               $rs, "$($script:ScpStatsOk)|$($script:CalHardNsUser)", $cv.ToString(), $ls, [string]$script:LevelBrand, $km.ToString())
    return ($parts -join "`n")
}

function Get-WritePlanCached {
    # 12.11 (L10) : plan de la ligne (Get-WritePlan) garde en memoire avec la signature de ses entrees (Get-WritePlanSig) :
    # recalcule seulement quand l une d elles change (image remplacee ou modifiee, format, lecteur ou sa connexion, lecteur
    # cible, reglages de l onglet, courbes) ; sinon, un seul acces au fichier (date de l image)
    $sig = Get-WritePlanSig
    if ($script:WPlanMemo -and [string]$script:WPlanMemo.Sig -ceq $sig) { return $script:WPlanMemo.Plan }
    $p = Get-WritePlan
    $script:WPlanMemo = @{ Sig = $sig; Plan = $p }
    return $p
}

function Format-WritePlan($segs, [switch]$Cut) {
    # 12.11 (L10) : phrase de la ligne : segments separes par « ; », majuscule au premier ; Cut : segments retires par la
    # coupe, phrase finie par « ; … » (texte complet en infobulle)
    $j = (@(@($segs) | ForEach-Object { [string]$_.T }) -join (T ' ; '))
    if ($j.Length -gt 0) { $j = $j.Substring(0, 1).ToUpper() + $j.Substring(1) }
    if ($Cut) { return ((T 'Ce qui va se passer : {0} ; …') -f $j) }
    return ((T 'Ce qui va se passer : {0}.') -f $j)
}

function Get-WPlanHeight([string]$t) {
    # 12.11 (L10) : hauteur du texte $t dans la ligne (meme police, meme largeur, memes options de dessin que $lblWPlan),
    # mesuree sur un libelle de mesure jamais affiche ni ajoute a la fenetre, comme Update-WPlanTip mesure la ligne
    if (-not $script:WPlanMeasure) { $script:WPlanMeasure = New-Object System.Windows.Forms.Label }
    $m = $script:WPlanMeasure
    $m.Font = $lblWPlan.Font; $m.UseMnemonic = $lblWPlan.UseMnemonic; $m.AutoEllipsis = $lblWPlan.AutoEllipsis
    $m.Text = $t
    return $m.GetPreferredSize((New-Object System.Drawing.Size($lblWPlan.Width, 0))).Height
}

function Show-WritePlan {
    # 12.11 (L10) : affiche le plan courant ($script:WPlanCur) dans la ligne, a sa largeur (appel aussi au changement de
    # taille, 520 : sans recalcul du plan). Refus : seul, a l encre d avertissement, en tete ; ses derniers mots peuvent
    # passer sous les points de suspension, texte complet en infobulle. Phrase : entiere si elle tient dans les trois
    # lignes ; sinon, segments descriptifs retires du dernier au premier jusqu a ce qu elle tienne, jamais un segment
    # critique (Crit : mesure refusee ou repliee, controle impose ou non applicable, lecteur cible sans effet) ; s ils ne
    # tiennent pas encore, segments critiques ramenes a leur forme courte (S : le fait sans sa raison), du dernier au
    # premier ; phrase finie par « ; … » et texte complet en infobulle (Update-WPlanTip)
    if (-not $lblWPlan) { return }
    $p = $script:WPlanCur
    if (-not $p) { Update-WPlanTip; return }
    if ($p.Refuse) {
        $full = [string]$p.Refuse; $shown = $full
        $lblWPlan.ForeColor = $script:Theme.WarnInk
    } else {
        $segs = @($p.Segs)
        $full = Format-WritePlan $segs
        $shown = $full
        if ((Get-WPlanHeight $full) -gt $lblWPlan.Height) {
            $keep = New-Object System.Collections.ArrayList
            foreach ($s in $segs) { [void]$keep.Add($s) }
            for ($i = $keep.Count - 1; $i -ge 0 -and $keep.Count -gt 1; $i--) {
                if ($keep[$i].Crit) { continue }
                $keep.RemoveAt($i)
                $shown = Format-WritePlan @($keep) -Cut
                if ((Get-WPlanHeight $shown) -le $lblWPlan.Height) { break }
            }
            for ($i = $keep.Count - 1; $i -ge 0 -and (Get-WPlanHeight $shown) -gt $lblWPlan.Height; $i--) {
                if (-not $keep[$i].Crit -or -not $keep[$i].S) { continue }
                $keep[$i] = @{ T = [string]$keep[$i].S; Crit = $true; S = '' }
                $shown = Format-WritePlan @($keep) -Cut
            }
        }
        $lblWPlan.ResetForeColor()
    }
    $script:WPlanFull = $full
    if ($lblWPlan.Text -cne $shown) { $lblWPlan.Text = $shown } else { Update-WPlanTip }
}

function Update-WritePlanUi([switch]$Typing, [switch]$NoPage) {
    # 12.11 (L10) : ligne a droite du bouton ECRIRE. Avant l affichage de la fenetre (aucun acces au fichier au demarrage,
    # racine reseau possible, comme Update-WLevelUi) ou sans image : options avancees modifiees seules, texte du lot L9
    # (« Options avancees : Sans verification. », vide sans option modifiee). Sinon : plan de Get-WritePlanCached, affiche
    # par Show-WritePlan. Typing (frappe dans un champ) ou profil en cours de calcul (Update-PrecompForImage, qui finit par
    # Update-WLevelUi) : phrase deja affichee gardee. Erreur du calcul : texte du lot L9, rien au journal ni a l ecran
    # ($script:WPlanError la garde). Appels : fin d Update-WLevelUi (140), Update-WAdvLink, Register-WAdvCtl,
    # Register-WPlanCtl
    # 12.11 (version finale, R12) : infobulle de la case de la mesure accordee au plan affiche (Update-WLevelSpreadTip)
    # Etape 12u : NoPage, page « Ecrire » mise a jour ensuite par l appelant (Exit-WrTabSwap, Open-WritePage, 147)
    if (-not $lblWPlan) { return }
    # Etape 12u : changement de page (WrTabSwap) ou arrivee de la Bibliotheque (WPlanHold) : un seul calcul, a la fin
    if ($script:WrTabSwap -or $script:WPlanHold) { return }
    if ($script:UiReady -and [string]$txtWFile.Text) {
        if (($Typing -or $script:WProfileBuilding) -and $script:WPlanCur) { Update-WLevelSpreadTip ([string]$script:WPlanCur.Spread); return }
        $p = $null
        try { $p = Get-WritePlanCached; $script:WPlanError = '' } catch { $script:WPlanError = [string]$_.Exception.Message; $script:WPlanMemo = $null }
        if ($p) {
            $script:WPlanCur = $p; Update-WVerifyUi $p.Verify; Update-WLevelSpreadTip ([string]$p.Spread); Show-WritePlan; Update-PatternNotes
            # 12.12 rc9 : page « Ecrire » affichee, vue des choix : « Ce qui va se passer » et ses listes a jour (147)
            if (-not $NoPage -and $tabWr -and $script:WrSel -and [string]$script:WrView -eq 'form' -and $tabs.SelectedTab -eq $tabWr -and -not $script:WrSync) { Update-WrFormView }
            return
        }
    }
    $script:WPlanCur = $null; $script:WPlanFull = ''
    Update-WVerifyUi
    Update-WLevelSpreadTip ''
    Update-PatternNotes
    $ch = @(Get-WriteAdvChanges)
    $t = ''
    if ($ch.Count -gt 0) {
        $t = (T 'options avancées : {0}') -f ($ch -join ', ')
        $t = $t.Substring(0, 1).ToUpper() + $t.Substring(1) + '.'
    }
    $lblWPlan.ResetForeColor()
    if ($lblWPlan.Text -cne $t) { $lblWPlan.Text = $t } else { Update-WPlanTip }
}

function Update-WLevelSpreadTip([string]$line) {
    # 12.11 (version finale, R12) : infobulle de la case « Mesurer la disquette » : celle que vient de poser Update-WLevelUi
    # (140, $script:WLevelTipCur), precedee de la ligne du facteur de la marque disperse du plan affiche (Get-WritePlan,
    # Spread : meme texte que le journal de l ecriture) ; sans conseil, celle d Update-WLevelUi telle quelle. Affichage
    # seulement. Appel : Update-WritePlanUi
    if (-not $chkWLevel -or -not $tip -or -not $script:WLevelTipCur) { return }
    $t = [string]$script:WLevelTipCur
    if ($line) { $t = $line + "`n" + $t }
    if ([string]$tip.GetToolTip($chkWLevel) -cne $t) { $tip.SetToolTip($chkWLevel, $t) }
}

function Update-WVerifyUi($vp = $null) {
    # Case « Sans verification », libelle et champ « Essais » des options avancees, d apres la decision de l ecriture
    # (Get-WriteVerifyPlan, 140). 12.12 rc9 : quand la verification du contenu par l application remplace celle de gw
    # (ByCheck) : case grisee, avec une infobulle qui le dit ; rc10 : champ « Essais » et son libelle grises aussi (les
    # reecritures du controle se font sans la verification de gw), infobulle accordee ; sinon actifs, infobulles de 520. Appel :
    # Update-WritePlanUi ; affichage seulement
    if (-not $chkWNoVerify -or -not $numWRetries) { return }
    if ($null -eq $vp) { $vp = Get-WriteVerifyPlan }
    $on = -not [bool]$vp.ByCheck
    if ($chkWNoVerify -and [bool]$chkWNoVerify.Enabled -ne $on) { $chkWNoVerify.Enabled = $on }
    foreach ($c in @($lblWRetries, $numWRetries)) { if ($c -and [bool]$c.Enabled -ne $on) { $c.Enabled = $on } }
    $t = Get-WriteVerifyText $vp 'tip'
    if ([string]$tip.GetToolTip($chkWNoVerify) -cne $t) { $tip.SetToolTip($chkWNoVerify, $t) }
    $t = Get-WriteVerifyText $vp 'tipn'
    if ([string]$tip.GetToolTip($numWRetries) -cne $t) { $tip.SetToolTip($numWRetries, $t) }
}

function Get-PrecompBoundTip {
    # 12.11 rc4 (R2) : infobulle de la liste « Borne de precompensation », tiree des fonctions qui decident : bornes du
    # reglage automatique et plage d une valeur choisie (constantes que lisent Set-CalibScale et Set-PrecompBound, 230),
    # plafond d une seule disquette (Get-DiskHardNs, Get-LevelAdaptHard, 265 : jamais sous CalHardNsDefault), seuil du
    # controle impose a la courbe d une mesure complete de la disquette, avec le reglage en place (Get-DiskOverNs, 265),
    # borne de la courbe ecrite avec un facteur (Get-WriteFactorPlan, 140, et la mesure sur
    # l image, 276 : en automatique, 400 ns en standard et 470 ns en long track ; une borne choisie, la meme partout)
    $d = "$($script:CalHardNsDefault)"; $mx = "$($script:CalHardMaxNs)"
    return ((T "Borne de précompensation : la plus forte valeur que la calibration du lecteur retient pour un cylindre.") + "`n" +
            ((T "Automatique : {0} ns pour une image standard (cellule de 2 us), {1} ns pour une image long track (le quart de sa cellule de 1,89 us). Valeur choisie, de {2} à {1} ns : la même pour les deux, {0} ns compris. La haute densité prend la moitié de la borne.") -f $d, $mx, "$($script:CalHardMinNs)") + "`n" +
            ((T "Au quart de la cellule, les intervalles écrits atteignent la limite au-delà de laquelle ils seraient lus pour d'autres : la borne ne dépasse pas {0} ns.") -f $mx) + "`n" +
            ((T "Borne d'au moins {0} ns : la courbe d'une seule disquette peut la dépasser quand son besoin est plus fort, jusqu'au quart de la cellule de la piste écrite ({1} ns au plus) ; borne choisie sous {0} ns : elle n'est jamais dépassée.") -f $d, "$($script:CalDiskCapMaxNs)") + "`n" +
            ((T "Avec le réglage actuel, la courbe d'une mesure complète de la disquette impose le contrôle de toutes les pistes après l'écriture dès qu'elle dépasse {0} ns.") -f "$(Get-DiskOverNs)") + "`n" +
            ((T "Une courbe déjà calculée garde la borne de son calcul : la nouvelle borne sert aux calibrations suivantes (le test rapide ramène à la borne en place les valeurs d'une référence calculée avec une borne plus haute). À l'écriture, la borne en place plafonne aussi la courbe multipliée par le facteur de précompensation et la mesure sur l'image : {0} ; une valeur déjà au-dessus n'est jamais augmentée.") -f $(if ($script:CalHardAuto) { (T '{0} ns au plus, {1} ns en long track') -f "$($script:CalHardNsUser)", "$($script:CalHardMaxNs)" } else { (T '{0} ns au plus, long track compris') -f "$($script:CalHardNsUser)" })) + "`n" +
            (T "Enregistrée dans la configuration (precompMaxNs)."))
}

function Update-WBoundUi {
    # 12.11 rc4 (R2) : liste « Borne de precompensation » des options avancees, d apres le reglage (Set-PrecompBound, 230,
    # qui appelle cette fonction) : elements de Get-PrecompBoundChoices (leurs valeurs gardees dans Tag, leurs textes de
    # Get-PrecompBoundText), element du reglage choisi, sous la garde des liaisons (Set-PrecompBoundFromUi ne s execute
    # pas) ; infobulle (Get-PrecompBoundTip). Elements refaits seulement quand le reglage a montrer n y figure pas : liste
    # vide (520 la cree avant les constantes de 560 ; Set-Defaults la remplit au demarrage), ou borne reglee hors du pas
    # de la liste (fichier de configuration) ; jamais pendant un choix de l utilisateur, dont la valeur vient de la liste
    if (-not $cmbWBound) { return }
    $show = if ($script:CalHardAuto) { 0 } else { [int]$script:CalHardNsUser }
    $cur = if ($null -ne $cmbWBound.Tag) { [int[]]@($cmbWBound.Tag) } else { [int[]]@() }
    $sv = $script:SettingSync; $script:SettingSync = $true
    try {
        if ($cmbWBound.Items.Count -eq 0 -or $cmbWBound.Items.Count -ne $cur.Count -or [array]::IndexOf($cur, $show) -lt 0) {
            $cur = [int[]]@(Get-PrecompBoundChoices)
            $cmbWBound.BeginUpdate()
            try {
                $cmbWBound.Items.Clear()
                foreach ($v in $cur) { [void]$cmbWBound.Items.Add((Get-PrecompBoundText $v)) }
                $cmbWBound.Tag = $cur
            } finally { $cmbWBound.EndUpdate() }
        }
        $sel = [array]::IndexOf($cur, $show)
        if ($cmbWBound.SelectedIndex -ne $sel) { $cmbWBound.SelectedIndex = $sel }
    } finally { $script:SettingSync = $sv }
    $t = Get-PrecompBoundTip
    if ([string]$tip.GetToolTip($cmbWBound) -cne $t) { $tip.SetToolTip($cmbWBound, $t) }
}

function Set-PrecompBoundFromUi {
    # 12.11 rc4 (R2) : gestionnaire SelectedIndexChanged de la liste « Borne de precompensation » (520) : reglage pose par
    # Set-PrecompBound (230), ligne de journal quand il change. Rien sous la garde des liaisons (Update-WBoundUi).
    # Operation en cours ou calibration B en attente (Get-AppBusy, CalRedo) : la borne en cours d emploi ne change pas,
    # la liste revient sur le reglage en place, et le journal le dit (le choix n est pas ignore en silence)
    if ($script:SettingSync -or -not $cmbWBound) { return }
    $i = [int]$cmbWBound.SelectedIndex
    $vals = @($cmbWBound.Tag)
    if ($i -lt 0 -or $i -ge $vals.Count) { return }
    if ((Get-AppBusy) -or $script:CalRedo) { Append-Log (T 'Borne de précompensation inchangée : une opération est en cours ou une calibration attend votre décision.'); Update-WBoundUi; return }
    $old = Get-PrecompBoundText
    $ns = [int]$vals[$i]
    Set-PrecompBound ($ns -le 0) $ns
    $new = Get-PrecompBoundText
    if ($new -cne $old) { Append-Log ((T 'Borne de précompensation : {0} (avant : {1}).') -f $new, $old) }
}

function Switch-WAdvView {
    # 12.11 (L9) : clic du lien des options avancees : inverse la case « Mode expert » du bandeau (reglage ui.expert de la
    # configuration, qui affiche aussi les onglets techniques), sauf quand elle est inactive (restauration en cours, 300)
    if (-not $chkExpert.Enabled) { return }
    $chkExpert.Checked = -not $chkExpert.Checked
}

function Update-WSourceLabel {
    # 12.11 (L9, decision DL4) : libelle « Lecteur qui ecrit » du cadre « 2. Disquette et lecteur » : texte de
    # Get-WriteSourceText (112 : lecteur du bandeau, nom et connexion de sa fiche), sur la ligne du titre du cadre, aligne
    # sur son bord droit (ancre a droite : il suit la largeur de la fenetre). Appel : Update-TargetDriveUi (140), au
    # changement de lecteur du bandeau, a Load-Config, a Set-Defaults et apres une action de la fenetre « Lecteurs
    # enregistres » (connexion changee sans que le texte du bandeau change)
    if (-not $lblWSource -or -not $grpWOpt) { return }
    $lblWSource.Text = Get-WriteSourceText
    $lblWSource.Left = $grpWOpt.DisplayRectangle.Right - $lblWSource.PreferredWidth
}

function Set-WriteTabLayout {
    # 12.11 (L9) : disposition de l onglet Ecriture. Places a la suite, mesurees dans la police de la fenetre : rangee 1
    # du cadre 2 (quatre cases, 24 px entre elles), liste « Mesure : » apres son libelle, liste « Lecteur cible »
    # (Set-TargetDriveLayout, 140), libelle du lecteur qui ecrit (Update-WSourceLabel) ; champs des options avancees apres
    # leur libelle, cases du materiel apres le bouton de « Diskdefs : ». Vue : cadre des options avancees affiche avec
    # « Mode expert » (seule difference entre les deux vues),
    # lien et ligne (Update-WAdvLink), onglet remis en haut. Seules les places dans les cadres changent : cadres, bouton,
    # lien et ligne gardent celles de 520 (un onglet defile ne decale rien). Appels : demarrage (600, apres Fit-ControlText,
    # qui fixe la largeur des cases), changement de « Mode expert » (520)
    if (-not $grpWAdv -or -not $lnkWAdv) { return }
    $f = $form.Font
    $x = 12
    foreach ($c in @($chkWPreErase, $chkWSlow, $chkWPostCheck, $chkWUnattended)) {
        $c.Location = New-Object System.Drawing.Point($x, 22)
        $x += $c.PreferredSize.Width + 24
    }
    $cmbWLevelMode.Left = $lblWLevelMode.Left + [System.Windows.Forms.TextRenderer]::MeasureText($lblWLevelMode.Text, $f).Width + 8
    Set-TargetDriveLayout
    Update-WSourceLabel
    $numWRetries.Left = $lblWRetries.Left + [System.Windows.Forms.TextRenderer]::MeasureText($lblWRetries.Text, $f).Width + 6
    $numWRepair.Left = $lblWRepair.Left + [System.Windows.Forms.TextRenderer]::MeasureText($lblWRepair.Text, $f).Width + 6
    # Rangee de « Diskdefs : » : cases du materiel a 8 px du bouton et l une de l autre ; en mode expert, l onglet defile a
    # la taille par defaut et sa barre verticale retire 17 px au cadre : la case TG43 tient dans le cadre (maquette : 314 et
    # 525, case TG43 coupee de 5 px par la barre)
    $chkWHard.Left = $btnWDiskdefs.Right + 8
    $chkWTG43.Left = $chkWHard.Left + $chkWHard.PreferredSize.Width + 8
    $numWWarmMin.Left = $lblWWarmMin.Left + [System.Windows.Forms.TextRenderer]::MeasureText($lblWWarmMin.Text, $f).Width + 8
    $lblWWarmMinU.Left = $numWWarmMin.Right + 6
    if ($cmbWBound -and $lblWBound) { $cmbWBound.Left = $lblWBound.Left + [System.Windows.Forms.TextRenderer]::MeasureText($lblWBound.Text, $f).Width + 8 }   # 12.11 rc4 (R2)
    $grpWAdv.Visible = [bool]$chkExpert.Checked
    Set-PatternWLayout                                     # 12.15 rc3
    Update-WAdvLink
    $tabW.AutoScrollPosition = New-Object System.Drawing.Point(0, 0)
}

function Set-PatternWLayout {
    # Etiquette de l onglet « Ecriture » : sous le lien des options avancees, a la hauteur de son texte ; le cadre de ces options
    # (Mode expert) descend d autant, et retrouve sa place de 520 sans texte. Places relatives au lien : l onglet peut etre defile
    if (-not $lblWPat -or -not $lnkWAdv -or -not $grpWAdv) { return }
    $h = 0; if ([string]$lblWPat.Text) { $h = [int]$lblWPat.GetPreferredSize((New-Object System.Drawing.Size($lblWPat.Width, 0))).Height }
    if ($lblWPat.Height -ne $h) { $lblWPat.Height = $h }
    $y = $lnkWAdv.Top + 24; if ($lblWPat.Top -ne $y) { $lblWPat.Top = $y }
    $lblWPat.Visible = ($h -gt 0)
    $y = $lnkWAdv.Top + 28; if ($h -gt 0) { $y += $h + 4 }
    if ($grpWAdv.Top -ne $y) { $grpWAdv.Top = $y }
}
