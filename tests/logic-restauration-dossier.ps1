param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci)
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.15 rc2 (D4) : dossier des restaurations. Jusqu a la 12.15 rc1, le dossier par defaut resolu (Documents du compte
# Windows) etait reecrit dans le champ apres la confirmation, puis enregistre en chemin complet dans la configuration,
# partagee entre postes. Correctif de vie privee : le champ garde ce que l utilisateur a tape ; vide = dossier par defaut de
# ce poste ; une ancienne valeur par defaut est videe au chargement.
#  RD1 vraie Get-RestoreFolderLoaded (300), chemins fabriques : dossier par defaut de ce poste, defaut d un autre compte,
#      variante anglaise, casse et barre finale, dossier choisi, sous-dossier du defaut, vide ; drapeau de la migration ;
#  RD2 instructions reelles de Start-Restore apres la confirmation : ligne de journal une fois apres une migration, champ
#      jamais reecrit, drapeau remis a faux ;
#  RD3 (statique) Start-Restore n ecrit plus le champ ; Load-Config passe la valeur relue par Get-RestoreFolderLoaded ;
#      Save-Config enregistre le champ tel quel ; infobulle du champ en francais et en anglais ;
#  RD4 (12.16) instructions reelles de Start-Restore qui creent le dossier : absent : cree, une ligne avec son chemin ; deja la :
#      rien ; impossible a creer (un fichier porte ce nom, caractere interdit) : aucune ligne, message garde.
# Aucun gw, aucune fenetre, aucune configuration reelle ; chemins du test inventes (compte « testeur »).
function Chk([string]$id, [bool]$ok, [string]$d) {
    $script:NChk++
    $v = 'conforme'; if (-not $ok) { $script:Fail++; $script:FailIds += $id; $v = 'NON CONFORME' }
    '{0,-8} {1,-12} {2}' -f $id, $v, $d
}
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
$here = Get-TestWorkDir $MyInvocation.MyCommand.Path $Work
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$script:NChk = 0; $script:Fail = 0; $script:FailIds = @()
$mods = Join-Path $Wt 'src\modules'
$tFn = [System.Management.Automation.Language.FunctionDefinitionAst]
$tIf = [System.Management.Automation.Language.IfStatementAst]
function Get-RdAst([string]$name) {
    $tk = $null; $er = $null
    $a = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $mods $name), [ref]$tk, [ref]$er)
    if (@($er).Count) { throw "erreurs de syntaxe dans $name : $(@($er)[0].Message)" }
    return $a
}
$fns = @{}
foreach ($m in '120-fn-configuration.ps1', '300-fn-restauration.ps1') { foreach ($fd in (Get-RdAst $m).FindAll({ param($x) $x -is $tFn }, $false)) { $fns[$fd.Name] = $fd } }
foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '01*-i18n*.ps1' | Sort-Object Name)) { . $f.FullName }
$script:Lang = 'fr'
# Start-Restore : de la confirmation (Show-AppConfirm) a la surcharge d operation (Exit-OpOverride), recopie telle quelle
$srSt = @($fns['Start-Restore'].Body.EndBlock.Statements)
$i0 = -1; $i1 = -1
for ($i = 0; $i -lt $srSt.Count; $i++) {
    if ($i0 -lt 0 -and $srSt[$i] -is $tIf -and $srSt[$i].Extent.Text.Contains('Show-AppConfirm @cq')) { $i0 = $i }
    elseif ($i0 -ge 0 -and $i1 -lt 0 -and $srSt[$i].Extent.Text.Contains('Exit-OpOverride')) { $i1 = $i }
}
if ($i0 -lt 0 -or $i1 -le $i0 + 1) { throw "instructions de Start-Restore apres la confirmation introuvables ($i0, $i1)" }
$after = (@($srSt[($i0 + 1)..($i1 - 1)] | ForEach-Object { $_.Extent.Text }) -join "`r`n")
$gen = Join-Path $here 'gen-dossier.ps1'
[System.IO.File]::WriteAllText($gen, ($fns['Get-RestoreDefaultDir'].Extent.Text + "`r`n" + $fns['Get-RestoreFolderLoaded'].Extent.Text + "`r`n" +
    "function Invoke-AfterConfirm([string]`$dir) {`r`n" + $after + "`r`n}`r`n"), (New-Object System.Text.UTF8Encoding($true)))
. $gen
$script:RLog = New-Object System.Collections.Generic.List[string]
function Append-Log([string]$text) { $script:RLog.Add($text) }

# Chemins fabriques (lettre de lecteur et « Users » assembles : aucun chemin de poste dans la source)
$cU = 'C' + ':\' + 'Us' + 'ers'; $eU = 'E' + ':\' + 'Us' + 'ers'
$cases = [ordered]@{
    'defaut de ce poste'            = @((Get-RestoreDefaultDir), '', $true)
    'defaut d un autre compte'      = @("$cU\testeur\Documents\Greaseweazle Studio\Restaurations", '', $true)
    'OneDrive d un autre poste'     = @("$eU\autre\OneDrive - Exemple\Documents\Greaseweazle Studio\Restaurations", '', $true)
    'variante anglaise'             = @("$cU\testeur\Documents\Greaseweazle Studio\Restorations", '', $true)
    'casse et barre finale'         = @("$cU\Testeur\documents\greaseweazle studio\RESTAURATIONS\", '', $true)
    'dossier choisi'                = @('D:\Disquettes', 'D:\Disquettes', $false)
    'sous-dossier du defaut'        = @("$cU\testeur\Documents\Greaseweazle Studio\Restaurations\Sous", "$cU\testeur\Documents\Greaseweazle Studio\Restaurations\Sous", $false)
    'meme nom hors d un profil'     = @('D:\Greaseweazle Studio\Restaurations', 'D:\Greaseweazle Studio\Restaurations', $false)
    'OneDrive simple'               = @("$cU\testeur\OneDrive\Documents\Greaseweazle Studio\Restaurations", '', $true)
    'meme nom sur le Bureau'        = @("$cU\testeur\Desktop\Greaseweazle Studio\Restaurations", "$cU\testeur\Desktop\Greaseweazle Studio\Restaurations", $false)   # 12.15 : choisi, jamais le dossier par defaut
    'sous un dossier de Documents'  = @("$cU\testeur\Documents\Copies\Greaseweazle Studio\Restaurations", "$cU\testeur\Documents\Copies\Greaseweazle Studio\Restaurations", $false)
    'vide'                          = @('', '', $false)
    'espaces'                       = @('   ', '', $false)
}
$rd1Bad = @()
foreach ($k in $cases.Keys) {
    $script:RsDirMigrated = $false
    $r = Get-RestoreFolderLoaded ([string]$cases[$k][0])
    if ($r -cne [string]$cases[$k][1] -or [bool]$script:RsDirMigrated -ne [bool]$cases[$k][2]) { $rd1Bad += "$k (« $r », $($script:RsDirMigrated))" }
}
Chk 'RD1' ($rd1Bad.Count -eq 0) "Get-RestoreFolderLoaded sur $($cases.Count) valeurs ($(@($cases.Keys) -join ', ')) : ancienne valeur par defaut videe et drapeau pose, choix de l utilisateur garde ; ecarts : $(if ($rd1Bad.Count) { $rd1Bad -join ' ; ' } else { 'aucun' })"

$txtRsDir = [pscustomobject]@{ Text = '' }
$dirT = "$cU\testeur\Documents\Greaseweazle Studio\Restaurations"
$script:RsDirMigrated = $true; $script:RLog.Clear()
Invoke-AfterConfirm $dirT; $l1 = @($script:RLog); $f1 = $script:RsDirMigrated; $t1 = $txtRsDir.Text
Invoke-AfterConfirm $dirT; $l2 = @($script:RLog)
$txtRsDir.Text = 'D:\Disquettes'; $script:RsDirMigrated = $true; $script:RLog.Clear()
Invoke-AfterConfirm 'D:\Disquettes'; $l3 = @($script:RLog); $t3 = $txtRsDir.Text
$expL = "Restauration : dossier des restaurations par défaut de ce poste ($dirT) ; le chemin complet n'est plus enregistré dans la configuration partagée."
Chk 'RD2' ($l1.Count -eq 1 -and $l1[0] -ceq $expL -and -not $f1 -and $t1 -ceq '' -and $l2.Count -eq 1 -and $l3.Count -eq 0 -and $t3 -ceq 'D:\Disquettes' -and -not $script:RsDirMigrated) "apres une migration, champ vide : une ligne « $(if ($l1.Count) { $l1[0].Substring(0, 60) } else { '' })... », champ toujours vide ; restauration suivante : aucune nouvelle ligne ; dossier choisi : aucune ligne, champ inchange"

$sr = [string]$fns['Start-Restore'].Extent.Text; $lc = [string]$fns['Load-Config'].Extent.Text; $sc = [string]$fns['Save-Config'].Extent.Text
$s540 = [System.IO.File]::ReadAllText((Join-Path $mods '540-ui-accueil-restauration-barre.ps1'), [System.Text.Encoding]::UTF8)
$kTip = "Dossier où sont enregistrés la lecture de l'original, la relecture de la copie et le rapport de restauration. Vide : dossier « Restaurations » dans les Documents de ce poste. Un autre dossier choisi ici est enregistré tel quel dans la configuration ; le dossier par défaut n'y est pas gardé."
$script:Lang = 'en'; $tipEn = T $kTip; $script:Lang = 'fr'
Chk 'RD3' (-not ($sr -match '\$txtRsDir\.Text\s*=') -and $lc.Contains("`$txtRsDir.Text = Get-RestoreFolderLoaded ([string](Get-Cfg `$rs 'folder' ''))") -and $sc.Contains('restore  = @{ folder = $txtRsDir.Text }') -and $s540.Contains('(T "' + $kTip.Replace('"', '`"') + '")') -and $tipEn -cne $kTip -and $tipEn.Contains('Empty:')) "Start-Restore n ecrit plus le champ ; Load-Config : valeur relue par Get-RestoreFolderLoaded ; Save-Config : champ tel quel ; infobulle (540) et sa traduction"

# RD4 : de l instruction qui suit GetFullPath a celle qui precede Get-SafeFileName, recopiees telles quelles
$j0 = -1; $j1 = -1
for ($i = 0; $i -lt $srSt.Count; $i++) {
    if ($j0 -lt 0 -and $srSt[$i].Extent.Text.Contains('GetFullPath($dir)')) { $j0 = $i }
    elseif ($j0 -ge 0 -and $j1 -lt 0 -and $srSt[$i].Extent.Text.Contains('Get-SafeFileName')) { $j1 = $i }
}
if ($j0 -lt 0 -or $j1 -le $j0 + 1) { throw "instructions de Start-Restore qui creent le dossier introuvables ($j0, $j1)" }
$mk = (@($srSt[($j0 + 1)..($j1 - 1)] | ForEach-Object { $_.Extent.Text }) -join "`r`n")
$gen4 = Join-Path $here 'gen-dossier-cree.ps1'
[System.IO.File]::WriteAllText($gen4, ("function Invoke-MakeDir([string]`$dir) {`r`n" + $mk + "`r`n    `$script:RdNext++`r`n}`r`n"), (New-Object System.Text.UTF8Encoding($true)))
. $gen4
function Show-AppMessage([string]$text, [string]$title, [string]$buttons = 'OK', [string]$icon = 'Information') { $script:RMsg.Add($text); return 'OK' }
$script:RMsg = New-Object System.Collections.Generic.List[string]
$root4 = Join-Path $here 'rd4'; if (Test-Path -LiteralPath $root4) { Remove-Item -LiteralPath $root4 -Recurse -Force }
[void](New-Item -ItemType Directory -Path $root4 -Force)
$new4 = Join-Path $root4 'neuf\sous'; $acc4 = Join-Path $root4 'Mes copies été'; $busy4 = Join-Path $root4 'fichier'; $en4 = Join-Path $root4 'anglais'
[System.IO.File]::WriteAllText($busy4, 'x')
$rd4Bad = @()
# D : dossier demande ; L : ligne attendue ('' : aucune) ; M : messages ; la suite de Start-Restore n a lieu que sans message.
# M = -1 : non juge : New-Item -Force ne dit rien quand un fichier porte ce nom (comme avant la 12.16) ; aucune ligne ne doit mentir
foreach ($c in @(@{ N = 'absent, deux niveaux'; D = $new4; L = "Restauration : dossier de sauvegarde créé : $new4"; M = 0 }, @{ N = 'le meme, deja la'; D = $new4; L = ''; M = 0 },
                 @{ N = 'un fichier porte ce nom'; D = $busy4; L = ''; M = -1 }, @{ N = 'espaces et accents'; D = $acc4; L = "Restauration : dossier de sauvegarde créé : $acc4"; M = 0 },
                 @{ N = 'caractere interdit'; D = "$root4\a|b"; L = ''; M = 1 }, @{ N = 'anglais'; D = $en4; L = "Restore: backup folder created: $en4"; M = 0; Lang = 'en' })) {
    $script:RLog.Clear(); $script:RMsg.Clear(); $script:RdNext = 0; $er4 = ''
    $script:Lang = $(if ($c.Lang) { $c.Lang } else { 'fr' })
    try { Invoke-MakeDir $c.D } catch { $er4 = 'erreur non rattrapee' }
    $script:Lang = 'fr'
    $there = [System.IO.Directory]::Exists($c.D)
    if ($er4 -or ($script:RLog -join '|') -cne $c.L -or ($c.M -ge 0 -and ($script:RMsg.Count -ne $c.M -or $script:RdNext -ne 1 - $c.M)) -or $there -ne ($c.M -eq 0)) { $rd4Bad += "$($c.N) : $er4 « $($script:RLog -join '|') », $($script:RMsg.Count) message(s), dossier $there" }
}
Remove-Item -LiteralPath $root4 -Recurse -Force
Chk 'RD4' ($rd4Bad.Count -eq 0) "dossier de sauvegarde absent : cree, et dit au journal avec son chemin ; deja la : aucune ligne ; impossible a creer : message seul ; anglais ; ecarts : $(if ($rd4Bad.Count) { $rd4Bad -join ' ; ' } else { 'aucun' })"

$nk = if ($script:Fail) { " ; non conformes : $($script:FailIds -join ', ')" } else { '' }
"=== bilan logic-restauration-dossier : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$nk ; $([int]$sw.Elapsed.TotalSeconds) s"
if ($script:Fail) { exit 1 }
