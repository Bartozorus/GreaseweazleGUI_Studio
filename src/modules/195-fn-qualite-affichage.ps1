# ============================== FONCTIONS : QUALITE, AFFICHAGE (12.8, LOT 3) ===
# Etat unique de l affichage de l onglet Qualite & alignement ($script:QualView, A2 § 2.2) : vide, en cours, resultat,
# perime ; jamais efface pendant une mesure, mais grise et marque (D16). Carte de resultat de la variante A (D14), dessinee
# dans un bitmap (fond de pnlQualCard) : pas de grisage des libelles quand Set-Busy desactive les onglets, pas de
# clignotement en mesure continue. Pictogrammes de score (barres de signal) et d etat (coche, !, croix) en GDI+ (D15),
# couleurs Theme.Ok / Good / WarnInk / Danger (D17). Ressources GDI+ (pinceaux, stylos, polices, formats, icones) en cache
# dans $script:QualGdi, liberees a la fermeture de la fenetre (Clear-QualityGdi).

# --- Ressources GDI+ en cache -----------------------------------------------------------------------------------------
function Get-QualBrush([System.Drawing.Color]$c) {
    $k = 'b' + $c.ToArgb()
    $o = $script:QualGdi[$k]
    if (-not $o) { $o = New-Object System.Drawing.SolidBrush($c); $script:QualGdi[$k] = $o }
    return $o
}

function Get-QualPen([System.Drawing.Color]$c, [single]$w = 1) {
    $k = 'p' + $c.ToArgb() + '|' + $w
    $o = $script:QualGdi[$k]
    if (-not $o) { $o = New-Object System.Drawing.Pen($c, $w); $script:QualGdi[$k] = $o }
    return $o
}

function Get-QualFont([string]$fam, [single]$size, [string]$style = 'Regular') {
    $k = "f$fam|$size|$style"
    $o = $script:QualGdi[$k]
    if (-not $o) { $o = New-Object System.Drawing.Font($fam, $size, [System.Drawing.FontStyle]$style); $script:QualGdi[$k] = $o }
    return $o
}

function Get-QualSf([string]$kind) {
    # Formats du tableau : 'near' / 'center' (cellules : une ligne, points de suspension), 'hnear' / 'hcenter' (en-tetes)
    $k = "s$kind"
    $o = $script:QualGdi[$k]
    if (-not $o) {
        $o = New-Object System.Drawing.StringFormat
        $o.LineAlignment = [System.Drawing.StringAlignment]::Center
        $o.Alignment = $(if ($kind -match 'near$') { [System.Drawing.StringAlignment]::Near } else { [System.Drawing.StringAlignment]::Center })
        if ($kind -notmatch '^h') { $o.FormatFlags = [System.Drawing.StringFormatFlags]::NoWrap; $o.Trimming = [System.Drawing.StringTrimming]::EllipsisCharacter }
        $script:QualGdi[$k] = $o
    }
    return $o
}

function Clear-QualityGdi {
    # Fermeture de la fenetre : pinceaux, stylos, polices, formats et icones du cache, bitmap de la carte
    foreach ($o in @($script:QualGdi.Values)) { try { $o.Dispose() } catch { } }
    $script:QualGdi.Clear()
    if ($pnlQualCard -and $pnlQualCard.BackgroundImage) { $b = $pnlQualCard.BackgroundImage; $pnlQualCard.BackgroundImage = $null; $b.Dispose() }
}

# --- Couleurs et noms des niveaux -------------------------------------------------------------------------------------
function Get-QualLevelColor([int]$lvl) {
    # Couleur d un niveau de score (barres, bord de la carte) : EXCELLENT Ok, BON Good, MOYEN WarnInk, MAUVAIS Danger (D17)
    switch ($lvl) { 0 { return $script:Theme.Ok } 1 { return $script:Theme.Good } 2 { return $script:Theme.WarnInk } default { return $script:Theme.Danger } }
}

function Get-QualInk([int]$lvl) {
    # Encre du texte d un niveau sur fond blanc ou teinte (contraste >= 4,5:1, WCAG 2.1 SC 1.4.3) : vert 20,90,45 (8,3:1),
    # vert-jaune 62,96,26 (7,3:1), Theme.WarnInk (5,3:1), rouge 140,30,25 (9,1:1)
    switch ($lvl) {
        0 { return [System.Drawing.Color]::FromArgb(20, 90, 45) }
        1 { return [System.Drawing.Color]::FromArgb(62, 96, 26) }
        2 { return $script:Theme.WarnInk }
        default { return [System.Drawing.Color]::FromArgb(140, 30, 25) }
    }
}

function Get-QualDimInk {
    # 12.8 (FIX3) : encre grise du texte secondaire pose sur une teinte (carte en cours ou perimee, tableau grise, lignes
    # paires 243,246,250) : 100,106,118, contraste >= 4,5:1 (4,78:1 sur la teinte « cur », 4,98:1 sur « skip », 5,01:1 sur
    # les lignes paires) ; Theme.Muted n y fait que 4,13:1 a 4,33:1 (il reste sur fond blanc : 4,69:1)
    return [System.Drawing.Color]::FromArgb(100, 106, 118)
}

function Get-AlName([int]$lvl) {
    # Nom d un niveau de score dans la langue courante (la table $script:AlNames est fixee au demarrage)
    switch ($lvl) { 0 { return 'EXCELLENT' } 1 { return (T 'BON') } 2 { return (T 'MOYEN') } default { return (T 'MAUVAIS') } }
}

# --- Pictogrammes -----------------------------------------------------------------------------------------------------
function Draw-QualityState($g, [string]$kind, [single]$ring) {
    # Etat sur la grille de 64 : h0 cercle Ok et coche, h1 triangle WarnInk et « ! », h2 cercle Danger et croix, h2a anneau
    # et croix Danger (piste absente), hq cercle Muted et « ? », pend anneau Muted (etape en attente), skip anneau Muted et
    # tiret (etape sans objet). Liseré blanc de $ring unites : lisible sur les cases colorees du tableau.
    $th = $script:Theme; $wh = [System.Drawing.Color]::White
    if ($kind -eq 'h1') {
        $p = New-Object System.Drawing.Drawing2D.GraphicsPath
        $p.AddPolygon([System.Drawing.PointF[]]@((New-Object System.Drawing.PointF(32, 7)), (New-Object System.Drawing.PointF(59, 56)), (New-Object System.Drawing.PointF(5, 56))))
        $pr = New-Object System.Drawing.Pen($wh, [single](8 + 2 * $ring)); $pr.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Round
        $g.DrawPath($pr, $p); $pr.Dispose()
        $pc = New-Object System.Drawing.Pen($th.WarnInk, [single]8); $pc.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Round
        $g.DrawPath($pc, $p); $pc.Dispose()
        $g.FillPath((Get-QualBrush $th.WarnInk), $p); $p.Dispose()
        $rr = New-RoundRect 28.5 20 7 22 3.5; $g.FillPath((Get-QualBrush $wh), $rr); $rr.Dispose()
        $g.FillEllipse((Get-QualBrush $wh), [single]28.25, [single]45, [single]7.5, [single]7.5)
        return
    }
    $c = switch ($kind) { 'h0' { $th.Ok } 'hq' { $th.Muted } 'pend' { $th.Muted } 'skip' { $th.Muted } default { $th.Danger } }
    $g.FillEllipse((Get-QualBrush $wh), [single](4 - $ring), [single](4 - $ring), [single](56 + 2 * $ring), [single](56 + 2 * $ring))
    if (@('h2a', 'pend', 'skip') -contains $kind) {
        $pen = New-Object System.Drawing.Pen($c, [single]6)
        $g.DrawEllipse($pen, [single]7, [single]7, [single]50, [single]50); $pen.Dispose()
    } else { $g.FillEllipse((Get-QualBrush $c), [single]4, [single]4, [single]56, [single]56) }
    $sc = if (@('h2a') -contains $kind) { $c } else { $wh }
    $pen = New-Object System.Drawing.Pen($sc, [single]7)
    $pen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round; $pen.EndCap = [System.Drawing.Drawing2D.LineCap]::Round; $pen.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Round
    switch ($kind) {
        'h0' { $g.DrawLines($pen, [System.Drawing.PointF[]]@((New-Object System.Drawing.PointF(18, 33)), (New-Object System.Drawing.PointF(28, 43)), (New-Object System.Drawing.PointF(46, 23)))) }
        'skip' { $pen.Color = $c; $g.DrawLine($pen, [single]21, [single]32, [single]43, [single]32) }
        'hq' {
            $f = New-Object System.Drawing.Font('Segoe UI Semibold', [single]40, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
            $sf = New-Object System.Drawing.StringFormat; $sf.Alignment = [System.Drawing.StringAlignment]::Center; $sf.LineAlignment = [System.Drawing.StringAlignment]::Center
            $g.DrawString('?', $f, (Get-QualBrush $wh), (New-Object System.Drawing.RectangleF(4, 6, 56, 56)), $sf)
            $f.Dispose(); $sf.Dispose()
        }
        'pend' { }
        default { $g.DrawLine($pen, [single]22, [single]22, [single]42, [single]42); $g.DrawLine($pen, [single]42, [single]22, [single]22, [single]42) }
    }
    $pen.Dispose()
}

function Draw-QualityBars16($g, [int]$filled, [System.Drawing.Color]$fill) {
    # Score a 16 px (A2 § 3.1) : 4 barres alignees sur les pixels, x = 0, 4, 8, 12, largeur 3, hauteurs 4, 7, 10, 13, base
    # a la ligne 14, $filled pleines dans $fill, les autres 205,212,224 ; anticrenelage coupe (bords nets). 12.8 (FIX3) :
    # liseré blanc de 1 px autour de chaque barre, a la place de la pastille blanche qui reduisait les barres a 2 px de
    # large et 9 px de haut : lisible sur les cases colorees du tableau (barre pleine de la couleur de la case)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::None
    $wh = Get-QualBrush ([System.Drawing.Color]::White)
    $empty = [System.Drawing.Color]::FromArgb(205, 212, 224)
    for ($i = 0; $i -lt 4; $i++) { $hh = 4 + 3 * $i; $g.FillRectangle($wh, [int](4 * $i - 1), [int](14 - $hh), 5, [int]($hh + 2)) }
    for ($i = 0; $i -lt 4; $i++) {
        $hh = 4 + 3 * $i
        $g.FillRectangle((Get-QualBrush $(if ($i -lt $filled) { $fill } else { $empty })), [int](4 * $i), [int](15 - $hh), 3, [int]$hh)
    }
}

function Draw-QualityBars48($g, [int]$filled, [System.Drawing.Color]$fill, [bool]$outline) {
    # Score sur la grille de 64 : pastille blanche en bas a droite (24,22 ; 40 x 40), 4 barres de 6 unites (hauteurs 8 a 29),
    # $filled pleines dans $fill ; $outline : barres en contour de $fill (mesure en cours)
    $rr = New-RoundRect 24 22 40 40 6
    $g.FillPath((Get-QualBrush ([System.Drawing.Color]::White)), $rr)
    $g.DrawPath((Get-QualPen ([System.Drawing.Color]::FromArgb(205, 212, 224)) 2), $rr); $rr.Dispose()
    $empty = [System.Drawing.Color]::FromArgb(215, 220, 229)
    for ($i = 0; $i -lt 4; $i++) {
        $hh = 8 + 7 * $i; $x = 27.5 + 9 * $i
        if ($outline) { $g.DrawRectangle((Get-QualPen $fill 2), [single]$x, [single](56 - $hh), [single]6, [single]$hh) }
        else { $g.FillRectangle((Get-QualBrush $(if ($i -lt $filled) { $fill } else { $empty })), [single]$x, [single](56 - $hh), [single]6, [single]$hh) }
    }
}

function New-QualityPicto([string]$kind, [int]$size, [string]$badge = '') {
    # Pictogramme de qualite (A2 § 3.1, D15) en GDI+, comme New-CleanPicto (aucune image externe, aucun Add-Type) :
    #  q0..q3 : score EXCELLENT, BON, MOYEN, MAUVAIS, barres de signal (4 a 1 pleine(s)) dans la couleur du niveau ;
    #  s0..s3 : resultat precedent ou perime (barres du niveau en gris) ; none : aucune mesure (barres vides) ;
    #  run : mesure en cours (horloge) ; bad : aucune piste lisible ; h0, h1, h2, h2a, hq, pend, skip : etats (Draw-QualityState).
    # 16 px : jeu de pixels propre (barres sans anticrenelage) ; 48 px : disquette du logo, pastille de barres, horloge ou
    # badge d etat $badge (h1, h2) en haut a droite ; autres tailles (20 px) : etats a l echelle de la grille de 64.
    $bmp = New-Object System.Drawing.Bitmap($size, $size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    try {
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
        $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
        $th = $script:Theme
        $lvl = if ($kind -match '^[qs]([0-3])$') { [int]$Matches[1] } else { -1 }
        if ($size -le 16) {
            if ($kind -match '^q[0-3]$') { Draw-QualityBars16 $g (4 - $lvl) (Get-QualLevelColor $lvl) }
            elseif ($kind -match '^s[0-3]$') { Draw-QualityBars16 $g (4 - $lvl) ([System.Drawing.Color]::FromArgb(150, 156, 168)) }
            elseif ($kind -eq 'none') { Draw-QualityBars16 $g 0 $th.Muted }
            elseif ($kind -eq 'run') {
                $pen = Get-QualPen $th.Accent 1.6
                $g.FillEllipse((Get-QualBrush ([System.Drawing.Color]::White)), [single]1.5, [single]1.5, [single]13, [single]13)
                $g.DrawEllipse($pen, [single]1.5, [single]1.5, [single]13, [single]13)
                $g.DrawLine($pen, [single]8, [single]8, [single]8, [single]4.2); $g.DrawLine($pen, [single]8, [single]8, [single]10.8, [single]8)
            } else {
                $g.ScaleTransform([single]($size / 64.0), [single]($size / 64.0))
                Draw-QualityState $g $(if ($kind -eq 'bad') { 'h2' } else { $kind }) ([single](64.0 / $size))
            }
            return $bmp
        }
        $g.ScaleTransform([single]($size / 64.0), [single]($size / 64.0))
        if ($size -lt 40 -or $kind -match '^h|^pend$|^skip$') { Draw-QualityState $g $kind ([single](64.0 / $size)); return $bmp }
        # 48 px : disquette « donnees » du logo (grisee hors resultat), pastille de barres, horloge ou badge d etat
        Draw-PictoFloppy $g 0 1 42 $false
        if ($kind -match '^s[0-3]$|^none$') { $g.FillRectangle((Get-QualBrush ([System.Drawing.Color]::FromArgb(160, 255, 255, 255))), [single]0, [single]0, [single]44, [single]46) }
        switch -regex ($kind) {
            '^q[0-3]$' { Draw-QualityBars48 $g (4 - $lvl) (Get-QualLevelColor $lvl) $false }
            '^s[0-3]$' { Draw-QualityBars48 $g (4 - $lvl) ([System.Drawing.Color]::FromArgb(160, 166, 178)) $false; Draw-PictoClock $g 52 12 10 $th.Muted }
            '^none$' { Draw-QualityBars48 $g 0 $th.Muted $false }
            '^run$' { Draw-QualityBars48 $g 0 $th.Accent $true; Draw-PictoClock $g 52 12 10 $th.Accent }
            '^bad$' {
                $rr = New-RoundRect 24 22 40 40 6; $g.FillPath((Get-QualBrush $th.Danger), $rr); $rr.Dispose()
                $pen = New-Object System.Drawing.Pen([System.Drawing.Color]::White, [single]6)
                $pen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round; $pen.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
                $g.DrawLine($pen, [single]35, [single]33, [single]53, [single]51); $g.DrawLine($pen, [single]53, [single]33, [single]35, [single]51); $pen.Dispose()
            }
        }
        if ($badge -and $kind -match '^q') {
            $st = $g.Save()
            $g.TranslateTransform([single]40, [single]0); $g.ScaleTransform([single](24 / 64.0), [single](24 / 64.0))
            Draw-QualityState $g $badge ([single]8)
            $g.Restore($st)
        }
        return $bmp
    } finally { $g.Dispose() }
}

function New-QualityGreyBitmap($src) {
    # Copie grisee et attenuee d un pictogramme (tableau et carte hors resultat : D16, griser et marquer)
    $bmp = New-Object System.Drawing.Bitmap($src.Width, $src.Height, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $cm = New-Object System.Drawing.Imaging.ColorMatrix
    $cm.Matrix00 = [single]0.3; $cm.Matrix01 = [single]0.3; $cm.Matrix02 = [single]0.3
    $cm.Matrix10 = [single]0.59; $cm.Matrix11 = [single]0.59; $cm.Matrix12 = [single]0.59
    $cm.Matrix20 = [single]0.11; $cm.Matrix21 = [single]0.11; $cm.Matrix22 = [single]0.11
    $cm.Matrix33 = [single]0.55
    $ia = New-Object System.Drawing.Imaging.ImageAttributes
    $ia.SetColorMatrix($cm)
    $g.DrawImage($src, (New-Object System.Drawing.Rectangle(0, 0, $src.Width, $src.Height)), 0, 0, $src.Width, $src.Height, [System.Drawing.GraphicsUnit]::Pixel, $ia)
    $ia.Dispose(); $g.Dispose()
    return $bmp
}

function Get-QualityIcon([string]$kind, [int]$size, [string]$badge = '', [switch]$Grey) {
    # Pictogramme en cache (cree une fois, libere par Clear-QualityGdi)
    $k = "i$kind|$size|$badge|$([bool]$Grey)"
    $o = $script:QualGdi[$k]
    if ($o) { return $o }
    if ($Grey) { $o = New-QualityGreyBitmap (Get-QualityIcon $kind $size $badge) } else { $o = New-QualityPicto $kind $size $badge }
    $script:QualGdi[$k] = $o
    return $o
}

# --- Etat de l affichage ($script:QualView) ---------------------------------------------------------------------------
# State : empty | run | result | stale ; Kind : measure (mesure, continue ou non) ou check (controle apres ecriture) ;
# Has : un resultat existe (Res) ; Reason : code de la raison (stop, error, gwerror, noscp, thresholds, written,
# checkabort, checknone) ; Pass : passe de la mesure continue ; Drive, Heads, Revs, NCyl : mesure en cours ; RunText : etape du
# controle en cours ; Res : dernier resultat (Kind, At, Score, Lvl, Count, Bad, Health, HealthText, ScoreText...).

function Set-QualityPending([string]$kind, $ctx = $null) {
    # Debut d une mesure ou d un controle apres ecriture : resultat precedent grise, marque « en cours », jamais efface
    $v = $script:QualView
    $v.State = 'run'; $v.Kind = $kind; $v.Reason = ''; $v.RunText = ''
    if ($kind -eq 'measure') {
        $v.Pass = $(if ($script:AlignLoop) { [int]$v.Pass + 1 } else { 0 })
        if ($ctx) { $v.Drive = [string]$ctx.Drive; $v.Heads = [string]$ctx.Heads; $v.Revs = [int]$ctx.Revs; $v.NCyl = [int]$ctx.NCyl }
    } else { $v.Pass = 0; $v.RunText = (T "Contrôle après écriture : en attente de la fin de l'écriture") }
    Update-QualityView
}

function Set-QualityRunText([string]$text) {
    # Etape du controle apres ecriture en cours (relecture, reecriture, remesure), sur la carte
    $v = $script:QualView
    if ($v.State -ne 'run' -or $v.Kind -ne 'check' -or -not $text -or $v.RunText -eq $text) { return }
    $v.RunText = $text
    Update-QualityView
}

function Set-QualityResult($res) {
    # Fin d une mesure (Invoke-AlignAnalysis) ou d un controle (Show-WriteCheckTable) : nouveau resultat affiche
    $v = $script:QualView
    if (-not $res.Kind) { $res.Kind = 'measure' }
    $res.At = Get-Date
    if ($res.Kind -eq 'measure' -and $v.State -eq 'run' -and $v.Kind -eq 'measure' -and $v.Drive) { $res.Ctx = @{ Drive = $v.Drive; Heads = $v.Heads; Revs = $v.Revs } }
    $v.Res = $res; $v.State = 'result'; $v.Has = $true; $v.At = $res.At; $v.Reason = ''; $v.Kind = $res.Kind; $v.RunText = ''
    Update-QualityView
}

function Set-QualityStale([string]$reason) {
    # Resultat affiche qui ne correspond plus a la disquette ou aux reglages (arret, erreur, seuils, ecriture) : grise et
    # marque « perime », avec la raison ; sans resultat, la carte reste vide avec la raison d un echec
    $v = $script:QualView
    if ($v.State -eq 'empty') { return }
    $v.Reason = $reason; $v.RunText = ''
    $v.State = $(if ($v.Has) { 'stale' } else { 'empty' })
    Update-QualityView
}

function Reset-QualityView {
    # Bouton Reinitialiser de l onglet : plus aucun resultat
    $v = $script:QualView
    $v.State = 'empty'; $v.Kind = ''; $v.Reason = ''; $v.At = $null; $v.Has = $false; $v.Pass = 0; $v.Res = $null; $v.RunText = ''
    Update-QualityView
}

function Set-QualityCheckState([int]$lvl, [string]$text, [string]$short, [int]$nWeak, [string]$mini = '') {
    # Verdict du controle apres ecriture (Complete-WriteCheck, niveau 0, 2 ou 3) sur le resultat du controle ; $mini (etape 12u) :
    # forme breve de $short pour la carte, quand il ne tient pas dans la fenetre (vide : forme generale, Get-QualityCardModel) ;
    # $nWeak : pistes faibles que dit le titre, sans celles qui n ont que d etre non comparees
    $r = $script:QualView.Res
    if (-not $r -or $r.Kind -ne 'check') { return }
    $r.CheckLvl = $lvl; $r.Health = $(if ($lvl -le 0) { 0 } elseif ($lvl -le 2) { 1 } else { 2 }); $r.HealthText = $text; $r.HealthSub = $short; $r.HealthMini = $mini; $r.Weak = $nWeak
    Update-QualityView
}

function Get-QualStaleText([string]$reason, [string]$at) {
    # Texte de la raison d un resultat perime ($at : heure du resultat) ou d une carte vide apres un echec
    switch ($reason) {
        'gwerror'    { return (T 'Mesure interrompue (erreur gw)') }
        'noscp'      { return (T 'Mesure impossible : fichier de lecture absent ou illisible') }
        'thresholds' { return (T 'Seuils de jitter modifiés : relancez la mesure') }
        'written'    { return (T 'Disquette écrite depuis la mesure') }
        'checkabort' { return (T 'Contrôle après écriture interrompu.') }
        'nowrite'    { return (T "L'écriture prévue est annulée : elle n'avait pas commencé.") }   # 12.16 : prechauffage arrete par le surveillant (Stop-WriteCheck -Warm, 170)
        'checknone'  { return (T 'Contrôle après écriture : aucune piste à relire.') }   # 12.8 (FIX-PISTES) : champ Pistes
        default      { if ($at) { return ((T 'Mesure interrompue : résultat de {0}') -f $at) } else { return '' } }
    }
}

function Get-QualStateTitle($r) {
    if ([int]$r.Health -lt 0) { return '' }
    if ($r.Kind -eq 'check') {
        if ([int]$r.CheckLvl -le 0) { return (T 'COPIE SAINE') }
        if ([int]$r.Weak -gt 0) { return ((T '{0} PISTE(S) FAIBLE(S)') -f "$($r.Weak)") }
        # 12.12 rc12 (capture de l utilisateur du 30/11/2026 : « Aucune piste analysable » au-dessus de « 160/160 pistes
        # saines, disquette deconseillee pour le lecteur cible ») : controle a verifier ou a refaire sans piste faible
        # (lecteur cible, erreur de gw...) : son niveau ; « Aucune piste analysable » seulement sans piste lisible
        if ([int]$r.Count -gt 0) { if ([int]$r.Health -ge 2) { return (T 'COPIE À REFAIRE') } else { return (T 'COPIE À VÉRIFIER') } }
        return (T 'Aucune piste analysable')
    }
    if ($r.NoFormat) { return (T 'AUCUNE PISTE FORMATÉE') }   # 12.14 rc2 : mesure dont toutes les pistes sont sans signal (190)
    switch ([int]$r.Health) { 0 { return (T 'SUPPORT SAIN') } 1 { return (T 'SUPPORT À SURVEILLER') } default { return (T 'SUPPORT CRITIQUE') } }
}

function Update-AlTargetUi {
    # 12.12 rc12 (demande de l utilisateur du 30/11/2026) : case « Juger pour le lecteur cible » de l onglet Qualite
    # ($chkAlTarget, 530) : visible quand le lecteur du bandeau a un lecteur cible (Get-TargetDrive, 140), inactive en mode
    # reglage du lecteur (le guide compare les scores d un alignement des tetes, pas un lecteur cible) ; infobulle au nom
    # des deux lecteurs ; place (Set-AlTargetLayout). Changement du lecteur du bandeau ou du lecteur cible
    # (Update-TargetDriveUi, Set-TargetDriveFromUi, 140), case du guide (530)
    # 12.14 (version finale, decision de l auteur du 12/12/2026) : masquee tant que le guide est affiche (elle y etait
    # inactive et son texte coupe par le libelle « Pause (s) : ») ; etat coche inchange, retrouve en quittant le guide ;
    # mesure en mode guide jamais jugee pour le lecteur cible, comme avant (Invoke-AlignAnalysis, 190)
    # 12.15 rc2 (D8-n) : infobulle sans « Inactive en mode reglage du lecteur » : la case est masquee dans ce mode (12.14),
    # la phrase ne se lisait jamais
    if (-not $chkAlTarget) { return }
    $src = [string]$cmbDrive.Text
    $tgt = Get-TargetDrive $src
    $guide = [bool]($chkAlGuide -and $chkAlGuide.Checked)
    $chkAlTarget.Visible = ([bool]$tgt -and -not $guide)
    $en = -not $guide
    if ($chkAlTarget.Enabled -ne $en) { $chkAlTarget.Enabled = $en }
    if ($tgt -and $tip) { $tip.SetToolTip($chkAlTarget, ((T "Juge la mesure pour une lecture par le lecteur {0}, lecteur cible des écritures du lecteur {1} (« La disquette sera lue par », page « Écrire ») : l'asymétrie relue est comparée à celle qu'une écriture lente de l'application pour le lecteur {0} montrerait au lecteur {1}, sans mesure de la disquette (facteur de la marque choisie dans la page « Écrire », sinon 1), et les pistes saines où le lecteur {1} compte des erreurs sont signalées. Le facteur de la disquette mesurée n'étant pas connu, la lecture par le lecteur {0} n'est pas prédite.") -f "$tgt", "$src") + "`n" + ((T 'Décochée : mesure jugée pour le lecteur {0} lui-même. Prise en compte à la prochaine mesure.') -f "$src")) }
    Set-AlTargetLayout
}

function Set-AlTargetLayout {
    # 12.12 rc12 : place de la case du lecteur cible sur la ligne de la reference : 16 px apres son texte, au moins a x =
    # 440 ; largeur jusqu a 8 px avant « Exporter le tableau » (ancre a droite), texte coupe par des points de suspension
    # au-dela (texte entier dans l infobulle du lecteur cible). Texte de la reference ou taille de l onglet changes (530)
    # 12.14 (version finale) : champ de la pause du mode continu ($numAlPause) et son libelle ($lblAlPause, 530), affiches
    # avec le guide, sur la meme ligne : 6 px avant « Exporter le tableau » (gauche reelle : Fit-ControlText l elargit a
    # son texte et a son icone), libelle 2 px avant le champ. La case, masquee avec le guide (Update-AlTargetUi), n est
    # jamais affichee avec eux : sa largeur ne depend que d « Exporter le tableau ». Case de taille fixe (Fit-ControlText
    # la passait en AutoSize : la largeur posee ici etait sans effet, la case pouvait recouvrir « Exporter le tableau »).
    # Appels : aussi case du guide (Update-AlTargetUi)
    if (-not $chkAlTarget -or -not $lblAlRef -or -not $btnAlExport) { return }
    if ($numAlPause -and $lblAlPause) {
        $numAlPause.Left = $btnAlExport.Left - 6 - $numAlPause.Width; $lblAlPause.Left = $numAlPause.Left - 2 - $lblAlPause.Width
    }
    $x = [math]::Max(440, $lblAlRef.Left + $lblAlRef.Width + 16)
    $w = [math]::Max(40, [math]::Min([int]$chkAlTarget.GetPreferredSize([System.Drawing.Size]::Empty).Width, $btnAlExport.Left - 8 - $x))
    if ($chkAlTarget.AutoSize) { $chkAlTarget.AutoSize = $false }
    $chkAlTarget.SetBounds($x, 78, $w, 20)
}

function Get-QualityCardModel($v) {
    # Contenu de la carte (textes, couleurs, pictogrammes) pour l etat $v : fonction sans interface (niveau 2 du banc)
    $th = $script:Theme; $wh = [System.Drawing.Color]::White
    $edge = [System.Drawing.Color]::FromArgb(205, 212, 224)
    $m = @{ Back = $wh; Bar = $edge; Icon = 'none'; Badge = ''; GreyIcon = $false; Score = [string][char]0x2013; ScoreInk = $th.Muted
            Caption = (T 'pire piste · plus bas = mieux'); CaptionInk = $th.Muted; Level = ''; LevelInk = $th.Muted; Line2 = ''; Line2Short = ''; Line2More = @()
            Line2Ink = $th.Muted; Line3 = ''; Line3Short = ''; Line3More = @(); Line3Ink = $th.Muted; StateIcon = ''; State = ''; StateInk = $th.Muted; Sub = ''; SubShort = ''; SubMore = @(); SubEnd = @(); SubInk = $th.Muted; Chip = ''; ChipBack = $th.Muted
            Tip = ''; Access = '' }
    $r = $v.Res
    $at = if ($r -and $r.At -is [datetime]) { $r.At.ToString('HH:mm') } else { '' }
    # 12.8 (FIX3) : etape d un controle apres ecriture en cours, forme courte sans le prefixe « Controle apres ecriture : »
    # (la pastille « CONTROLE EN COURS » le dit) ; infobulle : resultat precedent remplace a la fin du controle ; ligne 2
    # complete d un resultat avec des pistes illisibles (D15), quand la carte n en montre qu une forme courte
    $runShort = [string]$v.RunText -replace '^[^:]*:\s*', ''
    if ($runShort) { $runShort = $runShort.Substring(0, 1).ToUpper() + $runShort.Substring(1) }
    $prevTip = ''; $fullL2 = ''
    $chipRun = if ($v.Kind -eq 'check') { (T 'CONTRÔLE EN COURS') } elseif ($script:AlignLoop -and [int]$v.Pass -gt 0) { (T 'MESURE CONTINUE · PASSE {0}') -f "$($v.Pass)" } else { (T 'MESURE EN COURS') }
    $show = $null                       # resultat a afficher : $true en couleurs, $false grise
    switch ($v.State) {
        'run' {
            $m.Chip = $chipRun; $m.ChipBack = $th.Accent; $m.Bar = $th.Accent
            if ($v.Has -and $r) { $show = $false }
            else {
                $m.Back = [System.Drawing.Color]::FromArgb(234, 241, 251); $m.Icon = 'run'; $m.Score = [string][char]0x2026; $m.ScoreInk = $th.Accent
                $m.LevelInk = $th.Accent2; $m.Line2Ink = $th.Accent
                if ($v.Kind -eq 'check') { $m.Level = (T 'Contrôle après écriture en cours'); $m.Line2 = $v.RunText; $m.Line2Short = $runShort }
                else {
                    $m.Level = (T 'Mesure en cours')
                    $m.Line2 = (T 'Lecture de {0} cylindre(s), tête(s) {1}, {2} tour(s) (lecteur {3})') -f "$($v.NCyl)", "$($v.Heads)", "$($v.Revs)", "$($v.Drive)"
                }
            }
        }
        'stale' {
            $show = $false
            $m.Back = [System.Drawing.Color]::FromArgb(244, 245, 247); $m.Chip = (T 'PÉRIMÉ'); $m.ChipBack = $th.Muted; $m.Bar = $th.Muted
        }
        'result' { if ($r) { $show = $true } }
        default {
            $m.Level = (T 'Aucune mesure')
            $m.Line2 = Get-QualStaleText $v.Reason ''
            if (-not $m.Line2 -or @('stop', 'error', 'thresholds', 'written') -contains $v.Reason) { $m.Line2 = (T 'Insérez une disquette, puis cliquez sur « MESURER LA DISQUETTE ».') }
            $m.State = (T 'État du support : après la mesure')
        }
    }
    if ($null -ne $show -and $r) {
        $count = [int]$r.Count; $bad = [int]$r.Bad; $lvl = [int]$r.Lvl; $hl = [int]$r.Health
        $m.State = Get-QualStateTitle $r
        $m.StateIcon = $(if ($hl -ge 0) { "h$hl" } else { '' })
        if ($r.Kind -eq 'check') {
            $m.Sub = [string]$r.HealthSub; $m.SubShort = $m.Sub
            # Etape 12u : formes breves (Set-QualityCheckState) ; verdict entier dans l infobulle (Res.HealthText)
            if ($m.Sub) { $m.SubEnd = @(@([string]$r.HealthMini, (T "bilan du contrôle : voir l'infobulle")) | Where-Object { $_ }) }
        }
        else {
            $keys = if ($hl -eq 2) { @($r.CritKeys) } elseif ($hl -eq 1) { @($r.WatchKeys) } else { @() }
            # 12.14 : aucune piste jugee (toutes protegees d un IPF ou sans signal, Res.NTracks 0) : « aucune piste jugée »
            # au lieu de « 0/0 pistes propres »
            $cln = if ($null -ne $r.NTracks -and [int]$r.NTracks -le 0) { (T 'aucune piste jugée') } else { (T '{0}/{1} pistes propres') -f "$($r.NTracks)", "$($r.NTracks)" }
            $part = switch ($hl) {
                0 { $cln }
                1 { if ($r.NoSigMany) { $cln } else { (T '{0}/{1} piste(s) marginale(s) : {2}') -f "$($keys.Count)", "$($r.NTracks)", "$($keys -join ', ')" } }   # 12.14 rc2 : Res.NoSigMany (190) : pistes jugees propres, trop de pistes sans signal
                default { (T '{0} piste(s) en erreur : {1}') -f "$($keys.Count)", "$($keys -join ', ')" }
            }
            if ($r.TargetWarn) { $part += (T ', disquette déconseillée pour le lecteur cible') }   # 12.12 rc12 : mesure jugee pour le lecteur cible (190)
            # 12.13 (version finale) : pistes protegees d un IPF non jugees (Res.ProtKeys, 190) : la carte le dit aussi
            if ($r.ProtKeys -and @($r.ProtKeys).Count -gt 0) { $part += ((T ', {0} piste(s) protégée(s) (IPF) non jugée(s)') -f "$(@($r.ProtKeys).Count)") }
            $p0 = $part
            # 12.15 (etape 12r) : pistes non ecrites par l ecriture de la disquette reconnue, non jugees (Res.NoWrKeys, 190)
            if ($r.NoWrKeys -and @($r.NoWrKeys).Count -gt 0) { $part += ((T ', {0} piste(s) non écrite(s)') -f "$(@($r.NoWrKeys).Count)") }
            # 12.14 rc2 : pistes sans signal non jugees (Res.NoSigKeys, 190) ; aucune piste jugee et toutes sans signal
            # (Res.NoFormat) : la carte le dit a la place du compte des pistes
            if ($r.NoFormat) { $part = (T 'aucune piste formatée reconnue') }
            # 12.14 : Res.NoSigTooMany (190) : trop de pistes sans signal sous tout etat (CRITIQUE ou marginal compris),
            # comme la variante « leur nombre … » du journal
            elseif ($r.NoSigMany -or $r.NoSigTooMany) { $part += ((T ', {0} piste(s) sans signal : lecture à confirmer') -f "$(@($r.NoSigKeys).Count)") }
            elseif ($r.NoSigKeys -and @($r.NoSigKeys).Count -gt 0) { $part += ((T ', {0} piste(s) sans signal non jugée(s)') -f "$(@($r.NoSigKeys).Count)") }
            $m.SubShort = $part + ' · ' + $at
            # Etape 12s : pistes non ecrites et pistes sans signal : formes plus courtes quand la ligne ne tient pas
            # (Render-QualityCard) : mentions raccourcies, puis sans l heure ni « à confirmer » (258 px a la fenetre minimale) ;
            # texte entier dans l infobulle (Res.HealthText). Etape 12u : trop de pistes sans signal : la seconde forme, sans
            # « à confirmer », n existe pas : la carte passe au renvoi a l infobulle (SubEnd)
            $nNw = @($r.NoWrKeys | Where-Object { $_ }).Count; $nNs = @($r.NoSigKeys | Where-Object { $_ }).Count
            if ($nNw -gt 0 -and $nNs -gt 0 -and -not $r.NoFormat) {
                $m.SubMore = @($p0 + $(if ($r.NoSigMany -or $r.NoSigTooMany) { (T ', {0} non écrite(s), {1} sans signal (à confirmer)') -f "$nNw", "$nNs" } else { (T ', {0} non écrite(s), {1} sans signal') -f "$nNw", "$nNs" }) + ' · ' + $at)
                if (-not $r.NoSigMany -and -not $r.NoSigTooMany) { $m.SubMore += $(if ($p0 -ceq $cln -and [int]$r.NTracks -gt 0) { (T '{0}/{1} propres') -f "$($r.NTracks)", "$($r.NTracks)" } else { $p0 }) + ((T ', {0} non écrite(s), {1} sans signal') -f "$nNw", "$nNs") }
            }
            # Etape 12u : dernieres formes (SubEnd, apres SubMore) ; la derniere tient toujours dans 258 px : sans l heure, puis
            # sans la liste des pistes, puis l etat seul et le renvoi a l infobulle (ligne entiere et Res.HealthText)
            $m.SubEnd = @($part)
            if (-not $r.NoFormat) {
                $nNj = @($r.ProtKeys | Where-Object { $_ }).Count + $nNw + $nNs
                $cb = if ($hl -eq 2) { (T '{0} piste(s) en erreur') -f "$($keys.Count)" }
                      elseif ($hl -eq 1 -and -not $r.NoSigMany) { (T '{0}/{1} piste(s) marginale(s)') -f "$($keys.Count)", "$($r.NTracks)" }
                      elseif ([int]$r.NTracks -gt 0) { (T '{0}/{1} propres') -f "$($r.NTracks)", "$($r.NTracks)" } else { $cln }
                # Trop de pistes sans signal : « lecture a confirmer » n est jamais reduite a un compte : renvoi a l infobulle
                if (-not $r.NoSigMany -and -not $r.NoSigTooMany) {
                    $c = $cb; if ($r.TargetWarn) { $c += (T ', déconseillée (lecteur cible)') }; if ($nNj -gt 0) { $c += ((T ', {0} non jugée(s)') -f "$nNj") }
                    if ($c -cne $cb) { $m.SubEnd += $c }      # etat seul : la forme suivante, avec le renvoi, dit plus
                    if ($r.TargetWarn) { $m.SubEnd += (T "déconseillée (lecteur cible) · voir l'infobulle") }
                }
                $m.SubEnd += ($cb + (T " · voir l'infobulle"))
            }
            $m.Sub = if ($r.Ctx) { $part + ' · ' + ((T 'lecteur {0}, têtes {1}, {2} tours · {3}') -f "$($r.Ctx.Drive)", "$($r.Ctx.Heads)", "$($r.Ctx.Revs)", $at) } else { $m.SubShort }
        }
        if ($count -le 0) {
            $m.Icon = 'bad'; $m.Level = (T 'Aucune piste analysable'); $m.Line2 = (T 'Vérifiez la disquette, le lecteur et le format')
            $lvl = 3
        } else {
            $m.Score = "$($r.Score)"; $m.Level = Get-AlName $lvl
            $m.Icon = "q$lvl"
            if ($hl -ge 2 -or $bad -gt 0) { $m.Badge = 'h2' } elseif ($hl -eq 1 -or $r.TargetWarn) { $m.Badge = 'h1' }
            if ($r.Kind -eq 'check') {
                # 12.8 (FIX3) : formes courtes (ligne 2 de 272 a 283 px a la taille minimale de la fenetre) : sans le prefixe,
                # puis le nombre de pistes illisibles non comptees seul (D15)
                if ($bad -gt 0) {
                    $m.Line2 = (T 'Contrôle après écriture : sur {0} piste(s) lisible(s), {1} illisible(s) non comptée(s)') -f "$count", "$bad"
                    $m.Line2Short = (T 'sur {0} piste(s) lisible(s), {1} illisible(s) non comptée(s)') -f "$count", "$bad"
                    $m.Line2More = @((T '{0} piste(s) illisible(s) non comptée(s)') -f "$bad")
                } else { $m.Line2 = (T 'Contrôle après écriture : sur {0} piste(s) lisible(s)') -f "$count"; $m.Line2Short = $m.Line2 }
                # 12.12 (demande de l utilisateur du 30/11/2026) : piste du score (la pire), nombre de pistes de son niveau et
                # score moyen devant ; formes courtes : la piste et le score moyen, puis celles de toujours
                if ($r.Worst) {
                    $pw = Get-ScoreWorstLabel ([string]$r.Worst) ([bool]$r.WorstWeak)
                    $pa = (T 'score moyen {0}') -f "$(if ($null -ne $r.Avg) { $r.Avg } else { $r.Score })"
                    $pc = $(if ($null -ne $r.NAt) { Get-ScoreCountText ([int]$r.NAt) $count $lvl } else { '' })
                    if ($bad -gt 0) {
                        $ill = [string]$m.Line2Short
                        $m.Line2 = @(@($pw, $pc, $pa, $ill) | Where-Object { $_ }) -join ' · '
                        $m.Line2Short = $ill + ' · ' + $pw
                        $m.Line2More = @(@($ill) + @($m.Line2More) + @($pw))
                    } else {
                        $m.Line2 = @(@($pw, $pc, $pa, ((T 'sur {0} piste(s) lisible(s)') -f "$count")) | Where-Object { $_ }) -join ' · '
                        $m.Line2Short = @($pw, $pa) -join ' · '
                        $m.Line2More = @($pw)
                    }
                }
            } else {
                # 12.12 (demande de l utilisateur du 30/11/2026) : score et niveau de la pire piste lisible (Get-ScoreVerdict,
                # 190) : sa piste et le nombre de pistes de son niveau d abord ; puis le score moyen, mesure des comparaisons
                # (mesure precedente, meilleure moyenne, reference)
                $avgR = $(if ($null -ne $r.Avg) { $r.Avg } else { $r.Score })
                $p0 = @(); if ($r.Worst) { $p0 += (Get-ScoreWorstLabel ([string]$r.Worst) ([bool]$r.WorstWeak)); if ($null -ne $r.NAt) { $p0 += (Get-ScoreCountText ([int]$r.NAt) $count $lvl) } }
                $pa = @($(if ($null -ne $r.RefAvg) { (T 'score moyen {0} (réf. {1})') -f "$avgR", "$($r.RefAvg)" } else { (T 'score moyen {0}') -f "$avgR" }))
                $p1 = @(); $p2 = @()
                if ($null -ne $r.Prev) {
                    if ([double]$avgR -lt [double]$r.Prev - 2) { $p1 += ((T 'Mieux que la mesure précédente ({0})') -f "$($r.Prev)") }
                    elseif ([double]$avgR -gt [double]$r.Prev + 2) { $p1 += ((T 'Moins bien que la mesure précédente ({0})') -f "$($r.Prev)") }
                    else { $p1 += (T 'Stable') }
                } elseif ($r.NoCmp) {
                    # 12.15 rc2 (D2) : mesure d une autre disquette, d autres pistes ou par un autre lecteur (Set-AlignSeries, 190)
                    $p1 += (T 'Sans comparaison (disquette, pistes ou lecteur différents de la mesure précédente)')
                }
                if ($null -ne $r.Best) { $p2 += ((T 'meilleure moyenne {0}') -f "$($r.Best)") }
                $p3 = @(); if ($bad -gt 0) { $p3 += ((T 'sur {0} piste(s) lisible(s), {1} illisible(s) non comptée(s)') -f "$count", "$bad") }
                $m.Line2 = @(@($p0) + @($pa) + @($p1) + @($p2) + @($p3)) -join ' · '
                # 12.8 (FIX3) : formes courtes, la phrase des pistes illisibles d abord (D15). 12.12 : puis la piste du score et le
                # score moyen ; puis la phrase des illisibles seule, puis leur nombre seul ; sans illisible : la piste seule
                $m.Line2Short = @(@($p3) + @($p0 | Select-Object -First 1) + @($pa)) -join ' · '
                if ($bad -gt 0) { $m.Line2More = @($p3[0], ((T '{0} piste(s) illisible(s) non comptée(s)') -f "$bad")) }
                elseif ($p0.Count -gt 0) { $m.Line2More = @([string]$p0[0]) }
            }
            if ($bad -gt 0) { $fullL2 = $m.Line2 }
        }
        # 12.11 rc6 (R14) : controle d une ecriture destinee a un lecteur cible : ligne de l asymetrie attendue sous le score et
        # l etat (Res.AsymLine, Show-WriteCheckTable, 170), encre de son jugement ; grise avec le resultat
        # 12.12 rc12 : aussi pour une mesure jugee pour le lecteur cible (Invoke-AlignAnalysis, 190 : Res.AsymLine)
        if ($r.AsymLine) {
            $m.Line3 = [string]$r.AsymLine; $m.Line3Short = [string]$r.AsymLineShort
            # Relecture rc7 (R16) : zones corrigees a la suite de la ligne ; forme courte sans elles quand aucune ne tient
            # (Res.AsymLineBare : le nombre de zones reste dans le verdict, infobulle). Rendu de la rc8 : avant elle, la forme
            # compacte avec les zones (Res.AsymLineCompact), qui tient a la taille par defaut
            if ($r.AsymLineBare) { $m.Line3More = @(@([string]$r.AsymLineCompact, [string]$r.AsymLineBare) | Where-Object { $_ }) }
            if ($show) { $m.Line3Ink = Get-QualInk $(switch ([string]$r.AsymJudge) { 'ok' { 0 } 'near' { 2 } default { 3 } }) }
        }
        if ($show) {
            $m.Bar = $(if ($count -le 0) { $th.Danger } else { Get-QualLevelColor $lvl })
            $m.ScoreInk = Get-QualInk $lvl; $m.LevelInk = Get-QualInk $lvl
            $m.StateInk = Get-QualInk $(if ($hl -le 0) { 0 } elseif ($hl -eq 1) { 2 } else { 3 })
            if ($r.TargetWarn) { $m.SubInk = Get-QualInk 2 }   # 12.12 rc12 : mesure jugee pour le lecteur cible, disquette deconseillee
        } else {
            # Resultat precedent (mesure en cours) ou perime : memes textes en gris, pictogrammes gris ; ligne 2 : la raison
            $m.GreyIcon = $true
            $m.Icon = $(if ($count -le 0) { 'bad' } else { "s$lvl" }); $m.Badge = ''; $m.Line2More = @()
            if ($v.State -eq 'stale') { $m.Line2 = Get-QualStaleText $v.Reason $at; $m.Line2Short = $m.Line2 }
            elseif ($v.Kind -eq 'check' -and $v.RunText) {
                # 12.8 (FIX3) : controle apres ecriture en cours : son etape (en attente de l ecriture, relecture, reecriture,
                # remesure) en Accent, comme pour un premier controle ; le resultat precedent grise est explique dans l infobulle
                $m.Line2 = [string]$v.RunText; $m.Line2Short = $runShort; $m.Line2Ink = $th.Accent
                $prevTip = (T 'Résultat précédent ({0}), remplacé à la fin du contrôle') -f $at
            } else {
                $m.Line2 = (T 'Résultat précédent ({0}), remplacé à la fin de la mesure') -f $at
                $m.Line2Short = (T 'Résultat précédent ({0}), remplacé à la fin') -f $at      # 12.8 (FIX3) : tient sur 272 px
            }
        }
    }
    if (-not $m.Line2Short) { $m.Line2Short = $m.Line2 }
    if (-not $m.SubShort) { $m.SubShort = $m.Sub }
    # 12.8 (FIX3) : texte gris pose sur une teinte (en cours, premiere mesure : « cur » 234,241,251 ; perime : « skip »
    # 244,245,247) : gris plus fonce (Get-QualDimInk), pour un contraste >= 4,5:1 ; sur fond blanc, Theme.Muted (4,69:1)
    if ($m.Back.ToArgb() -ne $wh.ToArgb()) {
        $dim = Get-QualDimInk
        foreach ($k in @('ScoreInk', 'CaptionInk', 'LevelInk', 'Line2Ink', 'Line3Ink', 'StateInk', 'SubInk')) { if ($m[$k].ToArgb() -eq $th.Muted.ToArgb()) { $m[$k] = $dim } }
    }
    # Infobulle : etat d affichage, textes complets du resultat (listes de pistes), puis les deux definitions
    $tips = @()
    if ($m.Chip) { $tips += ($m.Chip + (T ' : ') + $m.Line2) } elseif ($v.State -eq 'empty' -and $m.Line2) { $tips += $m.Line2 }
    if ($prevTip) { $tips += $prevTip }
    if ($show -eq $true -and $fullL2) { $tips += $fullL2 }
    if ($r -and $null -ne $show -and $r.Kind -ne 'check' -and $m.Sub) { $tips += ((T 'Ligne entière : {0}') -f $m.Sub) }   # etape 12u : la carte peut n en montrer qu une forme breve
    if ($r -and $null -ne $show) { if ($r.HealthText) { $tips += [string]$r.HealthText }; if ($r.ScoreText) { $tips += [string]$r.ScoreText }; if ($r.AsymText) { $tips += [string]$r.AsymText }; if ($r.OffsetText) { $tips += [string]$r.OffsetText } }   # 12.11 : AsymText, resume de l asymetrie (Get-AsymSummaryText, 190) ; 12.15 rc2 (C5.3) : OffsetText, decalage corrigible, a part
    $tips += ''
    $tips += (T "État du support : basé uniquement sur les erreurs, les trous de signal, la stabilité entre tours et le jitter. Erreurs comptées sans le premier intervalle de la lecture ni, en double densité, le raccord d'écriture dans la zone de ± 1 ms autour de l'index ; stabilité mesurée sur des tours alignés (double densité, 3 tours ou plus).`nIndépendant du contenu : comparable d'une disquette à l'autre.")
    $tips += (T "Score de qualité de lecture (plus bas = mieux). Dépend du contenu : à comparer uniquement sur une même image`n(deux lecteurs, deux précompensations, deux réglages).")
    $tips += (T "Le score affiché est celui de la pire piste lisible : une seule piste faible suffit à rendre une disquette douteuse. Le score moyen sert aux comparaisons (réglage du lecteur, mesure précédente, référence).")
    $m.Tip = ($tips -join "`n").Trim()
    $m.Access = @(@($m.Chip, "$($m.Score) $($m.Level)".Trim(), $m.State, $m.Line3) | Where-Object { $_ -and $_ -ne [string][char]0x2013 }) -join (T ' ; ')
    return $m
}

# --- Rendu ------------------------------------------------------------------------------------------------------------
function Update-QualityView {
    # Rendu de $script:QualView : carte de resultat, infobulle et tableau (gris hors resultat, D16)
    $script:QualCard = Get-QualityCardModel $script:QualView
    Set-QualityCardRoom ([bool]$script:QualCard.Line3)      # 12.11 rc6 (R14) : ligne de l asymetrie attendue
    # 12.8 (FIX3) : bandeau orange des zones instables de la derniere mesure (Set-UnstableBanner) grise comme la carte tant
    # que ce resultat n est pas le resultat courant (mesure en cours, perime) ; le guide d alignement, qui utilise la meme
    # ligne, garde ses couleurs
    if ($lblAlReco -and $script:UnstableBannerText -and $lblAlReco.Text -eq $script:UnstableBannerText) {
        $lblAlReco.ForeColor = $(if ($script:QualView.State -eq 'result') { [System.Drawing.Color]::DarkOrange } else { $script:Theme.Muted })
    }
    if (-not $pnlQualCard) { return }
    Render-QualityCard
    $tip.SetToolTip($pnlQualCard, $script:QualCard.Tip)
    $pnlQualCard.AccessibleName = $script:QualCard.Access
    if ($lvAl) { $lvAl.Invalidate() }
}

function Set-QualityCardRoom([bool]$extra) {
    # 12.11 rc6 (R14) : carte haute de QualCardLine3H px de plus quand elle porte la ligne de l asymetrie attendue (controle
    # d une ecriture pour un lecteur cible) : la ligne du guide et le tableau descendent d autant, le bas du tableau ne
    # bouge pas ; sans cette ligne (mesure, carte vide), positions de toujours (530)
    if (-not $pnlQualCard) { return }
    $want = $(if ($extra) { [int]$script:QualCardLine3H } else { 0 })
    $d = $want - [int]$script:QualCardRoom
    if ($d -eq 0) { return }
    $script:QualCardRoom = $want
    $pnlQualCard.Height += $d
    if ($lblAlReco) { $lblAlReco.Top += $d }
    # 12.11 (version finale, relecture du rendu) : hauteur du tableau tiree de son parent (Set-QualityTableHeight), et non
    # plus par difference ; sans parent, comme avant
    if ($lvAl) { $lvAl.Top += $d; if ($lvAl.Parent) { Set-QualityTableHeight } else { $lvAl.Height -= $d } }
}

function Set-QualityTableHeight {
    # 12.11 (version finale, relecture du rendu) : bas du tableau a AlTableBottomGap px (530 : 6) du bas de l onglet, hauteur
    # tiree de la zone cliente de son parent, 0 au moins. Avant, par differences : une hauteur negative demandee (onglet
    # court : mode expert, journal au plus haut, ligne 3 de la carte puis guide) etait ramenee a 0 par Windows, l ancrage du
    # bas se recalculait sur elle et le tableau gardait une marge basse fausse jusqu au redemarrage. Appels : Set-QualityCardRoom,
    # Set-QualityRowsRoom et changement de taille de l onglet (530), qui retablit la marge apres une hauteur ramenee a 0.
    # Sans parent (tableau hors fenetre) : rien
    # 12.15 rc3 (etape 12j) : texte de la table par motif ($lblAlPat, 530) sous le tableau, a la hauteur qu il demande tant que
    # le tableau garde AlTableMinH px (530) ; sinon (journal affiche, petite fenetre) autant de lignes entieres que la place le
    # permet, une au moins, finies par des points de suspension, et le texte entier en infobulle. Jamais au-dessus du haut du
    # tableau : sans place pour une ligne, etiquette cachee. Etape 12m : texte coupe : precede de la ligne qui dit tout ce qu il
    # y a a faire (Tag de l etiquette, une variante par ligne : Get-PatternBrief, 143), la plus complete qui tient sur une ligne
    if (-not $lvAl -or -not $lvAl.Parent) { return }
    $room = 0
    if ($lblAlPat) {
        $w = [math]::Max(200, [int]$lvAl.Parent.ClientSize.Width - 2 * [int]$lvAl.Left); $cut = $false
        $brs = @(([string]$lblAlPat.Tag) -split "`n" | Where-Object { $_ })
        foreach ($br in $brs) { if (([string]$lblAlPat.Text).StartsWith("$br`n", [System.StringComparison]::Ordinal)) { $lblAlPat.Text = ([string]$lblAlPat.Text).Substring($br.Length + 1); break } }
        if ([string]$lblAlPat.Text) {
            $lblAlPat.AutoEllipsis = $false                # hauteur du texte entier
            $ph = [int]$lblAlPat.GetPreferredSize((New-Object System.Drawing.Size($w, 0))).Height
            $av = [int]$lvAl.Parent.ClientSize.Height - [int]$script:AlTableBottomGap - 6 - [int]$lvAl.Top
            $pv = [int]$lblAlPat.Padding.Vertical; $lh = [int]$lblAlPat.Font.Height
            if ($ph -gt $av - [int]$script:AlTableMinH) {
                if ($brs.Count -gt 0) {
                    $br = $brs[$brs.Count - 1]; foreach ($b in $brs) { if ([System.Windows.Forms.TextRenderer]::MeasureText($b, $lblAlPat.Font).Width -le $w - [int]$lblAlPat.Padding.Horizontal) { $br = $b; break } }
                    $lblAlPat.Text = "$br`n$($lblAlPat.Text)"
                }
                $cut = $true; $ph = [math]::Min($ph, $pv + $lh * [int][math]::Max(1, [math]::Floor(($av - [int]$script:AlTableMinH - $pv) / $lh)))
            }
            if ($ph -le $av) {
                $room = $ph + 6; $lblAlPat.AutoEllipsis = $cut
                $lblAlPat.SetBounds($lvAl.Left, ([int]$lvAl.Parent.ClientSize.Height - [int]$script:AlTableBottomGap - $ph), $w, $ph)
            }
        }
        $lblAlPat.Visible = ($room -gt 0)
        if ($tip) { $tt = $(if ($cut) { [string]$lblAlPat.Text } else { '' }); if ([string]$tip.GetToolTip($lblAlPat) -cne $tt) { $tip.SetToolTip($lblAlPat, $tt) } }
    }
    $h = [math]::Max(0, [int]$lvAl.Parent.ClientSize.Height - [int]$script:AlTableBottomGap - $room - [int]$lvAl.Top)
    if ($lvAl.Height -ne $h) { $lvAl.Height = $h }
}

function Set-QualityRowsRoom {
    # 12.11 finale (affichage) : rangee des boutons du guide (AlGuideRowH px, sous la reference) reservee seulement guide
    # affiche : la carte, la ligne $lblAlReco et le tableau descendent d autant ; ligne $lblAlReco (AlBannerRowH px, sous la
    # carte) reservee seulement guide affiche, ou ligne affichee avec un texte (zones instables, Set-UnstableBanner, 190) :
    # le tableau descend d autant. Bas du tableau fixe ; se compose avec Set-QualityCardRoom (decalages). Ligne vide hors
    # guide : masquee (elle couvrirait le haut du tableau). Visible lu tel que l affiche la fenetre : onglet masque, ligne
    # comptee absente, puis recalculee quand l onglet s affiche (VisibleChanged). Appels (530) : case du guide, texte et
    # visibilite de $lblAlReco
    if (-not $pnlQualCard -or -not $lblAlReco -or -not $lvAl -or -not $chkAlGuide) { return }
    $guide = [bool]$chkAlGuide.Checked
    $txt = [bool][string]$lblAlReco.Text
    if (-not $guide -and -not $txt) { $lblAlReco.Visible = $false }
    $dg = $(if ($guide) { [int]$script:AlGuideRowH } else { 0 }) - [int]$script:AlGuideRoom
    $db = $(if ($guide -or ($txt -and $lblAlReco.Visible)) { [int]$script:AlBannerRowH } else { 0 }) - [int]$script:AlBannerRoom
    $script:AlGuideRoom += $dg; $script:AlBannerRoom += $db
    if ($dg -ne 0) { $pnlQualCard.Top += $dg; $lblAlReco.Top += $dg }
    # 12.11 (version finale, relecture du rendu) : hauteur tiree du parent (Set-QualityTableHeight) ; sans parent, comme avant
    if ($dg + $db -ne 0) { $lvAl.Top += ($dg + $db); if ($lvAl.Parent) { Set-QualityTableHeight } else { $lvAl.Height -= ($dg + $db) } }
}

function Set-AlNumColumnWidths {
    # 12.11 (version finale, relecture du rendu) : colonnes des nombres du tableau (index 2 a 9, d « Erreurs » a « Cell ns »)
    # elargies a leur plus longue case quand elle ne tient pas dans la largeur de 530 ($script:AlColMin : au moins l en-tete),
    # ramenees a celle-ci sinon : un score ou des erreurs de 1 000 et plus se lisent entiers (cases dessinees sur une ligne,
    # points de suspension, Draw-AlSubItem : texte dans la case moins 8 px, moins 26 px pour « Score » et son icone).
    # Police des cases a chasse fixe : la case la plus longue en caracteres est mesuree (GDI+, format des cases). Appels :
    # fin du remplissage du tableau (Invoke-AlignAnalysis, 190 ; Show-WriteCheckTable, 170). Affichage seulement
    if (-not $lvAl -or -not $script:AlColMin) { return }
    $n = [math]::Min([math]::Min(10, $lvAl.Columns.Count), @($script:AlColMin).Count)
    $bmp = New-Object System.Drawing.Bitmap(1, 1)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    try {
        for ($i = 2; $i -lt $n; $i++) {
            $long = ''
            foreach ($it in $lvAl.Items) { if ($it.SubItems.Count -gt $i) { $t = [string]$it.SubItems[$i].Text; if ($t.Length -gt $long.Length) { $long = $t } } }
            $w = [int]@($script:AlColMin)[$i]
            if ($long) {
                $pad = $(if ($i -eq 6) { 26 } else { 8 })
                $tw = [int][math]::Ceiling($g.MeasureString($long, $lvAl.Font, 10000, (Get-QualSf 'center')).Width) + $pad + 1
                if ($tw -gt $w) { $w = $tw }
            }
            if ($lvAl.Columns[$i].Width -ne $w) { $lvAl.Columns[$i].Width = $w }
        }
    } finally { $g.Dispose(); $bmp.Dispose() }
}

function Get-QualFitText([string]$long, [string]$short, $font, [int]$w, [string[]]$more = @()) {
    # Texte long s il tient sur $w px, sinon sa forme courte (sans les details repris dans l infobulle) ; 12.8 (FIX3) : puis
    # les formes plus courtes $more, dans l ordre ; aucune ne tient : la derniere (coupee par des points de suspension)
    if (-not $long) { return $short }
    $tf = [System.Windows.Forms.TextFormatFlags]::NoPrefix -bor [System.Windows.Forms.TextFormatFlags]::SingleLine
    $sz = New-Object System.Drawing.Size(32000, 100)
    $cands = @(@($long, $short) + @($more) | Where-Object { $_ })
    foreach ($s in $cands) { if ([System.Windows.Forms.TextRenderer]::MeasureText($s, $font, $sz, $tf).Width -le $w) { return $s } }
    return $cands[-1]
}

function Get-QualityCardLayout([int]$w, [int]$lx, [bool]$hasState, [bool]$hasSub = $true) {
    # Zones de la carte de $w px de large (768 au minimum de la fenetre) : pictogramme et score a gauche, niveau et ligne 2
    # a partir de $lx, separateur et zone d etat a droite ; sans etat a afficher (premiere mesure en cours), pas de
    # separateur : la ligne 2 prend toute la largeur ; etat sans detail (carte vide) : separateur court, ligne 2 aussi
    if (-not $hasState) { return @{ Lx = $lx; Sep = -1; SepBottom = 0; L2W = $w - $lx - 10; StX = $w; StW = 0 } }
    $sep = [int]($lx + ($w - $lx) * 0.5)
    if (-not $hasSub) { return @{ Lx = $lx; Sep = $sep; SepBottom = 28; L2W = $w - $lx - 10; StX = $sep + 12; StW = $w - $sep - 22 } }
    return @{ Lx = $lx; Sep = $sep; SepBottom = 50; L2W = $sep - $lx - 10; StX = $sep + 12; StW = $w - $sep - 22 }
}

function Render-QualityCard {
    # Carte (A2 § 3.2) dessinee dans un bitmap, fond de pnlQualCard : barre de couleur a gauche, pictogramme 48 px, score,
    # legende, niveau, ligne 2, separateur, etat (pictogramme 20 px, titre, detail), pastille d etat d affichage
    $m = $script:QualCard
    if (-not $m -or -not $pnlQualCard) { return }
    $w = [math]::Max(200, [int]$pnlQualCard.ClientSize.Width); $h = [math]::Max(40, [int]$pnlQualCard.ClientSize.Height)
    $fScore = Get-QualFont 'Segoe UI Semibold' 22; $fSmall = Get-QualFont 'Segoe UI' 8.25; $fLevel = Get-QualFont 'Segoe UI Semibold' 12
    $fState = Get-QualFont 'Segoe UI Semibold' 10.5; $fChip = Get-QualFont 'Segoe UI Semibold' 8.25
    $one = [System.Windows.Forms.TextFormatFlags]::NoPrefix -bor [System.Windows.Forms.TextFormatFlags]::SingleLine
    # Colonne du niveau apres la legende du score (« score · plus bas = mieux », plus longue en francais)
    $capW = [System.Windows.Forms.TextRenderer]::MeasureText($m.Caption, $fSmall, (New-Object System.Drawing.Size(32000, 100)), $one).Width
    $lay = Get-QualityCardLayout $w ([math]::Max(180, 66 + $capW + 8)) ([bool]($m.State -or $m.StateIcon)) ([bool]$m.Sub)
    # Bitmap sans canal alpha : le texte GDI (TextRenderer) y est opaque
    $bmp = New-Object System.Drawing.Bitmap($w, $h, [System.Drawing.Imaging.PixelFormat]::Format24bppRgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    try {
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $g.Clear($m.Back)
        $edge = [System.Drawing.Color]::FromArgb(205, 212, 224)
        $g.DrawRectangle((Get-QualPen $edge 1), 0, 0, ($w - 1), ($h - 1))
        $g.FillRectangle((Get-QualBrush $m.Bar), 0, 0, 5, $h)
        $tf = $one -bor [System.Windows.Forms.TextFormatFlags]::VerticalCenter -bor [System.Windows.Forms.TextFormatFlags]::EndEllipsis
        if ($m.Icon) { $g.DrawImage((Get-QualityIcon $m.Icon 48 $m.Badge -Grey:([bool]$m.GreyIcon)), 12, 5, 48, 48) }
        # 12.16 : le fond du score part du haut de la carte et efface le trait du cadre : trait redessine ensuite (sans couleur
        # de fond, le texte GDI d un bitmap prend un lisere noir)
        [System.Windows.Forms.TextRenderer]::DrawText($g, $m.Score, $fScore, (New-Object System.Drawing.Rectangle(64, 0, ($lay.Lx - 68), 40)), $m.ScoreInk, $m.Back, $tf)
        $g.DrawLine((Get-QualPen $edge 1), 64, 0, ($lay.Lx - 4), 0)
        [System.Windows.Forms.TextRenderer]::DrawText($g, $m.Caption, $fSmall, (New-Object System.Drawing.Rectangle(66, 38, ($lay.Lx - 70), 17)), $m.CaptionInk, $m.Back, $tf)
        # Pastille « en cours » / « perime » : au bout de la ligne du niveau, avant le separateur ; en haut a droite de la carte
        # sans zone d etat
        $right = $(if ($lay.Sep -gt 0) { $lay.Sep - 10 } else { $w - 8 })
        $lvW = $right - $lay.Lx
        if ($m.Chip) {
            $cw = [System.Windows.Forms.TextRenderer]::MeasureText($m.Chip, $fChip).Width + 14
            $chipX = $right - $cw
            $rr = New-RoundRect $chipX 8 $cw 18 9; $g.FillPath((Get-QualBrush $m.ChipBack), $rr); $rr.Dispose()
            [System.Windows.Forms.TextRenderer]::DrawText($g, $m.Chip, $fChip, (New-Object System.Drawing.Rectangle($chipX, 8, $cw, 18)), [System.Drawing.Color]::White, $m.ChipBack,
                ($one -bor [System.Windows.Forms.TextFormatFlags]::VerticalCenter -bor [System.Windows.Forms.TextFormatFlags]::HorizontalCenter))
            $lvW = $chipX - 6 - $lay.Lx
        }
        [System.Windows.Forms.TextRenderer]::DrawText($g, $m.Level, $fLevel, (New-Object System.Drawing.Rectangle($lay.Lx, 4, [math]::Max(10, $lvW), 26)), $m.LevelInk, $m.Back, $tf)
        $l2 = Get-QualFitText $m.Line2 $m.Line2Short $fSmall $lay.L2W $m.Line2More
        [System.Windows.Forms.TextRenderer]::DrawText($g, $l2, $fSmall, (New-Object System.Drawing.Rectangle($lay.Lx, 32, $lay.L2W, 20)), $m.Line2Ink, $m.Back, $tf)
        # 12.11 rc6 (R14) : ligne de l asymetrie attendue, sur toute la largeur sous le pictogramme (Set-QualityCardRoom)
        if ($m.Line3) {
            $l3 = Get-QualFitText $m.Line3 $m.Line3Short $fSmall ($w - 22) $m.Line3More
            [System.Windows.Forms.TextRenderer]::DrawText($g, $l3, $fSmall, (New-Object System.Drawing.Rectangle(12, 56, ($w - 22), 18)), $m.Line3Ink, $m.Back, $tf)
        }
        if ($lay.Sep -gt 0) {
            $g.DrawLine((Get-QualPen $edge 1), $lay.Sep, 8, $lay.Sep, [math]::Min(($h - 8), $lay.SepBottom))
            $tx = $lay.StX
            if ($m.StateIcon) { $g.DrawImage((Get-QualityIcon $m.StateIcon 20 -Grey:([bool]$m.GreyIcon)), $lay.StX, 8, 20, 20); $tx = $lay.StX + 26 }
            [System.Windows.Forms.TextRenderer]::DrawText($g, $m.State, $fState, (New-Object System.Drawing.Rectangle($tx, 6, [math]::Max(10, $w - 10 - $tx), 24)), $m.StateInk, $m.Back, $tf)
            $sub = Get-QualFitText $m.Sub $m.SubShort $fSmall $lay.StW (@($m.SubMore) + @($m.SubEnd))
            [System.Windows.Forms.TextRenderer]::DrawText($g, $sub, $fSmall, (New-Object System.Drawing.Rectangle($lay.StX, 32, $lay.StW, 20)), $m.SubInk, $m.Back, $tf)
        }
    } finally { $g.Dispose() }
    $old = $pnlQualCard.BackgroundImage
    $pnlQualCard.BackgroundImage = $bmp
    if ($old) { $old.Dispose() }
}

function Draw-AlSubItem($e, $font) {
    # Case du tableau de l onglet Qualite (DrawSubItem de $lvAl ; fonction pour la tester sans afficher la fenetre : une
    # ListView hors ecran ne recoit jamais ce dessin). Fond de la case (couleur du niveau) ou de la ligne ; gris tant que
    # le resultat affiche n est pas le resultat courant (mesure en cours, perime : D16) ; icone de 16 px (D15) devant
    # l etat (colonne 1) et devant le score (colonne 6), d apres Item.Tag (New-AlignRow) ; pinceaux, stylo et formats en
    # cache (plus d allocation a chaque case)
    $row = $e.Item.Index
    $grey = ($script:QualView.State -ne 'result')
    $baseBg = if ($row % 2) { [System.Drawing.Color]::FromArgb(243, 246, 250) } else { [System.Drawing.Color]::White }
    $bg = if (-not $grey -and $e.SubItem.BackColor -ne [System.Drawing.Color]::Empty -and $e.SubItem.BackColor.ToArgb() -ne [System.Drawing.SystemColors]::Window.ToArgb() -and $e.SubItem.BackColor.ToArgb() -ne 0) { $e.SubItem.BackColor } else { $baseBg }
    $e.Graphics.FillRectangle((Get-QualBrush $bg), $e.Bounds)
    $e.Graphics.DrawLine((Get-QualPen ([System.Drawing.Color]::FromArgb(225, 229, 235)) 1), $e.Bounds.Right - 1, $e.Bounds.Top, $e.Bounds.Right - 1, $e.Bounds.Bottom)
    $fg = if ($grey) { Get-QualDimInk } elseif ($e.SubItem.ForeColor -ne [System.Drawing.Color]::Empty) { $e.SubItem.ForeColor } else { [System.Drawing.Color]::FromArgb(32, 36, 44) }
    $fnt = if ($e.SubItem.Font) { $e.SubItem.Font } else { $font }
    $r = [System.Drawing.RectangleF]::new($e.Bounds.X + 4, $e.Bounds.Y, $e.Bounds.Width - 8, $e.Bounds.Height)
    $ik = ''
    if ($e.Item.Tag -is [hashtable]) { if ($e.ColumnIndex -eq 1) { $ik = [string]$e.Item.Tag.State } elseif ($e.ColumnIndex -eq 6) { $ik = [string]$e.Item.Tag.Score } }
    if ($ik) {
        $e.Graphics.DrawImage((Get-QualityIcon $ik 16 -Grey:$grey), ($e.Bounds.X + 3), ($e.Bounds.Y + [int][math]::Floor(($e.Bounds.Height - 16) / 2)), 16, 16)
        $r = [System.Drawing.RectangleF]::new($e.Bounds.X + 22, $e.Bounds.Y, [math]::Max(1, $e.Bounds.Width - 26), $e.Bounds.Height)
    }
    $e.Graphics.DrawString($e.SubItem.Text, $fnt, (Get-QualBrush $fg), $r, (Get-QualSf $(if ($e.ColumnIndex -eq 0) { 'near' } else { 'center' })))
}

# --- Icones d etat hors de l onglet Qualite : onglet Ecriture, etapes et verdict de la restauration --------------------
function Set-WCalVerdict([string]$text, [string]$kind) {
    # Verdict du controle apres ecriture dans le libelle de l onglet Ecriture : icone d etat 16 px a gauche (h0, h1, h2) et
    # encre de l etat ; retires des que le libelle prend un autre texte (TextChanged de $lblWCal : Clear-WCalVerdict)
    $script:WCalIcon = @{ Kind = $kind; Text = $text }
    $lblWCal.Padding = New-Object System.Windows.Forms.Padding(20, 0, 0, 0)
    $lblWCal.ForeColor = Get-QualInk $(switch ($kind) { 'h0' { 0 } 'h1' { 2 } default { 3 } })
    $lblWCal.Text = $text; $lblWCal.Visible = $true
    $lblWCal.Invalidate()
}

function Clear-WCalVerdict {
    if (-not $script:WCalIcon) { return }
    $script:WCalIcon = $null
    $lblWCal.Padding = New-Object System.Windows.Forms.Padding(0); $lblWCal.ForeColor = [System.Drawing.Color]::DimGray
}

function Hide-WCalVerdict {
    # 12.8 (FIX3) : disquette ecrite ou effacee sans controle apres ecriture (Start-Gw), ou prechauffage d une ecriture
    # (Start-WriteWarmup, qui retablit ensuite le libelle) : le verdict affiche du controle precedent ne la decrit plus ;
    # libelle masque, icone et encre retirees. Sans effet sans verdict affiche (calibration : le libelle a deja change)
    if (-not $script:WCalIcon) { return }
    $lblWCal.Visible = $false
    Clear-WCalVerdict
}

function Draw-WCalIcon($l, $e) {
    if (-not $script:WCalIcon -or $l.Text -ne $script:WCalIcon.Text) { return }
    $e.Graphics.DrawImage((Get-QualityIcon $script:WCalIcon.Kind 16), 1, [int][math]::Max(0, [math]::Floor(($l.Height - 16) / 2)), 16, 16)
}

function Draw-RsStepLabel($l, $e) {
    # Etape de la restauration : icone d etat 16 px (D15, a la place des glyphes), puis le texte sans son glyphe, dans sa
    # couleur, aussi quand Set-Busy desactive les onglets. Le texte du libelle garde son glyphe (infobulle, fins de test).
    $g = $e.Graphics
    $g.FillRectangle((Get-QualBrush $l.BackColor), $l.ClientRectangle)
    $kind = switch ([string]$l.Tag) { 'run' { 'run' } 'ok' { 'h0' } 'fail' { 'h2' } 'warn' { 'h1' } 'skip' { 'skip' } default { 'pend' } }
    $g.DrawImage((Get-QualityIcon $kind 16), 0, [int][math]::Max(0, [math]::Floor(($l.Height - 16) / 2)), 16, 16)
    $txt = [string]$l.Text -replace '^\S+\s+', ''
    $tf = [System.Windows.Forms.TextFormatFlags]::NoPrefix -bor [System.Windows.Forms.TextFormatFlags]::SingleLine -bor [System.Windows.Forms.TextFormatFlags]::VerticalCenter -bor [System.Windows.Forms.TextFormatFlags]::EndEllipsis
    [System.Windows.Forms.TextRenderer]::DrawText($g, $txt, $l.Font, (New-Object System.Drawing.Rectangle(21, 0, [math]::Max(1, $l.Width - 21), $l.Height)), $l.ForeColor, $tf)
}

function Draw-RsResultIcon($e) {
    # Verdict de la restauration : icone d etat 48 px dans la marge gauche (RESTAUREE h0, avec reserve h1, ECHOUEE h2)
    if ($script:RsResultIcon) { $e.Graphics.DrawImage((Get-QualityIcon $script:RsResultIcon 48), 8, 8, 48, 48) }
}
