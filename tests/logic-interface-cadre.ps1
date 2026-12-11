param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci)
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.12 (interface, lot A) : cadre de la nouvelle interface (100, 500, 540, 600).
#  N1  rubriques du rail (instruction reelle de 540) : chaque page attachee appartient a une rubrique et une seule, la
#      premiere page d une rubrique est sa page d entree ; sans le mode expert, seules « Delais » et « Commande libre »
#      manquent.
#  N2  Get-NavKey, Show-NavPage et Update-NavRail reels, sur de vrais controles jamais affiches : page d entree de chaque
#      rubrique, rubrique en evidence, titre de la page, lien de retour pour une page qui n est pas la page d entree, journal.
#  N3  New-NavButton et New-TaskCard reels : nom, etiquette, action au clic sur toute la carte (comme une carte de l Accueil).
#  N4  page « Disquettes » : les six taches ouvrent les pages existantes ; pages provisoires « Lecteurs » et « Parametres » :
#      actions des cartes de l Accueil reprises telles quelles.
#  N5  fenetre et assemblage (statique) : 1 000 x 700, taille minimale elargie du rail, en-tetes des onglets masques, rail
#      ancre a la fenetre avant les barres du bas, bande de titre au-dessus des pages, page de demarrage.
#  N6  (rc5) hote des pages : instructions reelles de 540 et Update-PageHost reelle, sur de vrais controles jamais
#      affiches : la zone de page du controle d onglets prend exactement le panneau hote et ses en-tetes restent
#      au-dessus de la zone visible, a plusieurs tailles, pages du mode expert comme pages courantes, en-tetes masques
#      comme en-tetes de hauteur normale ; deuxieme appel sans effet ; panneau de taille nulle sans effet.
#  N7  (rc6) taille des pages a la construction : instructions reelles de 510 et de 540 rejouees dans leur ordre
#      (creation du controle d onglets, taille, attache des pages, en-tetes masques, panneau hote) : une page a la
#      taille de conception garde ses controles ancres a leur place (champ ancre a gauche et a droite, liste ancree
#      des quatre cotes, bouton ancre a droite) a la taille par defaut, en grande fenetre et au retour ; sans
#      l instruction de taille, le defaut des rc4 et rc5 reparait (champ et liste trop grands).
# Fonctions reelles extraites par l arbre syntaxique ; aucun gw, aucune fenetre affichee.
# Non couvert ici : le rendu de la fenetre entiere (controle hors depot, image par image).
function Chk([string]$id, [bool]$ok, [string]$d) {
    $script:NChk++
    $v = 'conforme'; if (-not $ok) { $script:Fail++; $script:FailIds += $id; $v = 'NON CONFORME' }
    '{0,-8} {1,-12} {2}' -f $id, $v, $d
}
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
Set-TestCulture
Import-TestWinForms
$here = Get-TestWorkDir $MyInvocation.MyCommand.Path $Work
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$mods = Join-Path $Wt 'src\modules'
$script:NChk = 0; $script:Fail = 0; $script:FailIds = @()
$tFn = [System.Management.Automation.Language.FunctionDefinitionAst]
function Get-IcAst([string]$path) {
    $tk = $null; $er = $null
    $a = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tk, [ref]$er)
    if (@($er).Count) { throw "erreurs de syntaxe dans $path : $(@($er)[0].Message)" }
    return $a
}
function Get-IcMod([string]$px) { return @(Get-ChildItem -LiteralPath $mods -Filter "$px-*.ps1" -File)[0].FullName }
foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '01*-i18n*.ps1' | Sort-Object Name)) { . $f.FullName }
$script:Lang = 'fr'
$st540 = @((Get-IcAst (Get-IcMod '540')).EndBlock.Statements | ForEach-Object { [string]$_.Extent.Text })
$st500 = @((Get-IcAst (Get-IcMod '500')).EndBlock.Statements | ForEach-Object { [string]$_.Extent.Text })
$st600 = @((Get-IcAst (Get-IcMod '600')).EndBlock.Statements | ForEach-Object { [string]$_.Extent.Text })
$fn100 = @{}
foreach ($fd in (Get-IcAst (Get-IcMod '100')).FindAll({ param($x) $x -is $tFn }, $false)) { $fn100[$fd.Name] = $fd.Extent.Text }
$load = @('Get-NavKey', 'New-NavButton', 'Show-NavPage', 'Update-NavOp', 'Update-NavRail', 'Update-PageHost', 'New-TaskCard', 'Get-HomeCard', 'New-GlyphBitmap')
$miss = @($load | Where-Object { -not $fn100.ContainsKey($_) })
if ($miss.Count) { throw "fonctions introuvables : $($miss -join ', ')" }
$gen = Join-Path $here 'gen-interface-cadre.ps1'
[System.IO.File]::WriteAllText($gen, ((@($load | ForEach-Object { $fn100[$_] }) -join "`r`n`r`n") + "`r`n"), (New-Object System.Text.UTF8Encoding($true)))
. $gen

'--- N. rubriques et rail'
function Get-IcVars([string]$text) { return @([regex]::Matches($text, '\$(tab\w+)') | ForEach-Object { $_.Groups[1].Value }) }
$allV = Get-IcVars ([string]@($st540 | Where-Object { $_ -match '^\$script:AllTabs = ' })[0])
$novV = Get-IcVars ([string]@($st540 | Where-Object { $_ -match '^\$script:NoviceTabs = ' })[0])
$navSt = [string]@($st540 | Where-Object { $_ -match '^\$script:NavPages = ' })[0]
$nav = [ordered]@{}
foreach ($m in [regex]::Matches($navSt, '(\w+) = @\(([^)]*)\)')) { $nav[$m.Groups[1].Value] = @(Get-IcVars $m.Groups[2].Value) }
$inNav = @(foreach ($k in @($nav.Keys)) { $nav[$k] })
$dup = @($inNav | Group-Object | Where-Object { $_.Count -gt 1 } | ForEach-Object { $_.Name })
$out = @($allV | Where-Object { $inNav -notcontains $_ }); $ext = @($inNav | Where-Object { $allV -notcontains $_ })
$novMiss = @($allV | Where-Object { $novV -notcontains $_ } | Sort-Object)
$first = (@($nav.Keys | ForEach-Object { "$_=$($nav[$_][0])" }) -join ' ')
# 12.12 rc9 : 15 pages, la page « Ecrire » (522) dans la rubrique « Bibliotheque », juste apres sa page d entree
# 12.14 : 16 pages, la page « Assistant d alignement » (532) dans la rubrique « Lecteurs » (N8b)
Chk 'N1' ($allV.Count -eq 16 -and $inNav.Count -eq 16 -and (@($nav['Lib']) -join ',') -ceq 'tabL,tabWr,tabW' -and $dup.Count -eq 0 -and $out.Count -eq 0 -and $ext.Count -eq 0 -and ($novMiss -join ',') -ceq 'tabC,tabD' -and (@($nav.Keys) -join ',') -ceq 'Home,Lib,Disk,Drives,Set' -and $first -ceq 'Home=tabH Lib=tabL Disk=tabDk Drives=tabDr Set=tabSet') "$($allV.Count) pages attachees, $($inNav.Count) dans les rubriques $(@($nav.Keys) -join ', ') : aucune page hors rubrique ($($out -join ',')), aucune en double ($($dup -join ',')) ; pages d entree : $first ; sans le mode expert, absentes : $($novMiss -join ', ')"

# Monde de test : vrais controles, jamais affiches ; pages nommees comme les variables de l application
$script:Theme = @{ Accent = [System.Drawing.Color]::FromArgb(37, 99, 168); Accent2 = [System.Drawing.Color]::FromArgb(22, 54, 98); Muted = [System.Drawing.Color]::FromArgb(110, 116, 128); Page = [System.Drawing.Color]::White }
$script:IconFont = $null; $script:Glyph = @{}
$script:NavBack = [System.Drawing.Color]::FromArgb(243, 245, 249); $script:NavSel = [System.Drawing.Color]::FromArgb(226, 236, 250)
$tabs = New-Object System.Windows.Forms.TabControl
$pg = @{}
foreach ($v in $allV) { $p = New-Object System.Windows.Forms.TabPage; $p.Text = "page $v"; $pg[$v] = $p; $tabs.TabPages.Add($p) }
$script:NavPages = [ordered]@{}
foreach ($k in @($nav.Keys)) { $script:NavPages[$k] = @($nav[$k] | ForEach-Object { $pg[$_] }) }
$split = New-Object System.Windows.Forms.SplitContainer
$script:LogCalls = New-Object System.Collections.Generic.List[string]
function Set-LogVisible([bool]$visible) { $script:LogCalls.Add("$visible"); $split.Panel2Collapsed = -not $visible }
function Show-Tab($page) { $tabs.SelectedTab = $page }
function Clear-HomeProgress { $script:Cleared++ }
$lblPageTitle = New-Object System.Windows.Forms.Label; $lblPageTitle.AutoSize = $true
$lnkPageBack = New-Object System.Windows.Forms.LinkLabel; $lnkPageBack.AutoSize = $true; $lnkPageBack.Location = New-Object System.Drawing.Point(12, 8)
$script:NavButtons = @(foreach ($k in @($nav.Keys)) { New-NavButton $k 'Help' "rubrique $k" })

$keys = (@($allV | ForEach-Object { "$_=$(Get-NavKey $pg[$_])" }) -join ' ')
$wantKeys = (@($allV | ForEach-Object { $v = $_; "$v=$(@($nav.Keys | Where-Object { $nav[$_] -contains $v })[0])" }) -join ' ')
$n2 = @()
foreach ($k in @($nav.Keys)) {
    Show-NavPage $k
    $on = @($script:NavButtons | Where-Object { $_.Tag.On } | ForEach-Object { [string]$_.Tag.Key })
    if ($tabs.SelectedTab -ne $pg[$nav[$k][0]] -or ($on -join ',') -cne $k -or $lblPageTitle.Text -cne "page $($nav[$k][0])" -or $lnkPageBack.Visible) { $n2 += "entree $k" }
    foreach ($v in @($nav[$k] | Select-Object -Skip 1)) {
        $tabs.SelectedTab = $pg[$v]; Update-NavRail
        $on = @($script:NavButtons | Where-Object { $_.Tag.On } | ForEach-Object { [string]$_.Tag.Key })
        if (($on -join ',') -cne $k -or $lblPageTitle.Text -cne "page $v" -or -not $lnkPageBack.Visible -or $lnkPageBack.Text -cne ('‹ ' + "page $($nav[$k][0])") -or [string]$lnkPageBack.Tag -cne $k -or $lblPageTitle.Left -le $lnkPageBack.Left) { $n2 += "page $v" }
    }
}
$selBtn = @($script:NavButtons | Where-Object { $_.Tag.On })[0]
$styleOk = ($selBtn.BackColor.ToArgb() -eq $script:NavSel.ToArgb() -and $selBtn.Font.Name -ceq 'Segoe UI Semibold' -and @($script:NavButtons | Where-Object { -not $_.Tag.On -and $_.BackColor.ToArgb() -ne $script:NavBack.ToArgb() }).Count -eq 0)
$before = $tabs.SelectedTab; $split.Panel2Collapsed = $false
Show-NavPage 'Log'; $l1 = $split.Panel2Collapsed; Show-NavPage 'Log'; $l2 = $split.Panel2Collapsed
$none = (Get-NavKey (New-Object System.Windows.Forms.TabPage))
Chk 'N2' ($keys -ceq $wantKeys -and $n2.Count -eq 0 -and $styleOk -and $l1 -and -not $l2 -and ($script:LogCalls -join ',') -ceq 'False,True' -and $tabs.SelectedTab -eq $before -and $none -ceq '') "rubrique de chaque page ($($keys -ceq $wantKeys)) ; chaque rubrique ouvre sa page d entree, se met en evidence, donne le titre de la page ; une autre page de la rubrique montre le lien de retour vers la page d entree (ecarts : $(if ($n2.Count) { $n2 -join ', ' } else { 'aucun' })) ; style de l entree choisie ($styleOk) ; « Journal » masque puis montre le journal sans changer de page ($($script:LogCalls -join ',')) ; page hors rubrique : aucune rubrique"

$script:Cleared = 0; $script:Hit = ''
$card = New-TaskCard 'Help' 'Titre' 'Description de la tâche.' '14,66' { $script:Hit = 'action' }
$kids = @($card.Controls | ForEach-Object { $_.GetType().Name })
$viaChild = (Get-HomeCard $card.Controls[1])
& $card.Tag
$b0 = $script:NavButtons[0]
$n3t = $fn100['New-TaskCard']
Chk 'N3' ($card.Name -ceq 'HomeCard' -and $card.Size.Width -eq 250 -and $card.Size.Height -eq 120 -and ($kids -join ',') -ceq 'PictureBox,Label,Label' -and $viaChild -eq $card -and $script:Hit -ceq 'action' -and $n3t.Contains('$c.Add_Click({ $card = Get-HomeCard $this; if ($card -and $card.Tag) { Clear-HomeProgress; & $card.Tag } })') -and $b0.Name -ceq 'btnNavHome' -and $b0.Text.Trim() -ceq 'rubrique Home' -and [string]$b0.Tag.Key -ceq 'Home' -and [string]$b0.FlatStyle -ceq 'Flat' -and $b0.Width -eq 148) "carte de tache : nommee comme une carte de l Accueil (clic sur toute la carte, par Get-HomeCard), 250 x 120, icone, titre et description, action gardee dans son Tag ; entree du rail : $($b0.Name), bouton plat de $($b0.Width) px, rubrique dans son Tag"

'--- N8. rc8 : retour a l operation en cours, coherence des rubriques'
# Monde de N2 ; Get-AppBusy et la surcharge de la Bibliotheque sont joues ici
$script:FakeBusy = ''
function Get-AppBusy([switch]$Text) { return $script:FakeBusy }
$script:OpOverride = $null; $script:NavOpPage = $null; $script:NavOpIdle = 0
$btnNavOp = New-NavButton 'Op' 'Play' 'en cours'; $btnNavOp.Visible = $false; $btnNavOp.Tag.Shown = $false
$pW = $pg['tabW']; $pL = $pg['tabL']; $pDr = $pg['tabDr']; $pAl = $pg['tabAl']
$tabs.SelectedTab = $pW; Update-NavRail
Update-NavOp; $s0 = "$($null -eq $script:NavOpPage)/$($btnNavOp.Tag.Shown)"
$script:FakeBusy = 'gw'; Update-NavOp
$s1 = "$($script:NavOpPage -eq $pW)/$($btnNavOp.Tag.Shown)"
Show-NavPage 'Drives'; Update-NavOp
$s2 = "$($tabs.SelectedTab -eq $pDr)/$($script:NavOpPage -eq $pW)/$($btnNavOp.Tag.Shown)"
Show-NavPage 'Lib'; Update-NavOp
$s3 = "$($tabs.SelectedTab -eq $pW)/$($btnNavOp.Tag.Shown)/$($lnkPageBack.Visible)"
Show-NavPage 'Lib' -Entry; Update-NavOp
$s4 = "$($tabs.SelectedTab -eq $pL)/$($btnNavOp.Tag.Shown)"
Show-NavPage 'Lib'; $s5 = "$($tabs.SelectedTab -eq $pL)"
Show-NavPage 'Op'; Update-NavOp
$s6 = "$($tabs.SelectedTab -eq $pW)/$($btnNavOp.Tag.Shown)"
# Fin de l operation : la page est oubliee apres cinq tours de repos, pas avant (etapes enchainees)
Show-NavPage 'Drives'
$script:FakeBusy = ''
foreach ($i in 1..4) { Update-NavOp }
$s7 = "$($script:NavOpPage -eq $pW)/$($btnNavOp.Tag.Shown)"
$script:FakeBusy = 'chain'; Update-NavOp; $script:FakeBusy = ''
foreach ($i in 1..4) { Update-NavOp }
$s8 = "$($script:NavOpPage -eq $pW)"
Update-NavOp
$s9 = "$($null -eq $script:NavOpPage)/$($btnNavOp.Tag.Shown)"
Show-NavPage 'Lib'; $s10 = "$($tabs.SelectedTab -eq $pL)"
Show-NavPage 'Op'; $s11 = "$($tabs.SelectedTab -eq $pL)"
# Detection des lecteurs : pas une operation a laquelle revenir ; operation de la Bibliotheque suivie par sa surcharge
$script:FakeBusy = 'detect'; Update-NavOp; $s12 = "$($null -eq $script:NavOpPage)"
$script:FakeBusy = ''; $tabs.SelectedTab = $pAl; $script:OpOverride = @{ Kind = 'library'; Started = $true }; Update-NavOp
$s13 = "$($script:NavOpPage -eq $pAl)"
$script:OpOverride = $null; foreach ($i in 1..5) { Update-NavOp }
$all8 = "$s0 $s1 $s2 $s3 $s4 $s5 $s6 $s7 $s8 $s9 $s10 $s11 $s12 $s13"
Chk 'N8a' ($all8 -ceq 'True/False True/False True/True/True True/False/True True/True True True/False True/True True True/False True True True True' -and $null -eq $script:NavOpPage) "operation lancee sur la page d ecriture : page notee, entree « En cours… » masquee tant qu on y est ; autre rubrique : entree montree ; « Bibliotheque » ramene a l ecriture, son lien de retour a la liste, l entree « En cours… » a l ecriture ; page oubliee apres cinq tours de repos seulement ; detection des lecteurs ignoree ; operation de la Bibliotheque suivie ($all8)"
$navLine = [string]@($st540 | Where-Object { $_ -match '^\$script:NavPages = ' })[0]
$helpTitle = @($st540 | Where-Object { $_ -ceq '$tabH = New-TabPage (T ''Accueil'')' }).Count
$railSt = [string]@($st540 | Where-Object { $_ -match '^\$script:NavButtons = ' })[0]
$homeBtn = @($st540 | Where-Object { $_ -ceq '$btnNavHome = New-NavButton ''Home'' ''Home'' (T ''Accueil'')' }).Count
$setAdd = [string]@($st540 | Where-Object { $_.StartsWith('$tabSet.Controls.AddRange(') })[0]
$drAdd = [string]@($st540 | Where-Object { $_.StartsWith('$tabDr.Controls.AddRange(') })[0]
$hAdd = [string]@($st540 | Where-Object { $_.StartsWith('$tabH.Controls.AddRange(') })[0]
$opBtn = @($st540 | Where-Object { $_ -ceq '$btnNavOp = New-NavButton ''Op'' ''Play'' (T ''En cours…'')' -or $_ -ceq '$flowRail.Controls.Add($btnNavOp)' -or $_ -ceq '$lnkPageBack.Add_LinkClicked({ Show-NavPage ([string]$this.Tag) -Entry })' }).Count
$tick = [regex]::Matches(([System.IO.File]::ReadAllText((Get-IcMod '600'), [System.Text.Encoding]::UTF8)), '(?m)^\s+Update-NavOp\b').Count
Chk 'N8b' ($helpTitle -eq 1 -and $nav['Drives'] -join ',' -ceq 'tabDr,tabT,tabC,tabAlign' -and $nav['Set'] -join ',' -ceq 'tabSet,tabD' -and $nav['Home'] -join ',' -ceq 'tabH' -and $homeBtn -eq 1 -and $railSt -ceq '$script:NavButtons = @($btnNavHome, $btnNavLib, $btnNavDisk, $btnNavDrives, $btnNavSet)' -and @($st540 | Where-Object { $_ -match 'btnNavHelp' }).Count -eq 0 -and $setAdd.Contains('@($txtSetSearch, $btnSetDefaults, $lstSetCat, $pnlSetRows)') -and @($st540 | Where-Object { $_.StartsWith("`$rowsSet += New-SetRow 'measure'") -and $_.Contains("'cmb' 'measureAsk'") }).Count -eq 1 -and @($st540 | Where-Object { $_ -ceq '$drvPage = New-DrvPage $tabDr' }).Count -eq 1 -and $hAdd.Contains('$pnlHomeProg, $cardRestore,') -and $opBtn -eq 3 -and $tick -eq 1) "rc9 : la page d accueil et son entree du rail s appellent « Accueil », premiere entree du rail, sans entree « Aide » ; « Outils » et « Commande libre » sont dans la rubrique Lecteurs, « Parametres » ne garde que des reglages (jitter, delais ; rc12 : fenetre de la mesure de la disquette, liste liee au reglage measureAsk) ; entree « En cours… » dans le rail, lien de retour vers la page d entree, appel au minuteur ($tick)"

'--- pages et assemblage'
function Get-IcCard([string]$var) { return [string]@($st540 | Where-Object { $_.StartsWith('$' + $var + ' ') -or $_.StartsWith('$' + $var + '=') })[0] }
$tasks = [ordered]@{ cardDkRead = '{ Show-Tab $tabR }'; cardDkRestore = '{ Show-Tab $tabRs }'; cardDkCheck = '{ Show-Tab $tabAl }'; cardDkCompare = '{ Show-Tab $tabCmp }'; cardDkConvert = '{ Show-Tab $tabCv }'; cardDkClean = '{ Show-CleanDialog }' }
$n4a = @(foreach ($k in @($tasks.Keys)) { $t = Get-IcCard $k; if (-not $t -or $t -notmatch '^\$' + $k + '\s+= New-TaskCard ' -or -not $t.EndsWith($tasks[$k])) { $k } })
# 12.12 finale (adapte a dessein) : pages « Lecteurs » et « Parametres » definitives, sans cartes provisoires : la page
# « Lecteurs » reprend l action de la carte « Tester le Greaseweazle » et ouvre « Outils », le nettoyage et la commande libre
$reuse = [ordered]@{}
$n4b = @(foreach ($k in @($reuse.Keys)) { $t = Get-IcCard $k; if (-not $t -or $t -notmatch '^\$' + $k + '\s+= New-HomeCard ' -or -not $t.EndsWith($reuse[$k])) { $k } })
$n4d = @(@('$drvPage.GwTest.Tag = $cardTest.Tag', '$lnkDrClean.Add_LinkClicked({ Show-CleanDialog })', '$lnkDrCmd.Add_LinkClicked({ Show-Tab $tabC })') | Where-Object { $st540 -cnotcontains $_ })
if ($n4d.Count) { $n4b += $n4d }
$dkAdd = [string]@($st540 | Where-Object { $_.StartsWith('$tabDk.Controls.AddRange(') })[0]
$n4c = (@($tasks.Keys | Where-Object { -not $dkAdd.Contains('$' + $_) }).Count -eq 0 -and $dkAdd.Contains('$lnkDkWrite') -and @($st540 | Where-Object { $_ -ceq '$lnkDkWrite.Add_LinkClicked({ Show-Tab $tabW })' }).Count -eq 1)
Chk 'N4' ($n4a.Count -eq 0 -and $n4b.Count -eq 0 -and $n4c) "page « Disquettes » : six cartes de tache, chacune avec l action attendue (Sauvegarder, Restaurer, Verifier, Comparer, Convertir vers leurs pages ; Nettoyer vers la procedure de nettoyage ; en ecart : $(if ($n4a.Count) { $n4a -join ', ' } else { 'aucune' })), lien vers la page d ecriture ($n4c) ; pages provisoires : actions des cartes de l Accueil reprises par leur Tag, pages techniques ouvertes par Show-Tab (en ecart : $(if ($n4b.Count) { $n4b -join ', ' } else { 'aucune' }))"

$i500 = @($st500 | Where-Object { $_ -match '^\$form\.(ClientSize|MinimumSize) = ' })
$iHide = @($st540 | Where-Object { $_ -match '^\$tabs\.(Multiline = \$false|Appearance = ''FlatButtons''|SizeMode = ''Fixed''|ItemSize = New-Object System\.Drawing\.Size\(0, 1\))$' })
$adds = @($st540 | Where-Object { $_ -match '^\$form\.Controls\.Add\(\$(\w+)\)$' } | ForEach-Object { [regex]::Match($_, '\$(\w+)\)$').Groups[1].Value })
$p1 = @($st540 | Where-Object { $_ -match '^\$split\.Panel1\.Controls\.Add\(\$(\w+)\)$' } | ForEach-Object { [regex]::Match($_, '\$(\w+)\)$').Groups[1].Value })
$rail = @($st540 | Where-Object { $_ -match '^\$pnlRail\.(Dock = ''Left''|Width = 148)$' })
$bar = @($st540 | Where-Object { $_ -match '^\$pnlPageBar\.(Dock = ''Top''|Height = 34)$' })
$ev = @($st540 | Where-Object { $_ -ceq '$tabs.Add_SelectedIndexChanged({ Update-NavRail; Update-PagesEnabled })' })   # rc12 : zone des pages selon la page
$i600 = [array]::IndexOf($st600, 'Update-TabSet')
$start = ($i600 -ge 0 -and $i600 + 3 -lt $st600.Count -and $st600[$i600 + 1] -ceq 'if ($txtLibRoot.Text.Trim()) { $tabs.SelectedTab = $tabL }' -and $st600[$i600 + 2] -ceq 'Update-NavRail' -and $st600[$i600 + 3] -ceq 'Update-PageHost')
Chk 'N5' (($i500 -join ' | ') -ceq '$form.ClientSize = New-Object System.Drawing.Size(1000, 700) | $form.MinimumSize = New-Object System.Drawing.Size(964, 620)' -and $iHide.Count -eq 4 -and ($adds -join ',') -ceq 'pnlRail,flowButtons,status,pnlTop,split' -and ($p1 -join ',') -ceq 'pnlPages,pnlPageBar' -and $rail.Count -eq 2 -and $bar.Count -eq 2 -and $ev.Count -eq 1 -and $start) "fenetre de 1 000 x 700, au moins 964 x 620 ; en-tetes des onglets masques ($($iHide.Count) instructions) ; rail de 148 px ancre a gauche de la fenetre, ajoute avant les barres du bas, le bandeau et le volet des pages ($($adds -join ', ')) ; volet des pages : $($p1 -join ', ') ; rail accorde a chaque changement de page ($($ev.Count)) ; demarrage sur la Bibliotheque quand son dossier est regle, rail puis hote des pages accordes ($start)"

'--- hote des pages'
# 12.12 rc5 : a l ecran, les en-tetes reduits a 1 px restaient dessines au-dessus de la page (hauts des icones) ; le rendu
# hors ecran ne les montre pas. C est donc la geometrie qui est verifiee : la zone de page prend tout le panneau hote, et
# le panneau rogne tout ce que le controle d onglets dessine hors de cette zone, quelle que soit la hauteur des en-tetes
$hostSt = @($st540 | Where-Object { $_ -match '^\$pnlPages( = |\.)' -or $_ -ceq '$tabs.Dock = ''None''' })
$hostExp = '$pnlPages = New-Object System.Windows.Forms.Panel | $pnlPages.Name = ''pnlPages'' | $pnlPages.Dock = ''Fill'' | $pnlPages.BackColor = $script:Theme.Page | $tabs.Dock = ''None'' | $pnlPages.Controls.Add($tabs) | $pnlPages.Add_Resize({ Update-PageHost })'
$u8 = New-Object System.Text.UTF8Encoding($true)
$hostGen = Join-Path $here 'gen-interface-hote.ps1'; [System.IO.File]::WriteAllText($hostGen, (($hostSt -join "`r`n") + "`r`n"), $u8)
$hideGen = Join-Path $here 'gen-interface-entetes.ps1'; [System.IO.File]::WriteAllText($hideGen, (($iHide -join "`r`n") + "`r`n"), $u8)
$n6 = @(); $n6Txt = @(); $n6N = 0
foreach ($mode in 'masques', 'normaux') {
    foreach ($set in @(@{ K = 'expert'; V = $allV }, @{ K = 'courant'; V = $novV })) {
        try { $tabs.Dispose() } catch { }
        $tabs = New-Object System.Windows.Forms.TabControl
        $img = New-Object System.Windows.Forms.ImageList; $img.ImageSize = New-Object System.Drawing.Size(16, 16)
        $img.Images.Add('g', (New-Object System.Drawing.Bitmap(16, 16)))
        $tabs.ImageList = $img
        foreach ($v in $set.V) { $p = New-Object System.Windows.Forms.TabPage; $p.Text = "page $v"; $p.ImageKey = 'g'; $tabs.TabPages.Add($p) }
        if ($mode -ceq 'masques') { . $hideGen }      # instructions reelles de 540
        . $hostGen                                     # panneau hote reel et son gestionnaire de taille
        $pnlPages.Dock = 'None'; $strip = 0
        foreach ($sz in @(@(852, 301), @(816, 266), @(1624, 454), @(852, 600))) {
            $pnlPages.Size = New-Object System.Drawing.Size($sz[0], $sz[1])      # le gestionnaire reel appelle Update-PageHost
            $dr = $tabs.DisplayRectangle; $strip = [int]$dr.Top
            $low = [int](@(for ($k = 0; $k -lt $tabs.TabCount; $k++) { $tabs.Top + $tabs.GetTabRect($k).Bottom }) | Measure-Object -Maximum).Maximum
            $n6N++
            if ($tabs.Parent -ne $pnlPages -or ($tabs.Left + $dr.Left) -ne 0 -or ($tabs.Top + $dr.Top) -ne 0 -or $dr.Width -ne $sz[0] -or $dr.Height -ne $sz[1] -or $low -gt 0) {
                $n6 += "$mode $($set.K) $($sz[0]) x $($sz[1]) : page en $($tabs.Left + $dr.Left),$($tabs.Top + $dr.Top), $($dr.Width) x $($dr.Height), bas des en-tetes a $low"
            }
        }
        $n6Txt += "en-tetes $mode, mode $($set.K) : $strip px au-dessus de la page"
        # deuxieme appel sans changement de taille : rien ne bouge ; panneau de taille nulle (fenetre reduite) : sans effet
        $b0 = [string]$tabs.Bounds; Update-PageHost
        if ([string]$tabs.Bounds -cne $b0) { $n6 += "$mode $($set.K) : deuxieme appel, $b0 devient $($tabs.Bounds)" }
        $zErr = ''
        try { $pnlPages.Size = New-Object System.Drawing.Size(0, 0); Update-PageHost } catch { $zErr = $_.Exception.Message }
        if ($zErr -or [string]$tabs.Bounds -cne $b0) { $n6 += "$mode $($set.K) : panneau de taille nulle : $zErr $($tabs.Bounds)" }
        $pnlPages.Dispose(); $img.Dispose()
    }
}
"  N6 : $($n6Txt -join ' ; ')"
Chk 'N6' ($n6.Count -eq 0 -and $n6N -eq 16 -and ($hostSt -join ' | ') -ceq $hostExp) "hote des pages (instructions reelles de 540 : $($hostSt.Count), Update-PageHost reelle) : la zone de page prend exactement le panneau et les en-tetes restent au-dessus de la zone visible, dans $n6N situations (4 tailles, pages du mode expert et pages courantes, en-tetes masques et en-tetes de hauteur normale) ; deuxieme appel et panneau de taille nulle sans effet ; en ecart : $(if ($n6.Count) { $n6 -join ' | ' } else { 'aucun' })"

'--- taille des pages a la construction'
# 12.12 rc6 : en rc4 et rc5, les pages etaient ramenees a la taille par defaut du controle d onglets (200 x 100) pendant la
# construction : un controle ancre a gauche et a droite y tombait a une largeur nulle et restait ensuite trop large de ce
# qui lui avait manque (champ « Racine » de la Bibliotheque sur ses boutons, liste sur le panneau de detail). Condition
# eprouvee : aucune page, meme non affichee, ne passe sous sa taille de conception pendant la construction
$st510 = @((Get-IcAst (Get-IcMod '510')).EndBlock.Statements | ForEach-Object { [string]$_.Extent.Text })
$tabs510 = @($st510 | Where-Object { $_ -match '^\$tabs = New-Object |^\$tabs\.(Dock|Padding|Multiline) = ' })
$seq540 = @($st540 | Where-Object { $_ -match '^\$tabs\.Size = |^\$tabs\.TabPages\.AddRange\(|^\$tabs\.(Multiline = \$false|Appearance = |SizeMode = |ItemSize = )|^\$pnlPages( = |\.)' -or $_ -ceq '$tabs.Dock = ''None''' })
$pwD = [int](@($st500 | Where-Object { $_ -match '^\$script:PageW = (\d+)$' } | ForEach-Object { [regex]::Match($_, '(\d+)$').Value }) + @(0))[0]
$phD = [int](@($st500 | Where-Object { $_ -match '^\$script:PageH = (\d+)$' } | ForEach-Object { [regex]::Match($_, '(\d+)$').Value }) + @(0))[0]
$gen510 = Join-Path $here 'gen-interface-510-onglets.ps1'; [System.IO.File]::WriteAllText($gen510, (($tabs510 -join "`r`n") + "`r`n"), $u8)
function Invoke-IcBuild([string[]]$statements, [string]$tag) {
    # Page a la taille de conception : champ comme le champ « Racine » (85, largeur 240, ancre a gauche et a droite), liste
    # comme celle de la Bibliotheque (10,98, 448 x 214, ancree des quatre cotes), bouton ancre a droite
    $g = Join-Path $here "gen-interface-540-ordre-$tag.ps1"; [System.IO.File]::WriteAllText($g, (($statements -join "`r`n") + "`r`n"), $u8)
    $script:PageW = $pwD; $script:PageH = $phD
    . $gen510
    $pg = New-Object System.Windows.Forms.TabPage; $pg.Size = New-Object System.Drawing.Size($pwD, $phD)
    $tb = New-Object System.Windows.Forms.TextBox; $tb.Location = '85,11'; $tb.Width = 240; $tb.Anchor = 'Top,Left,Right'
    $lv = New-Object System.Windows.Forms.ListBox; $lv.IntegralHeight = $false; $lv.Location = '10,98'; $lv.Size = '448,214'; $lv.Anchor = 'Top,Bottom,Left,Right'
    $bt = New-Object System.Windows.Forms.Button; $bt.Location = '330,10'; $bt.Width = 36; $bt.Anchor = 'Top,Right'
    $pg.Controls.AddRange(@($tb, $lv, $bt))
    # La page eprouvee n est pas la page choisie, comme la Bibliotheque derriere l Accueil : une page qui n est pas affichee
    # garde la taille prise a la creation de la poignee du controle d onglets jusqu a ce qu on l ouvre
    $script:AllTabs = @((New-Object System.Windows.Forms.TabPage), $pg)
    . $g
    # Place du panneau hote a son entree dans le volet des pages (790 x 346) : la poignee du controle d onglets est creee
    # ici ; taille de la page avant qu on l ouvre
    $pnlPages.Dock = 'None'; $pnlPages.Size = New-Object System.Drawing.Size(790, 346); Update-PageHost
    $first = "$($pg.Width)x$($pg.Height)"; $firstOk = ($pg.Width -ge $pwD -and $pg.Height -ge $phD)
    $tabs.SelectedTab = $pg
    $o = @()
    foreach ($sz in @(@(852, 301), @(1772, 484), @(852, 301))) {
        $pnlPages.Size = New-Object System.Drawing.Size($sz[0], $sz[1]); Update-PageHost
        $o += "$($pg.Width)x$($pg.Height):$($tb.Left)-$($tb.Right),$($lv.Width)x$($lv.Height),$($bt.Left)"
    }
    $pnlPages.Dispose(); Remove-Item -LiteralPath $g -Force
    return @{ First = $first; FirstOk = $firstOk; Seq = ($o -join ' | ') }
}
# Attendu par les ancrages depuis la taille de conception (782 x 340) : champ de 85 a largeur de page - 457, liste de
# 448 + (largeur - 782) sur 214 + (hauteur - 340), bouton a 330 + (largeur - 782)
$want7 = '852x301:85-395,518x175,400 | 1772x484:85-1315,1438x358,1320 | 852x301:85-395,518x175,400'
$got7 = Invoke-IcBuild $seq540 'reel'
$bad7 = Invoke-IcBuild @($seq540 | Where-Object { $_ -notmatch '^\$tabs\.Size = ' }) 'sans-taille'
$order7 = ((@($seq540 | ForEach-Object { if ($_ -match '^\$tabs\.Size = ') { 'S' } elseif ($_ -match 'AddRange') { 'A' } elseif ($_ -match '^\$tabs\.ItemSize') { 'I' } elseif ($_ -match '^\$pnlPages = ') { 'P' } }) -join ''))
Chk 'N7' ($pwD -eq 782 -and $phD -eq 340 -and $tabs510.Count -eq 4 -and $order7 -ceq 'SAIP' -and $got7.FirstOk -and $got7.Seq -ceq $want7 -and -not $bad7.FirstOk) "instructions reelles de 510 et de 540 dans leur ordre ($order7 : taille, attache des pages, en-tetes masques, panneau hote) : une page de $pwD x $phD qui n est pas affichee garde au moins sa taille de conception ($($got7.First)) ; ouverte, ses controles ancres sont a leur place a la taille par defaut, en grande fenetre et au retour ($($got7.Seq)) ; sans l instruction de taille, la page tombe a $($bad7.First)"
if (Test-Path -LiteralPath $gen510) { Remove-Item -LiteralPath $gen510 -Force }

foreach ($c in @($card, $tabs, $split, $lblPageTitle, $lnkPageBack) + @($script:NavButtons)) { try { $c.Dispose() } catch { } }
foreach ($g in @($gen, $hostGen, $hideGen)) { if (Test-Path -LiteralPath $g) { Remove-Item -LiteralPath $g -Force } }
$nk = if ($script:Fail) { ' ; NON CONFORMES : ' + (@($script:FailIds) -join ', ') } else { '' }
"=== bilan logic-interface-cadre : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$nk ; $([int]$sw.Elapsed.TotalSeconds) s"
if ($script:Fail) { exit 1 }
exit 0
