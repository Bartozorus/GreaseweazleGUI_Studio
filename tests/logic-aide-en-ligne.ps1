param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci)
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.16 (lot A) : aide en ligne (F1, bouton « Aide ») et champ « Positionner » de la page « Outils ».
#  AI1  pages du wiki citees par la source (Tag des pages, Open-Help, Get-SetHelpPage) : dans la liste des pages du wiki ;
#       assistant d alignement : sa propre page.
#  AI2  avec -Wiki : la liste est celle des pages du wiki.
#  AI3  Get-HelpPage et Open-HelpForTab : page « Parametres » selon ses lignes, autres pages selon leur Tag.
#  AI4  Open-Help : adresse ouverte, accents et apostrophe codes.
#  AI5  Invoke-ConfirmHelp : F1 dans une fenetre de confirmation, autres touches.
#  AI6  les sept fenetres de la table par motif, et elles seules, ont une page d aide.
#  AI7  Show-AppConfirm : aucun bouton par defaut, touches ecoutees seulement avec une page d aide.
#  AI8  champ « Positionner » (instructions reelles de 530) : bornes de gw seek 1.23, infobulle dans les deux langues, valeur
#       enregistree hors bornes ramenee dans les bornes (Set-Num, 120).
#  AI9  vraie Show-AppConfirm, ShowDialog remplace (aucune fenetre), evenement KeyDown reel : F1 ouvre la page et la fenetre
#       attend toujours ; Entree et Espace : rien ; fenetre ouverte par-dessus : sa propre page ou rien ; page rendue ensuite.
# Fonctions reelles de 100, 120 et 148 ; pages, lignes et focus simules ; Start-Process remplace : aucun navigateur ouvert.
# Une fonction absente de la source testee rend ses cas non conformes, sans arreter le test. Non couvert : F1 dans une
# vraie fenetre et le focus reel d une ligne (ContainsFocus est toujours faux pour un controle jamais affiche).
function Chk([string]$id, [bool]$ok, [string]$d) {
    $script:NChk++
    $v = 'conforme'; if (-not $ok) { $script:Fail++; $script:FailIds += $id; $v = 'NON CONFORME' }
    '{0,-8} {1,-12} {2}' -f $id, $v, $d
}
Import-TestWinForms
$here = Get-TestWorkDir $MyInvocation.MyCommand.Path $Work
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$mods = Join-Path $Wt 'src\modules'
$script:NChk = 0; $script:Fail = 0; $script:FailIds = @()
$tFn = [System.Management.Automation.Language.FunctionDefinitionAst]; $tAsg = [System.Management.Automation.Language.AssignmentStatementAst]
$tCmd = [System.Management.Automation.Language.CommandAst]; $tMem = [System.Management.Automation.Language.MemberExpressionAst]
$tVar = [System.Management.Automation.Language.VariableExpressionAst]; $tStr = [System.Management.Automation.Language.StringConstantExpressionAst]
$tPar = [System.Management.Automation.Language.CommandParameterAst]; $tIf = [System.Management.Automation.Language.IfStatementAst]
$tRet = [System.Management.Automation.Language.ReturnStatementAst]
function Get-AiAst([string]$path) {
    $tk = $null; $er = $null
    $a = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tk, [ref]$er)
    if (@($er).Count) { throw "erreurs de syntaxe dans $path" }
    return $a
}
$asts = [ordered]@{}
foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '*.ps1' -File | Sort-Object Name)) { if ($f.Name -notlike '01*-i18n*' -and $f.Name -notlike '030-*') { $asts[$f.Name] = Get-AiAst $f.FullName } }
$m100 = '100-fn-interface.ps1'; $m143 = '143-fn-table-motif.ps1'; $m148 = '148-fn-page-parametres.ps1'
# Fonctions reelles, celles qui existent dans la source testee
$sb = New-Object System.Text.StringBuilder; $fnText = @{}
$want = @{ $m100 = @('Open-Help', 'Get-HelpPage', 'Open-HelpForTab', 'Invoke-ConfirmHelp', 'Show-AppConfirm'); $m148 = @('Test-SetRowPattern', 'Get-SetFocusRow', 'Get-SetHelpPage'); '120-fn-configuration.ps1' = @('Set-Num') }
foreach ($m in @($want.Keys | Sort-Object)) {
    foreach ($fd in $asts[$m].FindAll({ param($x) $x -is $tFn }, $false)) {
        if ($want[$m] -cnotcontains $fd.Name) { continue }
        $fnText[$fd.Name] = $fd
        if ($fd.Name -cne 'Show-AppConfirm') { [void]$sb.AppendLine($fd.Extent.Text) }
    }
}
foreach ($st in $asts['500-fenetre-theme.ps1'].EndBlock.Statements) { if ($st.Extent.Text.StartsWith('$script:WikiBase = ')) { [void]$sb.AppendLine($st.Extent.Text) } }
$gen = Join-Path $here 'gen-ai-fonctions.ps1'
[System.IO.File]::WriteAllText($gen, $sb.ToString(), (New-Object System.Text.UTF8Encoding($true)))
$script:Urls = @(); $script:Log = @(); $script:ConfirmDlg = $null
function T([string]$s) { return $s }
function Append-Log([string]$t) { $script:Log += $t }
function Start-Process([string]$FilePath) { $script:Urls += $FilePath }
. $gen
function Test-AiFn([string]$n) { return [bool](Get-Command -Name $n -CommandType Function -ErrorAction SilentlyContinue) }

# Pages du wiki (comparees au wiki par AI2)
$pages = @("Assistant-d'alignement", 'Autres-onglets', 'Calibration-détails-techniques', 'Compilation-et-publication', 'Configuration-et-fichiers',
    'Contrôle-après-écriture', 'Dépannage', 'Formats-et-limites', 'Glossaire', 'Home', 'Installation', 'Nettoyer-les-têtes', 'Premiers-pas',
    'Précompensation-et-calibration', 'Qualité-et-alignement', 'Restaurer-une-disquette', 'Table-par-motif', 'Écriture-lente', 'Écriture')

'--- AI1 : pages citees par la source'
$tags = [ordered]@{}; $cited = @()
foreach ($m in $asts.Keys) {
    foreach ($a in $asts[$m].FindAll({ param($x) $x -is $tAsg -and $x.Left -is $tMem -and $x.Left.Expression -is $tVar -and $x.Left.Member -is $tStr }, $true)) {
        $v = [string]$a.Left.Expression.VariablePath.UserPath
        if ($v -clike 'tab*' -and [string]$a.Left.Member.Value -ceq 'Tag' -and $a.Right -is [System.Management.Automation.Language.CommandExpressionAst] -and $a.Right.Expression -is $tStr) { $tags[$v] = [string]$a.Right.Expression.Value }
    }
    foreach ($c in $asts[$m].FindAll({ param($x) $x -is $tCmd -and $x.GetCommandName() -ceq 'Open-Help' }, $true)) { if ($c.CommandElements.Count -gt 1 -and $c.CommandElements[1] -is $tStr) { $cited += [string]$c.CommandElements[1].Value } }
}
$ret = @()
if ($fnText['Get-SetHelpPage']) { foreach ($r in $fnText['Get-SetHelpPage'].FindAll({ param($x) $x -is $tRet }, $true)) { foreach ($s in $r.FindAll({ param($x) $x -is $tStr }, $true)) { if ($s.Value) { $ret += [string]$s.Value } } } }
$unk = @(@($tags.Values) + $cited + $ret | Where-Object { $pages -cnotcontains $_ } | Sort-Object -Unique)
Chk 'AI1' ($tags.Count -ge 14 -and $cited.Count -ge 1 -and $ret.Count -eq 3 -and $unk.Count -eq 0 -and [string]$tags['tabAlign'] -ceq "Assistant-d'alignement" -and [string]$tags['tabAl'] -ceq 'Qualité-et-alignement' -and [string]$tags['tabSet'] -ceq 'Premiers-pas') "$($tags.Count) pages de la fenetre, $($cited.Count) lien(s) direct(s), $($ret.Count) page(s) rendues par Get-SetHelpPage ; assistant d alignement : « $($tags['tabAlign']) » ; hors du wiki : $(if ($unk.Count) { $unk -join ', ' } else { 'aucune' })"

'--- AI2 : liste des pages du wiki'
if ($Wiki) {
    $md = @(Get-ChildItem -LiteralPath $Wiki -Filter '*.md' -File | ForEach-Object { [System.IO.Path]::GetFileNameWithoutExtension($_.Name) } | Where-Object { $_ -cne '_Sidebar' })
    $noMd = @($pages | Where-Object { $md -cnotcontains $_ }); $more = @($md | Where-Object { $pages -cnotcontains $_ })
    Chk 'AI2' ($noMd.Count -eq 0 -and $more.Count -eq 0) "$($pages.Count) pages dans la liste, $($md.Count) dans le wiki ; absentes du wiki : $(if ($noMd.Count) { $noMd -join ', ' } else { 'aucune' }) ; absentes de la liste : $(if ($more.Count) { $more -join ', ' } else { 'aucune' })"
} else { 'AI2 saute : pas de copie du wiki (-Wiki)' }

'--- AI3 : page d aide de l ecran affiche'
function New-AiRow([string]$cat, $src, [string]$act = '', [bool]$focus = $false) { return @{ Cat = $cat; Src = $src; Act = $act; Box = [pscustomobject]@{ ContainsFocus = $focus } } }
$tabSet = [pscustomobject]@{ Tag = 'Premiers-pas' }
$tabOther = [pscustomobject]@{ Tag = 'Restaurer-une-disquette' }
$tabNone = [pscustomobject]@{ Tag = $null }
$chkMirror = New-Object System.Windows.Forms.CheckBox
$pre = (New-AiRow 'precomp' 'precompProfile'), (New-AiRow 'precomp' 'calMode'), (New-AiRow 'precomp' 'patternTable'), (New-AiRow 'precomp' $null 'patTab')
$cases = @(
    @{ N = 'theme precompensation'; Tab = $tabSet; Q = ''; Rows = $pre; Want = 'Précompensation-et-calibration' }
    @{ N = 'recherche faite d espaces'; Tab = $tabSet; Q = '   '; Rows = $pre; Want = 'Précompensation-et-calibration' }
    @{ N = 'focus sur la case de la table'; Tab = $tabSet; Q = ''; Rows = @($pre[0], (New-AiRow 'precomp' 'patternTable' '' $true), $pre[3]); Want = 'Table-par-motif' }
    @{ N = 'focus sur « Table apprise »'; Tab = $tabSet; Q = ''; Rows = @($pre[0], $pre[2], (New-AiRow 'precomp' $null 'patTab' $true)); Want = 'Table-par-motif' }
    @{ N = 'focus sur une autre ligne du theme'; Tab = $tabSet; Q = ''; Rows = @((New-AiRow 'precomp' 'calMode' '' $true), $pre[2], $pre[3]); Want = 'Précompensation-et-calibration' }
    @{ N = 'recherche : les deux lignes de la table'; Tab = $tabSet; Q = 'table'; Rows = @($pre[2], $pre[3]); Want = 'Table-par-motif' }
    @{ N = 'recherche : une seule ligne de la table'; Tab = $tabSet; Q = 'apprise'; Rows = @(, $pre[3]); Want = 'Table-par-motif' }
    @{ N = 'recherche : lignes du seul theme'; Tab = $tabSet; Q = 'calibration'; Rows = $pre; Want = 'Premiers-pas' }
    @{ N = 'recherche melee'; Tab = $tabSet; Q = 'lecteur'; Rows = @($pre[2], (New-AiRow 'write' $chkMirror)); Want = 'Premiers-pas' }
    @{ N = 'recherche melee, focus sur la table'; Tab = $tabSet; Q = 'lecteur'; Rows = @((New-AiRow 'precomp' 'patternTable' '' $true), (New-AiRow 'write' $chkMirror)); Want = 'Table-par-motif' }
    @{ N = 'autre theme'; Tab = $tabSet; Q = ''; Rows = @((New-AiRow 'write' $chkMirror), (New-AiRow 'write' 'warmMinutes' '' $true)); Want = 'Premiers-pas' }
    @{ N = 'aucune ligne'; Tab = $tabSet; Q = 'zzzz'; Rows = @(); Want = 'Premiers-pas' }
    @{ N = 'autre page'; Tab = $tabOther; Q = ''; Rows = @((New-AiRow 'precomp' 'patternTable' '' $true)); Want = 'Restaurer-une-disquette' }
    @{ N = 'page sans Tag'; Tab = $tabNone; Q = ''; Rows = $pre; Want = 'Home' }
    @{ N = 'aucune page'; Tab = $null; Q = ''; Rows = $pre; Want = 'Home' }
)
$bad3 = @()
if (-not (Test-AiFn 'Get-HelpPage') -or -not (Test-AiFn 'Get-SetHelpPage')) { $bad3 += 'Get-HelpPage ou Get-SetHelpPage absente' } else {
    foreach ($c in $cases) {
        $tabs = [pscustomobject]@{ SelectedTab = $c.Tab }; $txtSetSearch = [pscustomobject]@{ Text = $c.Q }; $script:SetShown = @($c.Rows)
        $got = Get-HelpPage; if ($got -isnot [string] -or $got -cne $c.Want) { $bad3 += "$($c.N) : « $got » au lieu de « $($c.Want) »" }
        $script:Urls = @(); Open-HelpForTab
        if ($script:Urls.Count -ne 1 -or $script:Urls[0] -cne ($script:WikiBase + [System.Uri]::EscapeDataString($c.Want))) { $bad3 += "$($c.N) : ouvert « $($script:Urls -join ' ') »" }
    }
}
Chk 'AI3' ($bad3.Count -eq 0) "$($cases.Count) ecrans : page « Parametres » selon ses lignes, le focus et la recherche, autres pages selon leur Tag, une adresse ouverte a chaque fois ; ecarts : $(if ($bad3.Count) { $bad3 -join ' ; ' } else { 'aucun' })"

'--- AI4 : adresse ouverte (temoin : selon l edition de .NET, l apostrophe etait deja codee)'
$urlOf = [ordered]@{ 'Table-par-motif' = 'Table-par-motif'; 'Précompensation-et-calibration' = 'Pr%C3%A9compensation-et-calibration'; "Assistant-d'alignement" = 'Assistant-d%27alignement'; '' = '' }
$bad4 = @()
foreach ($p in $urlOf.Keys) { $script:Urls = @(); Open-Help $p; if ($script:Urls.Count -ne 1 -or $script:Urls[0] -cne ($script:WikiBase + $urlOf[$p])) { $bad4 += "« $p » : $($script:Urls -join ' ')" } }
Chk 'AI4' ($bad4.Count -eq 0 -and $script:WikiBase.EndsWith('/wiki/') -and $script:Log.Count -eq 0) "adresses de $($urlOf.Count) pages, dont l accueil du wiki ; ecarts : $(if ($bad4.Count) { $bad4 -join ' ; ' } else { 'aucun' })"

'--- AI5 : touches dans une fenetre de confirmation'
$bad5 = @()
if (-not (Test-AiFn 'Invoke-ConfirmHelp')) { $bad5 += 'Invoke-ConfirmHelp absente' } else {
    $dHelp = @{ Go = $null; Alt = $null; Help = 'Table-par-motif' }; $dNone = @{ Go = $null; Alt = $null; Help = '' }
    foreach ($k in @(@('F1', $dHelp, 1), @('F1', $dNone, 0), @('F1', $null, 0), @('Enter', $dHelp, 0), @('Space', $dHelp, 0), @('Escape', $dHelp, 0), @('F2', $dHelp, 0))) {
        $script:ConfirmDlg = $k[1]; $script:Urls = @()
        $e5 = New-Object System.Windows.Forms.KeyEventArgs([System.Windows.Forms.Keys]$k[0])
        Invoke-ConfirmHelp $e5
        $okU = ($script:Urls.Count -eq $k[2] -and ($k[2] -eq 0 -or $script:Urls[0] -ceq ($script:WikiBase + 'Table-par-motif')))
        if (-not $okU -or $e5.Handled -ne [bool]$k[2]) { $bad5 += "$($k[0]), $(if (-not $k[1]) { 'sans fenetre' } elseif ($k[1].Help) { 'avec page' } else { 'sans page' }) : $($script:Urls.Count) ouverture(s), touche prise $($e5.Handled)" }
    }
    $script:ConfirmDlg = $null
}
Chk 'AI5' ($bad5.Count -eq 0) "F1 avec une page d aide : une ouverture, touche prise ; F1 sans page, Entree, Espace, Echap : rien ; ecarts : $(if ($bad5.Count) { $bad5 -join ' ; ' } else { 'aucun' })"

'--- AI6 : fenetres de la table par motif'
$with = @(); $without = 0; $bad6 = @()
foreach ($m in $asts.Keys) {
    foreach ($c in $asts[$m].FindAll({ param($x) $x -is $tCmd -and $x.GetCommandName() -ceq 'Show-AppConfirm' }, $true)) {
        $ix = -1; for ($i = 0; $i -lt $c.CommandElements.Count; $i++) { if ($c.CommandElements[$i] -is $tPar -and $c.CommandElements[$i].ParameterName -ceq 'HelpPage') { $ix = $i } }
        if ($ix -lt 0) { if ($m -ceq $m143) { $without++ }; continue }
        $v = $c.CommandElements[$ix + 1]; $with += $m
        if ($m -cne $m143 -or $v -isnot $tStr -or [string]$v.Value -cne 'Table-par-motif') { $bad6 += "$m, ligne $($c.Extent.StartLineNumber) : $($v.Extent.Text)" }
    }
}
Chk 'AI6' ($with.Count -eq 7 -and $without -eq 0 -and $bad6.Count -eq 0) "appels de Show-AppConfirm avec une page d aide : $($with.Count) (7 attendus, tous dans 143) ; dans 143 sans page : $without ; ecarts : $(if ($bad6.Count) { $bad6 -join ' ; ' } else { 'aucun' })"

'--- AI7 : Show-AppConfirm'
$fAc = $fnText['Show-AppConfirm']; $acc = 0; $kp = 0; $kpOut = 0; $wire = 0
foreach ($a in $fAc.FindAll({ param($x) $x -is $tAsg -and $x.Left -is $tMem -and $x.Left.Member -is $tStr }, $true)) {
    $n = [string]$a.Left.Member.Value
    if ($n -ceq 'AcceptButton') { $acc++ }
    if ($n -ceq 'KeyPreview') {
        $kp++; $p = $a.Parent; while ($p -and $p -isnot $tIf) { $p = $p.Parent }
        if (-not $p -or $p.Clauses[0].Item1.Extent.Text -cne '$HelpPage') { $kpOut++ } elseif ($p.Extent.Text.Contains('$dlg.Add_KeyDown({ Invoke-ConfirmHelp $_ })')) { $wire++ }
    }
}
Chk 'AI7' ($acc -eq 0 -and $kp -eq 1 -and $kpOut -eq 0 -and $wire -eq 1 -and $fAc.Extent.Text.Contains('Help = $HelpPage }')) "aucun AcceptButton ($acc) ; touches ecoutees une fois ($kp), seulement avec une page d aide (hors condition : $kpOut), par Invoke-ConfirmHelp ($wire)"

'--- AI8 : champ « Positionner »'
$bad8 = @()
$script:I18n = @{}
foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '01*-i18n*.ps1' -File | Sort-Object Name)) { . $f.FullName }
function T([string]$s) { return $s }
$st8 = @($asts['530-ui-onglets-techniques.ps1'].EndBlock.Statements | ForEach-Object { $_.Extent.Text } | Where-Object { $_.StartsWith('$numSeek') -or $_.StartsWith('$tip.SetToolTip($numSeek,') })
$gen8 = Join-Path $here 'gen-ai-positionner.ps1'
[System.IO.File]::WriteAllText($gen8, ($st8 -join "`r`n") + "`r`n", (New-Object System.Text.UTF8Encoding($true)))
$xT = 300; $tip = New-Object System.Windows.Forms.ToolTip
. $gen8
$k8 = [string]$tip.GetToolTip($numSeek); $old8 = 'Cylindre cible. Valeurs négatives possibles sur lecteur flippy.'
if ([int]$numSeek.Minimum -ne 0 -or [int]$numSeek.Maximum -ne 83) { $bad8 += "bornes $($numSeek.Minimum) a $($numSeek.Maximum)" }
if ($k8 -cne 'Cylindre où placer la tête, de 0 à 83.') { $bad8 += "infobulle « $k8 »" }
if ([string]$script:I18n['Cylindre où placer la tête, de 0 à 83.'] -cne 'Cylinder to move the head to, from 0 to 83.') { $bad8 += 'infobulle non traduite' }
if ($script:I18n.ContainsKey($old8)) { $bad8 += 'ancienne infobulle encore traduite' }
foreach ($v in @(@(-3, '0'), @(0, '0'), @(40, '40'), @(83, '83'), @(84, '83'), @(85, '83'))) {
    $numSeek.Value = 1; Set-Num $numSeek $v[0]
    if ("$($numSeek.Value)" -cne $v[1]) { $bad8 += "valeur enregistree $($v[0]) : $($numSeek.Value) au lieu de $($v[1])" }
}
Chk 'AI8' ($st8.Count -ge 5 -and $bad8.Count -eq 0) "champ de $($numSeek.Minimum) a $($numSeek.Maximum), infobulle « $k8 » ; valeurs enregistrees -3, 0, 40, 83, 84 et 85 ; ecarts : $(if ($bad8.Count) { $bad8 -join ' ; ' } else { 'aucun' })"
$numSeek.Dispose(); $tip.Dispose()

'--- AI9 : F1 dans la vraie Show-AppConfirm'
$bad9 = @(); $keys9 = 0; $script:ConfirmDlg = $null
$tx9 = $fnText['Show-AppConfirm'].Extent.Text.Replace('$dlg.ShowDialog($form)', '(Invoke-AiDialog $dlg)').Replace('$dlg.ShowDialog()', '(Invoke-AiDialog $dlg)')
$more9 = @($asts[$m100].FindAll({ param($x) $x -is $tFn -and @('Set-ConfirmGo', 'Get-ConfirmShort') -ccontains $x.Name }, $false) | ForEach-Object { $_.Extent.Text })
# Jamais de fenetre : sans le remplacement attendu, la fonction n est pas appelee
if ($tx9.Contains('ShowDialog(') -or -not $tx9.Contains('(Invoke-AiDialog $dlg)') -or $more9.Count -ne 2) { $bad9 += 'Show-AppConfirm non preparee' } else {
    $gen9 = Join-Path $here 'gen-ai-confirmation.ps1'
    [System.IO.File]::WriteAllText($gen9, ((@($more9) + $tx9) -join "`r`n") + "`r`n", (New-Object System.Text.UTF8Encoding($true)))
    . $gen9
    # Pictogramme, style des boutons et ajustement a l ecran : sans effet sur les touches
    function New-ConfirmPicto([string]$kind) { return (New-Object System.Drawing.Bitmap(4, 4)) }
    function Set-Btn($b, [string]$glyph, [string]$style) { }
    function Set-CleanDlgFit($d, $area) { return $false }
    $on9 = [System.Windows.Forms.Control].GetMethod('OnKeyDown', [System.Reflection.BindingFlags]'NonPublic, Instance')
    function Send-AiKey($d, [string]$k, [string]$page) {
        # Vrai evenement KeyDown de la fenetre ; $page : page attendue, vide : rien
        $script:Keys9++; $script:Urls = @(); $e = [System.Windows.Forms.KeyEventArgs]::new([System.Windows.Forms.Keys]$k)
        [void]$on9.Invoke($d, @(, $e))
        $w = $(if ($page) { $script:WikiBase + $page } else { '' })
        if (($script:Urls -join ' ') -cne $w -or $e.Handled -ne [bool]$page) { $script:Bad9 += "$($d.Text), $k : ouvert « $($script:Urls -join ' ') », touche prise $($e.Handled)" }
        if ($d.DialogResult -ne [System.Windows.Forms.DialogResult]::None) { $script:Bad9 += "$($d.Text), $k : fenetre fermee" }
    }
    function Invoke-AiDialog($d) {
        # A la place de ShowDialog : la « mere » ouvre deux autres fenetres et retrouve sa page apres chacune
        $p = $(if ($d.Text -ceq 'sans page') { '' } elseif ($d.Text -ceq 'autre page') { 'Home' } else { 'Table-par-motif' })
        foreach ($k in 'F1', 'Enter', 'Space') { Send-AiKey $d $k $(if ($k -ceq 'F1') { $p } else { '' }) }
        if ($d.Text -ceq 'mere') {
            [void](Show-AppConfirm -Title 'sans page' -Heading 'Titre' -Text 'Texte'); Send-AiKey $d 'F1' $p
            [void](Show-AppConfirm -Title 'autre page' -Heading 'Titre' -Text 'Texte' -HelpPage 'Home'); Send-AiKey $d 'F1' $p
        }
        return [System.Windows.Forms.DialogResult]::Cancel
    }
    $form = New-Object System.Windows.Forms.Form; $form.Font = New-Object System.Drawing.Font('Segoe UI', 9.75)
    $bold = New-Object System.Drawing.Font('Segoe UI', 9.75, [System.Drawing.FontStyle]::Bold); $script:BtnFont = $form.Font; $script:BtnFontBold = $bold
    $c9 = [System.Drawing.Color]::Navy; $script:Theme = @{ Danger = $c9; Accent = $c9; Accent2 = $c9; Warn = $c9 }
    $r9 = Show-AppConfirm -Title 'mere' -Heading 'Titre' -Text 'Texte' -Check 'Case' -AltText 'Autre' -HelpPage 'Table-par-motif'
    if ($r9 -isnot [bool] -or $r9 -or [string]$script:ConfirmChoice -cne 'close') { $bad9 += "reponse « $r9 », choix « $($script:ConfirmChoice) »" }
    if ($null -ne $script:ConfirmDlg) { $bad9 += 'fenetre encore notee apres la fermeture' }
    $form.Dispose(); $bold.Dispose()
}
Chk 'AI9' ($keys9 -eq 11 -and $bad9.Count -eq 0) "$keys9 touches (11 attendues) dans trois fenetres : F1 ouvre la page de la fenetre, qui attend toujours ; Entree, Espace et F1 sans page : rien ; page de la premiere rendue apres chaque autre ; ecarts : $(if ($bad9.Count) { $bad9 -join ' ; ' } else { 'aucun' })"

$nk = if ($script:Fail) { ' ; non conformes : ' + (@($script:FailIds) -join ', ') } else { '' }
"=== bilan logic-aide-en-ligne : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$nk ; $([int]$sw.Elapsed.TotalSeconds) s"
if ($script:Fail) { exit 1 }
exit 0
