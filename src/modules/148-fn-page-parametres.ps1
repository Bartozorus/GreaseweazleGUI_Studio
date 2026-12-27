# ============================== FONCTIONS : PAGE « PARAMETRES » (12.12 FINALE) ==============================

# 12.12 finale (lot E, maquette ui2-02 validee par l utilisateur le 27/11/2026) : page « Parametres » ($tabSet, construite
# par 540). Recherche en haut, categories a gauche, reglages de la categorie a droite : titre, description, controle,
# lien « modifie » (retour a la valeur par defaut de ce seul reglage), nombre de reglages differents de leur valeur par
# defaut ; « Retablir les reglages par defaut » (Invoke-SettingsReset, meme geste que « Reinitialiser » de la barre du bas).
# Chaque ligne est liee soit a un reglage de la table $script:SettingDefs (Register-SettingCtl, 120 : bornes, stockage et
# propagation de toujours), soit a un controle qui existe deja dans un onglet (case ou compteur, dont la ligne est le
# miroir : ses gestionnaires et son enregistrement restent les seuls). La page n a aucun etat propre a enregistrer.

function Get-SetCategories {
    # Categories de la page, dans l ordre de la liste de gauche
    return [ordered]@{
        gen = (T 'Général'); write = (T 'Écriture'); measure = (T 'Mesure de la disquette'); precomp = (T 'Précompensation')
        quality = (T 'Contrôle et qualité'); read = (T 'Sauvegarde et restauration'); lib = (T 'Bibliothèque'); adv = (T 'Avancé')
    }
}

function New-SetRow([string]$cat, [string]$title, [string]$desc, [string]$kind, $src, $def = $null, [string[]]$items = @(), [string]$act = '') {
    # Ligne de la page. $kind : 'chk' (case), 'num' (compteur), 'cmb' (liste), 'act' (bouton $items[0], geste $act :
    # Invoke-SetAction). $src : cle de la table des reglages (chaine) ou controle existant dont la ligne est le miroir ;
    # $def : valeur par defaut d un miroir (celle de Set-Defaults ; $null : jamais « modifie ») ; $items : elements d une
    # liste liee a un reglage qu aucune autre liste ne porte (dans l ordre de ses codes)
    return @{ Cat = $cat; Title = $title; Desc = $desc; Kind = $kind; Src = $src; Def = $def; Items = @($items); Act = $act
              Box = $null; Ctl = $null; Lbl = $null; LblD = $null; Mod = $null; Val = $null; Shown = $false; IsMod = $false }
}

function Get-SetRowValue($r) {
    # Valeur courante d une ligne : reglage de la table (Get-Setting) ou valeur du controle miroir ; $null pour un bouton
    if ($r.Kind -eq 'act') { return $null }
    if ($r.Src -is [string]) { return (Get-Setting ([string]$r.Src)) }
    if ($r.Kind -eq 'chk') { return [bool]$r.Src.Checked }
    return [decimal]$r.Src.Value
}

function Get-SetRowDef($r) {
    # Valeur par defaut d une ligne : celle de la table, ou celle donnee pour un miroir ; $null : sans defaut
    if ($r.Kind -eq 'act') { return $null }
    if ($r.Src -is [string]) { return $script:SettingDefs[[string]$r.Src].Def }
    return $r.Def
}

function Test-SetRowModified($r) {
    # Vrai quand la valeur differe de la valeur par defaut (case : vrai / faux ; nombre : valeur ; liste : code)
    $d = Get-SetRowDef $r
    if ($null -eq $d) { return $false }
    $v = Get-SetRowValue $r
    if ($null -eq $v) { return $false }
    if ($d -is [bool]) { return ([bool]$v -ne $d) }
    if ($d -is [string]) { return ([string]$v -cne $d) }
    return ([double]$v -ne [double]$d)
}

function Reset-SetRow($r) {
    # Lien « modifie » : ce reglage seul revient a sa valeur par defaut, par le chemin de toujours (Set-Setting, ou le
    # controle miroir, dont les gestionnaires font le reste)
    if (-not $r -or -not (Test-SetRowModified $r)) { return }
    $d = Get-SetRowDef $r
    if ($r.Src -is [string]) { Set-Setting ([string]$r.Src) $d }
    elseif ($r.Kind -eq 'chk') { $r.Src.Checked = [bool]$d }
    else { $r.Src.Value = [decimal]$d }
    Update-SetMods
}

function Get-SetFold([string]$s) {
    # Texte compare par la recherche : minuscules, sans accents
    $n = $s.Normalize([System.Text.NormalizationForm]::FormD)
    $sb = New-Object System.Text.StringBuilder
    foreach ($ch in $n.ToCharArray()) { if ([System.Globalization.CharUnicodeInfo]::GetUnicodeCategory($ch) -ne [System.Globalization.UnicodeCategory]::NonSpacingMark) { [void]$sb.Append($ch) } }
    return $sb.ToString().ToLowerInvariant()
}

function Get-SetVisibleRows([string]$cat, [string]$search) {
    # Lignes montrees : celles de la categorie, ou, pendant une recherche, celles de toutes les categories dont le titre ou
    # la description contient chaque mot cherche (sans accents ni majuscules)
    $words = @((Get-SetFold $search) -split '\s+' | Where-Object { $_ })
    if ($words.Count -eq 0) { return @($script:SetRows | Where-Object { $_.Cat -eq $cat }) }
    return @($script:SetRows | Where-Object {
        $t = Get-SetFold ([string]$_.Title + ' ' + [string]$_.Desc)
        @($words | Where-Object { -not $t.Contains($_) }).Count -eq 0 })
}

function Test-SetRowPattern($r) {
    # Ligne de la table par motif : la case ou « Table apprise » (540)
    return [bool]([string]$r.Src -ceq 'patternTable' -or [string]$r.Act -ceq 'patTab')
}

function Get-SetFocusRow {
    # Ligne montree qui a le focus du clavier ; $null : aucune
    foreach ($r in @($script:SetShown)) { if ($r -and $r.Box -and $r.Box.ContainsFocus) { return $r } }
    return $null
}

function Get-SetHelpPage {
    # 12.16 : page du wiki pour les lignes montrees ; '' : page habituelle (Get-HelpPage, 100). Une recherche large, qui
    # melange les themes, garde la page habituelle
    $vis = @($script:SetShown | Where-Object { $_ })
    if ($vis.Count -eq 0) { return '' }
    $f = Get-SetFocusRow
    if ($f -and (Test-SetRowPattern $f)) { return 'Table-par-motif' }
    if (@($vis | Where-Object { -not (Test-SetRowPattern $_) }).Count -eq 0) { return 'Table-par-motif' }
    if (-not ([string]$txtSetSearch.Text).Trim() -and @($vis | Where-Object { [string]$_.Cat -cne 'precomp' }).Count -eq 0) { return 'Précompensation-et-calibration' }
    return ''
}

function Get-SetCountText([int]$n) {
    # Nombre de reglages montres differents de leur valeur par defaut
    if ($n -le 0) { return (T 'Réglages à leur valeur par défaut') }
    if ($n -eq 1) { return (T '1 réglage différent de sa valeur par défaut') }
    return ((T '{0} réglages différents de leur valeur par défaut') -f "$n")
}

function Invoke-SetAction([string]$id) {
    # Bouton d une ligne : seuils de jitter (fenetre de toujours), liste de reference de la Bibliotheque, delais du lecteur
    switch ($id) {
        'jitter'  { Show-JitterSettings }
        'libDat'  { Select-LibDatFile }
        'delays'  { Show-Tab $tabD }
        'patTab'  { $pr = Get-PatternTabPair ([string]$cmbDrive.Text); if ($pr) { if ($pr.Act -ceq 'resume') { [void](Invoke-PatternResume $pr.Src $pr.Tgt) } elseif ($pr.Act -ceq 'away') { [void](Invoke-PatternForgetAway) } else { [void](Invoke-PatternForget $pr.Src $pr.Tgt) } } }   # 12.15 rc3 (143)
    }
}

function Get-SetActionValue([string]$id) {
    # Valeur montree a cote d un bouton
    switch ($id) {
        'jitter' { return ((T 'SAIN sous {0} ns, À SURVEILLER sous {1} ns') -f "$($script:JitterOk)", "$($script:JitterWatch)") }
        'libDat' { $p = [string](Get-Setting 'libDat'); if ($p) { return [System.IO.Path]::GetFileName($p) } else { return (T 'aucune') } }
        'patTab' { return (Get-PatternStateText) }   # 12.15 rc3 : tous les couples, quel que soit le lecteur choisi (143)
    }
    return ''
}

function Initialize-SetRows($rows, $parent) {
    # Controles des lignes (places par Update-SetLayout), liaison avec la table ou avec le controle miroir
    $script:SetRows = @($rows); $script:SetRowOf = @{}; $script:SetShown = @(); $script:SetSync = $false
    $fT = New-Object System.Drawing.Font('Segoe UI Semibold', 9.75)
    foreach ($r in $script:SetRows) {
        $box = New-Object System.Windows.Forms.Panel
        $box.BackColor = [System.Drawing.Color]::White; $box.Visible = $false
        $box.Add_Paint({ $p = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(226, 231, 239)); $_.Graphics.DrawLine($p, 0, $this.Height - 1, $this.Width, $this.Height - 1); $p.Dispose() })
        $r.Box = $box
        $d = New-Object System.Windows.Forms.Label
        $d.Text = [string]$r.Desc; $d.ForeColor = $script:Theme.Muted; $d.UseMnemonic = $false; $d.AutoSize = $false
        $r.LblD = $d
        $m = New-Object System.Windows.Forms.LinkLabel
        $m.Text = (T 'modifié'); $m.AutoSize = $true; $m.Visible = $false; $m.UseMnemonic = $false
        $m.LinkColor = $script:Theme.Accent; $m.ActiveLinkColor = $script:Theme.Accent2
        $m.Add_LinkClicked({ Reset-SetRow $script:SetRowOf[$this] })
        $r.Mod = $m; $script:SetRowOf[$m] = $r
        $parts = @($d, $m)
        if ($r.Kind -eq 'chk') {
            $c = New-Object System.Windows.Forms.CheckBox
            $c.Text = [string]$r.Title; $c.Font = $fT; $c.AutoSize = $true; $c.UseMnemonic = $false
            $r.Lbl = $c; $r.Ctl = $c
        } else {
            $l = New-Object System.Windows.Forms.Label
            $l.Text = [string]$r.Title; $l.Font = $fT; $l.AutoSize = $false; $l.AutoEllipsis = $true; $l.UseMnemonic = $false
            $r.Lbl = $l
            switch ($r.Kind) {
                'num' { $c = New-Object System.Windows.Forms.NumericUpDown; $c.Width = 90; $c.TextAlign = 'Right' }
                'cmb' { $c = New-Object System.Windows.Forms.ComboBox; $c.DropDownStyle = 'DropDownList'; $c.Width = 300 }
                default {
                    $c = New-Object System.Windows.Forms.Button
                    $c.Text = [string]@($r.Items)[0]; $c.Height = 30; $c.Width = Get-DlgButtonWidth $c.Text '' 110
                    Set-Btn $c '' 'normal'
                    $c.Add_Click({ $rr = $script:SetRowOf[$this]; if ($rr) { Invoke-SetAction ([string]$rr.Act); Update-SetMods } })
                    $v = New-Object System.Windows.Forms.Label
                    $v.AutoSize = $true; $v.UseMnemonic = $false; $v.ForeColor = $script:Theme.Accent2
                    $r.Val = $v; $parts += $v
                }
            }
            $r.Ctl = $c; $parts += $l
        }
        $parts += $r.Ctl
        $script:SetRowOf[$r.Ctl] = $r
        if ($r.Kind -ne 'act') {
            if ($r.Src -is [string]) {
                # Reglage de la table : elements et bornes repris du controle deja lie a ce reglage (memes textes, ordre
                # des codes), sinon ceux de la ligne ; valeur posee sous la garde de la table
                $k = [string]$r.Src; $dk = $script:SettingDefs[$k]
                $same = @(@($script:SettingCtl[$k]) | Where-Object { $_ -and $_.GetType() -eq $r.Ctl.GetType() })
                if ($r.Kind -eq 'cmb') {
                    if ($same.Count -gt 0) { foreach ($it in $same[0].Items) { [void]$r.Ctl.Items.Add($it) } }
                    else { foreach ($it in @($r.Items)) { [void]$r.Ctl.Items.Add($it) } }
                } elseif ($r.Kind -eq 'num') {
                    $r.Ctl.Minimum = [decimal]$dk.Min; $r.Ctl.Maximum = [decimal]$dk.Max
                    if ($same.Count -gt 0) { $r.Ctl.DecimalPlaces = $same[0].DecimalPlaces; $r.Ctl.Increment = $same[0].Increment }
                }
                Register-SettingCtl $k $r.Ctl
                $sv = $script:SettingSync; $script:SettingSync = $true
                try { Set-SettingCtlValue $r.Ctl $k (Get-Setting $k) } finally { $script:SettingSync = $sv }
            } elseif ($r.Kind -eq 'chk') {
                $r.Ctl.Checked = [bool]$r.Src.Checked
                $script:SetRowOf[$r.Src] = $r
                $r.Ctl.Add_CheckedChanged({ $rr = $script:SetRowOf[$this]; if ($rr -and -not $script:SetSync -and $rr.Src.Checked -ne $this.Checked) { $rr.Src.Checked = $this.Checked } })
                $r.Src.Add_CheckedChanged({ Sync-SetMirror $this })
            } else {
                $r.Ctl.Minimum = $r.Src.Minimum; $r.Ctl.Maximum = $r.Src.Maximum; $r.Ctl.DecimalPlaces = $r.Src.DecimalPlaces; $r.Ctl.Increment = $r.Src.Increment
                $r.Ctl.Value = $r.Src.Value
                $script:SetRowOf[$r.Src] = $r
                $r.Ctl.Add_ValueChanged({ $rr = $script:SetRowOf[$this]; if ($rr -and -not $script:SetSync -and $rr.Src.Value -ne $this.Value) { $rr.Src.Value = $this.Value } })
                $r.Src.Add_ValueChanged({ Sync-SetMirror $this })
            }
            if ($r.Ctl -is [System.Windows.Forms.CheckBox]) { $r.Ctl.Add_CheckedChanged({ Update-SetMods }) }
            elseif ($r.Ctl -is [System.Windows.Forms.ComboBox]) { $r.Ctl.Add_SelectedIndexChanged({ Update-SetMods }) }
            else { $r.Ctl.Add_ValueChanged({ Update-SetMods }) }
        }
        $box.Controls.AddRange([System.Windows.Forms.Control[]]@($parts))
        $parent.Controls.Add($box)
    }
}

function Sync-SetMirror($src) {
    # Controle d un onglet change (utilisateur, code, chargement de la configuration) : sa ligne de la page le suit, sans
    # revenir vers lui (garde $script:SetSync)
    $r = $script:SetRowOf[$src]
    if (-not $r -or -not $r.Ctl) { return }
    $sv = $script:SetSync; $script:SetSync = $true
    try {
        if ($r.Kind -eq 'chk') { if ($r.Ctl.Checked -ne $src.Checked) { $r.Ctl.Checked = $src.Checked } }
        elseif ($r.Ctl.Value -ne $src.Value) { $r.Ctl.Value = $src.Value }
    } finally { $script:SetSync = $sv }
    Update-SetMods
}

function Update-SetMods {
    # Liens « modifie » et nombre de reglages differents de leur valeur par defaut des lignes montrees ; etat actif des
    # miroirs (un compteur grise dans son onglet l est aussi ici) ; valeurs a cote des boutons
    if (-not $script:SetRows) { return }
    $n = 0; $re = $false
    foreach ($r in $script:SetRows) {
        if ($r.Kind -eq 'act') {
            if ($r.Val) { $t = Get-SetActionValue ([string]$r.Act); if ($r.Val.Text -cne $t) { $r.Val.Text = $t; if ($r.Shown) { $re = $true } } }
            if ([string]$r.Act -ceq 'patTab') {
                # 12.15 rc3 : couple du lecteur choisi, celui qui ecrit ou la cible (Get-PatternTabPair, 143) ; « Reprendre… » des
                # qu une de ses familles n est plus que dans la copie de secours ; sans couple, « Oublier… » reste actif pour les
                # tables de lecteurs absents (Act 'away')
                $pr = Get-PatternTabPair ([string]$cmbDrive.Text); $pa = ''; if ($pr) { $pa = [string]$pr.Act }; $en = [bool]$pa
                if ($r.Ctl.Enabled -ne $en) { $r.Ctl.Enabled = $en }
                $bt = if ($pa -ceq 'resume') { (T 'Reprendre…') } else { (T 'Oublier…') }
                if ($r.Ctl.Text -cne $bt) { $r.Ctl.Text = $bt; $r.Ctl.Width = Get-DlgButtonWidth $bt '' 110; if ($r.Shown) { $re = $true } }
            }
            continue
        }
        # Etat tenu sur la ligne (IsMod, Shown) : la propriete Visible d un controle d une page cachee se lit toujours fausse
        $mod = Test-SetRowModified $r
        $r.IsMod = $mod; $r.Mod.Visible = $mod
        if ($mod -and $r.Shown) { $n++ }
        if ($r.Src -isnot [string]) { $en = [bool]$r.Src.Enabled; if ($r.Ctl.Enabled -ne $en) { $r.Ctl.Enabled = $en } }
        else {
            # Relecture finale : valeur reprise de la table, qui a pu la borner (seuils de jitter, l un pousse l autre) ou
            # la recevoir d ailleurs (fenetre « Regler le jitter ») ; Set-Setting ne reecrit pas le controle qui l a changee
            $sv = $script:SettingSync; $script:SettingSync = $true
            try { Set-SettingCtlValue $r.Ctl ([string]$r.Src) (Get-Setting ([string]$r.Src)) } finally { $script:SettingSync = $sv }
        }
    }
    if ($re) { Update-SetLayout }   # 12.15 rc3 : place d une ligne selon la longueur de sa valeur
    if ($lblSetCount) {
        $t = Get-SetCountText $n; if ($lblSetCount.Text -cne $t) { $lblSetCount.Text = $t }
        # Relecture finale : place du compte d apres son texte (plus long des qu un reglage est modifie)
        if ($pnlSetRows) { $iw = [int]$pnlSetRows.ClientSize.Width - [System.Windows.Forms.SystemInformation]::VerticalScrollBarWidth - 2; $lblSetCount.Location = New-Object System.Drawing.Point([math]::Max(16, $iw - 16 - $lblSetCount.PreferredWidth), (18 + $pnlSetRows.AutoScrollPosition.Y)) }
    }
}

function Show-SetRows {
    # Lignes de la categorie choisie, ou resultats de la recherche ; titre de la colonne de droite ; place (Update-SetLayout)
    if (-not $script:SetRows -or -not $lstSetCat) { return }
    $q = [string]$txtSetSearch.Text
    $cats = Get-SetCategories
    $cat = if ($lstSetCat.SelectedIndex -ge 0) { [string]@($cats.Keys)[$lstSetCat.SelectedIndex] } else { [string]@($cats.Keys)[0] }
    $vis = @(Get-SetVisibleRows $cat $q)
    $script:SetShown = $vis
    foreach ($r in $script:SetRows) { $on = ($vis -contains $r); $r.Shown = $on; $r.Box.Visible = $on }
    $lblSetHead.Text = $(if ($q.Trim()) { (T 'Recherche : « {0} »') -f $q.Trim() } else { [string]$cats[$cat] })
    $script:SetNone = ($vis.Count -eq 0); $lblSetNone.Visible = $script:SetNone
    # Relecture finale : colonne remise en haut (une categorie courte restait sinon defilee hors de vue)
    $pnlSetRows.AutoScrollPosition = New-Object System.Drawing.Point(0, 0)
    Update-SetLayout
    Update-SetMods
}

function Update-SetLayout {
    # Place de la page : recherche et « Retablir » en haut, categories a gauche (188 px), colonne des reglages a droite
    # (defilante) ; lignes empilees, hauteur de chacune selon son titre et sa description (retour a la ligne)
    if (-not $tabSet -or -not $pnlSetRows -or -not $lstSetCat) { return }
    $W = [math]::Max(600, [int]$tabSet.ClientSize.Width); $H = [math]::Max(260, [int]$tabSet.ClientSize.Height)
    $txtSetSearch.SetBounds(14, 12, 318, 24)
    $btnSetDefaults.Location = New-Object System.Drawing.Point(($W - 14 - $btnSetDefaults.Width), 8)
    $lstSetCat.SetBounds(14, 48, 188, ($H - 48 - 12))
    $pnlSetRows.SetBounds(214, 48, ($W - 214 - 14), ($H - 48 - 12))
    $iw = [int]$pnlSetRows.ClientSize.Width - [System.Windows.Forms.SystemInformation]::VerticalScrollBarWidth - 2
    $oy = $pnlSetRows.AutoScrollPosition.Y
    $lblSetHead.Location = New-Object System.Drawing.Point(16, (12 + $oy))
    $lblSetCount.Location = New-Object System.Drawing.Point([math]::Max(16, $iw - 16 - $lblSetCount.PreferredWidth), (18 + $oy))
    $lblSetNone.Location = New-Object System.Drawing.Point(16, (56 + $oy))
    $y = 50 + $pnlSetRows.AutoScrollPosition.Y
    $one = [System.Windows.Forms.TextFormatFlags]::WordBreak -bor [System.Windows.Forms.TextFormatFlags]::NoPrefix
    foreach ($r in @($script:SetShown)) {
        $bw = [math]::Max(360, $iw - 16)
        # Liste : 40 % de la ligne, de 200 a 300 px (a 1 000 x 700, le titre garde sa place)
        if ($r.Kind -eq 'cmb') { $r.Ctl.Width = [math]::Max(200, [math]::Min(300, [int]($bw * 0.4))) }
        $ctlX = $bw - 12 - [int]$r.Ctl.Width
        if ($r.Kind -eq 'chk') {
            $r.Ctl.Location = New-Object System.Drawing.Point(12, 10)
            $r.Mod.Location = New-Object System.Drawing.Point(($bw - 12 - $r.Mod.PreferredWidth), 12)
            # 12.15 (etape 9) : titre de la case borne a la place laissee par le lien « modifie » : au-dela, sur plusieurs
            # lignes ; avant, la case passait de 3 a 16 px sur le lien a la taille minimale. Hauteur mesuree sur le texte :
            # celle que la case demande (GetPreferredSize) reste d une ligne meme quand son texte revient a la ligne
            $cw = [math]::Max(60, $r.Mod.Left - 8 - 12)
            $pf = $r.Ctl.GetPreferredSize([System.Drawing.Size]::Empty)
            if ($pf.Width -gt $cw) {
                $mk = $pf.Width - [System.Windows.Forms.TextRenderer]::MeasureText([string]$r.Ctl.Text, $r.Ctl.Font, [System.Drawing.Size]::Empty, [System.Windows.Forms.TextFormatFlags]::NoPrefix).Width   # case et marges
                $th = [System.Windows.Forms.TextRenderer]::MeasureText([string]$r.Ctl.Text, $r.Ctl.Font, (New-Object System.Drawing.Size(($cw - [math]::Max(18, $mk)), 0)), $one).Height
                $r.Ctl.AutoSize = $false; $r.Ctl.Size = New-Object System.Drawing.Size($cw, ($th + 6))
                $r.Ctl.CheckAlign = 'TopLeft'; $r.Ctl.TextAlign = 'TopLeft'
            } elseif (-not $r.Ctl.AutoSize) { $r.Ctl.AutoSize = $true; $r.Ctl.CheckAlign = 'MiddleLeft'; $r.Ctl.TextAlign = 'MiddleLeft' }
            $dy = [math]::Max(38, $r.Ctl.Bottom + 5)
            $dx = 30
        } else {
            $r.Ctl.Location = New-Object System.Drawing.Point($ctlX, 7)
            $r.Mod.Location = New-Object System.Drawing.Point(($ctlX - 10 - $r.Mod.PreferredWidth), 12)
            $lw = [math]::Max(60, $r.Mod.Left - 8 - 12)
            # 12.15 rc3 : valeur trop longue pour tenir entre le titre entier et le bouton, ou sur plusieurs lignes (table par
            # motif, deux familles) : sous le titre, sur la largeur de la ligne
            $under = $false
            if ($r.Val) {
                $r.Val.MaximumSize = [System.Drawing.Size]::Empty
                $under = ([string]$r.Val.Text).Contains("`n") -or ($r.Val.PreferredWidth -gt $ctlX - 12 - 12 - 8 - $r.Lbl.PreferredWidth)
                if ($under) { $lw = [math]::Max(60, $ctlX - 12 - 12) }
                else { $r.Val.Location = New-Object System.Drawing.Point([math]::Max(12, $ctlX - 12 - $r.Val.PreferredWidth), 13); $lw = [math]::Max(60, $r.Val.Left - 8 - 12) }
            }
            # 12.15 rc2 (etape 7, rendu) : titre plus large que sa place (titre long a la taille minimale de la fenetre) :
            # sur deux lignes ou plus au lieu d etre coupe
            $th = 22
            if ($r.Lbl.PreferredWidth -gt $lw) { $th = [math]::Max(22, [int]$r.Lbl.GetPreferredSize((New-Object System.Drawing.Size($lw, 0))).Height) }
            $r.Lbl.SetBounds(12, 11, $lw, $th)
            $dy = 16 + $th
            if ($under) {
                $vs = $r.Val.GetPreferredSize((New-Object System.Drawing.Size(($bw - 24), 0)))
                $r.Val.MaximumSize = New-Object System.Drawing.Size(($bw - 24), 0)
                $r.Val.Location = New-Object System.Drawing.Point(12, [math]::Max($dy, $r.Ctl.Bottom + 1))
                $dy = $r.Val.Top + [int]$vs.Height + 5
            }
            $dx = 12
        }
        $dw = [math]::Max(80, $bw - $dx - 12)
        # 12.15 rc2 (etape 7, rendu) : hauteur que le libelle demande pour son texte (GetPreferredSize, meme mise en forme
        # que son dessin) ; TextRenderer.MeasureText donnait 6 a 8 px de moins : derniere ligne coupee d une description
        # de dix lignes (« Adapter la precompensation a la longueur de chaque piste »)
        $dh = [int]$r.LblD.GetPreferredSize((New-Object System.Drawing.Size($dw, 0))).Height
        $r.LblD.SetBounds($dx, $dy, $dw, $dh)
        $r.Box.SetBounds(8, $y, $bw, ($dy + $dh + 12))
        $y += $r.Box.Height
    }
}

function Invoke-SettingsReset {
    # « Reinitialiser » de la barre du bas et « Retablir les reglages par defaut » de la page « Parametres » : meme
    # question, memes gestes (corps du gestionnaire de la barre jusqu a la 12.12 rc12)
    # 12.8 (lot 5, D3) : question simple, par Show-AppMessage en Oui / Non (texte ecrit au journal), pas par frmConfirm
    # 12.11 rc4 (R1, maquette 06b approuvee) : le texte dit ce que fait le code : reglages remis par defaut (Set-Defaults,
    # qui garde lecteurs, courbes et lecteurs cibles), configuration reenregistree aussitot (avant : fichier supprime,
    # lecteurs et calibrations dependant du prochain enregistrement)
    $r = Show-AppMessage (T "Remettre tous les réglages de l'interface à leurs valeurs par défaut ?`n`nVos lecteurs et leurs calibrations ne sont pas touchés : ils gardent leur nom, leur connexion, leurs courbes et leur lecteur cible ; le lecteur choisi revient à la connexion par défaut. La configuration est réenregistrée aussitôt.`n`nPour effacer les calibrations : onglet Écriture, options avancées, « Effacer les calibrations ». Pour retirer un lecteur : page « Lecteurs », « Supprimer… ».`n`n(Aucun effet sur le Greaseweazle, ni sur vos fichiers image, ni sur l'index de la bibliothèque.)") `
        (T 'Réinitialiser les paramètres') 'YesNo' 'Question'
    if ($r -eq 'Yes') {
        Set-Defaults
        Update-Library
        if (Save-Config) { Append-Log (T 'Valeurs par défaut restaurées ; lecteurs et calibrations gardés, configuration réenregistrée.') }
        else { Append-Log (T 'Valeurs par défaut restaurées ; configuration non réenregistrée (voir le journal).') }
    }
}
