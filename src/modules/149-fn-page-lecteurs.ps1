# ============================== FONCTIONS : PAGE « LECTEURS » (12.12 FINALE) ===============================

# 12.12 finale (lot D, maquette ui2-01 validee par l utilisateur le 27/11/2026) : page « Lecteurs » ($tabDr, construite par
# 540 avec New-DrvPage). En haut, « Qui ecrit, qui lira » : le lecteur qui ecrit (miroir de la liste du bandeau, $cmbDrive)
# et le lecteur qui lira (miroir de la liste « La disquette sera lue par » de l onglet Ecriture, $cmbWTarget), etat de la
# calibration croisee. A gauche, les lecteurs enregistres et la carte Greaseweazle ; a droite, la fiche du lecteur choisi
# et les calibrations. La liste et la fiche sont celles de la fenetre « Lecteurs » (112) : memes fonctions
# (Update-DrivesDialog, Set-DrivesDialogDetail, Invoke-DrivesDialogGesture, Show-DrivesDialogCurve,
# Undo-TargetRecalGesture), sur un etat de meme forme ($script:DrvPage) dont les controles sont dans la page. Les deux
# listes du haut ne decident rien : un choix y est rejoue dans la liste d origine, dont les gestionnaires font le reste.

function Get-DrvCrossState([string]$src, [string]$tgt) {
    # Calibration croisee du lecteur qui ecrit pour le lecteur qui lira : familles qui ont leurs courbes croisees
    # (Get-TargetCurves, 140), titre, explication, encre ('ok', 'warn', 'muted')
    if (-not $src) { return @{ Done = @(); Title = (T 'Aucun lecteur choisi'); Sub = ''; Ink = 'muted' } }
    if (-not $tgt) { return @{ Done = @(); Title = (T 'Lecture par le même lecteur'); Sub = ((T 'Les disquettes écrites par {0} sont réglées pour lui-même ; aucune calibration croisée.') -f $src); Ink = 'muted' } }
    $done = @(foreach ($fam in 'std', 'long') { if (@(Get-TargetCurves $fam $true $src $tgt).Count -gt 0) { $fam } })
    if ($done.Count -gt 0) {
        $names = @($done | ForEach-Object { Get-CalibFamilyName $_ }) -join ', '
        return @{ Done = $done; Title = (T 'Calibration croisée : faite'); Sub = ((T '{0}. Les disquettes écrites par {1} sont réglées pour être lues par {2}.') -f $names, $src, $tgt); Ink = 'ok' }
    }
    return @{ Done = @(); Title = (T 'Calibration croisée : à faire'); Sub = ((T '« Calibrer pour {1}… » règle les écritures du lecteur {0} pour une lecture par {1}.') -f $src, $tgt); Ink = 'warn' }
}

function New-DrvPageLabel([string]$name, [string]$text, $font = $null, $ink = $null) {
    $l = New-Object System.Windows.Forms.Label
    $l.Name = $name; $l.Text = $text; $l.AutoSize = $false; $l.UseMnemonic = $false
    if ($font) { $l.Font = $font }
    if ($ink) { $l.ForeColor = $ink }
    return $l
}

function New-DrvPageButton([string]$name, [string]$text, [string]$glyph, [string]$style = 'normal') {
    $b = New-Object System.Windows.Forms.Button
    $b.Name = $name; $b.Text = $text; $b.Height = 34; $b.Width = Get-DlgButtonWidth $text $glyph 120
    Set-Btn $b $glyph $style
    return $b
}

function New-DrvPage($page) {
    # Controles de la page dans $page ; etat de meme forme que celui de la fenetre « Lecteurs » (New-DrivesDialog), plus
    # les controles propres a la page ; gestionnaires sur $script:DrvPage
    $f = $form.Font
    $fS = New-Object System.Drawing.Font('Segoe UI Semibold', 9.75)
    $fT = New-Object System.Drawing.Font('Segoe UI Semibold', 12)
    $fB = New-Object System.Drawing.Font($f, [System.Drawing.FontStyle]::Bold)
    $box = New-Object System.Windows.Forms.Panel
    $box.Name = 'pnlDrWho'; $box.BackColor = [System.Drawing.Color]::White
    $box.Add_Paint({ $p = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(205, 212, 224)); $_.Graphics.DrawRectangle($p, 0, 0, $this.Width - 1, $this.Height - 1); $p.Dispose() })
    $who = New-DrvPageLabel 'lblDrWho' (T 'Qui écrit, qui lira') $fS $script:Theme.Accent2
    $lW = New-DrvPageLabel 'lblDrWriter' (T 'Lecteur qui écrit les disquettes :')
    $lR = New-DrvPageLabel 'lblDrReader' (T 'Les disquettes seront lues par :')
    $cW = New-Object System.Windows.Forms.ComboBox; $cW.Name = 'cmbDrWriter'; $cW.DropDownStyle = 'DropDownList'
    $cR = New-Object System.Windows.Forms.ComboBox; $cR.Name = 'cmbDrReader'; $cR.DropDownStyle = 'DropDownList'
    $xT = New-DrvPageLabel 'lblDrCross' '' $fS
    $xS = New-DrvPageLabel 'lblDrCrossSub' '' $null $script:Theme.Muted
    $box.Controls.AddRange(@($who, $lW, $cW, $lR, $cR, $xT, $xS))
    $lblL = New-DrvPageLabel 'lblDrListTitle' (T 'Lecteurs enregistrés') $fS $script:Theme.Accent2
    $lv = New-Object System.Windows.Forms.ListView
    $lv.Name = 'lvDrPage'; $lv.View = 'Details'; $lv.FullRowSelect = $true; $lv.MultiSelect = $false; $lv.HideSelection = $false
    $lv.HeaderStyle = 'Nonclickable'; $lv.Font = $f; $lv.ShowGroups = $true
    [void]$lv.Columns.Add((T 'Lecteur'), 150); [void]$lv.Columns.Add((T 'Calibrations'), 150)
    $bAdd = New-DrvPageButton 'btnDrPageAdd' (T 'Ajouter un lecteur…') 'Add' 'normal'
    $st = New-DrvPageLabel 'lblDrPageState' ''
    $gw = New-Object System.Windows.Forms.Panel
    $gw.Name = 'pnlDrGw'; $gw.BackColor = [System.Drawing.Color]::White
    $gw.Add_Paint({ $p = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(205, 212, 224)); $_.Graphics.DrawRectangle($p, 0, 0, $this.Width - 1, $this.Height - 1); $p.Dispose() })
    $gT = New-DrvPageLabel 'lblDrGwTitle' (T 'Greaseweazle') $fS $script:Theme.Accent2
    $gS = New-DrvPageLabel 'lblDrGwState' ''
    $gTest = New-DrvPageButton 'btnDrGwTest' (T 'Tester le Greaseweazle') 'Usb' 'normal'
    $gTools = New-Object System.Windows.Forms.LinkLabel
    $gTools.Name = 'lnkDrGwTools'; $gTools.Text = (T 'Outils de la carte et du lecteur…'); $gTools.AutoSize = $true; $gTools.UseMnemonic = $false
    $gTools.LinkColor = $script:Theme.Accent; $gTools.ActiveLinkColor = $script:Theme.Accent2
    $gw.Controls.AddRange(@($gT, $gS, $gTest, $gTools))
    $title = New-DrvPageLabel 'lblDrPageTitle' '' $fT $script:Theme.Accent2
    $sub = New-DrvPageLabel 'lblDrPageSub' '' $null $script:Theme.Muted
    $bA = New-Object System.Windows.Forms.Button; $bA.Name = 'btnDrPageA'; $bA.Height = 34; $bA.Width = 130
    $bB = New-Object System.Windows.Forms.Button; $bB.Name = 'btnDrPageB'; $bB.Height = 34; $bB.Width = 210
    $bC = New-Object System.Windows.Forms.Button; $bC.Name = 'btnDrPageC'; $bC.Height = 34; $bC.Width = 140
    $lblC = New-DrvPageLabel 'lblDrPageCurves' (T 'Ses calibrations') $fS $script:Theme.Accent2
    $bV = New-DrvPageButton 'btnDrPageView' (T 'Voir la courbe') 'Diagnostic' 'normal'
    $bR = New-DrvPageButton 'btnDrPageRecal' (T 'Annuler le recalage…') 'Delete' 'normal'; $bR.Enabled = $false
    $lvC = New-Object System.Windows.Forms.ListView
    $lvC.Name = 'lvDrPageCurves'; $lvC.View = 'Details'; $lvC.FullRowSelect = $true; $lvC.MultiSelect = $false; $lvC.HideSelection = $false
    $lvC.HeaderStyle = 'Nonclickable'; $lvC.Font = $f; $lvC.ShowGroups = $true
    # Colonnes de la fenetre « Lecteurs » : mesurees sur leur en-tete et leurs textes les plus larges ; « Famille » prend
    # le reste (Update-DrvPageLayout)
    # Page : Famille, Courbe, Test, Date (la fiche remplit aussi Calcul et Borne, sous-elements sans colonne ici : ils
    # restent dans la fenetre Courbe et dans la fenetre « Lecteurs »)
    $cs = @(@((T 'Courbe'), (T 'commune'), ((T 'tête {0}') -f '1')), @((T 'Test'), (T 'test standard'), (T 'test fin'), (T 'non convergée')), @((T 'Date'), '30/10/2026 09:00'))
    [void]$lvC.Columns.Add((T 'Famille'), 120)
    foreach ($cd in $cs) { $m = 0; foreach ($t in $cd) { $w0 = [System.Windows.Forms.TextRenderer]::MeasureText([string]$t, $f).Width; if ($w0 -gt $m) { $m = $w0 } }; [void]$lvC.Columns.Add([string]$cd[0], [int]($m + 8)) }
    $info = New-DrvPageLabel 'lblDrPageInfo' ''
    $help = New-DrvPageLabel 'lblDrPageHelp' ''
    $help.BackColor = [System.Drawing.Color]::FromArgb(236, 242, 250); $help.Padding = New-Object System.Windows.Forms.Padding(10, 8, 10, 8)
    $kCal = New-DrvPageButton 'btnDrCalib' (T 'Calibrer le lecteur qui écrit…') 'Stopwatch' 'primary'
    $kCross = New-DrvPageButton 'btnDrCross' (T 'Calibrer pour le lecteur qui lira…') 'Switch' 'normal'
    $kBack = New-DrvPageButton 'btnDrCalBack' (T 'Calibration précédente…') 'History' 'normal'
    # 12.14 : acces a la page « Assistant d alignement » (532), sous « Ajouter un lecteur… » : visible sans faire defiler
    # la page (l assistant agit sur le lecteur branche, pas sur le lecteur choisi dans la liste)
    $kAlign = New-DrvPageButton 'btnDrAlign' (T "Assistant d'alignement…") 'Repair' 'normal'
    $page.Controls.AddRange(@($box, $lblL, $lv, $bAdd, $st, $gw, $title, $sub, $bA, $bB, $bC, $lblC, $bR, $bV, $lvC, $info, $help, $kCal, $kCross, $kBack, $kAlign))
    $s = @{ Dlg = $form; Lv = $lv; Title = $title; Sub = $sub; A = $bA; B = $bB; C = $bC; View = $bV; Recal = $bR; Curves = $lvC; Info = $info; Help = $help; Add = $bAdd; State = $st
            Gdi = @($fS, $fT, $fB); Bold = $fB; Rows = @(); CRows = @(); Busy = $false; InfoBase = ''
            Page = $page; Who = $box; WhoTitle = $who; WriterLbl = $lW; ReaderLbl = $lR; Writer = $cW; Reader = $cR; CrossTitle = $xT; CrossSub = $xS; ListTitle = $lblL
            Gw = $gw; GwTitle = $gT; GwState = $gS; GwTest = $gTest; GwTools = $gTools; CurvesTitle = $lblC; Calib = $kCal; Cross = $kCross; Back = $kBack; Align = $kAlign; Sync = $false }
    $script:DrvPage = $s
    $lv.Add_SelectedIndexChanged({ $s = $script:DrvPage; if ($s -and -not $s.Busy -and $s.Lv.SelectedItems.Count -gt 0) { Set-DrivesDialogDetail $s; Update-DrvPageLayout } })
    $lvC.Add_SelectedIndexChanged({ $s = $script:DrvPage; if ($s -and -not $s.Busy) { Update-DrivesDialogRecal $s; Update-DrvPageLayout } })
    $bR.Add_Click({ $s = $script:DrvPage; if ($s) { [void](Undo-TargetRecalGesture $s); Show-DrvPage } })
    $bA.Add_Click({ $s = $script:DrvPage; if ($s) { $r = Get-DrivesDialogRow $s; if ($r) { [void](Invoke-DrivesDialogGesture $s $(if ($r.Kind -eq 'rec') { 'rename' } else { 'name' })); Show-DrvPage } } })
    $bB.Add_Click({ $s = $script:DrvPage; if ($s) { $r = Get-DrivesDialogRow $s; if ($r) { [void](Invoke-DrivesDialogGesture $s $(if ($r.Kind -eq 'rec') { 'move' } else { 'purge' })); Show-DrvPage } } })
    $bC.Add_Click({ $s = $script:DrvPage; if ($s) { [void](Invoke-DrivesDialogGesture $s 'delete'); Show-DrvPage } })
    $bAdd.Add_Click({ $s = $script:DrvPage; if ($s) { [void](Invoke-DrivesDialogGesture $s 'add'); Show-DrvPage } })
    $bV.Add_Click({ $s = $script:DrvPage; if ($s) { [void](Show-DrivesDialogCurve $s) } })
    $cW.Add_SelectedIndexChanged({ Set-DrvPageWriter })
    # 12.12 finale (pastille « materiel ») : la liste du bandeau etant masquee, un choix fait dans cette liste deroulee vaut
    # confirmation du lecteur branche (comme Set-DriveHandChoice pour la liste du bandeau), quel que soit l ordre des evenements
    $cW.Add_SelectionChangeCommitted({ $s = $script:DrvPage; if ($s) { $s.HandPick = [bool]$this.DroppedDown; if ($s.HandPick -and $cmbDrive.SelectedIndex -eq $this.SelectedIndex) { $script:DriveChecked = [string]$cmbDrive.Text; $s.HandPick = $false } } })
    $cR.Add_SelectedIndexChanged({ Set-DrvPageReader })
    # 12.12 finale : molette sans effet sur une liste fermee, comme la liste du bandeau (510) : un geste involontaire
    # changeait de lecteur ; liste deroulee, la molette la fait defiler
    foreach ($cb in @($cW, $cR)) { $cb.Add_MouseWheel({ if (-not $this.DroppedDown -and $_ -is [System.Windows.Forms.HandledMouseEventArgs]) { $_.Handled = $true } }) }
    $kCal.Add_Click({ Show-HomeCalib })
    $kCross.Add_Click({ [void](Start-CrossCalib); Show-DrvPage })
    $kBack.Add_Click({ [void](Start-CalibBack); Show-DrvPage })
    $gTools.Add_LinkClicked({ Show-Tab $tabT })
    $kAlign.Add_Click({ Show-Tab $tabAlign; Update-NavRail })
    return $s
}

function Sync-DrvPageCombos {
    # Listes du haut : elements et choix de la liste du bandeau et de la liste « La disquette sera lue par » (onglet
    # Ecriture), actives comme elles ; sous la garde de la page (aucun choix rejoue)
    $s = $script:DrvPage
    if (-not $s -or -not $cmbDrive -or -not $cmbWTarget) { return }
    # Relecture finale : pendant une operation (Get-AppBusy, comme le verrou du bandeau Update-DriveLock, sauf la mesure
    # continue de l onglet Qualite), listes inactives meme quand la zone des pages est reactivee entre deux commandes gw
    $b = Get-AppBusy; $busy = ([bool]$b -and $b -ne 'quality')
    $sv = $s.Sync; $s.Sync = $true
    try {
        foreach ($pair in @(@($cmbDrive, $s.Writer), @($cmbWTarget, $s.Reader))) {
            $o = $pair[0]; $c = $pair[1]
            $want = @($o.Items | ForEach-Object { [string]$_ }); $cur = @($c.Items | ForEach-Object { [string]$_ })
            if (($want -join "`n") -cne ($cur -join "`n")) { $c.Items.Clear(); foreach ($x in $want) { [void]$c.Items.Add($x) } }
            if ($c.SelectedIndex -ne $o.SelectedIndex) { $c.SelectedIndex = $o.SelectedIndex }
            $en = ([bool]$o.Enabled -and -not $busy)
            if ($c.Enabled -ne $en) { $c.Enabled = $en }
        }
    } finally { $s.Sync = $sv }
}

function Set-DrvPageWriter {
    # Choix dans la liste « Lecteur qui ecrit » : rejoue dans la liste du bandeau (confirmation d identite, lecteur cible,
    # courbes : ses gestionnaires), puis page a jour
    $s = $script:DrvPage
    if (-not $s -or $s.Sync -or $s.Writer.SelectedIndex -lt 0) { return }
    # Relecture finale : une operation commencee avec un lecteur se termine avec lui (Update-DriveLock) : choix refuse
    $b = Get-AppBusy
    if (([bool]$b -and $b -ne 'quality') -or -not $cmbDrive.Enabled) { Sync-DrvPageCombos; return }
    if ($cmbDrive.SelectedIndex -ne $s.Writer.SelectedIndex -and $s.Writer.SelectedIndex -lt $cmbDrive.Items.Count) { $cmbDrive.SelectedIndex = $s.Writer.SelectedIndex }
    if ($s.HandPick) { $script:DriveChecked = [string]$cmbDrive.Text; $s.HandPick = $false }
    Show-DrvPage
}

function Set-DrvPageReader {
    # Choix dans la liste « Les disquettes seront lues par » : rejoue dans la liste de l onglet Ecriture (Set-TargetDriveFromUi)
    $s = $script:DrvPage
    if (-not $s -or $s.Sync -or $s.Reader.SelectedIndex -lt 0) { return }
    # Relecture finale : lecteur cible inchange pendant une operation (une ecriture pour lui le lit a chaque passe)
    $b = Get-AppBusy
    if ([bool]$b -and $b -ne 'quality') { Sync-DrvPageCombos; return }
    if ($cmbWTarget.SelectedIndex -ne $s.Reader.SelectedIndex -and $s.Reader.SelectedIndex -lt $cmbWTarget.Items.Count) { $cmbWTarget.SelectedIndex = $s.Reader.SelectedIndex }
    Show-DrvPage
}

function Show-DrvPage {
    # Page a jour : listes du haut, etat de la calibration croisee, lecteurs (ligne choisie gardee), fiche, Greaseweazle,
    # boutons des calibrations ; puis disposition
    $s = $script:DrvPage
    if (-not $s) { return }
    Sync-DrvPageCombos
    $src = [string]$cmbDrive.Text; $tgt = [string](Get-TargetDrive $src)
    $x = Get-DrvCrossState $src $tgt
    $s.CrossTitle.Text = [string]$x.Title; $s.CrossSub.Text = [string]$x.Sub
    $s.CrossTitle.ForeColor = switch ([string]$x.Ink) { 'ok' { $script:Theme.Ok } 'warn' { $script:Theme.WarnInk } default { $script:Theme.Muted } }
    $keep = ''; $r = Get-DrivesDialogRow $s; if ($r) { $keep = [string]$r.Drive }
    Update-DrivesDialog $s $keep
    $gwTxt = if ($lblGwStatus) { ([string]$lblGwStatus.Text) -replace '^[^\w]+', '' } else { '' }
    $s.GwState.Text = $gwTxt
    $s.Cross.Text = $(if ($tgt) { (T 'Calibrer pour {0}…') -f $tgt } else { (T 'Calibrer pour le lecteur qui lira…') })
    $s.Cross.Width = Get-DlgButtonWidth $s.Cross.Text 'Switch' 120
    $s.Cross.Enabled = [bool]$tgt
    Update-DrvPageLayout
}

function Get-DrvPageListWidth($font, $bold) {
    # 12.15 rc2 (D8-o) : largeur de la liste des lecteurs de la page « Lecteurs » : en-tete de connexion le plus large
    # (« Connexion A  ·  nappe PC avec twist  ·  99 lecteurs nommes », Get-DriveConnGroupText, mesure dans la police de la
    # liste : la ListView dessine ses en-tetes de groupe dans sa police, sans gras, rendu de la 12.14), ou nom le
    # plus large (190 px au plus) suivi du texte de calibration le plus long (« 99 courbe(s), dont 99 croisee(s) »,
    # Get-DriveShortCalText) ; marges et barre de defilement comprises, de 300 (largeur d avant) a 400 px. Avant : 300 px
    # fixes, en-tetes et colonne « Calibrations » coupes au bord droit. Mesures faites sur les six connexions et les trois
    # formes du nombre de lecteurs nommes : la largeur ne depend pas des lecteurs enregistres (la page ne saute pas)
    $tr = [System.Windows.Forms.TextRenderer]
    $gm = 0
    $nts = @((T 'aucun lecteur nommé'), (T '1 lecteur nommé'), ((T '{0} lecteurs nommés') -f '99'))
    foreach ($c in @($script:SettingDefs['drive'].Codes)) {
        $head = ((T 'Connexion {0}') -f $c) + '  ·  ' + (Get-DriveCableText $c) + '  ·  '
        foreach ($nt in $nts) { $gm = [math]::Max($gm, $tr::MeasureText(($head + $nt), $font).Width) }
    }
    $gm = [math]::Max($gm, $tr::MeasureText((T 'Connexion à préciser'), $font).Width)
    $cal = 0
    foreach ($t in @((T 'aucune calibration'), ((T '{0} courbe(s)') -f '99'), ((T '{0} courbe(s), dont {1} croisée(s)') -f '99', '99'))) { $cal = [math]::Max($cal, $tr::MeasureText($t, $font).Width) }
    $c0 = [math]::Min(190, $tr::MeasureText((Get-DriveWidestName $bold), $bold).Width + 8)
    $need = [math]::Max(($gm + 16), ($c0 + $cal + 12)) + 4 + [System.Windows.Forms.SystemInformation]::VerticalScrollBarWidth
    return [int][math]::Min(400, [math]::Max(300, [math]::Ceiling($need)))
}

function Get-DrvPageSheetMinWidth($s) {
    # 12.15 rc2 (D8-o) : largeur minimale de la fiche du lecteur de la page « Lecteurs » : tableau des courbes avec sa
    # colonne « Famille » au nom de famille le plus large (Get-CalibFamilyName, 230 : standard, long track, haute densite)
    # et ses autres colonnes (largeurs posees par New-DrvPage), barre de defilement comprise. Update-DrvPageLayout ne
    # donne a la liste des lecteurs que la place qui reste au-dela : sur une page etroite, la fiche garde son tableau
    # entier et la liste peut rester sous sa largeur voulue (Get-DrvPageListWidth)
    $fw = 0
    foreach ($fm in 'std', 'long', 'hd') { $fw = [math]::Max($fw, [System.Windows.Forms.TextRenderer]::MeasureText((Get-CalibFamilyName $fm), $s.Curves.Font).Width + 8) }
    $sum = 0; for ($k = 1; $k -lt $s.Curves.Columns.Count; $k++) { $sum += $s.Curves.Columns[$k].Width }
    return [int]($fw + $sum + 4 + [System.Windows.Forms.SystemInformation]::VerticalScrollBarWidth)
}

function Update-DrvPageLayout {
    # Place des controles : cadre « Qui ecrit, qui lira » sur toute la largeur ; a gauche (320 px) la liste des lecteurs,
    # « Ajouter un lecteur… », l etat du dernier geste et la carte Greaseweazle ; a droite la fiche du lecteur choisi, ses
    # calibrations et les boutons des calibrations. Hauteurs des textes de la fiche : celles des plus longs textes possibles
    # (Get-DrivesDetailSamples, comme la fenetre « Lecteurs ») : la page ne saute pas d un lecteur a l autre
    $s = $script:DrvPage
    if (-not $s) { return }
    $f = $form.Font
    # Etape 12s : 797 et non 820 : la page de la fenetre minimale (964 x 620) a 783 px sans la barre verticale, le bord droit du
    # contenu ($W - 14) y tombe juste (barre horizontale et textes coupes avant). La liste des lecteurs (300 px au moins) et les
    # deux listes du haut ($dn) cedent la place : etat de la calibration croisee et fiche gardent leur largeur de 820
    $W = [math]::Max(797, [int]$s.Page.ClientSize.Width - 2)
    $dn = [math]::Max(0, 820 - $W)
    $sx = $s.Page.AutoScrollPosition.X; $sy = $s.Page.AutoScrollPosition.Y
    $s.Who.SetBounds((14 + $sx), (10 + $sy), ($W - 28), 92)
    $s.WhoTitle.SetBounds(14, 8, 300, 20)
    $s.WriterLbl.SetBounds(14, 36, 214, 22); $s.Writer.SetBounds(230, 32, (250 - $dn), 24)
    $s.ReaderLbl.SetBounds(14, 64, 214, 22); $s.Reader.SetBounds(230, 60, (250 - $dn), 24)
    $xw = [math]::Max(120, $W - 28 - (500 - $dn) - 14)
    $s.CrossTitle.SetBounds((500 - $dn), 10, $xw, 20)
    $s.CrossSub.SetBounds((500 - $dn), 32, $xw, 56)
    $y0 = 114 + $sy
    # 12.15 rc2 (D8-o) : 300 px fixes avant, textes coupes ; largeur voulue par les textes de la liste, dans la place que
    # laisse la fiche a sa largeur minimale (Get-DrvPageSheetMinWidth), 300 px au moins
    $wL = [int][math]::Max(300, [math]::Min((Get-DrvPageListWidth $f $s.Bold), ($W - 14 - 18 - 14 - (Get-DrvPageSheetMinWidth $s))))
    $s.ListTitle.SetBounds((14 + $sx), $y0, $wL, 20)
    $s.Lv.SetBounds((14 + $sx), ($y0 + 24), $wL, 214)
    $c0 = [math]::Min(190, [System.Windows.Forms.TextRenderer]::MeasureText((Get-DriveWidestName $s.Bold), $s.Bold).Width + 8)
    $s.Lv.Columns[0].Width = $c0; $s.Lv.Columns[1].Width = [math]::Max(60, $wL - 4 - [System.Windows.Forms.SystemInformation]::VerticalScrollBarWidth - $c0)
    # 12.15 rc2 (D8-o) : en-tetes de connexion trop larges pour la liste (page etroite, dont la taille par defaut de la
    # fenetre) rendus sans la nappe (Get-DriveConnGroupText), plutot que coupes au bord droit ; largeur gardee pour
    # Update-DrivesDialog, qui refait les en-tetes ; meme marge que Get-DrvPageListWidth (16 px + bord + barre)
    $gmw = $wL - 20 - [System.Windows.Forms.SystemInformation]::VerticalScrollBarWidth
    if ([int]$s.GroupMaxW -ne $gmw) {
        $s.GroupMaxW = $gmw
        foreach ($g in @($s.Lv.Groups)) { $g.Header = Get-DriveConnGroupText (([string]$g.Name).Substring(1)) $gmw $s.Lv.Font }
    }
    $s.Add.Location = New-Object System.Drawing.Point((14 + $sx), ($s.Lv.Bottom + 8))
    $yS = $s.Add.Bottom + 4
    if ($s.Align) { $s.Align.Location = New-Object System.Drawing.Point((14 + $sx), ($s.Add.Bottom + 6)); $yS = $s.Align.Bottom + 4 }
    $s.State.SetBounds((14 + $sx), $yS, $wL, [math]::Max(40, (Get-DrvTextHeight (Get-DrivesStateSamples $f) $f $wL)))
    $s.Gw.SetBounds((14 + $sx), ($s.State.Bottom + 8), $wL, $(if ($s.GwClean) { 160 } else { 120 }))
    $s.GwTitle.SetBounds(12, 8, 200, 20); $s.GwState.SetBounds(12, 32, ($wL - 24), 22)
    # Port du Greaseweazle (champ « COM : » du bandeau, masque depuis la pastille « materiel ») : miroir dans la carte
    $yT = 58
    if ($s.GwCom) { $s.GwComLbl.Location = New-Object System.Drawing.Point(12, 60); $s.GwCom.Location = New-Object System.Drawing.Point(($s.GwComLbl.Right + 6), 57); $yT = 90 }
    $s.GwTest.Location = New-Object System.Drawing.Point(12, $yT)
    $ly = $s.GwTest.Bottom + 8
    foreach ($k in @($s.GwTools, $s.GwClean, $s.GwCmd)) { if ($k) { $k.Location = New-Object System.Drawing.Point(12, $ly); $ly = $k.Bottom + 2 } }
    $s.Gw.Height = $ly + 8
    $xR = 14 + $wL + 18 + $sx; $wR = $W - 14 - 18 - $wL - 14
    $s.Title.SetBounds($xR, $y0, $wR, 26); $s.Sub.SetBounds($xR, ($y0 + 28), $wR, 20)
    # Gestes du lecteur (textes et largeurs poses par Set-DrivesDialogDetail) a la suite, ligne suivante au besoin
    $bx = $xR; $by = $y0 + 54; $bBot = $by + 34
    foreach ($b in @($s.A, $s.B, $s.C)) {
        # Lecteur sans nom : pas de troisieme geste (Set-DrivesDialogDetail le masque, la page cachee ne le dit pas)
        if ($b -eq $s.C) { $rw = Get-DrivesDialogRow $s; if (-not $rw -or $rw.Kind -ne 'rec') { continue } }
        if ($bx -gt $xR -and $bx + $b.Width -gt $xR + $wR) { $bx = $xR; $by += $b.Height + 8 }
        $b.Location = New-Object System.Drawing.Point($bx, $by); $bx = $b.Right + 8; $bBot = [math]::Max($bBot, $b.Bottom)
    }
    $yC = $bBot + 12
    # 12.15 rc2 (etape 7, rendu) : titre « Ses calibrations » plus large que la place a gauche des deux boutons (fiche a
    # sa largeur minimale : taille par defaut et minimale de la fenetre, « Ses calibrati ») : titre seul sur sa ligne,
    # boutons sur la suivante, a droite ; la liste des lecteurs garde sa largeur (D8-o)
    $ctw = [System.Windows.Forms.TextRenderer]::MeasureText([string]$s.CurvesTitle.Text, $s.CurvesTitle.Font).Width + 8
    $yB = $yC
    if ($ctw + 8 + $s.Recal.Width + 8 + $s.View.Width -gt $wR) { $yB = $yC + 28 }
    $s.View.Location = New-Object System.Drawing.Point(($xR + $wR - $s.View.Width), $yB)
    $s.Recal.Location = New-Object System.Drawing.Point(($s.View.Left - 8 - $s.Recal.Width), $yB)
    if ($yB -eq $yC) { $s.CurvesTitle.SetBounds($xR, ($yC + 8), [math]::Max(80, $s.Recal.Left - 8 - $xR), 20) }
    else { $s.CurvesTitle.SetBounds($xR, ($yC + 4), $wR, 20) }
    $s.Curves.SetBounds($xR, ($yB + 40), $wR, 150)
    $sum = 0; for ($k = 1; $k -lt $s.Curves.Columns.Count; $k++) { $sum += $s.Curves.Columns[$k].Width }
    $s.Curves.Columns[0].Width = [math]::Max(80, $wR - 4 - [System.Windows.Forms.SystemInformation]::VerticalScrollBarWidth - $sum)
    # Textes de la fiche a la hauteur de leur texte (la page defile ; la fenetre « Lecteurs » garde des hauteurs fixes)
    $s.Info.SetBounds($xR, ($s.Curves.Bottom + 8), $wR, [math]::Max(20, (Get-DrvTextHeight @([string]$s.Info.Text) $f $wR)))
    $s.Help.SetBounds($xR, ($s.Info.Bottom + 8), $wR, ([math]::Max(20, (Get-DrvTextHeight @([string]$s.Help.Text) $f ($wR - 20))) + 16))
    $s.Calib.Location = New-Object System.Drawing.Point($xR, ($s.Help.Bottom + 12))
    # Boutons suivants a la suite, sur la ligne d apres quand ils ne tiennent pas dans la colonne
    $bx = $s.Calib.Right + 8; $by = $s.Calib.Top
    foreach ($b in @($s.Cross, $s.Back)) {
        if ($bx + $b.Width -gt $xR + $wR) { $bx = $xR; $by += $b.Height + 8 }
        $b.Location = New-Object System.Drawing.Point($bx, $by); $bx = $b.Right + 8
    }
}

# --- Pastille « materiel » du bandeau (12.12 finale, demande de l utilisateur du 30/11/2026, maquettes validees le 27/11) ---
# Au bandeau, a droite : « Aide », la pastille (etat de gw.exe, lecteur qui ecrit, lecteur qui lira) et « Changer », qui
# mene a la page « Lecteurs » (un clic sur la pastille aussi). Les controles du bandeau d avant (liste « Lecteur : »,
# « COM : », « Chrono », « Mode expert », « Lecteurs… », etat de gw.exe, « Aide ») restent crees et lies, mais masques :
# leurs gestionnaires et tout ce qui les lit (Get-CommonArgs, Update-DriveLock, Set-DriveBannerLayout...) ne changent pas ;
# le lecteur se choisit dans la page « Lecteurs », le port aussi, « Chrono » et « Mode expert » dans la page « Parametres ».

function Get-HwChipModel {
    # Textes de la pastille : etat de gw.exe (vu au demarrage), lecteur qui ecrit et lecteur qui lira (Get-DriveLabel), port
    $src = [string]$cmbDrive.Text; $tgt = [string](Get-TargetDrive $src)
    $port = if ([string]$txtDev.Text) { [string]$txtDev.Text } else { 'auto' }
    return @{
        Ok = [bool]$script:HwGwFound
        Gw = $(if ($script:HwGwFound) { (T 'gw.exe prêt') } else { (T 'gw.exe introuvable') })
        Writer = $(if ($src) { (T 'Écrit : {0}') -f (Get-DriveLabel $src) } else { (T 'Écrit : aucun lecteur') })
        Reader = $(if ($tgt) { (T 'Lu par : {0}') -f (Get-DriveLabel $tgt) } else { (T 'Lu par : le même lecteur') })
        Port = $port
        Tip = (((T 'Lecteur qui écrit : {0}') -f $(if ($src) { Get-DriveLabel $src } else { '-' })) + "`n" + ((T 'Lecteur qui lira : {0}') -f $(if ($tgt) { Get-DriveLabel $tgt } else { (T 'le même lecteur') })) + "`n" +
               ((T 'Port du Greaseweazle : {0}') -f $port) + "`n" + (T 'Cliquez pour changer : page « Lecteurs ».'))
    }
}

function New-HwChip {
    # Controles de la pastille dans le bandeau ; controles d avant masques ; etat dans $script:HwChip
    $script:HwGwFound = [bool](Test-Path -LiteralPath $script:GwExe)
    $font = New-Object System.Drawing.Font('Segoe UI', 9)
    $p = New-Object System.Windows.Forms.Panel
    $p.Name = 'pnlHwChip'; $p.BackColor = [System.Drawing.Color]::Transparent; $p.Cursor = [System.Windows.Forms.Cursors]::Hand
    $p.Anchor = 'Top,Right'; $p.Size = New-Object System.Drawing.Size(300, 32)
    $p.Add_Paint({ Draw-HwChip $_.Graphics })
    $p.Add_Click({ Show-NavPage 'Drives' -Entry })
    $h = New-Object System.Windows.Forms.Button
    $h.Name = 'btnHwHelp'; $h.Text = (T 'Aide'); $h.Size = New-Object System.Drawing.Size(64, 32); $h.Anchor = 'Top,Right'
    $h.Add_Click({ Open-HelpForTab })
    $c = New-Object System.Windows.Forms.Button
    $c.Name = 'btnHwChange'; $c.Text = (T 'Changer'); $c.Size = New-Object System.Drawing.Size(96, 32); $c.Anchor = 'Top,Right'
    $c.Add_Click({ Show-NavPage 'Drives' -Entry })
    foreach ($b in @($h, $c)) {
        $b.FlatStyle = 'Flat'; $b.FlatAppearance.BorderSize = 1; $b.UseVisualStyleBackColor = $false
        $b.BackColor = [System.Drawing.Color]::White; $b.ForeColor = [System.Drawing.Color]::FromArgb(40, 46, 58)
        $b.FlatAppearance.BorderColor = [System.Drawing.Color]::FromArgb(196, 204, 216)
    }
    # Marges (Pad), ecart entre segments (Gap), point et son blanc (Dot), bord gauche permis (Left : fin du sous-titre du
    # bandeau, dessine a 68 px par Render-Banner)
    $script:HwChip = @{ Panel = $p; Help = $h; Change = $c; Font = $font; Model = $null; Sig = ''; W = @(0, 0, 0); Pad = 12; Gap = 16; Dot = 14; Left = 325 }
    $pnlTop.Controls.AddRange(@($p, $h, $c))
    foreach ($o in @($lblGwStatus, $lblDrive, $cmbDrive, $lblCom, $txtDev, $chkTime, $chkExpert, $btnHelpTop, $btnDrivesTop)) { if ($o) { $o.Visible = $false } }
    $pnlTop.Add_Resize({ Set-HwChipLayout })
    Update-HwChip -Force
}

function Get-HwChipWidths($m, $font) {
    # Largeurs naturelles des trois segments (point compris dans le premier), mesurees comme Draw-HwChip les dessine (GDI+,
    # anticrenelage) : TextRenderer mesure plus etroit et les noms etaient coupes de quelques pixels
    $bmp = New-Object System.Drawing.Bitmap(1, 1); $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
    $sf = New-Object System.Drawing.StringFormat; $sf.FormatFlags = [System.Drawing.StringFormatFlags]::NoWrap
    try {
        $w = @(foreach ($t in @([string]$m.Gw, [string]$m.Writer, [string]$m.Reader)) { [int][math]::Ceiling($g.MeasureString($t, $font, 4000, $sf).Width) + 2 })
    } finally { $sf.Dispose(); $g.Dispose(); $bmp.Dispose() }
    return @(($w[0] + 14), $w[1], $w[2])
}

function Set-HwChipLayout {
    # « Changer » contre le bord droit, la pastille a sa gauche (largeur naturelle, au plus la place laissee par le titre
    # du bandeau : noms coupes par des points de suspension au-dela), « Aide » a gauche de la pastille
    $k = $script:HwChip
    if (-not $k -or -not $k.Model) { return }
    $W = [math]::Max(600, [int]$pnlTop.ClientSize.Width)
    $y = [int](([int]$pnlTop.ClientSize.Height - 32) / 2)
    $k.Change.Location = New-Object System.Drawing.Point(($W - 14 - $k.Change.Width), $y)
    $nat = 2 * $k.Pad + $k.W[0] + 2 * $k.Gap + $k.W[1] + $k.W[2]
    $max = [math]::Max(200, $k.Change.Left - 10 - 10 - $k.Help.Width - $k.Left)
    $cw = [math]::Min($nat, $max)
    $k.Panel.SetBounds(($k.Change.Left - 10 - $cw), $y, $cw, 32)
    $k.Help.Location = New-Object System.Drawing.Point(($k.Panel.Left - 10 - $k.Help.Width), $y)
    $k.Panel.Invalidate()
}

function Draw-HwChip($g) {
    # Pastille : fond blanc translucide arrondi, point vert (gw.exe present) ou rouge, trois segments separes ; les deux noms
    # se partagent la place quand la pastille est plus etroite que son texte
    $k = $script:HwChip
    if (-not $k -or -not $k.Model) { return }
    $m = $k.Model; $p = $k.Panel
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
    $rr = New-RoundRect 0 0 ([single]($p.Width - 1)) ([single]($p.Height - 1)) 15
    $fill = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(46, 255, 255, 255)); $g.FillPath($fill, $rr); $fill.Dispose()
    $pen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(90, 255, 255, 255)); $g.DrawPath($pen, $rr); $pen.Dispose(); $rr.Dispose()
    $dot = New-Object System.Drawing.SolidBrush($(if ($m.Ok) { [System.Drawing.Color]::FromArgb(150, 235, 160) } else { [System.Drawing.Color]::FromArgb(255, 160, 150) }))
    $g.FillEllipse($dot, [single]$k.Pad, [single](($p.Height - 9) / 2), [single]9, [single]9); $dot.Dispose()
    $room = [math]::Max(40, $p.Width - 2 * $k.Pad - $k.W[0] - 2 * $k.Gap)
    $w1 = $k.W[1]; $w2 = $k.W[2]
    if ($w1 + $w2 -gt $room) { $half = [int]($room / 2); if ($w1 -lt $half) { $w2 = $room - $w1 } elseif ($w2 -lt $half) { $w1 = $room - $w2 } else { $w1 = $half; $w2 = $room - $half } }
    $sf = New-Object System.Drawing.StringFormat; $sf.LineAlignment = [System.Drawing.StringAlignment]::Center; $sf.Trimming = [System.Drawing.StringTrimming]::EllipsisCharacter; $sf.FormatFlags = [System.Drawing.StringFormatFlags]::NoWrap
    $wh = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::White)
    $x = $k.Pad + $k.Dot
    $g.DrawString([string]$m.Gw, $k.Font, $wh, (New-Object System.Drawing.RectangleF([single]$x, [single]0, [single]($k.W[0] - $k.Dot + 4), [single]$p.Height)), $sf)
    $x = $k.Pad + $k.W[0] + $k.Gap
    $g.DrawString([string]$m.Writer, $k.Font, $wh, (New-Object System.Drawing.RectangleF([single]$x, [single]0, [single]$w1, [single]$p.Height)), $sf)
    $x += $w1 + $k.Gap
    $g.DrawString([string]$m.Reader, $k.Font, $wh, (New-Object System.Drawing.RectangleF([single]$x, [single]0, [single]$w2, [single]$p.Height)), $sf)
    $wh.Dispose(); $sf.Dispose()
}

function Update-HwChip([switch]$Force) {
    # Minuteur principal (600), choix du lecteur ou du lecteur cible : pastille redessinee seulement quand un texte change
    $k = $script:HwChip
    if (-not $k) { return }
    $m = Get-HwChipModel
    $sig = "$($m.Ok)|$($m.Gw)|$($m.Writer)|$($m.Reader)|$($m.Port)"
    if (-not $Force -and $sig -ceq [string]$k.Sig) { return }
    $k.Sig = $sig; $k.Model = $m; $k.W = Get-HwChipWidths $m $k.Font
    if ($tip) { $tip.SetToolTip($k.Panel, [string]$m.Tip); $tip.SetToolTip($k.Change, [string]$m.Tip) }
    Set-HwChipLayout
}
