# ============================== FONCTIONS : CONFIGURATION ======================

# --- Reglages a source unique (12.8, point 7) ----------------------------------
# Table $script:SettingDefs (040-etat-formats). Une valeur passe toujours par Set-Setting : bornes et type
# (ConvertTo-SettingValue), stockage (Set-SettingStore), recopie dans les controles d onglet lies sous la garde de
# reentrance $script:SettingSync, puis reglages et affichages dependants (Update-SettingDependents, aiguillage statique).
# Les gestionnaires propres des controles (Update-SlowUi, Update-PrecompForImage...) restent attaches a leurs controles :
# ils s executent a chaque changement, qu il vienne de l utilisateur ou de Set-Setting. Les dialogues (frmHomeCalib,
# frmClean) lisent le reglage a leur ouverture et l ecrivent quand l action est lancee. Un seul Import-Settings
# (Load-Config), Export-Settings (Save-Config) et Reset-Settings (Set-Defaults) pour tous les reglages de la table.

function ConvertTo-SettingValue([string]$k, $v) {
    # Valeur ramenee au type et aux bornes du reglage $k ; absente, tableau ou illisible : defaut. Enum : code exact, ou
    # ancien texte traduit (Legacy, francais ou anglais), ou rang entier (Json 'index', configuration 12.7)
    $d = $script:SettingDefs[$k]
    if (-not $d) { return $null }
    if ($null -eq $v -or $v -is [array]) { return $d.Def }
    switch ($d.Type) {
        'bool' {
            if ($v -is [bool]) { return $v }
            $s = ([string]$v).Trim()
            if ($s -eq 'True') { return $true }
            if ($s -eq 'False') { return $false }
            return $d.Def
        }
        'int' {
            if ($v -is [bool]) { return $d.Def }
            $x = 0.0
            if (-not [double]::TryParse(([string]$v).Trim(), [System.Globalization.NumberStyles]::Float, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$x) -or [double]::IsNaN($x) -or [double]::IsInfinity($x)) { return $d.Def }
            return [int][math]::Max([double]$d.Min, [math]::Min([double]$d.Max, [math]::Round($x)))
        }
        'double' {
            if ($v -is [bool]) { return $d.Def }
            $x = 0.0
            if (-not [double]::TryParse(([string]$v).Trim(), [System.Globalization.NumberStyles]::Float, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$x) -or [double]::IsNaN($x) -or [double]::IsInfinity($x)) { return $d.Def }
            return [double][math]::Max([double]$d.Min, [math]::Min([double]$d.Max, $x))
        }
        'string' {
            # 12.8 (lot 4b) : texte libre (chemin de la liste de reference) ; booleen : defaut
            if ($v -is [bool]) { return $d.Def }
            return ([string]$v).Trim()
        }
        'enum' {
            $s = [string]$v
            foreach ($c in $d.Codes) { if ($c -ceq $s) { return $c } }
            if ($d.Legacy -and $d.Legacy.ContainsKey($s)) { return $d.Legacy[$s] }
            if ($d.Json -eq 'index' -and $v -isnot [bool]) {
                $x = 0.0
                if ([double]::TryParse($s.Trim(), [System.Globalization.NumberStyles]::Float, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$x) -and $x -eq [math]::Floor($x) -and $x -ge 0 -and $x -lt $d.Codes.Count) { return $d.Codes[[int]$x] }
            }
            return $d.Def
        }
    }
    return $d.Def
}

function Get-Setting([string]$k) {
    # Valeur courante du reglage $k. Reglages a variable propre (Var) : la variable, que lisent aussi le code existant,
    # les fins de test et l enveloppe du prechauffage de make-test (CalWarmupMinutes)
    switch ($k) {
        'warmMinutes'        { return [double]$script:CalWarmupMinutes }
        'precompThresholdNs' { return [int]$script:PrecompThresholdNs }
        'jitterOk'           { return [int]$script:JitterOk }
        'jitterWatch'        { return [int]$script:JitterWatch }
        'contentKMid'        { return [double]$script:ContentKMid }     # 12.8.1 : niveaux de la mesure sur l image (276)
        'contentKLow'        { return [double]$script:ContentKLow }
        'contentKeepMeasures' { return [int]$script:ContentKeepMeasures }   # 12.9 (D6) : relectures gardees (276)
        'fluxSplice'         { return [bool]$script:FluxSpliceOn }          # 12.15 rc2 (A1) : point de fin d ecriture (040)
    }
    return $script:Settings[$k]
}

function Set-SettingStore([string]$k, $v) {
    # Stockage d une valeur deja bornee ; seuils de jitter : paire bornee par Set-JitterThresholds (A SURVEILLER au moins
    # 10 ns au-dessus de SAIN)
    switch ($k) {
        'warmMinutes'        { $script:CalWarmupMinutes = [double]$v; return }
        'precompThresholdNs' { $script:PrecompThresholdNs = [int]$v; return }
        'jitterOk'           { Set-JitterThresholds ([int]$v) ([int]$script:JitterWatch); return }
        'jitterWatch'        { Set-JitterThresholds ([int]$script:JitterOk) ([int]$v); return }
        'contentKMid'        { $script:ContentKMid = [double]$v; return }
        'contentKLow'        { $script:ContentKLow = [double]$v; return }
        'contentKeepMeasures' { $script:ContentKeepMeasures = [int]$v; return }
        'fluxSplice'         { $script:FluxSpliceOn = [bool]$v; return }
    }
    $script:Settings[$k] = $v
}

function Set-SettingCtlValue($c, [string]$k, $v) {
    # Valeur affichee par un controle lie (CheckBox, ComboBox dans l ordre des codes, NumericUpDown borne a ses limites) ;
    # propriete modifiee seulement si elle change (pas d evenement inutile)
    if ($c -is [System.Windows.Forms.CheckBox]) { if ($c.Checked -ne [bool]$v) { $c.Checked = [bool]$v } }
    elseif ($c -is [System.Windows.Forms.ComboBox]) {
        # 12.11 (lot LN-b) : avec des lecteurs enregistres, la liste du bandeau porte des lecteurs et le reglage drive leur
        # connexion : le lecteur choisi reste s il est sur cette connexion, sinon le lecteur retenu pour elle (112)
        if ($k -eq 'drive' -and $script:DriveReg.Count -gt 0) { Sync-DriveCombo; return }
        $i = [array]::IndexOf([string[]]$script:SettingDefs[$k].Codes, [string]$v)
        if ($i -lt $c.Items.Count -and $c.SelectedIndex -ne $i) { $c.SelectedIndex = $i }
    }
    elseif ($c -is [System.Windows.Forms.NumericUpDown]) {
        $x = [decimal]$v
        if ($x -lt $c.Minimum) { $x = $c.Minimum } elseif ($x -gt $c.Maximum) { $x = $c.Maximum }
        if ($c.Value -ne $x) { $c.Value = $x }
    }
}

function Set-Setting([string]$k, $v, $from = $null) {
    # Nouvelle valeur du reglage $k : bornee, stockee si elle change, recopiee dans les controles lies (sauf $from, le
    # controle qui l a changee ; valeur inchangee : controles resynchronises), puis propagee. Garde sauvegardee et
    # retablie : un appel imbrique ne leve pas la garde d un appel en cours
    if (-not $script:SettingDefs.Contains($k)) { return }
    $nv = ConvertTo-SettingValue $k $v
    $cur = Get-Setting $k
    if (-not ($null -ne $cur -and $cur -eq $nv -and $cur.GetType() -eq $nv.GetType())) { Set-SettingStore $k $nv }
    $nv = Get-Setting $k
    $sv = $script:SettingSync; $script:SettingSync = $true
    try {
        if ($script:SettingCtl.ContainsKey($k)) {
            foreach ($c in @($script:SettingCtl[$k])) { if ($c -and -not $c.IsDisposed -and -not [object]::ReferenceEquals($c, $from)) { Set-SettingCtlValue $c $k $nv } }
        }
    } finally { $script:SettingSync = $sv }
    Update-SettingDependents $k
}

function Register-SettingCtl([string]$k, $c) {
    # Liaison directe d un controle d onglet au reglage $k : toute modification du controle (utilisateur, code, fin de
    # test) passe par Set-Setting, sauf sous la garde (recopie par Set-Setting). Aucune valeur posee ici : Set-Defaults,
    # puis Load-Config, initialisent les controles au demarrage
    if (-not $script:SettingCtl.ContainsKey($k)) { $script:SettingCtl[$k] = New-Object System.Collections.ArrayList }
    [void]$script:SettingCtl[$k].Add($c); $script:SettingOf[$c] = $k
    # 12.11 (lot LN-b) : liste du bandeau, element au-dela des six connexions (lecteur enregistre) : le reglage drive recoit
    # sa connexion (Get-DriveConn, 112)
    if ($c -is [System.Windows.Forms.CheckBox]) { $c.Add_CheckedChanged({ if (-not $script:SettingSync) { Set-Setting $script:SettingOf[$this] $this.Checked $this } }) }
    elseif ($c -is [System.Windows.Forms.ComboBox]) { $c.Add_SelectedIndexChanged({ if (-not $script:SettingSync -and $this.SelectedIndex -ge 0) { $kk = $script:SettingOf[$this]; $cd = $script:SettingDefs[$kk].Codes[$this.SelectedIndex]; if ($kk -eq 'drive' -and $this.SelectedIndex -ge @($script:SettingDefs[$kk].Codes).Count) { $cd = Get-DriveConn ([string]$this.SelectedItem) }; Set-Setting $kk $cd $this } }) }
    elseif ($c -is [System.Windows.Forms.NumericUpDown]) { $c.Add_ValueChanged({ if (-not $script:SettingSync) { Set-Setting $script:SettingOf[$this] $this.Value $this } }) }
}

function Update-SettingDependents([string]$k) {
    # Propagation d un changement : aiguillage statique (appels visibles par impact.ps1 et par static-check). Les controles
    # lies portent deja leurs gestionnaires (ecriture lente, mode de calibration, profil, mesure de qualite) ; restent ici
    # les reglages sans controle propre ou affiches ailleurs : duree du prechauffage (textes et cases de l onglet
    # Ecriture), mesure de la disquette (case cochee et verrouillee en test rapide, D5) ; lot 2 : lecteur de la
    # restauration (cadre 1, D10) et ligne du format detecte (D11) ; format de la comparaison (format saisi, ligne du format
    # detecte, D13) ; lot 4b : liste de reference de la Bibliotheque (dechargee, relue a la prochaine demande)
    switch ($k) {
        'warmMinutes'      { Update-SlowUi }
        'levelBeforeWrite' { Update-SlowUi }
        'levelBeforeWriteMode' { Update-SlowUi; Update-RsRules }      # 12.8 (S3) : liste active, texte de la case de la mesure ; 12.10 (relecture de la RC) : regles de la restauration (mesure complete)
        'drive'            { Update-RsDrive }
        'restoreFormat'    { Update-RsFmtFound; Update-RsCalib }   # 12.10 (relecture de la RC) : regles et infobulle selon le lecteur cible
        'restoreRegular'   { Update-RsCalib }                      # 12.15 rc3 : regles, infobulle et bouton « Courbe » de la page Restauration
        'compareFormat'    { Update-CmpFmtFound }
        'libDat'           { Reset-LibDat }
        'patternTable'     { Update-WritePlanUi }                  # 12.15 rc3 : la table change ce que l onglet Ecriture annonce
        'targetHeadFix'    { if ($script:PatternEnd) { try { Update-PatternEnd } catch { } } }   # 12.15 rc4 : le remede montre par le rappel (143) suit ce reglage
        'trackLenFix'      { Update-WritePlanUi }                  # 12.15 rc3 : pistes ecartees de la mesure : mesure sur l image possible ou non
        'eraseHfreqPasses' { Update-WritePlanUi }                  # 12.15 rc3 : nombre d effacements annonce
        'hardErase'        { Update-WritePlanUi }                  # 12.15 rc3 : effacement renforce des pistes difficiles annonce
    }
}

function Get-SettingText([string]$k, $v) {
    # Texte de la valeur $v dans la langue de l interface (element de la liste liee) : enregistre sous LegacyKey pour une
    # 12.7 ; sans liste liee : le code
    $d = $script:SettingDefs[$k]
    $i = [array]::IndexOf([string[]]$d.Codes, [string]$v)
    if ($i -ge 0 -and $script:SettingCtl.ContainsKey($k)) {
        foreach ($c in @($script:SettingCtl[$k])) { if ($c -is [System.Windows.Forms.ComboBox] -and $i -lt $c.Items.Count) { return [string]$c.Items[$i] } }
    }
    return [string]$v
}

function Reset-Settings {
    # Set-Defaults : defaut de la table pour chaque reglage
    foreach ($k in @($script:SettingDefs.Keys)) { Set-Setting $k $script:SettingDefs[$k].Def }
}

function Import-Settings($cfg, [string[]]$Only = @(), [string[]]$Except = @()) {
    # Load-Config : chaque reglage lu a sa cle (enum : code d abord, sinon ancien texte traduit de LegacyKey), puis
    # Set-Setting ; cle absente : defaut. Duree du prechauffage : lignes de journal de la 12.6 (valeur illisible, ou
    # ramenee aux bornes). Only / Except : reglages lus a cet appel (Load-Config lit chaque reglage une fois, a la
    # place qu il avait en 12.7)
    foreach ($k in @($script:SettingDefs.Keys)) {
        if ($Only.Count -gt 0 -and $Only -notcontains $k) { continue }
        if ($Except -contains $k) { continue }
        $d = $script:SettingDefs[$k]
        $sec = Get-Cfg $cfg $d.Sec $null
        $raw = Get-Cfg $sec $d.Key $null
        if ($d.LegacyKey) {
            $ok = $false
            if ($null -ne $raw -and $raw -isnot [array]) { foreach ($c in $d.Codes) { if ($c -ceq [string]$raw) { $ok = $true } } }
            if (-not $ok) { $raw = Get-Cfg $sec $d.LegacyKey $null }
        }
        $v = ConvertTo-SettingValue $k $raw
        if ($k -eq 'warmMinutes' -and $null -ne $raw) {
            $wd = 0.0
            if ($raw -isnot [bool] -and $raw -isnot [array] -and [double]::TryParse(([string]$raw).Trim(), [System.Globalization.NumberStyles]::Float, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$wd) -and -not [double]::IsNaN($wd) -and -not [double]::IsInfinity($wd)) {
                if ($v -ne $wd) { Append-Log ((T "Préchauffage du lecteur (calWarmupMinutes) de {0} min ramené à {1} min : il va de 0 à {2} min.") -f "$raw", "$v", "$($d.Max)") }
            } else { Append-Log ((T "Préchauffage du lecteur (calWarmupMinutes) illisible ({0}) : {1} min par défaut.") -f "$raw", "$($d.Def)") }
        }
        Set-Setting $k $v
    }
}

function Export-Settings($cfg) {
    # Save-Config : chaque reglage ecrit a sa cle (Json 'index' : rang ; Text : texte traduit aussi sous LegacyKey) ;
    # section creee si elle manque
    foreach ($k in @($script:SettingDefs.Keys)) {
        $d = $script:SettingDefs[$k]
        if (-not $cfg.Contains($d.Sec)) { $cfg[$d.Sec] = @{} }
        $v = Get-Setting $k
        if ($d.Json -eq 'index') { $cfg[$d.Sec][$d.Key] = [int][math]::Max(0, [array]::IndexOf([string[]]$d.Codes, [string]$v)) }
        else { $cfg[$d.Sec][$d.Key] = $v }
        if ($d.Text) { $cfg[$d.Sec][$d.LegacyKey] = Get-SettingText $k $v }
    }
}

function Update-LegacyCleanDefault($cfg) {
    # 12.8 (D9) : nettoyage de l onglet Outils a 3 x 500 ms par defaut ; la 12.7 ecrivait son defaut, 3 x 100 ms, a chaque
    # enregistrement. Configuration d une version anterieure (aucune cle 12.8 : write.calibWarmup, ui.homeCalHeads) avec
    # exactement l ancien defaut : nouveau defaut, ligne de journal ; toute autre valeur est gardee. Load-Config, apres
    # Import-Settings
    if ($null -ne (Get-Cfg (Get-Cfg $cfg 'write' $null) 'calibWarmup' $null) -or $null -ne (Get-Cfg (Get-Cfg $cfg 'ui' $null) 'homeCalHeads' $null)) { return }
    if ((Get-Setting 'cleanPasses') -ne 3 -or (Get-Setting 'cleanLinger') -ne 100) { return }
    Set-Setting 'cleanLinger' $script:SettingDefs['cleanLinger'].Def
    Append-Log ((T "Nettoyage de l'onglet Outils : ancien réglage par défaut (3 passes, {0} ms par position) remplacé par le nouveau, 3 passes de {1} ms par position, comme le préréglage « Standard » de la fenêtre « Nettoyage des têtes ».") -f '100', "$(Get-Setting 'cleanLinger')")
}

function Update-LegacyLevelMode($cfg) {
    # 12.8.1 (spec-1281 § C.6) : liste « Mesure : » de l onglet Ecriture. Configuration d une version anterieure (section
    # write sans contentCalc) a « rapide » : la 12.8 ecrivait son defaut a chaque enregistrement, defaut et choix explicite
    # ne se distinguent pas : mesure sur l image a ecrire, ligne de journal ; « complete » (choix explicite, la 12.8 ayant
    # « rapide » pour defaut) gardee. contentCalc est ecrit au prochain enregistrement : migration faite une fois.
    # Load-Config, apres Import-Settings des reglages de l ecriture lente
    $w = Get-Cfg $cfg 'write' $null
    if ($null -eq $w -or $null -ne (Get-Cfg $w 'contentCalc' $null)) { return }
    if ((Get-Setting 'levelBeforeWriteMode') -ne 'quick') { return }
    Set-Setting 'levelBeforeWriteMode' 'content'
    Append-Log (T "Mesure de la disquette avant l'écriture lente : la liste « Mesure : » passe de « rapide » à « sur l'image à écrire », la nouvelle mesure de la version 12.8.1. Pour revenir à la calibration rapide, choisissez « rapide, au motif ».")
}

function Update-LegacyEraseMode($cfg) {
    # 12.8.2 : case « Effacer avant d ecrire » (write.preErase, auparavant « Pre-effacer chaque piste »). Configuration
    # d une version anterieure (section write sans le marqueur eraseMode = 'hfreq') avec la case decochee : son sens
    # change (double densite : effacement haute frequence, et non plus pre-effacement en continu), elle est recochee une
    # fois, ligne de journal ; Save-Config ecrit le marqueur, le choix suivant de l utilisateur est garde. Load-Config,
    # apres la lecture de la case
    $w = Get-Cfg $cfg 'write' $null
    if ($null -eq $w -or [string](Get-Cfg $w 'eraseMode' '') -eq 'hfreq') { return }
    if ($chkWPreErase.Checked) { return }
    $chkWPreErase.Checked = $true
    Append-Log (T "Case « Effacer avant d'écrire » (auparavant « Pré-effacer chaque piste ») recochée, une seule fois : son effet change dans cette version. Sur une disquette double densité, elle efface désormais les pistes en haute fréquence avant l'écriture, au lieu du pré-effacement en continu qui coûtait de la marge de lecture ; en haute densité, elle pré-efface comme avant. Décochez-la de nouveau si vous ne voulez aucun effacement avant l'écriture.")
}

function Update-LegacyZoneFix($cfg) {
    # 12.12 : case « Corriger les zones ecartees de l attendu (lecteur cible) » (write.zoneFix), cochee par defaut en
    # 12.11, decochee par defaut en 12.12 : les relectures par le lecteur cible n ont pas confirme les ecarts vus par le
    # lecteur qui ecrit, et la correction eloignait la disquette de ce que lit le lecteur cible. Configuration d une
    # version anterieure (section write sans le marqueur zoneFixDef = 'off') avec la case cochee : elle est decochee une
    # fois, ligne de journal ; Save-Config ecrit le marqueur, le choix suivant de l utilisateur est garde. Load-Config,
    # apres la lecture de la case
    # 12.13 rc3 : cochee par defaut de nouveau. Relectures par le lecteur cible du 05/12/2026 (hors depot : une image
    # pleine ecrite quatre fois sur la meme disquette, case decochee puis cochee) : par blocs de cylindres, l ecart a
    # l attendu vu par le lecteur qui ecrit se retrouvait a la lecture du lecteur cible, et la correction des zones l a
    # reduit (score moyen relu 86 -> 80). Configuration d une version anterieure (section write sans le marqueur
    # zoneFixDef1213 = 'on') avec la case decochee : cochee une fois, ligne de journal ; le marqueur ecrit par Save-Config
    # garde ensuite le choix de l utilisateur. Nouvelle cle : Save-Config ecrit toujours zoneFixDef = 'off', marqueur que la
    # 12.12 a la 12.13 rc2 attendent pour laisser la case telle quelle si l utilisateur relance une de ces versions
    $w = Get-Cfg $cfg 'write' $null
    if ($null -eq $w -or [string](Get-Cfg $w 'zoneFixDef1213' '') -eq 'on') { return }
    if ($chkWZones.Checked) { return }
    $chkWZones.Checked = $true
    Append-Log (T "Case « Corriger les zones écartées de l'attendu (lecteur cible) » cochée, une seule fois : elle est de nouveau cochée par défaut dans cette version. Sur des écritures relues par un lecteur cible, l'écart des zones vu par le lecteur qui écrit se retrouvait à la lecture du lecteur cible, et la correction l'a réduit. Décochez-la dans les options avancées de l'onglet « Écriture » ou dans la page « Paramètres » si vous n'en voulez pas.")
}

function Test-ContentLevelSettings($cfg) {
    # 12.8.1 (spec-1281 § A.4) : niveaux moyen et bas de la mesure sur l image (contentKMid, contentKLow, configuration
    # seulement) controles ensemble au chargement : valeurs lisibles et dans les bornes de la table, et bas <= moyen - 0,2 ;
    # sinon les deux defauts, ligne de journal. Load-Config, apres Import-Settings
    $w = Get-Cfg $cfg 'write' $null
    $bad = $false
    foreach ($k in @('contentKMid', 'contentKLow')) {
        $raw = Get-Cfg $w $k $null
        if ($null -eq $raw) { continue }
        $x = ConvertTo-FiniteOrNull $raw
        if ($null -eq $x -or [math]::Abs([double]$x - [double](Get-Setting $k)) -gt 1e-9) { $bad = $true }
    }
    $m = [double](Get-Setting 'contentKMid'); $l = [double](Get-Setting 'contentKLow')
    if ($l -gt $m - 0.2 + 1e-9) { $bad = $true }
    if (-not $bad) { return }
    $rm = Get-Cfg $w 'contentKMid' $m; $rl = Get-Cfg $w 'contentKLow' $l
    $dm = [double]$script:SettingDefs['contentKMid'].Def; $dl = [double]$script:SettingDefs['contentKLow'].Def
    Set-Setting 'contentKMid' $dm; Set-Setting 'contentKLow' $dl
    Append-Log ((T "Niveaux de la mesure sur l'image (contentKMid, contentKLow) incohérents ({0} ; {1}) : {2} et {3} par défaut. Le niveau bas va de 0 à 0,5, le niveau moyen de 0,3 à 0,8, et le niveau bas reste inférieur d'au moins 0,2 au niveau moyen.") -f "$rm", "$rl", (Format-UiNum $dm '0.0#'), (Format-UiNum $dl '0.0#'))
}

# --- Configuration -------------------------------------------------------------
function Set-Defaults {
    Set-PrecompBound $true   # 12.7 : bareme double densite ; 12.11 rc4 (R2) : borne de precompensation automatique, liste des options avancees a jour (230)
    $script:HomeCalFmt = 'amiga.amigados'
    $txtDev.Text = ''
    $chkTime.Checked = $false

    $txtLibRoot.Text = ''
    $txtLibFilter.Text = ''
    $chkLibImgOnly.Checked = $false
    # 12.8 (lot 4a) : options de la recherche et filtres de la liste des resultats (non enregistres)
    $chkLibInDirs.Checked = $false
    $chkLibHideMod.Checked = $false
    $chkLibOrig.Checked = $false
    if ($cmbLibFmt.Items.Count -gt 0) { $cmbLibFmt.SelectedIndex = 0 }
    if ($cmbLibLang.Items.Count -gt 0) { $cmbLibLang.SelectedIndex = 0 }
    # 12.12 (lot B) : affichage de la Bibliotheque (applique par Update-Library)
    $script:LibView = 'large'; $script:LibGameColW = 0; $script:LibGameColUser = $false; $script:LibPaneW = 0; $script:LibFilesH = 0

    $txtWFile.Text = ''
    $cmbWFmt.SelectedIndex = 0
    $script:WrTabKeep = $null; $script:WrTabBack = $false   # etape 12p : reglages d avant le prereglage de la page « Ecrire » (147) oublies
    $chkWPreErase.Checked = $true
    $chkWEraseEmpty.Checked = $true
    $chkWNoVerify.Checked = $false
    $chkWReverse.Checked = $false
    $chkWHard.Checked = $false
    $chkWTG43.Checked = $false
    $numWRetries.Value = 10
    $chkWPrecomp.Checked = $true
    $txtWPrecomp.Text = $script:PrecompStd
    $txtWPrecomp1.Text = $script:PrecompStd
    Set-PrecompFieldsOwner -Unknown            # 12.15 rc2 (C3) : valeurs par defaut, pour aucun couple de lecteurs
    $chkWPostCheck.Checked = $true
    $numWRepair.Value = 3
    $chkWZones.Checked = $true                 # 12.11 rc7 (R16) : correction par zones (lecteur cible) ; 12.12 : decochee par defaut ; 12.13 rc3 : cochee
    # 12.8 (point 7) : reglages de la table (lecteur, mode de calibration, ecriture lente, prechauffages et leur duree,
    # mesure de la disquette, profil precomp, seuil de famille, carte « Calibrer le lecteur », mesure de l onglet
    # Qualite, seuils de jitter, nettoyage de l onglet Outils) : defauts de la table, y compris le seuil precompThresholdNs
    # (12.7 : non remis par defaut)
    Reset-Settings
    Update-SlowUi
    $lblWProfileInfo.Text = ''
    $txtWTracks.Text = ''
    $cmbWDensel.SelectedIndex = 0
    $txtWFakeIdx.Text = ''
    $txtWDiskdefs.Text = ''

    $txtRFile.Text = ''
    $cmbRFmt.SelectedIndex = 0
    $numRevs.Value = 5
    $numRRetries.Value = 10
    $txtRTracks.Text = ''
    $chkRRaw.Checked = $false
    $chkRRev.Checked = $false
    $cmbRDensel.SelectedIndex = 0
    $txtRDiskdefs.Text = ''

    $txtCvIn.Text = ''
    $txtCvOut.Text = ''
    $cmbCvFmt.SelectedIndex = 0
    $txtCvTracks.Text = ''

    $cmbAlHead.SelectedIndex = 2
    $txtAlCyls.Text = '0,10,20,30,40,50,60,70'
    $numAlRevs.Value = 3
    $chkAlLoop.Checked = $false
    $numAlPause.Value = 2
    $chkAlGuide.Checked = $false

    $txtCmpRef.Text = ''
    # 12.8 (D13) : format de la comparaison (compareFormat, detection automatique) remis par Reset-Settings
    $numCmpRetries.Value = 10
    $txtCmpResult.Text = (T "Compare le contenu physique d'une disquette à une image de référence (IPF, ADF, SCP, HFE...).`r`n`r`n") +
                         (T "Principe : la référence est convertie par gw dans le format de décodage choisi, la disquette est`r`n") +
                         (T "lue dans ce même format, puis les deux fichiers sont comparés octet par octet, secteur par secteur.`r`n`r`n") +
                         (T "Détection automatique (par défaut) : format déduit de la référence, puis vérifié sur deux pistes de la`r`ndisquette avant la lecture complète.`r`n`r`n") +
                         (T "Limite : seules les pistes décodables dans ce format sont comparées. Les pistes de protection`r`n") +
                         (T "(non-AmigaDOS) d'un IPF n'apparaissent pas dans la comparaison. Le flux brut (SCP) n'est jamais`r`n") +
                         (T "identique d'une lecture à l'autre : il n'existe pas de comparaison bit à bit au niveau flux.")

    $numSeek.Value = 0
    $txtEraseTracks.Text = ''
    $script:CleanPrefs = @{ Wet = $true; Cyls = 80; Preset = 0 }      # fenetre de nettoyage : humide, 80 pistes, Standard
    $numPin.Value = 2
    $cmbPinLvl.SelectedIndex = 0

    foreach ($k in $script:DelayCtrls.Keys) {
        $c = $script:DelayCtrls[$k]
        $c.Chk.Checked = $false
        $c.Num.Value = $c.Def
    }

    # 12.8 (D10, D13) : restauration a un seul lecteur (celui du bandeau) ; format (restore.formatChoice) dans la table
    $txtRsDir.Text = ''; $txtRsName.Text = ''
    Update-RsRules; Reset-RsSteps; Update-RsFmtFound
    $cmbHelpAct.SelectedItem = 'write'
    $txtC.Text = 'write --erase-empty --retries=10 --precomp 40=140 "jeu.ipf"'   # 12.8.2 : sans --pre-erase (disquette double densite)
    Update-CurveButton $txtWFile.Text
    # 12.10 : liste « Lecteur cible » du lecteur du bandeau (choix par lecteur source, gardes comme les calibrations :
    # $script:TargetDrives n est pas remis)
    Update-TargetDriveUi
}

function Backup-ConfigBeforeRef([string[]]$keys, [string]$why = 'replace', [string]$Protect = '') {
    # 12.8 (lot 1c, point 4) : copie octet pour octet du fichier de configuration sur disque (dernier etat enregistre, qui
    # contient encore la reference en place), juste avant qu une reference existante soit remplacee ($why 'replace' :
    # Complete-PrecompCalib, toute calibration complete) ou effacee ('reset' : Reset-CalibProfiles). Rien si aucune des
    # cles n a de courbe (courbe d un autre calcul en attente du choix comprise) ou sans fichier. Nom :
    # <fichier>.ref-<familles>-<AAAAMMJJ-HHMM>.bak, a cote du fichier, date de la plus recente des references remplacees
    # (meme nom : meme reference, copie remplacee par l etat plus recent) ; date de modification de la copie mise a l heure
    # de la copie (rotation : copies les plus recentes, meme apres le retablissement manuel d une ancienne copie).
    # Rotation : ConfigRefBackupKeep copies gardees, les plus anciennes <fichier>.ref-*.bak supprimees (copies de
    # l application seulement), une ligne de journal par fichier. Echec de la copie : une ligne de journal, l operation
    # continue, sans rotation. Retablir une copie reste manuel (application fermee). Renvoie le chemin de la copie ou $null
    # 12.11 (L7) : motif 'back' (Restore-CalibBack, 240 : retour a une calibration precedente, qui annule le retour si la
    # copie echoue) : si le nom calcule existe deja (annuler un retour : la copie d origine de la calibration retablie
    # porte la date de la courbe remplacee), la copie prend le suffixe -r<AAAAMMJJ-HHmmss> avant .bak, puis -2, -3... si ce
    # nom existe aussi : un retour n ecrase jamais une copie. Elle reste couverte par la rotation <fichier>.ref-*.bak.
    # Fichier de configuration absent : echec note comme celui de la copie. $Protect : copie que la rotation de cet appel
    # ne supprime jamais (la copie lue par le retour)
    $oc = $script:OldCalib
    $cvs = @{}
    foreach ($k in @($keys | Where-Object { $_ } | Sort-Object -Unique)) {
        # 12.10 : cle de magasin « lecteur|cle », ou cle de courbe du lecteur courant ; courbes du magasin
        $p = Split-DriveCurveKey $k; $sk = Get-DriveCurveKey $p.Drive $p.Key
        $cv = Get-DriveCurve $p.Drive $p.Key
        if (-not $cv -and $oc -and $oc.Curves -and $oc.Curves.Contains($sk)) { $cv = $oc.Curves[$sk] }
        if ($cv) { $cvs[$sk] = $cv }
    }
    if ($cvs.Count -eq 0) { return $null }
    $cfg = [string]$script:ConfigFile
    if (-not $cfg -or (-not (Test-Path -LiteralPath $cfg -PathType Leaf) -and $why -ne 'back')) { return $null }
    $newest = @($cvs.Keys | Sort-Object { Get-CurveDate $cvs[$_] } -Descending)[0]
    $dt = Get-CurveDate $cvs[$newest]
    $stamp = if ($dt -ne [datetime]::MinValue) { $dt.ToString('yyyyMMdd-HHmm', [System.Globalization.CultureInfo]::InvariantCulture) } else { 'sans-date' }
    $fams = @($cvs.Keys | ForEach-Object { $ck = (Split-DriveCurveKey $_).Key; if ($ck -like 'hd*') { 'hd' } elseif ($ck -like 'long*') { 'long' } else { 'std' } } | Sort-Object -Unique)
    $leaf = [System.IO.Path]::GetFileName($cfg); $dir = Split-Path -Parent $cfg
    $bak = Join-Path $dir ($leaf + '.ref-' + ($fams -join '+') + '-' + $stamp + '.bak')
    if ($why -eq 'back' -and (Test-Path -LiteralPath $bak)) {
        # 12.11 (L7, m6) : nom deja pris : suffixe -r<date de la copie>, puis -2, -3... (jamais d ecrasement)
        $rb = Join-Path $dir ($leaf + '.ref-' + ($fams -join '+') + '-' + $stamp + '-r' + (Get-Date).ToString('yyyyMMdd-HHmmss', [System.Globalization.CultureInfo]::InvariantCulture))
        $bak = $rb + '.bak'; $i = 1
        while (Test-Path -LiteralPath $bak) { $i++; $bak = $rb + '-' + $i + '.bak' }
    }
    $famTxt = (@($fams | ForEach-Object { Get-CalibFamilyName $_ })) -join ', '
    $dateTxt = [string]$cvs[$newest].Date
    try {
        # File.Copy : copie du fichier seul (jamais dans un dossier de ce nom), remplace une copie de meme nom ; 12.11 :
        # jamais avec le motif back
        [System.IO.File]::Copy($cfg, $bak, ($why -ne 'back'))
        [System.IO.File]::SetLastWriteTime($bak, (Get-Date))
    } catch {
        $msg = ([string]$(if ($_.Exception.InnerException) { $_.Exception.InnerException.Message } else { $_.Exception.Message })).Trim().TrimEnd('.')
        if ($why -eq 'reset') { Append-Log ((T "Configuration non sauvegardée avant l'effacement des calibrations ({0}) : {1}. L'effacement continue sans copie.") -f "$famTxt", "$msg") }
        elseif ($why -eq 'back') { Append-Log ((T "Configuration non sauvegardée avant le retour à une calibration précédente ({0}) : {1}. Retour annulé : rien n'est modifié.") -f "$famTxt", "$msg") }
        else { Append-Log ((T "Configuration non sauvegardée avant le remplacement de la référence {0} : {1}. La calibration continue sans copie.") -f "$famTxt", "$msg") }
        return $null
    }
    if ($why -eq 'reset') { Append-Log ((T "Configuration sauvegardée avant l'effacement des calibrations (référence {0} du {1}) : {2}") -f "$famTxt", "$dateTxt", "$bak") }
    elseif ($why -eq 'back') { Append-Log ((T "Configuration sauvegardée avant le retour à une calibration précédente (référence {0} du {1}) : {2}") -f "$famTxt", "$dateTxt", "$bak") }
    else { Append-Log ((T "Configuration sauvegardée avant le remplacement de la référence {0} du {1} : {2}") -f "$famTxt", "$dateTxt", "$bak") }
    $keep = [math]::Max(1, [int]$script:ConfigRefBackupKeep)
    $protName = if ($Protect) { [System.IO.Path]::GetFileName($Protect) } else { '' }
    try {
        $bakName = [System.IO.Path]::GetFileName($bak)
        $all = @(Get-ChildItem -LiteralPath $dir -File -ErrorAction Stop | Where-Object { $_.Name -like ($leaf + '.ref-*.bak') -and $_.Name -ne $bakName } | Sort-Object LastWriteTime -Descending)
        foreach ($f in @($all | Select-Object -Skip ($keep - 1))) {
            if ($protName -and $f.Name -eq $protName) { continue }   # 12.11 (L7) : copie lue par le retour, jamais supprimee ici
            try { Remove-Item -LiteralPath $f.FullName -Force -ErrorAction Stop; Append-Log ((T "Ancienne sauvegarde de configuration supprimée ({1} gardées) : {0}") -f "$($f.FullName)", "$keep") } catch { }
        }
    } catch { }
    return $bak
}

function Export-CurveView($oc) {
    # 12.10 : bloc write.precompCurves : vue du lecteur courant (les neuf cles, haute densite seulement avec une courbe),
    # courbe d un autre calcul en attente du choix comprise ; format de la 12.9, qu elle relit tel quel
    $drv = [string]$cmbDrive.Text
    $curvesCfg = [ordered]@{}
    foreach ($k in $script:CurveKeys) {
        $cv = $script:PrecompCurves[$k]
        $sk = Get-DriveCurveKey $drv $k
        if (-not $cv -and $oc -and $oc.Curves.Contains($sk)) { $cv = $oc.Curves[$sk] }
        if (-not $cv -and $k -like 'hd*') { continue }   # 12.7 : cles haute densite ecrites seulement avec une courbe (configuration DD inchangee)
        $curvesCfg[$k] = ConvertTo-CurveConfig $cv
    }
    return $curvesCfg
}

function Export-DriveCurves($oc) {
    # 12.10 : bloc write.driveCurves : magasin de tous les lecteurs, « lecteur|cle » -> courbe, cles triees ; courbes d un
    # autre calcul en attente du choix gardees telles quelles ; une 12.9 ignore ce bloc (et le perd si elle enregistre)
    $o = [ordered]@{}
    $keys = @(@(Get-DriveCurveKeys) + @($(if ($oc -and $oc.Curves) { @($oc.Curves.Keys) })) | Where-Object { $_ } | Sort-Object -Unique)
    foreach ($sk in $keys) {
        $cv = $script:DriveCurves[$sk]
        if (-not $cv -and $oc -and $oc.Curves.Contains($sk)) { $cv = $oc.Curves[$sk] }
        if ($cv) { $o[$sk] = ConvertTo-CurveConfig $cv }
    }
    return $o
}

function Import-DriveCurves($pcv, $dcv, [string]$drive) {
    # 12.10 : courbes de la configuration -> magasin $script:DriveCurves (vide d abord). Bloc driveCurves ($dcv, 12.10) s il
    # existe ; sinon (configuration 12.9) chaque courbe du bloc precompCurves ($pcv) est rangee sous son lecteur (champ drive),
    # une courbe sans lecteur sous $drive (lecteur de la configuration, global.drive). Courbe d un autre calcul
    # (Test-CurveCalcOk) mise de cote. Rend @{ Old (cle de magasin -> courbe, dans l ordre lu) ; N (courbes reprises) ;
    # Migrated (bloc 12.9 lu) ; Drives (lecteurs des courbes lues, tries) }
    $script:DriveCurves = @{}
    $old = [ordered]@{}; $n = 0; $migrated = $false; $drives = @{}
    if ($dcv) {
        foreach ($p in @($dcv.PSObject.Properties)) {
            $sk = [string]$p.Name
            if ($sk.LastIndexOf('|') -le 0) { continue }
            $cv = ConvertFrom-CurveConfig $p.Value
            if (-not $cv) { continue }
            $kd = [string](Split-DriveCurveKey $sk).Drive
            # Courbe sans lecteur (champ drive vide) sous une cle ordinaire : lecteur de la cle (la calibration rapide et le
            # facteur de marque controlent le lecteur de la courbe) ; cle croisee source>cible (12.10, etape 2) : source (Drive,
            # le lecteur qui ecrit) et cible (Target, le lecteur qui relit) de la cle quand les champs sont vides, sinon gardes
            $kx = Split-CrossDrive $kd
            if ($kx) { if (-not [string]$cv.Drive) { $cv.Drive = [string]$kx.Src }; if (-not [string]$cv.Target) { $cv.Target = [string]$kx.Tgt } }
            elseif (-not [string]$cv.Drive) { $cv.Drive = $kd }
            $drives[$kd] = $true
            if (Test-CurveCalcOk $cv) { $script:DriveCurves[$sk] = $cv; $n++ } else { $old[$sk] = $cv }
        }
    } elseif ($pcv) {
        foreach ($k in $script:CurveKeys) {
            $cv = ConvertFrom-CurveConfig (Get-Cfg $pcv $k $null)
            if (-not $cv) { continue }
            $migrated = $true
            if (-not [string]$cv.Drive) { $cv.Drive = $drive }
            $sk = Get-DriveCurveKey ([string]$cv.Drive) $k
            $drives[[string]$cv.Drive] = $true
            if (Test-CurveCalcOk $cv) { $script:DriveCurves[$sk] = $cv; $n++ } else { $old[$sk] = $cv }
        }
    }
    return @{ Old = $old; N = $n; Migrated = $migrated; Drives = @($drives.Keys | Sort-Object) }
}

function Read-DriveCurves($pcv, $dcv, [string]$drive) {
    # 12.11 (L7) : courbes d une configuration lues sans effet sur le magasin (retour a une calibration precedente,
    # Read-CalibBackup) : memes regles qu au chargement, par Import-DriveCurves elle-meme, appelee telle quelle, le magasin
    # en place etant remis ensuite, meme en cas d erreur (finally) ; une seule lecture des blocs, et Import-DriveCurves
    # reste celle de la 12.10. Rend @{ Curves (cle de magasin -> courbe du calcul actuel ou conservee) ; Old (courbes d un
    # autre calcul) ; N ; Migrated ; Drives }
    $keep = $script:DriveCurves
    $r = $null; $cur = @{}
    try {
        $r = Import-DriveCurves $pcv $dcv $drive
        $cur = $script:DriveCurves
    } finally { $script:DriveCurves = $keep }
    return @{ Curves = $cur; Old = $r.Old; N = $r.N; Migrated = $r.Migrated; Drives = $r.Drives }
}

function Read-CalibBackup([string]$path) {
    # 12.11 (L7) : une copie de la configuration (<fichier>.*.bak : copies .ref-, .calib-, .lecteurs- et copies manuelles),
    # lue sans rien changer : toutes ses courbes, du calcul actuel ou non (Read-DriveCurves : bloc driveCurves, sinon
    # courbes d une configuration 12.9 rangees sous leur lecteur, a defaut sous le lecteur de cette copie), et son bloc
    # drives (registre des lecteurs enregistres de son epoque, $null sans bloc ; Resolve-DriveOfEra, 112). Lecture dans un
    # try : fichier absent ou illisible, JSON tronque : Ok faux, Why (message). Sans bloc write ou sans courbe : Ok vrai,
    # aucune courbe. Rend @{ Ok ; Why ; Path ; Name ; When (date de la copie) ; Curves (cle de magasin -> courbe, cles
    # triees) ; Drives ; Drive (lecteur de la copie, global.drive) }
    $res = @{ Ok = $false; Why = ''; Path = $path; Name = ''; When = [datetime]::MinValue; Curves = [ordered]@{}; Drives = $null; Drive = '' }
    try {
        $res.Name = [System.IO.Path]::GetFileName($path)
        $fi = New-Object System.IO.FileInfo($path)
        if (-not $fi.Exists) { throw (New-Object System.IO.FileNotFoundException($path)) }
        $res.When = $fi.LastWriteTime
        $cfg = [System.IO.File]::ReadAllText($path, [System.Text.Encoding]::UTF8) | ConvertFrom-Json
        $res.Drives = Get-Cfg $cfg 'drives' $null
        $res.Drive = [string](ConvertTo-SettingValue 'drive' (Get-Cfg (Get-Cfg $cfg 'global' $null) 'drive' $null))
        $w = Get-Cfg $cfg 'write' $null
        if ($w) {
            $rd = Read-DriveCurves (Get-Cfg $w 'precompCurves' $null) (Get-Cfg $w 'driveCurves' $null) $res.Drive
            foreach ($sk in @(@($rd.Curves.Keys) + @($rd.Old.Keys) | Sort-Object -Unique)) {
                $cv = $rd.Curves[$sk]; if (-not $cv) { $cv = $rd.Old[$sk] }
                if ($cv) { $res.Curves[[string]$sk] = $cv }
            }
        }
        $res.Ok = $true
    } catch {
        $res.Ok = $false; $res.Curves = [ordered]@{}
        $res.Why = ([string]$(if ($_.Exception.InnerException) { $_.Exception.InnerException.Message } else { $_.Exception.Message })).Trim().TrimEnd('.')
    }
    return $res
}

function Get-CalibBackFiles([int]$Max = 40) {
    # 12.11 (L7) : copies lues par le retour a une calibration precedente : <fichier>.*.bak du dossier de la configuration
    # (copies .ref- et .calib- de l application, .lecteurs- des lecteurs enregistres, copies manuelles), les $Max plus
    # recentes. La copie de secours du registre (<fichier>.lecteurs) n en est pas. Chemins rendus un a un
    $cfg = [string]$script:ConfigFile
    if (-not $cfg) { return }
    $leaf = [System.IO.Path]::GetFileName($cfg); $dir = Split-Path -Parent $cfg
    if (-not $dir -or -not (Test-Path -LiteralPath $dir -PathType Container)) { return }
    $fs = @(Get-ChildItem -LiteralPath $dir -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -like ($leaf + '.*.bak') } | Sort-Object -Property @{ Expression = { $_.LastWriteTime }; Descending = $true }, @{ Expression = { $_.Name }; Descending = $true })
    foreach ($f in @($fs | Select-Object -First ([math]::Max(1, $Max)))) { [string]$f.FullName }
}

function Export-TargetDrives {
    # 12.10 : bloc write.targetDrive : lecteur cible des ecritures par lecteur source (Set-TargetDrive, 140), « source » ->
    # « cible », sources triees ; entrees sans effet (cible vide, egale a la source ou inconnue : Get-TargetDrive) omises ;
    # une 12.9 ignore ce bloc
    $o = [ordered]@{}
    if ($null -eq $script:TargetDrives) { return $o }
    foreach ($s in @($script:TargetDrives.Keys | Sort-Object)) { $t = Get-TargetDrive ([string]$s); if ($t) { $o[[string]$s] = $t } }
    return $o
}

function Import-TargetDrives($o) {
    # 12.10 : bloc write.targetDrive -> $script:TargetDrives (vide d abord) ; objet de la configuration (ConvertFrom-Json) ou
    # table ; entree illisible (source ou cible vide, cible egale a la source, lecteur inconnu de la liste du bandeau :
    # Get-DriveIds) ignoree et comptee. Rend @{ N ; Bad }
    $script:TargetDrives = @{}
    $n = 0; $bad = 0
    if ($null -eq $o -or $o -is [array] -or $o -is [string] -or $o -is [ValueType]) { return @{ N = 0; Bad = 0 } }
    $pairs = @()
    if ($o -is [System.Collections.IDictionary]) { foreach ($k in @($o.Keys)) { $pairs += ,@([string]$k, $o[$k]) } }
    else { foreach ($p in @($o.PSObject.Properties)) { $pairs += ,@([string]$p.Name, $p.Value) } }
    $ids = Get-DriveIds                    # tableau protege par la virgule : pas de @() autour de l appel
    foreach ($pr in $pairs) {
        $s = ([string]$pr[0]).Trim(); $t = ([string]$pr[1]).Trim()
        if (-not $s -or -not $t -or $s -eq $t -or $ids -notcontains $s -or $ids -notcontains $t) { $bad++; continue }
        $script:TargetDrives[$s] = $t; $n++
    }
    return @{ N = $n; Bad = $bad }
}

function Get-FileStamp([string]$path) {
    # 12.15 : « taille|date de modification » d un fichier ; '' s il est absent ou inaccessible
    try { $f = New-Object System.IO.FileInfo($path); if ($f.Exists) { return "$($f.Length)|$($f.LastWriteTimeUtc.Ticks)" } } catch { }
    return ''
}

function Test-ConfigSaved([string]$path, [string]$json) {
    # 12.15 : vrai si le dernier enregistrement ($script:LastCfgSave) a ecrit ce contenu dans ce fichier et si le fichier est
    # encore celui que Studio a ecrit : meme taille et meme date. Date differente (un partage reseau peut l arrondir apres
    # coup) : le texte du fichier decide, sans rien reecrire
    $l = $script:LastCfgSave
    if (-not $l -or [string]$l.Path -cne $path -or [string]$l.Json -cne $json) { return $false }
    $st = Get-FileStamp $path
    if (-not $st) { return $false }
    if ($st -ceq [string]$l.Stamp) { return $true }
    try { if ([System.IO.File]::ReadAllText($path, [System.Text.Encoding]::UTF8) -ceq [string]$l.Text) { $l.Stamp = $st; return $true } } catch { }
    return $false
}

function Get-ConfigHoldLine([string]$why) {
    # 12.15 : ligne de journal d une configuration presente que Studio ne peut pas lire. Une commande gw enregistre d elle-meme
    # la configuration (Start-Gw) : la ligne le dit, le fichier serait alors garde de cote puis remplace
    return ((T "Configuration « {0} » présente mais impossible à lire ({1}) : valeurs par défaut pour l'instant. Studio n'y enregistre rien tant qu'elle reste inaccessible, pour ne pas effacer vos réglages et vos calibrations. Fermez l'application, puis relancez-la quand ce fichier est de nouveau accessible. Une opération lancée avant cette relance peut le remplacer par les réglages de la séance : il est alors d'abord gardé sous un nom qui commence par « {2} ».") -f [System.IO.Path]::GetFileName([string]$script:ConfigFile), $why.Trim().TrimEnd('.'), ([System.IO.Path]::GetFileName([string]$script:ConfigFile) + '.illisible-'))
}

function Copy-ConfigBad([string]$path) {
    # Etape 12r : configuration gardee de cote sous <fichier>.illisible-<AAAAMMJJ-HHmmss>, suffixe -2, -3... si le nom est pris (forme
    # de Backup-ConfigForDrives, 112) : une copie n en ecrase jamais une autre. Le meme fichier deja garde (meme taille, meme
    # date, que la copie conserve) n est pas copie de nouveau. Rend le nom de la copie ; echec : exception
    $leaf = [System.IO.Path]::GetFileName($path); $src = New-Object System.IO.FileInfo($path)
    foreach ($f in @(Get-ChildItem -LiteralPath (Split-Path -Parent $path) -Filter ($leaf + '.illisible-*') -File -ErrorAction SilentlyContinue)) {
        if ($f.Length -eq $src.Length -and $f.LastWriteTimeUtc -eq $src.LastWriteTimeUtc) { return $f.Name }
    }
    $base = $path + '.illisible-' + (Get-Date).ToString('yyyyMMdd-HHmmss', [System.Globalization.CultureInfo]::InvariantCulture)
    $bad = $base; $i = 1
    while (Test-Path -LiteralPath $bad) { $i++; $bad = $base + '-' + $i }
    [System.IO.File]::Copy($path, $bad, $false)
    return [System.IO.Path]::GetFileName($bad)
}

function Test-ConfigFree {
    # 12.15 : Save-Config peut-elle ecrire ? Fichier de configuration non lu au demarrage ($script:CfgHold, Load-Config) et
    # present maintenant : il est d abord garde sous un nom date (Copy-ConfigBad) ; copie impossible : faux, rien n est ecrit ;
    # etape 12r : sauf un fichier lu et illisible (Bad), remplace quand meme : ses reglages ne servent plus a Studio ; ligne prete
    # dans Lost, ecrite par Save-Config une fois le fichier vraiment remplace. Une seule
    # ligne de journal par etat, jamais une par tentative. Fichier absent (premier lancement) : vrai. Tried : enregistrement
    # demande, meme si le fichier est absent (son ecriture peut echouer, puis le dossier revenir : Test-ConfigUntouched)
    $h = $script:CfgHold
    if (-not $h -or $h.Kept -or [string]$h.Path -cne [string]$script:ConfigFile) { return $true }
    $h.Tried = $true
    if (-not (Test-Path -LiteralPath $h.Path)) { return $true }
    try { $nb = [string](Copy-ConfigBad ([string]$h.Path)); $h.Kept = $true; $h.Lost = '' } catch {
        if ($h.Bad) {
            $h.Lost = (T 'Configuration illisible impossible à garder ({0}) : elle est remplacée par les réglages de cette séance.') -f ([string]$_.Exception.GetBaseException().Message).Trim().TrimEnd('.')
            return $true
        }
        if (-not $h.Line) { $h.Line = Get-ConfigHoldLine ([string]$_.Exception.GetBaseException().Message); Append-Log $h.Line }
        return $false
    }
    $n = [System.IO.Path]::GetFileName([string]$h.Path)
    if ($h.Bad) { $h.Line = (T 'Configuration illisible gardée sous le nom {0} ; le prochain enregistrement en écrira une nouvelle.') -f $nb }
    else { $h.Line = ((T "Configuration « {0} » de nouveau accessible : gardée sous le nom « {1} » avant d'être remplacée par les réglages de cette séance. Pour retrouver vos réglages et vos calibrations d'avant, fermez l'application et mettez une copie de « {1} » à la place de « {0} ».") -f $n, $nb) }
    Append-Log $h.Line
    return $true
}

function Test-ConfigUntouched {
    # 12.15 : fermeture (600) : configuration presente, non lue au demarrage, et aucun enregistrement demande depuis (ni
    # commande gw, ni reglage enregistre) : elle reste telle quelle, un nouveau demarrage la relira
    $h = $script:CfgHold
    return [bool]($h -and -not $h.Tried -and [string]$h.Path -ceq [string]$script:ConfigFile -and (Test-Path -LiteralPath $h.Path))
}

function Save-Config {
    if ($null -ne $script:UiMarks) { Add-UiMark (T 'enregistrement de la configuration') }
    $swCfg = [System.Diagnostics.Stopwatch]::StartNew()   # 12.12 (vitesse) : duree au journal, case « Chrono » (Add-UiTiming, 110)
    $delays = @{}
    foreach ($k in $script:DelayCtrls.Keys) {
        $c = $script:DelayCtrls[$k]
        $delays[$k] = @{ on = [bool]$c.Chk.Checked; val = [int]$c.Num.Value }
    }
    $oc = $script:OldCalib          # calibrations d un autre calcul en attente du choix : gardees telles quelles
    # 12.10 : bloc precompCurves = vue du lecteur courant (lisible par une 12.9) ; bloc driveCurves = magasin de tous les
    # lecteurs, cles « lecteur|cle » (Export-DriveCurves) ; niveaux d une reference mise de cote : reference cherchee dans
    # le magasin de leur lecteur
    $curvesCfg = Export-CurveView $oc
    $dcCfg = Export-DriveCurves $oc
    $lvCfg = @(@($script:LevelShifts.Values) | Where-Object { $_ } | ForEach-Object { ConvertTo-LevelConfig $_ })
    if ($oc) { $lvCfg += @(@($oc.Levels.Values) | Where-Object { $_ -and -not (Get-DriveCurve ([string]$_.Drive) ([string]$_.RefKey)) } | ForEach-Object { ConvertTo-LevelConfig $_ }) }
    # 12.8 (lot 1c, § 10.2) : memoire par marque de disquette (une 12.7 l ignore)
    $brCfg = @(@($script:LevelBrands) | Where-Object { $_ } | ForEach-Object { ConvertTo-LevelBrandConfig $_ })
    # 12.8.1 (spec-1281 § C.5) : facteurs mesures des lecteurs (mesure de la disquette sur l image, un enregistrement par
    # tete mesuree) ; une 12.8 les ignore. 12.10 : lecteur cible des ecritures par lecteur source (Export-TargetDrives) ;
    # le bloc targetCorrection de la correction « lecteur cible » Dk n est plus ecrit (une 12.9 relit sa configuration sans lui)
    $cmCfg = @(@($script:ContentMeasures) | Where-Object { $_ } | ForEach-Object { ConvertTo-ContentConfig $_ })
    $tdCfg = Export-TargetDrives
    # 12.11 : lecteurs enregistres (Export-DriveRegistry, 112) : bloc drives, au premier niveau ; $null tant que personne
    # n a enregistre de lecteur (le fichier garde les cles exactes de la 12.10) ; une 12.10 ignore ce bloc et le perd si
    # elle enregistre : la copie de secours <fichier>.lecteurs le garde (Save-DriveRescue, apres l ecriture reussie)
    $drCfg = Export-DriveRegistry
    $cfg = [ordered]@{
        _comment = (T 'Configuration GreaseweazleGUI - régénérée automatiquement. Supprimable sans risque.')
        _saved   = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
        window   = @{
            width  = $(if ($form.WindowState -eq 'Normal') { $form.Width }  else { $form.RestoreBounds.Width })
            height = $(if ($form.WindowState -eq 'Normal') { $form.Height } else { $form.RestoreBounds.Height })
            split = $split.SplitterDistance; maximized = ($form.WindowState -eq 'Maximized')
            logVisible = -not $split.Panel2Collapsed
        }
        global   = @{ device = $txtDev.Text; time = [bool]$chkTime.Checked }   # 12.11 rc3 (R3) : detectNone retire (plus de detection au demarrage)
        # 12.12 (lot B) : affichage choisi ; rc8 : panneau du jeu et liste de ses fichiers regles a la souris (0 : automatique)
        library  = @{ root = $txtLibRoot.Text; imagesOnly = [bool]$chkLibImgOnly.Checked; view = [string]$script:LibView; paneW = [int]$script:LibPaneW; filesH = [int]$script:LibFilesH }
        write    = @{
            file = $txtWFile.Text; format = $cmbWFmt.Text
            preErase = [bool]$chkWPreErase.Checked; eraseEmpty = [bool]$chkWEraseEmpty.Checked
            eraseMode = 'hfreq'                # 12.8.2 : marqueur de migration de la case (Update-LegacyEraseMode)
            noVerify = [bool]$chkWNoVerify.Checked; reverse = [bool]$chkWReverse.Checked
            hardSectors = [bool]$chkWHard.Checked; genTg43 = [bool]$chkWTG43.Checked
            retries = [int]$numWRetries.Value
            precompOn = [bool]$chkWPrecomp.Checked; precomp = $txtWPrecomp.Text; precomp1 = $txtWPrecomp1.Text
            postCheck = [bool]$chkWPostCheck.Checked; repairMax = [int]$numWRepair.Value
            zoneFix = [bool]$chkWZones.Checked  # 12.11 rc7 (R16) : correction par zones au controle d une ecriture pour un lecteur cible ; une version anterieure ignore cette cle
            zoneFixDef = 'off'                 # 12.12 : marqueur de migration de la case ; garde pour la 12.12 a la 12.13 rc2 (sans lui, elles decocheraient la case une fois)
            zoneFixDef1213 = 'on'              # 12.13 rc3 : marqueur de migration de la case (Update-LegacyZoneFix), cochee par defaut de nouveau
            precompStd = $(if ($oc -and $oc.Std -and -not $script:PrecompCurves['std']) { $oc.Std } else { $script:PrecompStd })
            precompLong = $(if ($oc -and $oc.Long -and -not $script:PrecompCurves['long']) { $oc.Long } else { $script:PrecompLong })
            precompMaxNs = [int]$script:CalHardNsUser   # borne des valeurs calibrees (300 a 470 ns, 400 par defaut ; 12.7 : celle de la double densite, la haute densite en prend la moitie)
            precompMaxAuto = [bool]$script:CalHardAuto  # 12.11 rc4 (R2) : borne automatique (precompMaxNs vaut alors 400) ; faux : valeur choisie, 400 ns comprise ; une version anterieure ignore cette cle
            calibVersion = $script:Version     # version de l application qui a enregistre (information)
            calibCalc = $script:CalibCalc      # calcul de calibration courant ; chaque courbe porte le sien (calc)
            calibAlgo = $script:CalibAlgo
            precompCurves = $curvesCfg
            driveCurves = $dcCfg               # 12.10 : courbes de tous les lecteurs (« lecteur|cle ») ; une 12.9 ignore ce bloc
            levelAlgo = $script:LevelFormat; levelShifts = $lvCfg   # 12.8 (G2) : format 'lvl1', relu par une 12.7
            levelBrand = [string]$script:LevelBrand; levelBrands = $brCfg
            contentCalc = $script:ContentCalc; driveFactors = $cmCfg   # 12.8.1 (marqueur de migration : Update-LegacyLevelMode)
            targetDrive = $tdCfg               # 12.10 : lecteur cible des ecritures, par lecteur source (Export-TargetDrives)
            tracks = $txtWTracks.Text; densel = $cmbWDensel.Text
            fakeIndex = $txtWFakeIdx.Text; diskdefs = $txtWDiskdefs.Text
        }
        read     = @{
            file = $txtRFile.Text; format = $cmbRFmt.Text
            revs = [int]$numRevs.Value; retries = [int]$numRRetries.Value
            tracks = $txtRTracks.Text; raw = [bool]$chkRRaw.Checked; reverse = [bool]$chkRRev.Checked
            densel = $cmbRDensel.Text; diskdefs = $txtRDiskdefs.Text
        }
        convert  = @{ input = $txtCvIn.Text; output = $txtCvOut.Text; format = $cmbCvFmt.Text; tracks = $txtCvTracks.Text }
        # 12.8 (D13) : compare.format (12.7) n est plus ecrit ; le format est compare.formatChoice (Export-Settings)
        compare  = @{ reference = $txtCmpRef.Text; retries = [int]$numCmpRetries.Value }
        align    = @{ head = $cmbAlHead.Text; cyls = $txtAlCyls.Text; revs = [int]$numAlRevs.Value; loop = [bool]$chkAlLoop.Checked; pause = [int]$numAlPause.Value
                      guide = [bool]$chkAlGuide.Checked
                      # 12.14 : scores finis seulement (un NaN ou un infini relu fausserait « vs ref »)
                      reference = $(if ($script:AlignRef) { $r = @{}; foreach ($k in $script:AlignRef.Keys) { $rv = [double]$script:AlignRef[$k].Score; if (-not [double]::IsNaN($rv) -and -not [double]::IsInfinity($rv)) { $r[$k] = $rv } }; $r } else { $null })
                      referenceLabel = $script:AlignRefLabel }
        tools    = @{
            seek = [int]$numSeek.Value; eraseTracks = $txtEraseTracks.Text
            cleanWet = [bool]$script:CleanPrefs.Wet; cleanCyls = [int]$script:CleanPrefs.Cyls; cleanPreset = [int]$script:CleanPrefs.Preset
            pin = [int]$numPin.Value; pinLevel = $cmbPinLvl.Text
        }
        delays   = $delays
        free     = @{ command = $txtC.Text; helpAction = $cmbHelpAct.Text }
        ui       = @{ expert = [bool]$chkExpert.Checked; homeCalFormat = [string]$script:HomeCalFmt }   # type de la carte Calibration
        # 12.8 (D10, D13) : restore.source, restore.target et restore.format (12.7) ne sont plus ecrits : ils disparaissent
        # au premier enregistrement ; le format est restore.formatChoice, reglage de la table (Export-Settings)
        restore  = @{ folder = $txtRsDir.Text }
    }
    # 12.8 (point 7) : reglages de la table (global.drive ; write.calMode, slowWrite, slowWarmup, calibWarmup,
    # calWarmupMinutes, levelBeforeWrite, levelBeforeWriteMode, contentKMid et contentKLow (12.8.1), precompProfileCode et precompProfile, precompThresholdNs ; ui.homeCalHeads,
    # homeCalCyls et curveTrend (12.9, lot 1, A1-tendance) ; align.presetCode et preset ; quality ; tools.passes et linger ; restore.formatChoice ;
    # compare.formatChoice ; library.dat, lot 4b), puis, pendant
    # une operation surchargee (D4 : ecriture depuis la Bibliotheque ; lot 2 : restauration), reglages de l onglet
    # Ecriture d avant l operation
    if ($drCfg) { $cfg['drives'] = $drCfg }    # 12.11 : lecteurs enregistres
    # 12.11 rc8 (R17) : recalages des courbes croisees et derniere ecriture pour chaque lecteur cible (172), blocs
    # write.targetRecal2 et write.lastTargetWrite2 (12.12 rc5 : regle unique de la courbe ecrite pour un lecteur cible)
    # ecrits seulement quand ils ont une entree ; une version anterieure les ignore. Le bloc write.targetRecal d une
    # version anterieure, lu au chargement (TargetRecalLegacy), est rendu tel quel : cette version y retrouve ses
    # recalages, appris sous sa regle ; avec lui, write.targetRecal2 est ecrit meme vide (un recalage annule ici ne
    # revient pas du bloc anterieur au chargement suivant)
    $trCfg = Export-TargetRecal; $lwCfg = Export-LastTargetWrites
    if ($null -ne $script:TargetRecalLegacy) { $cfg.write['targetRecal'] = $script:TargetRecalLegacy }
    if ($trCfg.Count -gt 0 -or $null -ne $script:TargetRecalLegacy) { $cfg.write['targetRecal2'] = $trCfg }
    if ($lwCfg.Count -gt 0) { $cfg.write['lastTargetWrite2'] = $lwCfg }
    $rsCfg = Export-TargetRecalSince   # 12.15 rc2 (C5.2) : dates d oubli des relectures, bloc ignore par une version anterieure
    if ($rsCfg.Count -gt 0) { $cfg.write['targetRecalSince'] = $rsCfg }
    $ptCfg = Export-PatternTables      # 12.15 rc3 : tables par motif (143), que le reglage soit coche ou non ; une version anterieure ignore ce bloc
    if ($ptCfg.Count -gt 0) { $cfg.write['patternTables'] = $ptCfg }
    Export-Settings $cfg
    if ($script:OpOverride) { Set-OpOverrideConfig $cfg }
    # 12.15 rc2 (D8-g) : enregistrement seulement quand le contenu change (environ 90 ecritures par seance sur le partage
    # reseau, la plupart identiques) : contenu compare sans _saved (date de l enregistrement, differente a chaque appel) a
    # celui du dernier enregistrement de ce fichier ($script:LastCfgSave) ; identique, et fichier encore tel que Studio l a
    # ecrit (Test-ConfigSaved) : rien n est ecrit. Erreur d ecriture : faux, et l appel suivant reessaie (-ErrorAction Stop :
    # sans lui, l erreur de Set-Content est seulement affichee et l echec passait pour une reussite)
    $cfg.Remove('_saved')
    $cmpJson = $cfg | ConvertTo-Json -Depth 8
    $cfPath = [string]$script:ConfigFile
    if (Test-ConfigSaved $cfPath $cmpJson) {
        if ($drCfg -and $script:DriveRescueFail) { [void](Save-DriveRescue $drCfg) }   # etape 12r : copie des lecteurs ratee : essayee de nouveau
        return $true
    }
    if (-not (Test-ConfigFree)) { return $false }
    $cfg.Insert(1, '_saved', (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'))
    try {
        $cfTxt = $cfg | ConvertTo-Json -Depth 8
        $cfTxt | Set-Content -LiteralPath $script:ConfigFile -Encoding UTF8 -ErrorAction Stop
        $script:LastCfgSave = @{ Path = $cfPath; Json = $cmpJson; Text = ($cfTxt + [System.Environment]::NewLine); Stamp = (Get-FileStamp $cfPath) }
        if ($script:CfgHold -and $script:CfgHold.Lost) { $script:CfgHold.Line = [string]$script:CfgHold.Lost; Append-Log $script:CfgHold.Line }   # etape 12r
        $script:CfgHold = $null
        if ($drCfg) { [void](Save-DriveRescue $drCfg) }   # 12.11 : copie de secours du registre, si son contenu a change
        if (-not (Save-PatternRescue $ptCfg)) { $script:LastCfgSave = $null }   # 12.15 rc3 : copie de secours des tables par motif (143) ; echec : l appel suivant reessaie
        if ($chkTime -and $chkTime.Checked) { Add-UiTiming (T 'enregistrement de la configuration') $swCfg.ElapsedMilliseconds }
        return $true
    } catch {
        $script:LastCfgSave = $null                       # 12.15 rc2 (D8-g) : l appel suivant reessaie
        Append-Log ((T "ERREUR sauvegarde configuration : {0}") -f "$($_.Exception.Message)")
        return $false
    }
}

function Get-Cfg($obj, [string]$name, $default) {
    if ($null -ne $obj -and ($obj.PSObject.Properties.Name -contains $name) -and $null -ne $obj.$name) { return $obj.$name }
    return $default
}

function Set-Num($ctrl, $value) {
    try {
        $v = [decimal]$value
        if ($v -lt $ctrl.Minimum) { $v = $ctrl.Minimum }
        if ($v -gt $ctrl.Maximum) { $v = $ctrl.Maximum }
        $ctrl.Value = $v
    } catch { }
}

function Set-Combo($ctrl, $value) {
    if ([string]::IsNullOrEmpty($value)) { return }
    if ($ctrl.Items.Contains($value)) { $ctrl.SelectedItem = $value }
    elseif ($ctrl.DropDownStyle -ne 'DropDownList') { $ctrl.Text = $value }
}

function Load-Config {
    $script:LastCfgSave = $null    # 12.15 rc2 (D8-g) : le prochain Save-Config ecrit
    # 12.15 : fichier absent (premier lancement), ou partage reseau coupe : rien n est dit ; s il est la au premier
    # enregistrement, il est garde de cote avant d etre remplace (Test-ConfigFree)
    $script:CfgHold = $null; $hold = @{ Path = [string]$script:ConfigFile; Kept = $false; Tried = $false; Bad = $false; Line = '' }
    if (-not (Test-Path -LiteralPath $script:ConfigFile)) { $script:CfgHold = $hold; $h = [string](Get-PatternAloneLine); if ($h) { Append-Log $h }; return $false }
    # 12.15 : lecture refusee (fichier tenu par un autre programme, partage coupe), fichier vide ou sans objet JSON : trois
    # nouvelles lectures, 250 ms entre elles (un autre poste peut etre en train de l ecrire). $raw nul : fichier jamais lu
    $cfg = $null; $raw = $null; $why = ''
    for ($i = 1; $i -le 4; $i++) {
        if ($i -gt 1) { Start-Sleep -Milliseconds 250 }
        $cfg = $null; $raw = $null; $why = ''
        try {
            $raw = "$(Get-Content -LiteralPath $script:ConfigFile -Raw -Encoding UTF8 -ErrorAction Stop)"   # fichier vide : '', jamais nul
            if ($raw.Trim()) { $cfg = $raw | ConvertFrom-Json -ErrorAction Stop }
            if ($cfg -isnot [System.Management.Automation.PSCustomObject]) { throw (T 'contenu inattendu') }
            break
        } catch { $why = [string]$_.Exception.Message }
    }
    if ($why -and $null -eq $raw) {
        # Ni lu, ni copiable : aucun enregistrement avant qu une copie reussisse (Test-ConfigFree)
        $hold.Line = Get-ConfigHoldLine $why; $script:CfgHold = $hold; Append-Log $hold.Line
        return $false
    }
    if ($why) {
        Append-Log ((T "Configuration illisible, valeurs par défaut conservées : {0}") -f $why)
        # 12.15 rc3 (etape 12j) : fichier garde tel quel : le premier enregistrement le remplacera ; etape 12r : nom date (Copy-ConfigBad)
        try {
            $bad = [string](Copy-ConfigBad ([string]$script:ConfigFile))
            Append-Log ((T 'Configuration illisible gardée sous le nom {0} ; le prochain enregistrement en écrira une nouvelle.') -f $bad)
        } catch {
            # Etape 12r : copie impossible : essayee de nouveau au prochain enregistrement, qui a lieu dans tous les cas
            # (Test-ConfigFree) ; un fichier vide n a rien a perdre
            $hold.Line = (T 'Configuration illisible non gardée : {0}') -f ([string]$_.Exception.Message).Trim()
            if ($raw.Trim()) { $hold.Bad = $true; $script:CfgHold = $hold; $hold.Line += ' ' + (T "Le prochain enregistrement essaiera encore de la garder, puis la remplacera dans tous les cas : pour ne pas la perdre, copiez ce fichier vous-même avant.") }
            Append-Log $hold.Line
        }
        $h = [string](Get-PatternAloneLine); if ($h) { Append-Log $h }
        return $false
    }

    $win = Get-Cfg $cfg 'window' $null
    if ($win) {
        $w = [int](Get-Cfg $win 'width' $form.Width); $h = [int](Get-Cfg $win 'height' $form.Height)
        # Largeur enregistree avec le minimum de 800 px des versions anterieures a la 12.6 : portee au minimum actuel, la
        # hauteur enregistree est conservee
        if ($w -ge 800 -and $w -lt $form.MinimumSize.Width) { $w = $form.MinimumSize.Width }
        if ($w -ge $form.MinimumSize.Width -and $h -ge $form.MinimumSize.Height) { $form.Size = New-Object System.Drawing.Size($w, $h) }
        $script:PendingSplit = [int](Get-Cfg $win 'split' 0)
        if ([bool](Get-Cfg $win 'maximized' $false)) { $form.WindowState = 'Maximized' }
        $script:PendingLogVisible = [bool](Get-Cfg $win 'logVisible' $true)
    }

    $g = Get-Cfg $cfg 'global' $null
    $txtDev.Text = [string](Get-Cfg $g 'device' '')
    $chkTime.Checked = [bool](Get-Cfg $g 'time' $false)

    $l = Get-Cfg $cfg 'library' $null
    $txtLibRoot.Text = [string](Get-Cfg $l 'root' '')
    # 12.12 (lot B) : affichage de la Bibliotheque (grandes icones par defaut) ; pose avant la case qui relance la liste
    $libViewCfg = [string](Get-Cfg $l 'view' 'large')
    # rc8 : « Liste » de la rc7 retire : petites icones
    if ($libViewCfg -eq 'list') { $libViewCfg = 'small' }
    $script:LibView = $(if (@('large', 'small', 'details', 'tree') -contains $libViewCfg) { $libViewCfg } else { 'large' })
    $libPaneCfg = 0; $libFilesCfg = 0
    try { $libPaneCfg = [int](Get-Cfg $l 'paneW' 0); $libFilesCfg = [int](Get-Cfg $l 'filesH' 0) } catch { $libPaneCfg = 0; $libFilesCfg = 0 }
    $script:LibPaneW = $(if ($libPaneCfg -ge 260 -and $libPaneCfg -le 4000) { $libPaneCfg } else { 0 })
    $script:LibFilesH = $(if ($libFilesCfg -ge 46 -and $libFilesCfg -le 4000) { $libFilesCfg } else { 0 })
    $chkLibImgOnly.Checked = [bool](Get-Cfg $l 'imagesOnly' $false)

    $w = Get-Cfg $cfg 'write' $null
    $txtWFile.Text = [string](Get-Cfg $w 'file' '')
    Set-Combo $cmbWFmt (Get-Cfg $w 'format' '(auto)')
    $chkWPreErase.Checked   = [bool](Get-Cfg $w 'preErase' $true)
    Update-LegacyEraseMode $cfg                # 12.8.2 : case decochee d une version anterieure recochee une fois
    $chkWEraseEmpty.Checked = [bool](Get-Cfg $w 'eraseEmpty' $true)
    $chkWNoVerify.Checked   = [bool](Get-Cfg $w 'noVerify' $false)
    $chkWReverse.Checked    = [bool](Get-Cfg $w 'reverse' $false)
    $chkWHard.Checked       = [bool](Get-Cfg $w 'hardSectors' $false)
    $chkWTG43.Checked       = [bool](Get-Cfg $w 'genTg43' $false)
    Set-Num $numWRetries (Get-Cfg $w 'retries' 10)
    $chkWPrecomp.Checked    = [bool](Get-Cfg $w 'precompOn' $true)
    # Calibrations : courbe reprise si elle a ete faite avec le calcul de calibration actuel ($script:CalibCalc), quelle que
    # soit la version de l application qui l a faite, ou si l utilisateur l a conservee pour ce calcul (KeptFor). Courbe
    # d un autre calcul : mise de cote ($script:OldCalib) avec son profil de famille et ses niveaux ; au demarrage,
    # l utilisateur choisit de la conserver ou de recalibrer (Resolve-OldCalibrations) ; d ici la, elle n est pas utilisee.
    $calVer = [string](Get-Cfg $w 'calibVersion' '')
    $pcv = Get-Cfg $w 'precompCurves' $null
    $cfgStd = [string](Get-Cfg $w 'precompStd' $script:PrecompStdDefault)
    $cfgLong = [string](Get-Cfg $w 'precompLong' $script:PrecompLongDefault)
    # Premiere 12.3 publiee : elle a abandonne les courbes 12.2 et reecrit la configuration sans elles (sans calibCalc),
    # apres en avoir fait la copie .calib-v12.2.bak : ces courbes y sont relues pour etre proposees au choix
    $fromBak = $null
    $hasCurve = ($pcv -and @($script:CurveKeys | Where-Object { Get-Cfg $pcv $_ $null }).Count -gt 0)
    $bak122 = $script:ConfigFile + '.calib-v12.2.bak'
    if (-not $hasCurve -and $calVer -eq '12.3' -and $null -eq (Get-Cfg $w 'calibCalc' $null) -and (Test-Path -LiteralPath $bak122)) {
        try {
            $bw = Get-Cfg (Get-Content -LiteralPath $bak122 -Raw -Encoding UTF8 | ConvertFrom-Json) 'write' $null
            $bpcv = Get-Cfg $bw 'precompCurves' $null
            if ($bpcv -and @($script:CurveKeys | Where-Object { Get-Cfg $bpcv $_ $null }).Count -gt 0) {
                $pcv = $bpcv; $fromBak = $bak122
                $cfgStd = [string](Get-Cfg $bw 'precompStd' $script:PrecompStdDefault); $cfgLong = [string](Get-Cfg $bw 'precompLong' $script:PrecompLongDefault)
            }
        } catch { }
    }
    # 12.10 : courbes par lecteur (Import-DriveCurves : bloc driveCurves, sinon courbes 12.9 rangees sous leur lecteur, une
    # courbe sans lecteur sous le lecteur de la configuration, lu ici avant Import-Settings) ; vue du lecteur de la
    # configuration (Sync-PrecompCurves, qui pose aussi les profils de famille d apres les courbes communes) ; le changement
    # de lecteur par Import-Settings, plus bas, la reconstruit a l identique (gestionnaire du bandeau, 520)
    $ldDrive = [string](ConvertTo-SettingValue 'drive' (Get-Cfg (Get-Cfg $cfg 'global' $null) 'drive' $null))
    $imp = Import-DriveCurves $pcv $(if ($fromBak) { $null } else { Get-Cfg $w 'driveCurves' $null }) $ldDrive
    $old = $imp.Old
    # 12.11 : lecteurs enregistres (112) : bloc drives, sinon copie de secours du registre ; rien pour une configuration
    # qui n en a jamais eu. Les courbes sont deja rangees : une courbe sans lecteur d une configuration 12.9 reste sous la
    # connexion relue, jamais sous un nom
    Import-DriveRegistry $cfg $old
    # 12.11 (lot LN-b) : lecteur de la configuration : le dernier lecteur enregistre choisi sur la connexion relue s il y
    # est toujours (12.11 rc2.2 : sans dernier lecteur, le premier lecteur enregistre sur elle, Import-DriveRegistry),
    # sinon le lecteur non enregistre (vue, profils de famille et courbes mises de cote de ce lecteur)
    if ($script:DriveReg.Count -gt 0) { $ldDrive = Get-DriveForConn $ldDrive }
    Sync-PrecompCurves $ldDrive
    if ($imp.Migrated) { Append-Log ((T "Configuration d'une version antérieure : {0} courbe(s) de calibration rangée(s) par lecteur ({1}).") -f "$($imp.N + $old.Count)", ((@($imp.Drives)) -join ', ')) }
    # Profil de famille : celui de la courbe commune reprise du lecteur (Sync-PrecompCurves) ; mis de cote avec sa courbe ;
    # profil calibre sans courbe d aucun lecteur (anterieur a 12.1) : abandonne
    $oldStd = $null; $oldLong = $null; $lostProf = $false
    # Courbe commune de la famille sous un lecteur quelconque, reprise (magasin) ou mise de cote ($old) : le profil de la
    # configuration est le sien (une 12.9 enregistrait le profil de sa seule courbe, quel que soit le lecteur du bandeau au
    # dernier enregistrement) ; cle croisee « source>cible » non comptee, sa courbe n entre pas dans la vue
    $anyStd = (@(@(Get-DriveCurveKeys) + @($old.Keys) | Where-Object { (Split-DriveCurveKey $_).Key -eq 'std' -and (Split-DriveCurveKey $_).Drive -notlike '*>*' }).Count -gt 0)
    $anyLong = (@(@(Get-DriveCurveKeys) + @($old.Keys) | Where-Object { (Split-DriveCurveKey $_).Key -eq 'long' -and (Split-DriveCurveKey $_).Drive -notlike '*>*' }).Count -gt 0)
    if (-not $script:PrecompCurves['std']) { if ($old.Contains((Get-DriveCurveKey $ldDrive 'std'))) { $oldStd = $cfgStd } elseif ($cfgStd -ne $script:PrecompStdDefault -and -not $anyStd) { $lostProf = $true } }
    if (-not $script:PrecompCurves['long']) { if ($old.Contains((Get-DriveCurveKey $ldDrive 'long'))) { $oldLong = $cfgLong } elseif ($cfgLong -ne $script:PrecompLongDefault -and -not $anyLong) { $lostProf = $true } }
    # Niveaux de la calibration rapide : gardes avec leur reference (meme courbe, meme lecteur, meme algorithme de niveau) ;
    # ceux d une reference mise de cote le sont avec elle
    # 12.8 (lot 1c, § 12.1) : format 'lvl1' (12.7 et 12.8) ou 'lvl2' ; enregistrement 'lvl1' (relu avec s = b = 0) ou
    # 'lvl2' (forme adaptee)
    $script:LevelShifts = @{}; $oldLv = @{}
    if (@('lvl1', 'lvl2') -contains [string](Get-Cfg $w 'levelAlgo' '')) {
        foreach ($o in @(Get-Cfg $w 'levelShifts' @())) {
            $lr = ConvertFrom-LevelConfig $o
            if (-not $lr -or @('lvl1', 'lvl2') -notcontains [string]$lr.LevelAlgo) { continue }
            # 12.10 : reference dans le magasin du lecteur du niveau (une courbe d un autre lecteur ne reprend pas ses niveaux)
            $rc = Get-DriveCurve ([string]$lr.Drive) ([string]$lr.RefKey); $tgt = $script:LevelShifts
            $osk = Get-DriveCurveKey ([string]$lr.Drive) ([string]$lr.RefKey)
            if (-not $rc -and $old.Contains($osk)) { $rc = $old[$osk]; $tgt = $oldLv }
            if (-not $rc -or [string]$rc.Date -ne [string]$lr.RefDate -or [string]$rc.Drive -ne [string]$lr.Drive) { continue }
            $tgt["$($lr.RefKey)|$($lr.Tag)"] = $lr
        }
    }
    # 12.8 (lot 1c, § 10.2) : memoire par marque ; entrees gardees quelle que soit leur reference (une entree d une autre
    # reference n est plus un point de depart, Test-LevelBrandValid) ; entree illisible : ignoree, une ligne de journal
    $script:LevelBrand = [string](Get-Cfg $w 'levelBrand' '')
    $script:LevelBrands = @(); $brBad = 0
    foreach ($o in @(Get-Cfg $w 'levelBrands' @())) { $en = ConvertFrom-LevelBrandConfig $o; if ($en) { $script:LevelBrands += ,$en } else { $brBad++ } }
    if ($brBad -gt 0) { Append-Log ((T 'Mémoire par marque de disquette : {0} entrée(s) illisible(s) ignorée(s).') -f "$brBad") }
    # 12.8.1 (spec-1281 § C.5) : facteurs mesures des lecteurs (enregistrement illisible : ignore, une ligne de journal).
    # 12.10 : lecteur cible des ecritures par lecteur source (Import-TargetDrives, entree illisible ignoree, une ligne) ;
    # le bloc targetCorrection de la correction « lecteur cible » Dk n est plus lu.
    # Enregistrements d un autre calcul gardes : Get-DriveK ne les retient pas (decision du 25/10/2026 : facteurs gardes
    # apres une recalibration du lecteur, date de la courbe non exigee)
    $script:ContentMeasures = @(); $cmBad = 0
    foreach ($o in @(Get-Cfg $w 'driveFactors' @())) { $rec = ConvertFrom-ContentConfig $o; if ($rec) { $script:ContentMeasures += ,$rec } else { $cmBad++ } }
    if ($cmBad -gt 0) { Append-Log ((T 'Configuration : {0} facteur(s) mesuré(s) illisible(s), ignoré(s).') -f "$cmBad") }
    # 12.11 : une identite sans fiche n est jamais devinee : fiche sans connexion pour tout nom admis trouve dans les
    # donnees lues (Repair-DriveRegistry, 112 ; bloc targetDrive lu brut, avant qu Import-TargetDrives ecarte les lecteurs
    # inconnus) ; aucune pour une configuration dont toutes les donnees citent une connexion (12.10)
    [void](Repair-DriveRegistry $old (Get-Cfg $w 'targetDrive' $null))
    # 12.11 (lot LN-b) : liste du bandeau (les six connexions, puis les lecteurs enregistres qui ont une connexion) et sa
    # disposition (Update-DriveList, 112) ; registre vide et liste de six elements : rien (12.10)
    if ($script:DriveReg.Count -gt 0 -or $cmbDrive.Items.Count -gt @($script:SettingDefs['drive'].Codes).Count) { Update-DriveList }
    $tdi = Import-TargetDrives (Get-Cfg $w 'targetDrive' $null)
    if ([int]$tdi.Bad -gt 0) { Append-Log ((T 'Configuration : {0} lecteur(s) cible illisible(s) ou inconnu(s), ignoré(s).') -f "$($tdi.Bad)") }
    # 12.11 rc8 (R17) : recalages des courbes croisees et derniere ecriture pour chaque lecteur cible (172) ; entree
    # illisible ignoree, une ligne
    # 12.12 (rc5) : blocs de la regle unique (targetRecal2, lastTargetWrite2) ; sans eux, blocs d une version anterieure :
    # recalages convertis a la regle unique (Import-TargetRecal -Legacy), une ligne ; memoire d ecriture gardee sans
    # apprentissage (OldRule). Le bloc anterieur des recalages est garde tel quel pour l enregistrement (Save-Config)
    $script:TargetRecalLegacy = Get-Cfg $w 'targetRecal' $null
    $rsi = Import-TargetRecalSince (Get-Cfg $w 'targetRecalSince' $null)   # 12.15 rc2 (C5.2) : avant les recalages (Get-TargetRecalNs)
    $pti = Import-PatternTables (Get-Cfg $w 'patternTables' $null)         # 12.15 rc3 (143) : entree refusee ignoree, une ligne
    if ([int]$pti.Bad -gt 0) { Append-Log ((T "Configuration : {0} table(s) par motif illisible(s) ou d'une autre version, ignorée(s).") -f "$($pti.Bad)") }
    [void](Read-PatternRescue); [void](Resume-PatternRescue)               # 12.15 rc3 (143) : tables que la configuration n a plus et qui valent encore, reprises de leur copie de secours
    $tr2 = Get-Cfg $w 'targetRecal2' $null
    if ($null -ne $tr2) { $tri = Import-TargetRecal $tr2 }
    else {
        $tri = Import-TargetRecal $script:TargetRecalLegacy -Legacy
        if ([int]$tri.Converted + [int]$tri.Dropped -gt 0) { Append-Log ((T "Recalage des courbes croisées : la règle d'écriture pour un lecteur cible change dans cette version. {0} écriture(s) relue(s) convertie(s) à la nouvelle règle, {1} oubliée(s) (facteur de la disquette inconnu, ou courbe croisée recalibrée depuis) ; le recalage se complète à la prochaine relecture par le lecteur cible.") -f "$($tri.Converted)", "$($tri.Dropped)") }
    }
    $lw2 = Get-Cfg $w 'lastTargetWrite2' $null
    $lwi = if ($null -ne $lw2) { Import-LastTargetWrites $lw2 } else { Import-LastTargetWrites (Get-Cfg $w 'lastTargetWrite' $null) -Legacy }
    if ([int]$tri.Bad + [int]$lwi.Bad -gt 0) { Append-Log ((T 'Configuration : {0} recalage(s) de courbe croisée et {1} mémoire(s) d''écriture pour un lecteur cible illisibles, ignorés.') -f "$($tri.Bad)", "$($lwi.Bad)") }
    # 12.11 : registre relu dans la copie de secours : lecteurs cibles des lecteurs enregistres retablis depuis elle (une
    # version anterieure les retire), et ligne de journal qui dit ce qui a ete retrouve ; rien sinon
    [void](Restore-DriveRescueTargets $old)
    # Revue 12.8.2 : facteurs d un autre calcul qui ne s appliquent plus (aucune mesure du calcul actuel pour ce lecteur,
    # cette famille et cette tete, Get-StaleDriveFactors) : une ligne a chaque demarrage, jusqu a une nouvelle mesure
    $sdf = Get-StaleDriveFactors
    # 12.9 : facteurs d un autre calcul de mesure sur l image (ContentCalc avant la 12.9) : texte de la montee de calcul.
    # 12.11 rc6 (R15) : ContentCalc 12.11 (facteur par l asymetrie) : texte de cette montee
    if ([int]$sdf.Content -gt 0) { Append-Log (T "Facteurs mesurés sur l'image avant la 12.11 : le facteur se règle désormais par l'asymétrie de lecture, ils ne sont plus appliqués. Refaites une mesure sur l'image pour chaque marque.") }
    # Synthese C (A2) : mesures du calcul actuel relues sans etat (configuration reecrite par une version anterieure, qui
    # retire les champs de la 12.9) : Get-DriveK ne les retient plus ; une ligne a chaque demarrage, jusqu a une nouvelle
    # mesure du calcul actuel pour ce lecteur, cette famille et cette tete (comme Get-StaleDriveFactors)
    $cmEt = @{}
    foreach ($cmr in @($script:ContentMeasures)) { if ($cmr -and [string]$cmr.ContentCalc -eq [string]$script:ContentCalc -and [string]$cmr.Etat) { $cmEt["$($cmr.Drive)|$($cmr.Family)|$([int]$cmr.Head)"] = $true } }
    $nNoEtat = @($script:ContentMeasures | Where-Object { $_ -and [string]$_.ContentCalc -eq [string]$script:ContentCalc -and -not [string]$_.Etat -and -not $cmEt.ContainsKey("$($_.Drive)|$($_.Family)|$([int]$_.Head)") }).Count
    if ($nNoEtat -gt 0) { Append-Log ((T "Facteurs mesurés sur l'image : {0} mesure(s) du calcul {1} relue(s) sans marque ni état (configuration réécrite par une version antérieure) : elles ne sont plus appliquées. Refaites une mesure sur l'image pour chaque marque.") -f "$nNoEtat", "$($script:ContentCalc)") }
    # 12.9 (calcul de calibration 12.9) : facteurs d un autre calcul de calibration en plus de ceux d avant la 12.9 (ligne
    # ci-dessus) : les deux lignes s ecrivent
    if ([int]$sdf.N -gt [int]$sdf.Content) { Append-Log ((T "Facteurs de précompensation mesurés sur l'image : {0} mesure(s) du lecteur {1}, faite(s) avec un autre calcul de calibration, ne sont plus appliquées. Après la recalibration du lecteur, refaites une mesure sur l'image ; d'ici là, une écriture sans mesure utilise le facteur 1.") -f "$([int]$sdf.N - [int]$sdf.Content)", ((@($sdf.Drives)) -join ', ')) }
    $script:OldCalib = $null
    $calPurged = $lostProf
    if ($old.Count -gt 0) {
        $calPurged = $true
        $tags = @(@($old.Values) | ForEach-Object { Get-CurveCalc $_ } | Sort-Object -Unique)
        $tag = if ($tags.Count -eq 1 -and $tags[0]) { "v$($tags[0])" } elseif ($calVer) { "v$calVer" } else { 'ancienne' }
        # Copie de la configuration avant tout enregistrement, quel que soit le choix : une fois par passage d un calcul au
        # calcul actuel ; courbes relues dans la copie de la 12.3 publiee : cette copie
        if ($fromBak) { $bak = $fromBak; Append-Log ((T "Courbes de la version 12.2 relues dans la copie faite par la première version 12.3 : {0}") -f "$fromBak") }
        else {
            $bak = $script:ConfigFile + '.calib-' + $tag + '-avant-v' + $script:CalibCalc + '.bak'
            if (-not (Test-Path -LiteralPath $bak)) { try { Copy-Item -LiteralPath $script:ConfigFile -Destination $bak -ErrorAction Stop; Append-Log ((T "Configuration sauvegardée avant le choix sur les anciennes calibrations : {0}") -f "$bak") } catch { $bak = $null } }
        }
        $script:OldCalib = @{ Curves = $old; Std = $oldStd; Long = $oldLong; Levels = $oldLv; Bak = $bak; P0 = $null; P1 = $null }
        Append-Log ((T "Calibrations faites avec un autre calcul de calibration que le calcul actuel (v{0}) : {1}. Elles sont mises de côté jusqu'à votre choix.") -f "$($script:CalibCalc)", ((@($old.Keys | ForEach-Object { (T "{0}, calcul {1}") -f (Get-DriveCurveLabel $_), (Get-CurveCalcText $old[$_] -Plain) })) -join (T ' ; ')))   # 12.10 : lecteur nomme
    }
    if ($lostProf) { Append-Log (T 'Profil de famille calibré sans courbe (version antérieure à 12.1) : profil d''origine rétabli.') }
    # Borne des valeurs calibrees : reglage de la configuration, ramene a 300..470 ns ; valeur illisible : defaut, signale
    $hraw = Get-Cfg $w 'precompMaxNs' $null
    $hn = $script:CalHardNsDefault; $hd = 0.0; $hread = $false
    if ($null -ne $hraw) {
        if ($hraw -isnot [bool] -and $hraw -isnot [array] -and [double]::TryParse(([string]$hraw).Trim(), [System.Globalization.NumberStyles]::Float, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$hd) -and -not [double]::IsNaN($hd) -and -not [double]::IsInfinity($hd)) {
            $hn = [int][math]::Round([math]::Max(-1e9, [math]::Min(1e9, $hd))); $hread = $true
        } else { Append-Log ((T "Borne de précompensation (precompMaxNs) illisible ({0}) : {1} ns par défaut.") -f "$hraw", "$($script:CalHardNsDefault)") }
    }
    $script:CalHardNs = [int][math]::Max($script:CalHardMinNs, [math]::Min($script:CalHardMaxNs, $hn))
    if ($script:CalHardNs -ne $hn) { Append-Log ((T "Borne de précompensation (precompMaxNs) de {0} ns ramenée à {1} ns : elle va de {2} à {3} ns. Au-delà de 470 ns, la précompensation déplacerait une transition d'un quart de cellule en long track (1,89 us).") -f "$hraw", "$($script:CalHardNs)", "$($script:CalHardMinNs)", "$($script:CalHardMaxNs)") }
    elseif ($script:CalHardNs -ne $script:CalHardNsDefault) { Append-Log ((T "Borne de précompensation réglée dans la configuration (precompMaxNs) : {0} ns, au lieu de {1} ns par défaut.") -f "$($script:CalHardNs)", "$($script:CalHardNsDefault)") }
    # 12.11 rc4 (R2) : borne automatique ou valeur choisie (liste « Borne de precompensation » des options avancees).
    # Configuration d une version anterieure, sans la cle precompMaxAuto : 400 ns = automatique, toute autre valeur =
    # valeur reglee, comme avant. 400 ns choisi : valeur de 400 ns lue avec precompMaxAuto a faux. Une valeur autre que
    # 400 ns reste une valeur reglee quoi que dise la cle (fichier modifie a la main, comme avant)
    $hauto = Get-Cfg $w 'precompMaxAuto' $null
    $hset = ($script:CalHardNs -ne $script:CalHardNsDefault -or ($hread -and $null -ne $hauto -and $hauto -isnot [array] -and ([string]$hauto).Trim() -eq 'False'))
    if ($hset -and $script:CalHardNs -eq $script:CalHardNsDefault) { Append-Log ((T "Borne de précompensation choisie : {0} ns en standard comme en long track (en automatique : {1} ns en long track) ; la haute densité en prend la moitié.") -f "$($script:CalHardNs)", "$($script:CalHardMaxNs)") }
    Set-PrecompBound (-not $hset) ([int]$script:CalHardNs)   # 12.7 : borne configuree, bareme double densite ; 12.11 rc4 : Set-PrecompBound (230)
    # 12.8 (point 7) : reglages de la table, sauf ceux de l ecriture lente lus plus bas, a la place qu ils avaient en 12.7
    # (apres les champs --precomp) : lecteur, mode de calibration, duree du prechauffage (lignes de journal d une valeur
    # illisible ou ramenee a 0..30 min), profil precomp (code, sinon ancien texte francais ou anglais), seuil de famille,
    # carte « Calibrer le lecteur », mesure de l onglet Qualite, seuils de jitter, nettoyage de l onglet Outils
    $lateKeys = @('slowWrite', 'warmSlowWrite', 'warmFullCalib', 'levelBeforeWrite', 'levelBeforeWriteMode')
    # 12.11 (lot LN-b) : avec des lecteurs enregistres, aucune ligne « Lecteur choisi » au chargement (« avant : A » ne
    # serait que la valeur de Set-Defaults), puis bandeau sur le lecteur retenu pour la connexion du reglage : le reglage
    # seul ne change pas de lecteur sur une meme connexion (Sync-DriveCombo)
    if ($script:DriveReg.Count -gt 0) { $script:DriveCur = '' }
    Import-Settings $cfg -Except $lateKeys
    if ($script:DriveReg.Count -gt 0) { Set-Combo $cmbDrive (Get-DriveForConn ([string](Get-Setting 'drive'))); $script:DriveCur = [string]$cmbDrive.Text }
    Update-LegacyCleanDefault $cfg             # 12.8 (D9) : ancien defaut du nettoyage de l onglet Outils
    Test-ContentLevelSettings $cfg             # 12.8.1 : niveaux de la mesure sur l image, controles ensemble
    $chkWPostCheck.Checked = [bool](Get-Cfg $w 'postCheck' $true)
    $rm = [int](Get-Cfg $w 'repairMax' 3); $numWRepair.Value = [math]::Max(0, [math]::Min(10, $rm))
    $numWRepair.Enabled = $chkWPostCheck.Checked; $lblWRepair.Enabled = $chkWPostCheck.Checked
    $chkWZones.Checked = [bool](Get-Cfg $w 'zoneFix' $true)   # 12.11 rc7 (R16) ; 12.12 : decochee par defaut ; 12.13 rc3 : cochee
    Update-LegacyZoneFix $cfg                  # 12.13 rc3 : case decochee d une version anterieure cochee une fois (12.12 : l inverse)
    $txtWPrecomp.Text  = [string](Get-Cfg $w 'precomp' $script:PrecompStd)
    $txtWPrecomp1.Text = [string](Get-Cfg $w 'precomp1' $txtWPrecomp.Text)
    if ($script:OldCalib) { $script:OldCalib.P0 = $txtWPrecomp.Text; $script:OldCalib.P1 = $txtWPrecomp1.Text }   # retablis si conservees
    # Champs --precomp remplis par une ancienne calibration : profil d origine (sauf profil manuel, choisi par l utilisateur)
    if ($calPurged -and (Get-Setting 'precompProfile') -ne 'manual') { $txtWPrecomp.Text = $script:PrecompStd; $txtWPrecomp1.Text = $script:PrecompStd }
    Set-PrecompFieldsOwner -Unknown            # 12.15 rc2 (C3) : champs relus, couple de lecteurs inconnu
    Import-Settings $cfg -Only $lateKeys       # ecriture lente, prechauffages (D6), mesure de la disquette et son mode (S3)
    Update-LegacyLevelMode $cfg                # 12.8.1 : liste « Mesure : » d une configuration 12.8, rapide -> sur l image
    Update-SlowUi
    Update-TargetDriveUi                       # 12.10 : liste « Lecteur cible » du lecteur du bandeau
    $txtWTracks.Text   = [string](Get-Cfg $w 'tracks' '')
    Set-Combo $cmbWDensel (Get-Cfg $w 'densel' '(non)')
    $txtWFakeIdx.Text  = [string](Get-Cfg $w 'fakeIndex' '')
    $txtWDiskdefs.Text = [string](Get-Cfg $w 'diskdefs' '')

    $r = Get-Cfg $cfg 'read' $null
    $txtRFile.Text = [string](Get-Cfg $r 'file' '')
    Set-Combo $cmbRFmt (Get-Cfg $r 'format' '(auto)')
    Set-Num $numRevs     (Get-Cfg $r 'revs' 5)
    Set-Num $numRRetries (Get-Cfg $r 'retries' 10)
    $txtRTracks.Text = [string](Get-Cfg $r 'tracks' '')
    $chkRRaw.Checked = [bool](Get-Cfg $r 'raw' $false)
    $chkRRev.Checked = [bool](Get-Cfg $r 'reverse' $false)
    Set-Combo $cmbRDensel (Get-Cfg $r 'densel' '(non)')
    $txtRDiskdefs.Text = [string](Get-Cfg $r 'diskdefs' '')

    $c = Get-Cfg $cfg 'convert' $null
    $txtCvIn.Text  = [string](Get-Cfg $c 'input' '')
    $txtCvOut.Text = [string](Get-Cfg $c 'output' '')
    Set-Combo $cmbCvFmt (Get-Cfg $c 'format' '(auto)')
    $txtCvTracks.Text = [string](Get-Cfg $c 'tracks' '')

    $al = Get-Cfg $cfg 'align' $null
    $ref = Get-Cfg $al 'reference' $null
    if ($ref) {
        $script:AlignRef = @{}
        foreach ($prop in $ref.PSObject.Properties) { $script:AlignRef[[string]$prop.Name] = @{ Score = [double]$prop.Value } }
        $script:AlignRefLabel = ConvertTo-AlignRefLabel ([string](Get-Cfg $al 'referenceLabel' ''))   # 12.15 (etape 9) : dans la langue de l interface
        $lblAlRef.Text = ((T "Référence : {0} ({1} piste(s))") -f "$($script:AlignRefLabel)", "$($script:AlignRef.Count)")
    }
    Set-Combo $cmbAlHead (Get-Cfg $al 'head' '0+1')
    $txtAlCyls.Text = [string](Get-Cfg $al 'cyls' '0,10,20,30,40,50,60,70')
    $chkAlGuide.Checked = [bool](Get-Cfg $al 'guide' $false)
    Set-Num $numAlRevs (Get-Cfg $al 'revs' 3)
    $chkAlLoop.Checked = [bool](Get-Cfg $al 'loop' $false)
    Set-Num $numAlPause (Get-Cfg $al 'pause' 2)

    $cm = Get-Cfg $cfg 'compare' $null
    $txtCmpRef.Text = [string](Get-Cfg $cm 'reference' '')
    # 12.8 (D13) : compare.format (12.7) non relu, son defaut amiga.amigados n etant pas un choix : compare.formatChoice,
    # lu par Import-Settings, auto par defaut
    Set-Num $numCmpRetries (Get-Cfg $cm 'retries' 10)

    $t = Get-Cfg $cfg 'tools' $null
    Set-Num $numSeek   (Get-Cfg $t 'seek' 0)
    $txtEraseTracks.Text = [string](Get-Cfg $t 'eraseTracks' '')
    # Fenetre de nettoyage : humide sauf false explicite, 40 pistes ou 80, prereglage de duree 0..2
    $cc = 0; [void][int]::TryParse([string](Get-Cfg $t 'cleanCyls' 80), [ref]$cc)
    $cp = 0; [void][int]::TryParse([string](Get-Cfg $t 'cleanPreset' 0), [ref]$cp)
    $script:CleanPrefs = @{ Wet = ([string](Get-Cfg $t 'cleanWet' $true) -ne 'False'); Cyls = $(if ($cc -eq 40) { 40 } else { 80 }); Preset = [math]::Max(0, [math]::Min(2, $cp)) }
    Set-Num $numPin    (Get-Cfg $t 'pin' 2)
    Set-Combo $cmbPinLvl (Get-Cfg $t 'pinLevel' 'H')

    $dl = Get-Cfg $cfg 'delays' $null
    foreach ($k in $script:DelayCtrls.Keys) {
        $ctl = $script:DelayCtrls[$k]
        $e = Get-Cfg $dl $k $null
        if ($null -ne $e) {
            Set-Num $ctl.Num (Get-Cfg $e 'val' $ctl.Def)
            $ctl.Chk.Checked = [bool](Get-Cfg $e 'on' $false)
        }
    }

    $f = Get-Cfg $cfg 'free' $null
    $txtC.Text = [string](Get-Cfg $f 'command' $txtC.Text)
    Set-Combo $cmbHelpAct (Get-Cfg $f 'helpAction' 'write')

    # Configuration d une version precedente (sans section ui) : tous les onglets, comme avant
    $ui = Get-Cfg $cfg 'ui' $null
    $chkExpert.Checked = [bool](Get-Cfg $ui 'expert' ($null -eq $ui))
    # Type de disquette de la carte Calibration de l Accueil : nom de la table (format gw 1.23 ou type d image app.*)
    $hcf = [string](Get-Cfg $ui 'homeCalFormat' '')
    if ($hcf -and ($script:HomeCalApp -contains $hcf -or $script:GwFormats.Contains($hcf))) { $script:HomeCalFmt = $hcf }
    # 12.8 (D10, D13) : restore.source et restore.target ignores (un seul lecteur) ; restore.format (12.7) non relu, son
    # defaut amiga.amigados n etant pas un choix : restore.formatChoice, lu par Import-Settings, auto par defaut
    $rs = Get-Cfg $cfg 'restore' $null
    $txtRsDir.Text = Get-RestoreFolderLoaded ([string](Get-Cfg $rs 'folder' ''))   # 12.15 rc2 (D4) : dossier par defaut enregistre en chemin complet par une version precedente : vide

    return $true
}
