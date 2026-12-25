param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci)
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.12 : verification du contenu par l application (170, 140, 040) : etape 1 (constat, rc2) et etape 2 (rc9 : la
# comparaison decide pour les pistes sures, et remplace la verification de gw quand toutes les pistes ecrites le sont).
#  K1 a K9  Compare-TrackContent sur des tours synthetiques (int[] en ns) : meme contenu a une autre vitesse et avec de la
#           gigue ; un intervalle change ; une transition perdue ; autre contenu ; erreur de lecture d un seul tour ;
#           ajout dans une zone de remplissage (vu dans un seul sens) ; ecarts de la zone de l index ignores ; cas non
#           comparables ; limite connue (transition perdue dans un remplissage uniforme, en debut de bloc).
#  A1       Get-ContentRefArgs : arguments de gw convert, --format et --diskdefs repris ; cas ou la comparaison ne
#           s applique pas.
#  S1       Start-ContentRef : gw introuvable, aucune exception, raison gardee ; rien quand la comparaison ne s applique pas.
#  C1 a C3  Add-ContentCheck et Get-ContentCheckText sur de vrais fichiers SCP ecrits par le test : piste identique,
#           piste differente, piste absente de la reference, piste reecrite relue a la passe suivante, reference
#           indisponible (code retour, attente depassee, fichier absent), second tour de la reference.
#  C4       12.15 rc3 : image en flux (aucune piste sure, simple constat) : intervalle relu juste hors de sa classe sans
#           difference, vraie autre classe vue ; image avec des pistes sures : comparaison inchangee.
#  W1       cablage (statique) : la reference est lancee avant les relectures, hors de Start-Gw et de la chaine ; les
#           fonctions ajoutees n ecrivent ni l etat des pistes, ni les pistes faibles, ni la file des commandes.
#  G1       Test-RefIndexGap : blanc de chaque cote de l index sur le tour de reference.
#  G2       Get-ContentSureKeys : image ADF (format AmigaDOS de gw seulement) ; IPF factice ecrit par le test, avec ses
#           descripteurs de blocs : piste ordinaire dont l index tombe dans le blanc de piste, et les cas ecartes
#           (protection, nombre de blocs, piste longue, donnees trop pres de l index d un cote ou de l autre, blanc de
#           piste inconnu, piste vide) ; autres images, --format, --diskdefs.
#  P1       12.13 rc7 : Get-IpfProtectedKeys (pistes d un IPF de densite autre que 2, quels que soient longueur et nombre
#           de blocs ; autres images, IPF illisible) et Set-WriteIpfIgnore (Rep.Ignore complete par une copie, Rep.IpfProt ;
#           rien pour une autre image ou un IPF sans piste protegee).
#  P2       12.13 (version finale) : Get-ContentCheckText sans les pistes protegees d un IPF (Rep.IpfProt) : ni
#           comparees, ni differentes, ni non comparees, leur nombre a part ; temoin sans Rep.IpfProt.
#  G3       Get-WriteContentPlan : la verification du contenu remplace celle de gw pour l ecriture lente avec le
#           controle dont toutes les pistes retenues sont sures ; chaque condition qui l empeche.
#  D1 a D4  Set-ContentVerdicts, Get-ContentVerdict, Get-ContentCheckText et Set-ContentOff sur de vrais fichiers SCP :
#           piste sure differente = critique ; piste reecrite relue identique ; piste sure que le flux ne confirme pas ;
#           ecriture sans la verification de gw dont la comparaison fait defaut (pistes non comparees, reference non
#           obtenue) : erreur du verdict, verification de gw gardee ensuite ; erreur de gw ; piste que le controle ne
#           compte pas.
#  D7, D8   ecriture sans la verification de gw sans comparaison lancee : erreur, verification de gw gardee ensuite ;
#           arret du controle avec des pistes encore differentes : dit au journal (vraie Stop-WriteCheck).
#  D5, D6   rc10 : la comparaison decide seule (un accord de gw de la rc9, Rep.GwOk, ne change plus rien : la piste
#           differente est illisible) ; plus de la moitie des pistes differentes sous garde-fou : verdict propre, la
#           comparaison ne decide plus pour l image ensuite.
#  G4       rc10 : plus de passe confiee a la verification de gw (Get-GwVerifyBase, Rep.GwOk, PassGw, GwRetries retires).
#  G5       rc10 : facteur extrapole de la 4e passe de la mesure sur l image, au journal (Format-ContentKGuess).
#  W2       cablage de l etape 2 (statique) : ordre dans Invoke-WriteCheckAnalysis, verdict, arret du controle, passe
#           interrompue, lancement de la reference des le clic.
# Fonctions reelles extraites par l arbre syntaxique, bloc C# ScpStats de 030 copie tel quel ; aucun gw, aucune fenetre.
# Non couvert ici : gw convert lui-meme et la relecture d une vraie disquette (essais sur materiel) ; le deroulement des
# passes de reecriture d une piste differente (logic-ecriture-verification, V7c).
function Chk([string]$id, [bool]$ok, [string]$d) {
    $script:NChk++
    $v = 'conforme'; if (-not $ok) { $script:Fail++; $script:FailIds += $id; $v = 'NON CONFORME' }
    '{0,-8} {1,-12} {2}' -f $id, $v, $d
}
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
Set-TestCulture
$here = Get-TestWorkDir $MyInvocation.MyCommand.Path $Work
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$mods = Join-Path $Wt 'src\modules'
$script:NChk = 0; $script:Fail = 0; $script:FailIds = @()
$tFn = [System.Management.Automation.Language.FunctionDefinitionAst]
$tCmd = [System.Management.Automation.Language.CommandAst]
function Get-CcAst([string]$path) {
    $tk = $null; $er = $null
    $a = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tk, [ref]$er)
    if (@($er).Count) { throw "erreurs de syntaxe dans $path : $(@($er)[0].Message)" }
    return $a
}
foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '01*-i18n*.ps1' | Sort-Object Name)) { . $f.FullName }
$script:Lang = 'fr'
$all = @{}
foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '*.ps1' -File | Where-Object { $_.Name -match '^[1-4]\d\d-fn-' } | Sort-Object Name)) {
    foreach ($fd in (Get-CcAst $f.FullName).FindAll({ param($x) $x -is $tFn }, $false)) { $all[$fd.Name] = $fd }
}
$new = @('Get-ContentRefArgs', 'Start-ContentRef', 'Get-ContentRef', 'Get-FluxTrimmed', 'Compare-TrackContent', 'Add-ContentCheck', 'Get-ContentCheckText',
         'Compare-ContentRefs', 'Get-SnappedFlux', 'Test-SnapPlace',   # 12.15 rc3 : constat d une image en flux
         'Get-IpfZoneDiffs')   # 12.15 rc3 (P8) : zones d une piste protegee, constat seul (W1 ; testee par logic-restauration-zones, P)
# rc9 (etape 2) : fonctions ajoutees, et celles qu elles lisent (images, champ Pistes)
$new2 = @('Get-ContentGapWindows', 'Get-FluxIndexAt', 'Get-FluxSegments',   # 12.13 : blanc de piste d un IPF (serie R)
          'Test-ContentRefApplies', 'Get-ContentSureKeys', 'Test-RefIndexGap', 'Test-ContentOff', 'Set-ContentOff', 'Get-ContentDiffCounts', 'Set-ContentVerdicts', 'Get-ContentVerdict', 'Get-WriteContentPlan',
          'Get-IpfProtectedKeys', 'Set-WriteIpfIgnore')   # 12.13 rc7 : pistes protegees d un IPF (serie P)
$load = @($new + $new2 + @('Read-ScpTrackRevs', 'Get-ScpRevTable', 'Get-TSpecExtras', 'Get-TrackKeyOrder', 'Sort-TrackKeys', 'Format-TrackList', 'Format-CylList', 'Add-UiTiming',
                           'Get-ImageTrackSet', 'Get-ImageCylinders', 'Get-IpfTrackInfo', 'Get-BE32', 'Get-TSpecSelection', 'Get-TSpecHeads', 'Test-TSpecKey'))
$miss = @($load | Where-Object { -not $all.ContainsKey($_) })
if ($miss.Count) { throw "fonctions introuvables : $($miss -join ', ')" }
$cs = @((Get-CcAst (Join-Path $mods '030-csharp.ps1')).FindAll({ param($x) $x -is $tCmd -and $x.GetCommandName() -eq 'Add-Type' -and $x.Extent.Text -like '*class ScpStats*' }, $true))
if ($cs.Count -ne 1) { throw "statement Add-Type ScpStats : $($cs.Count)" }
$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine($cs[0].Extent.Text)
foreach ($n in $load) { [void]$sb.AppendLine($all[$n].Extent.Text); [void]$sb.AppendLine('') }
foreach ($st in (Get-CcAst (Join-Path $mods '040-etat-formats.ps1')).EndBlock.Statements) {
    if ($st -is [System.Management.Automation.Language.AssignmentStatementAst] -and ($st.Left.Extent.Text -like '$script:ContentCheck*' -or $st.Left.Extent.Text -like '$script:ContentSplice*' -or $st.Left.Extent.Text -like '$script:ContentSure*' -or $st.Left.Extent.Text -ceq '$script:ContentOff')) { [void]$sb.AppendLine($st.Extent.Text) }
}
$gen = Join-Path $here 'gen-controle-contenu.ps1'
[System.IO.File]::WriteAllText($gen, $sb.ToString(), (New-Object System.Text.UTF8Encoding($true)))
$script:RLog = New-Object System.Collections.Generic.List[string]
function Append-Log([string]$text, $raw = $false) { $script:RLog.Add($text) }
$chkTime = $null
. $gen
$inv = [System.Globalization.CultureInfo]::InvariantCulture
$cell = 2000.0
$rnd = New-Object System.Random(20261127)

# --- tours synthetiques ---------------------------------------------------------------------------------------------------
function New-CcClasses([int]$n) {
    # classes 2 / 3 / 4 (50 / 35 / 15 %) ; une zone de remplissage (classe 2) de 3 000 intervalles a partir de 16 000
    $c = New-Object 'int[]' $n
    for ($i = 0; $i -lt $n; $i++) { $u = $rnd.NextDouble(); $c[$i] = if ($u -lt 0.50) { 2 } elseif ($u -lt 0.85) { 3 } else { 4 } }
    for ($i = 16000; $i -lt 19000; $i++) { $c[$i] = 2 }
    return , $c
}
function ConvertTo-CcRev([int[]]$cls, [double]$speed = 1.0, [int]$jit = 0) {
    # @{ Flux ; DurNs } : intervalles de $cls a la cellule de 2 000 ns x $speed, gigue uniforme de +/- $jit ns
    $f = New-Object 'int[]' $cls.Length; [double]$t = 0
    for ($i = 0; $i -lt $cls.Length; $i++) { $f[$i] = [int]($cls[$i] * $cell * $speed) + $rnd.Next(-$jit, $jit + 1); $t += $f[$i] }
    return @{ Flux = $f; DurNs = $t }
}
function New-CcRevs($a, $b = $null, $c = $null) {
    $l = New-Object 'System.Collections.Generic.List[object]'
    foreach ($x in @($a, $b, $c)) { if ($null -ne $x) { $l.Add($x) } }
    return , $l
}
function Get-CcText($r) { if ($null -eq $r) { return 'rien' }; return "$($r.AB)/$($r.BA)/$($r.Miss)" }
$zone = [double]$script:ContentCheckZoneNs
$n = 46000
$cls = New-CcClasses $n
$ref = ConvertTo-CcRev $cls

'--- K. comparaison d une piste a son tour de reference'
$r1 = Compare-TrackContent $ref (New-CcRevs (ConvertTo-CcRev $cls 1.012 200) (ConvertTo-CcRev $cls 1.012 200) (ConvertTo-CcRev $cls 1.011 200)) ($cell * 1.012) $zone
Chk 'K1' ($r1 -and $r1.Miss -eq 0 -and $r1.Blocks -gt 1300) "meme contenu, vitesse +1,2 %, gigue de +/- 200 ns, trois tours : $(Get-CcText $r1) bloc(s) absent(s) (reference vers relu / relu vers reference / piste), $($r1.Blocks) blocs"

$c2 = [int[]]$cls.Clone(); $c2[30010] = if ($c2[30010] -eq 4) { 2 } else { 4 }
$r2 = Compare-TrackContent $ref (New-CcRevs (ConvertTo-CcRev $c2 1.012 200) (ConvertTo-CcRev $c2 1.012 200) (ConvertTo-CcRev $c2 1.012 200)) ($cell * 1.012) $zone
Chk 'K2' ($r2 -and $r2.AB -ge 1 -and $r2.BA -ge 1 -and $r2.Miss -le 2) "un intervalle change au milieu des donnees, sur les trois tours : $(Get-CcText $r2)"

$l3 = New-Object 'System.Collections.Generic.List[int]'
for ($i = 0; $i -lt $n; $i++) { if ($i -eq 30010) { $l3.Add([math]::Min(5, $cls[$i] + $cls[$i + 1])); $i++ } else { $l3.Add($cls[$i]) } }
$c3 = [int[]]$l3.ToArray()
$r3 = Compare-TrackContent $ref (New-CcRevs (ConvertTo-CcRev $c3 1.012 200) (ConvertTo-CcRev $c3 1.012 200) (ConvertTo-CcRev $c3 1.012 200)) ($cell * 1.012) $zone
Chk 'K3' ($r3 -and $r3.Miss -ge 1 -and $r3.Miss -le 3) "une transition perdue (la suite du tour est decalee d un intervalle, le suivi du decalage reprend) : $(Get-CcText $r3)"

$other = New-CcClasses $n
$r4 = Compare-TrackContent $ref (New-CcRevs (ConvertTo-CcRev $other 1.0 100) (ConvertTo-CcRev $other 1.0 100)) $cell $zone
Chk 'K4' ($r4 -and $r4.Miss -gt 0.8 * $r4.Blocks) "autre contenu : $(Get-CcText $r4) sur $($r4.Blocks) blocs"

$r5a = Compare-TrackContent $ref (New-CcRevs (ConvertTo-CcRev $c2 1.0 100) (ConvertTo-CcRev $cls 1.0 100) (ConvertTo-CcRev $cls 1.0 100)) $cell $zone
$r5b = Compare-TrackContent $ref (New-CcRevs (ConvertTo-CcRev $c2 1.0 100)) $cell $zone
Chk 'K5' ($r5a -and $r5a.Miss -eq 0 -and $r5b -and $r5b.Miss -ge 1) "erreur de lecture sur un seul des trois tours : $(Get-CcText $r5a) (le plus petit compte des tours) ; meme erreur sur l unique tour relu : $(Get-CcText $r5b)"

$c6 = [int[]]$cls.Clone(); foreach ($i in 17000..17063) { $c6[$i] = if ($i % 2) { 3 } else { 4 } }
$r6 = Compare-TrackContent $ref (New-CcRevs (ConvertTo-CcRev $c6 1.0 100) (ConvertTo-CcRev $c6 1.0 100)) $cell $zone
Chk 'K6' ($r6 -and $r6.BA -ge 1 -and $r6.Miss -ge 1) "64 intervalles ecrits dans la zone de remplissage de la reference : $(Get-CcText $r6) (le sens relu vers reference le voit)"

# zone de l index : 1 ms a chaque bout = 500 cellules, soit environ 190 intervalles de ce tour ; ecarts dans les 100 premiers
# et les 100 derniers intervalles
$c7 = [int[]]$cls.Clone(); foreach ($i in @(0..99) + @(($n - 100)..($n - 1))) { $c7[$i] = 5 }
$r7 = Compare-TrackContent $ref (New-CcRevs (ConvertTo-CcRev $c7 1.0 100) (ConvertTo-CcRev $c7 1.0 100)) $cell $zone
$t7 = Get-FluxTrimmed ([int[]]$ref.Flux) ([double]$ref.DurNs) $zone
$cut7 = [int][math]::Ceiling($n * $zone / [double]$ref.DurNs)
$t7e = Get-FluxTrimmed ([int[]]@(4000, 4000)) 8000.0 $zone
Chk 'K7' ($r7 -and $r7.Miss -eq 0 -and $t7.Length -eq $n - 2 * $cut7 -and $cut7 -gt 150 -and $cut7 -lt 260 -and $t7[0] -eq $ref.Flux[$cut7] -and $t7e.Length -eq 0) "ecarts a moins de 1 ms de l index (100 intervalles a chaque bout) : $(Get-CcText $r7) ; tour rogne de $cut7 intervalles a chaque bout ($($t7.Length) sur $n) ; tour plus court que la zone : $($t7e.Length) intervalle"

$r8 = @((Compare-TrackContent $ref (New-CcRevs (ConvertTo-CcRev $cls)) 1000.0 $zone), (Compare-TrackContent $ref (New-CcRevs (ConvertTo-CcRev $cls)) ([double]::NaN) $zone),
        (Compare-TrackContent $null (New-CcRevs (ConvertTo-CcRev $cls)) $cell $zone), (Compare-TrackContent $ref $null $cell $zone),
        (Compare-TrackContent (ConvertTo-CcRev ([int[]]$cls[0..600])) (New-CcRevs (ConvertTo-CcRev $cls)) $cell $zone), (Compare-TrackContent $ref (New-CcRevs) $cell $zone))
Chk 'K8' (@($r8 | Where-Object { $null -ne $_ }).Count -eq 0) "non comparable : cellule de 1 000 ns (haute densite), cellule non mesuree, pas de reference, pas de tour relu, reference trop courte, liste de tours vide -> rien ($(@($r8 | ForEach-Object { Get-CcText $_ }) -join ', '))"

# Limite connue : dans une zone de remplissage uniforme, une transition perdue au debut d un bloc donne un bloc qui existe
# ailleurs dans la reference (fin de donnees suivie du remplissage) : non vue. Le cas est fige pour signaler tout changement
$p9 = 16000 + 32 * 20; while (($p9 - [int][math]::Ceiling($n * $zone / [double]$ref.DurNs)) % 32 -ne 0) { $p9++ }
$l9 = New-Object 'System.Collections.Generic.List[int]'
for ($i = 0; $i -lt $n; $i++) { if ($i -eq $p9) { $l9.Add(4); $i++ } else { $l9.Add($cls[$i]) } }
$c9 = [int[]]$l9.ToArray()
$r9 = Compare-TrackContent $ref (New-CcRevs (ConvertTo-CcRev $c9) (ConvertTo-CcRev $c9)) $cell $zone
Chk 'K9' ($r9 -and $r9.AB -eq 0 -and $r9.Miss -le 1) "limite connue, transition perdue dans le remplissage uniforme : $(Get-CcText $r9) (zero ou un bloc : une erreur de ce genre peut ne pas se voir)"

'--- A. arguments de gw convert'
$script:TempDir = Join-Path $here 'tmp'; $script:AppDir = $here; $script:Restore = $null
function New-CcRep([hashtable]$set = @{}) {
    $r = @{ Image = 'D:\jeux\image factice.ipf'; Base = @('write', '--drive=0', '--retries=10', '--erase-empty'); UserTSpec = ''; EraseMode = 'hfreq'
            Scps = @(); State = @{}; Weak = @(); Pending = (New-Object System.Collections.Queue); Round = 0; Max = 3 }
    foreach ($k in @($set.Keys)) { $r[$k] = $set[$k] }
    return $r
}
$refPath = Join-Path $script:TempDir 'contenu-ref.scp'
$a1 = Get-ContentRefArgs (New-CcRep)
$a2 = Get-ContentRefArgs (New-CcRep @{ Image = 'x.adf'; Base = @('write', '--drive=0', '--format=amiga.amigados', '--diskdefs="d:\mes defs.cfg"', '--retries=10') })
$a1ok = (($a1 -join '|') -ceq ('convert|"D:\jeux\image factice.ipf"|"' + $refPath + '"') -and ($a2 -join '|') -ceq ('convert|--format=amiga.amigados|--diskdefs="d:\mes defs.cfg"|"x.adf"|"' + $refPath + '"'))
$no = [ordered]@{
    'haute densite' = (New-CcRep @{ EraseMode = 'pre' }); 'face retournee' = (New-CcRep @{ Base = @('write', '--reverse') }); 'secteurs durs' = (New-CcRep @{ Base = @('write', '--hard-sectors') })
    'TG43' = (New-CcRep @{ Base = @('write', '--gen-tg43') }); 'index simule' = (New-CcRep @{ Base = @('write', '--fake-index=300rpm') }); 'densite forcee' = (New-CcRep @{ Base = @('write', '--densel=H') })
    'hswap' = (New-CcRep @{ UserTSpec = 'c=0-79:hswap' }); 'pas double' = (New-CcRep @{ UserTSpec = 'c=0-39:step=2' }); 'sans image' = (New-CcRep @{ Image = '' })
}
$a1no = @(foreach ($k in @($no.Keys)) { if ($null -ne (Get-ContentRefArgs $no[$k])) { $k } })
$script:Restore = @{ Step = 1 }; $a1r = ($null -eq (Get-ContentRefArgs (New-CcRep))); $script:Restore = $null
$script:ContentCheckOn = $false; $a1off = ($null -eq (Get-ContentRefArgs (New-CcRep))); $script:ContentCheckOn = $true
$a1c = ($null -ne (Get-ContentRefArgs (New-CcRep @{ UserTSpec = 'c=0-39:h=0' })))
Chk 'A1' ($a1ok -and $a1no.Count -eq 0 -and $a1r -and $a1off -and $a1c) "gw convert <image> <reference> ; --format et --diskdefs de l ecriture repris, ses autres options non ($a1ok) ; champ Pistes limite a c= et h= : compare ($a1c) ; non applicable : $(@($no.Keys) -join ', ') (en defaut : $(if ($a1no.Count) { $a1no -join ', ' } else { 'aucun' })), restauration ($a1r), constante ContentCheckOn fausse ($a1off)"

'--- S. lancement de la reference'
$script:GwExe = Join-Path $here 'absent\gw.exe'
$rs = New-CcRep; $sErr = ''
try { Start-ContentRef $rs } catch { $sErr = "$($_.Exception.Message)" }
$rsNo = New-CcRep @{ EraseMode = 'pre'; Content = 'ancien' }; Start-ContentRef $rsNo
$s1t = Get-ContentCheckText $rs
Add-ContentCheck $rs @('0.0')
Chk 'S1' (-not $sErr -and $rs.Content -and [string]$rs.Content.Why -clike 'gw convert non lancé (*' -and $null -eq $rs.Content.Proc -and $rs.Content.Done.Count -eq 0 -and $null -eq $rsNo.Content -and $s1t -clike "Vérification du contenu (à l'essai) : non faite, gw convert non lancé (*). La vérification de gw et le contrôle n'en dépendent pas." -and (Get-ContentCheckText $rsNo) -ceq '') "gw introuvable : aucune exception ($(-not $sErr)), raison gardee et dite a la fin du controle, aucune piste comparee ; comparaison non applicable : rien de lance, Rep.Content vide, aucune ligne"

'--- C. comparaison au controle, sur des fichiers SCP ecrits par le test'
function Write-CcScp([string]$path, $tracks, [int]$revs) {
    # SCP minimal : en-tete de 16 octets, table de 168 decalages, par piste « TRK », numero, puis par tour duree (tics de
    # 25 ns), nombre d intervalles et decalage des donnees ; intervalles en mots de 16 bits, poids fort d abord
    $ms = New-Object System.IO.MemoryStream
    $bw = New-Object System.IO.BinaryWriter($ms)
    $hd = New-Object 'byte[]' (16 + 4 * 168); $hd[0] = 0x53; $hd[1] = 0x43; $hd[2] = 0x50; $hd[5] = [byte]$revs; $hd[8] = 0x03
    $bw.Write($hd)
    $offs = @{}
    foreach ($tn in @($tracks.Keys | Sort-Object)) {
        $offs[[int]$tn] = [int]$ms.Position
        $list = $tracks[$tn]
        $bw.Write([byte[]]@(0x54, 0x52, 0x4B, [byte]$tn))
        [int]$doff = 4 + 12 * $revs
        for ($r = 0; $r -lt $revs; $r++) {
            $f = [int[]]$list[$r].Flux
            $bw.Write([uint32][math]::Round([double]$list[$r].DurNs / 25)); $bw.Write([uint32]$f.Length); $bw.Write([uint32]$doff)
            $doff += 2 * $f.Length
        }
        for ($r = 0; $r -lt $revs; $r++) {
            $f = [int[]]$list[$r].Flux; $b = New-Object 'byte[]' (2 * $f.Length)
            for ($i = 0; $i -lt $f.Length; $i++) { $v = [int]($f[$i] / 25); $b[2 * $i] = [byte]($v -shr 8); $b[2 * $i + 1] = [byte]($v -band 255) }
            $bw.Write($b)
        }
    }
    $bw.Flush(); $d = $ms.ToArray(); $bw.Dispose()
    foreach ($tn in @($offs.Keys)) { [array]::Copy([BitConverter]::GetBytes([uint32]$offs[$tn]), 0, $d, 16 + 4 * $tn, 4) }
    [System.IO.File]::WriteAllBytes($path, $d)
}
function ConvertTo-CcRev25([int[]]$cls, [double]$speed = 1.0, [int]$jit = 0) {
    # comme ConvertTo-CcRev, intervalles multiples de 25 ns (resolution du fichier)
    $r = ConvertTo-CcRev $cls $speed $jit; [double]$t = 0
    for ($i = 0; $i -lt $r.Flux.Length; $i++) { $r.Flux[$i] = 25 * [int][math]::Round($r.Flux[$i] / 25); $t += $r.Flux[$i] }
    $r.DurNs = $t
    return $r
}
function New-CcProc([int]$code = 0, [bool]$done = $true) {
    $p = New-Object psobject -Property @{ ExitCode = $code; Done = $done }
    $p | Add-Member -MemberType ScriptMethod -Name WaitForExit -Value { param($ms) return [bool]$this.Done }
    return $p
}
if (-not (Test-Path -LiteralPath $script:TempDir)) { [void](New-Item -ItemType Directory -Path $script:TempDir -Force) }
$m = 20000
$tA = New-CcClasses $m; $tB = New-CcClasses $m; $tC = New-CcClasses $m; $tD = New-CcClasses $m
$tBx = [int[]]$tB.Clone(); $tBx[9000] = if ($tBx[9000] -eq 4) { 2 } else { 4 }
$refFile = Join-Path $script:TempDir 'contenu-ref.scp'
# reference : pistes 0.0 (0), 0.1 (1) et 2.0 (4) ; son premier tour de la piste 2.0 porte une erreur, le second non
$tDx = [int[]]$tD.Clone(); $tDx[5000] = if ($tDx[5000] -eq 4) { 2 } else { 4 }
Write-CcScp $refFile @{ 0 = @((ConvertTo-CcRev25 $tA), (ConvertTo-CcRev25 $tA)); 1 = @((ConvertTo-CcRev25 $tB), (ConvertTo-CcRev25 $tB)); 4 = @((ConvertTo-CcRev25 $tDx), (ConvertTo-CcRev25 $tD)) } 2
$rd0 = Join-Path $script:TempDir 'check-r0-0.scp'
# relecture : 0.0 identique, 0.1 avec un intervalle change, 1.0 (2) absente de la reference, 2.0 identique a l image
Write-CcScp $rd0 @{ 0 = @((ConvertTo-CcRev25 $tA 1.01 150), (ConvertTo-CcRev25 $tA 1.01 150), (ConvertTo-CcRev25 $tA 1.01 150))
                    1 = @((ConvertTo-CcRev25 $tBx 1.01 150), (ConvertTo-CcRev25 $tBx 1.01 150), (ConvertTo-CcRev25 $tBx 1.01 150))
                    2 = @((ConvertTo-CcRev25 $tC 1.01 150), (ConvertTo-CcRev25 $tC 1.01 150), (ConvertTo-CcRev25 $tC 1.01 150))
                    4 = @((ConvertTo-CcRev25 $tD 1.01 150), (ConvertTo-CcRev25 $tD 1.01 150), (ConvertTo-CcRev25 $tD 1.01 150)) } 3
$keys = @('0.0', '0.1', '1.0', '2.0', '3.0')
function New-CcCheckRep($proc) {
    $r = New-CcRep @{ Scps = @($rd0) }
    foreach ($k in $keys) { $r.State[$k] = @{ Cell = 2020.0; Missing = ($k -ceq '3.0'); Bad = $false; Level = 0 } }
    $r.Content = @{ Path = $refFile; Proc = $proc; Why = ''; Ref = $null; Done = @{}; Skip = @{} }
    return $r
}
$rc = New-CcCheckRep (New-CcProc)
$before = "$($rc.Weak.Count)/$($rc.Pending.Count)/$($rc.Round)/$(@($rc.State.Keys | Sort-Object) -join ',')"
Add-ContentCheck $rc $keys
$after = "$($rc.Weak.Count)/$($rc.Pending.Count)/$($rc.Round)/$(@($rc.State.Keys | Sort-Object) -join ',')"
$d1 = "0.0=$($rc.Content.Done['0.0']) 0.1=$(if ([int]$rc.Content.Done['0.1'] -ge 1) { 'diff' } else { $rc.Content.Done['0.1'] }) 2.0=$($rc.Content.Done['2.0']) ; non comparees : $(@($rc.Content.Skip.Keys | Sort-Object) -join ',')"
$txt1 = Get-ContentCheckText $rc
$want1 = "Vérification du contenu (à l'essai) : 3 piste(s) comparée(s) au flux que gw tire de l'image, 1 différente(s) : 0.1 ; 1 piste(s) non comparée(s). Ce constat ne change ni l'état des pistes ni les réécritures."
Chk 'C1' ($d1 -ceq '0.0=0 0.1=diff 2.0=0 ; non comparees : 1.0' -and -not $rc.Content.Why -and $before -ceq $after -and $txt1 -ceq $want1) "controle complet : $d1 (piste 1.0 absente de la reference ; piste 3.0 attendue mais absente de la relecture : hors de la comparaison, le controle la dit illisible ; piste 2.0 : le premier tour de la reference porte une erreur, le second concorde) ; etat du controle inchange ($($before -ceq $after)) ; ligne : $txt1"

# passe de reecriture : la piste 0.1 est relue, cette fois identique
$rd1 = Join-Path $script:TempDir 'check-r1-0.scp'
Write-CcScp $rd1 @{ 1 = @((ConvertTo-CcRev25 $tB 1.01 150), (ConvertTo-CcRev25 $tB 1.01 150), (ConvertTo-CcRev25 $tB 1.01 150)) } 3
$rc.Scps = @($rd1); $rc.Round = 1
Add-ContentCheck $rc @('0.1')
$txt2 = Get-ContentCheckText $rc
$want2 = "Vérification du contenu (à l'essai) : 3 piste(s) comparée(s) au flux que gw tire de l'image, aucune différence ; 1 piste(s) non comparée(s)."
Chk 'C2' ([int]$rc.Content.Done['0.1'] -eq 0 -and $rc.Content.Done.Count -eq 3 -and $txt2 -ceq $want2) "piste 0.1 reecrite puis relue identique : son resultat est remplace ($($rc.Content.Done['0.1'])), les autres gardes ; ligne : $txt2"

$why = @()
foreach ($pc in @((New-CcProc 1), (New-CcProc 0 $false), $null)) {
    $rx = New-CcCheckRep $pc
    Add-ContentCheck $rx $keys; Add-ContentCheck $rx $keys
    $why += "$($rx.Content.Why)|$($rx.Content.Done.Count)"
}
$rx = New-CcCheckRep (New-CcProc); $rx.Content.Path = Join-Path $script:TempDir 'absent.scp'; Add-ContentCheck $rx $keys; $why += "$($rx.Content.Why)|$($rx.Content.Done.Count)"
$bad = Join-Path $script:TempDir 'illisible.scp'; [System.IO.File]::WriteAllBytes($bad, [byte[]]@(1, 2, 3))
$rx = New-CcCheckRep (New-CcProc); $rx.Content.Path = $bad; Add-ContentCheck $rx $keys; $why += "$($rx.Content.Why)|$($rx.Content.Done.Count)"
$rn = New-CcRep @{ Scps = @($rd0) }; $nErr = ''; try { Add-ContentCheck $rn $keys } catch { $nErr = "$($_.Exception.Message)" }
$wantWhy = 'gw convert a rendu le code 1|0 ; gw convert non terminé après 15 s|0 ; gw convert non lancé|0 ; fichier de référence absent|0 ; fichier de référence illisible|0'
Chk 'C3' (($why -join ' ; ') -ceq $wantWhy -and -not $nErr -and (Get-ContentCheckText $rn) -ceq '') "reference indisponible, raison et pistes comparees : $($why -join ' ; ') ; controle sans comparaison lancee (Rep.Content absent) : rien, aucune erreur ($(-not $nErr))"

# C4 : un intervalle de 2 cellules de la piste 0.1 relu a 4 725 ns (2,3625, juste hors de sa classe) ; puis un vrai 3
$ix4 = 9000; while ($tB[$ix4] -ne 2) { $ix4++ }
$c4 = @{}
foreach ($v in 4725, 6000) {
    $q4 = ConvertTo-CcRev25 $tB; $q4.DurNs += $v - $q4.Flux[$ix4]; $q4.Flux[$ix4] = $v
    $rd4 = Join-Path $script:TempDir "check-c4-$v.scp"; Write-CcScp $rd4 @{ 1 = @($q4, $q4, $q4) } 3
    foreach ($su in 'flux', 'sure', 'retiree') {
        $r4 = New-CcCheckRep (New-CcProc); $r4.Scps = @($rd4); $r4.State['0.1'].Cell = 2000.0
        $r4.Content.Guard = @{ '0.0' = $true; '0.1' = $true }; $r4.Content.Unsure = $(if ($su -ceq 'retiree') { @{ '0.1' = $true } } else { @{} }); $r4.Content.Sure = $(if ($su -ceq 'sure') { @{ '0.0' = $true; '0.1' = $true } } else { @{} })
        Add-ContentCheck $r4 @('0.1'); $c4["$su $v"] = "$($r4.Content.Done['0.1'])$($r4.Content.Why)"
    }
}
Chk 'C4' ($c4['flux 4725'] -ceq '0' -and [int]$c4['flux 6000'] -ge 1 -and [int]$c4['sure 4725'] -ge 1 -and [int]$c4['retiree 4725'] -ge 1) "image en flux : 2 cellules relues a 2,3625 : $($c4['flux 4725']) bloc(s) different(s), relues a 3 : $($c4['flux 6000']) ; piste sure d une image ADF ou IPF : $($c4['sure 4725']), piste sure non confirmee : $($c4['retiree 4725']) (comparaison inchangee)"

'--- W. cablage'
$swc = $all['Start-WriteCheck'].Extent.Text; $iwa = $all['Invoke-WriteCheckAnalysis'].Extent.Text; $cwc = $all['Complete-WriteCheck'].Extent.Text
$w1a = ($swc.IndexOf('Start-ContentRef $rep') -gt 0 -and $swc.IndexOf('Start-ContentRef $rep') -lt $swc.IndexOf('Add-RepReads $groups') -and $iwa.Contains('Add-ContentCheck $rep $expected') -and $cwc.Contains('$ctl = Get-ContentCheckText $rep; if ($ctl) { Append-Log $ctl }'))
# commandes appelees (arbre syntaxique) et ecritures de l etat du controle (texte sans les lignes de commentaire)
$w1b = @($new | Where-Object {
    $fd = $all[$_]
    $calls = @($fd.Body.FindAll({ param($x) $x -is $tCmd }, $true) | ForEach-Object { [string]$_.GetCommandName() })
    $code = (@($fd.Extent.Text -split "`r?`n" | Where-Object { $_ -notmatch '^\s*#' }) -join "`n")
    @($calls | Where-Object { @('Start-Gw', 'Invoke-NextChainStep', 'Stop-WriteCheck', 'Complete-WriteCheck', 'Reset-GwSequence', 'Start-RepPending', 'Add-RepReads') -contains $_ }).Count -gt 0 -or
    $code -match '\$script:Chain|\.Pending|\.Weak\b|\.Rewrites|\.State\[[^\]]+\]\s*=|\.Round\s*(=|\+\+)'
})
# rc9 : Invoke-WriteCheckAnalysis pose la raison d une comparaison arretee (garde autour de l etat du contenu) ;
# Stop-WriteCheck lit si une comparaison a eu lieu (controle abandonne sans la verification de gw)
# 12.15 rc2 (A3) : comparaison de la copie d une restauration a l original (Add-ContentSpliceCheck et l original instable,
# Test-ContentOrigUnstable ; 12.15 rc3 : Compare-ContentRefs) : elle-meme une comparaison, testee par logic-controle-copie
# 12.15 rc3 : reecriture d une piste du flux prepare (Start-PatternPass, Move-PatternDirect, 143 : resultat d avant retire),
# testee par logic-table-motif-controle ; limite de la source (Get-SrcLimitNoRewrite), testee par logic-controle-copie (L13)
$w1c = @($all.Keys | Where-Object { $new -notcontains $_ -and $new2 -notcontains $_ -and @('Invoke-WriteCheckAnalysis', 'Stop-WriteCheck', 'Add-ContentSpliceCheck', 'Test-ContentOrigUnstable', 'Compare-ContentRefs', 'Start-PatternPass', 'Move-PatternDirect', 'Get-SrcLimitNoRewrite') -notcontains $_ -and $all[$_].Extent.Text -match '\.Content\.(Done|Skip|Why|Ref|Proc|Sure|Guard|Unsure)|Get-ContentRef\b|Compare-TrackContent' })
Chk 'W1' ($w1a -and $w1b.Count -eq 0 -and $w1c.Count -eq 0) "Start-WriteCheck lance la reference avant les relectures, Invoke-WriteCheckAnalysis compare, Complete-WriteCheck ecrit la ligne ($w1a) ; les $($new.Count) fonctions ajoutees n appellent ni Start-Gw ni la chaine et n ecrivent ni l etat des pistes, ni les pistes faibles, ni la file (en defaut : $(if ($w1b.Count) { $w1b -join ', ' } else { 'aucune' })) ; hors du controle lui-meme (Invoke-WriteCheckAnalysis, Stop-WriteCheck) et de l etape 2, aucune autre fonction ne lit le resultat de la comparaison (en defaut : $(if ($w1c.Count) { $w1c -join ', ' } else { 'aucune' }))"

# =====================================================================================================================
'--- G. etape 2 : pistes sures, garde sur le flux, decision de la verification de gw'
function New-CcGapRev([int]$nGapA, [int]$nGapB, [int]$nData = 4000, [int]$first = 1500, [int]$last = 2600) {
    # tour de reference : premier intervalle coupe a l index, $nGapA intervalles de blanc (4 000 ns), des donnees, $nGapB
    # intervalles de blanc, dernier intervalle coupe
    $l = New-Object 'System.Collections.Generic.List[int]'
    $l.Add($first)
    for ($i = 0; $i -lt $nGapA; $i++) { $l.Add(4000) }
    for ($i = 0; $i -lt $nData; $i++) { $l.Add($(if ($i % 3 -eq 0) { 6000 } elseif ($i % 3 -eq 1) { 4000 } else { 8000 })) }
    for ($i = 0; $i -lt $nGapB; $i++) { $l.Add(4000) }
    $l.Add($last)
    return @{ Flux = [int[]]$l.ToArray(); DurNs = 0.0 }
}
$gap = [double]$script:ContentSureGapNs
$g1 = [ordered]@{
    'blanc de 1,6 ms de chaque cote' = (Test-RefIndexGap (New-CcGapRev 400 400) $gap)
    'blanc de 1,5 ms juste' = (Test-RefIndexGap (New-CcGapRev 375 375) $gap)
    'blanc de 1,2 ms apres l index' = (-not (Test-RefIndexGap (New-CcGapRev 300 400) $gap))
    'blanc de 1,2 ms avant l index' = (-not (Test-RefIndexGap (New-CcGapRev 400 300) $gap))
    'donnees des l index' = (-not (Test-RefIndexGap (New-CcGapRev 0 400) $gap))
    'tour sans blanc' = (-not (Test-RefIndexGap $ref $gap))
    'tour absent ou trop court' = (-not (Test-RefIndexGap $null $gap) -and -not (Test-RefIndexGap @{ Flux = [int[]]@(4000, 4000, 4000) } $gap) -and -not (Test-RefIndexGap @{ Flux = $null } $gap))
}
$gx = New-CcGapRev 400 400; $gx.Flux[200] = 6000
$g1['intervalle de donnees dans le blanc'] = (-not (Test-RefIndexGap $gx $gap))
$g1Bad = @($g1.Keys | Where-Object { -not $g1[$_] })
Chk 'G1' ($g1Bad.Count -eq 0 -and $gap -eq 1500000) "garde sur le tour de reference : blanc (intervalles de deux cellules) de $([int]($gap / 1000)) us au moins apres l index et autant avant lui, premier et dernier intervalles (coupes a l index) non juges ; refus : blanc trop court d un cote ou de l autre, donnees des l index, intervalle de donnees dans le blanc, tour sans blanc, absent ou trop court ; ecarts : $(if ($g1Bad.Count) { $g1Bad -join ', ' } else { 'aucun' })"

# Images factices : ADF de 901 120 octets ; IPF avec ses enregistrements IMGE et DATA (descripteurs de blocs)
function Set-CcBE32([byte[]]$b, [int]$o, [int64]$v) { $b[$o] = [byte](($v -shr 24) -band 255); $b[$o + 1] = [byte](($v -shr 16) -band 255); $b[$o + 2] = [byte](($v -shr 8) -band 255); $b[$o + 3] = [byte]($v -band 255) }
function New-CcIpf([string]$path, $tracks) {
    # $tracks : @{ C ; H ; Den ; Bits ; Blocks ; Start ; Gap ; NoData } par piste. CAPS (12 octets), un IMGE (80) par piste,
    # puis un DATA (28 + 32 par bloc + 16) par piste, sauf NoData : intervalle de 16 bits apres chaque bloc, Gap apres le dernier
    $ms = New-Object System.IO.MemoryStream
    $h = New-Object byte[] 12; [System.Text.Encoding]::ASCII.GetBytes('CAPS').CopyTo($h, 0); Set-CcBE32 $h 4 12; $ms.Write($h, 0, 12)
    $i = 0
    foreach ($t in @($tracks)) {
        $i++
        $r = New-Object byte[] 80; [System.Text.Encoding]::ASCII.GetBytes('IMGE').CopyTo($r, 0); Set-CcBE32 $r 4 80
        Set-CcBE32 $r 12 ([int64]$t.C); Set-CcBE32 $r 16 ([int64]$t.H); Set-CcBE32 $r 20 ([int64]$t.Den); Set-CcBE32 $r 36 ([int64]$t.Start)
        Set-CcBE32 $r 48 ([int64]$t.Bits); Set-CcBE32 $r 52 ([int64]$t.Blocks); Set-CcBE32 $r 64 ([int64]$i)
        $ms.Write($r, 0, 80)
    }
    $i = 0
    foreach ($t in @($tracks)) {
        $i++
        if ($t.NoData) { continue }
        $n = [int]$t.Blocks; $sz = 32 * $n + 16
        $r = New-Object byte[] (28 + $sz); [System.Text.Encoding]::ASCII.GetBytes('DATA').CopyTo($r, 0); Set-CcBE32 $r 4 28; Set-CcBE32 $r 12 ([int64]$sz); Set-CcBE32 $r 24 ([int64]$i)
        for ($b = 0; $b -lt $n; $b++) { Set-CcBE32 $r (28 + 32 * $b) 8688; Set-CcBE32 $r (28 + 32 * $b + 4) $(if ($b -eq $n - 1) { [int64]$t.Gap } else { [int64]16 }) }
        $ms.Write($r, 0, $r.Length)
    }
    [System.IO.File]::WriteAllBytes($path, $ms.ToArray()); $ms.Dispose()
}
function New-CcTrk([int]$c, [int]$hd, [int]$den = 2, [int]$bits = 100000, [int]$blocks = 11, [int]$start = 2300, [int]$tgap = 4400, [bool]$noData = $false) {
    return @{ C = $c; H = $hd; Den = $den; Bits = $bits; Blocks = $blocks; Start = $start; Gap = $tgap; NoData = $noData }
}
$imgDir = Join-Path $here 'img'
if (-not (Test-Path -LiteralPath $imgDir)) { [void](New-Item -ItemType Directory -Path $imgDir -Force) }
$ccAdf = Join-Path $imgDir 'jeu.adf'; [System.IO.File]::WriteAllBytes($ccAdf, (New-Object byte[] 901120))
$ccIpf = Join-Path $imgDir 'melange.ipf'
New-CcIpf $ccIpf @(
    (New-CcTrk 0 0),                                   # ordinaire, index dans le blanc de piste : sure
    (New-CcTrk 0 1 3),                                 # densite 3 (protection)
    (New-CcTrk 1 0 2 100000 12),                       # 12 blocs
    (New-CcTrk 1 1 2 105000),                          # piste longue
    (New-CcTrk 2 0 2 100000 11 300),                   # donnees 0,6 ms apres l index
    (New-CcTrk 2 1 2 100000 11 4000 4400),             # blanc de piste 0,8 ms avant l index
    (New-CcTrk 3 0 2 100000 11 2300 4400 $true),       # descripteurs de blocs absents : blanc de piste inconnu
    (New-CcTrk 3 1 2 0 0 0 0 $true),                   # piste vide
    (New-CcTrk 4 0 2 100000 11 750 1500),              # 1,5 ms juste, des deux cotes : sure
    (New-CcTrk 4 1 2 101600),                          # plus longue piste admise : sure
    (New-CcTrk 5 0 2 101601))                          # un bit de plus : longue
$ccIpfOk = Join-Path $imgDir 'ordinaire.ipf'
New-CcIpf $ccIpfOk @((New-CcTrk 0 0), (New-CcTrk 0 1), (New-CcTrk 1 0), (New-CcTrk 1 1))
$ccScp = Join-Path $imgDir 'flux.scp'; [System.IO.File]::WriteAllBytes($ccScp, (New-Object byte[] 64))
$script:FileMemo = $null
$ti = Get-IpfTrackInfo $ccIpf
$kS = { param($h) (@($h.Keys | Sort-Object) -join ',') }
$sAdf = Get-ContentSureKeys $ccAdf @('write', '--drive=0')
$sIpf = Get-ContentSureKeys $ccIpf @('write', '--drive=0', '--retries=10')
$g2 = [ordered]@{
    'IPF : debut des donnees et blanc de piste lus' = ($ti -and [int64]$ti['0.0'].Start -eq 2300 -and [int64]$ti['0.0'].Gap -eq 4400 -and [int64]$ti['3.0'].Gap -eq -1 -and [int64]$ti['0.0'].Blocks -eq 11 -and [int64]$ti['0.1'].Den -eq 3 -and -not $ti['0.0'].ContainsKey('Did'))
    'ADF : toutes les pistes' = ($sAdf.Count -eq 160 -and $sAdf.ContainsKey('0.0') -and $sAdf.ContainsKey('79.1'))
    'ADF, format AmigaDOS explicite' = ((Get-ContentSureKeys $ccAdf @('write', '--format=amiga.amigados')).Count -eq 160)
    'ADF, autre format : aucune' = ((Get-ContentSureKeys $ccAdf @('write', '--format=ibm.720')).Count -eq 0)
    'ADF, --diskdefs : aucune' = ((Get-ContentSureKeys $ccAdf @('write', '--format=amiga.amigados', '--diskdefs="d:\defs.cfg"')).Count -eq 0)
    'IPF : pistes ordinaires dont l index tombe dans le blanc de piste' = ((& $kS $sIpf) -ceq '0.0,4.0,4.1')
    'IPF, --format : aucune' = ((Get-ContentSureKeys $ccIpf @('write', '--format=amiga.amigados')).Count -eq 0)
    'IPF aux pistes toutes ordinaires' = ((& $kS (Get-ContentSureKeys $ccIpfOk @('write'))) -ceq '0.0,0.1,1.0,1.1')
    'flux SCP, image absente, sans image : aucune' = ((Get-ContentSureKeys $ccScp @('write')).Count -eq 0 -and (Get-ContentSureKeys (Join-Path $imgDir 'absente.ipf') @('write')).Count -eq 0 -and (Get-ContentSureKeys '' @('write')).Count -eq 0)
}
$g2Bad = @($g2.Keys | Where-Object { -not $g2[$_] })
Chk 'G2' ($g2Bad.Count -eq 0 -and [int64]$script:ContentSureMaxBits -eq 101600) "pistes sures : image ADF au format AmigaDOS de gw (160 pistes ; aucune avec un autre --format ou --diskdefs) ; IPF : $(& $kS $sIpf) sur 11 pistes (ecartees : densite 3, 12 blocs, piste longue, donnees a 0,6 ms de l index, blanc de piste de 0,8 ms avant l index, blanc de piste inconnu, piste vide, un bit de trop) ; flux, image absente : aucune ; ecarts : $(if ($g2Bad.Count) { $g2Bad -join ', ' } else { 'aucun' })"

# P1 (12.13 rc7) : pistes protegees d un IPF : densite 3 (protection), 1 (bruit, piste vide), 4 (piste longue), 0 ; 2 : non
$ccIpfP = Join-Path $imgDir 'protegee.ipf'
New-CcIpf $ccIpfP @((New-CcTrk 0 0), (New-CcTrk 0 1 3), (New-CcTrk 1 0 1 0 0 0 0 $true), (New-CcTrk 1 1 4 110000), (New-CcTrk 2 0 0), (New-CcTrk 2 1))
$ccIpfX = Join-Path $imgDir 'illisible.ipf'; [System.IO.File]::WriteAllBytes($ccIpfX, [System.Text.Encoding]::ASCII.GetBytes('XXXX0000000000000000'))
$pIg = @{ '5.0' = $true }
$pRa = @{ Ignore = $null; IpfProt = $null }; $pNa = Set-WriteIpfIgnore $pRa $ccIpfP
$pRb = @{ Ignore = $pIg; IpfProt = $null }; $pNb = Set-WriteIpfIgnore $pRb $ccIpfP
$pRc = @{ Ignore = $pIg; IpfProt = $null }; $pNc = Set-WriteIpfIgnore $pRc $ccAdf
$pRd = @{ Ignore = $null; IpfProt = $null }; $pNd = Set-WriteIpfIgnore $pRd $ccIpfOk
$p1 = [ordered]@{
    'IPF : densites 0, 1, 3 et 4 protegees, 2 non' = ((& $kS (Get-IpfProtectedKeys $ccIpfP)) -ceq '0.1,1.0,1.1,2.0')
    'IPF du melange : 0.1 seule' = ((& $kS (Get-IpfProtectedKeys $ccIpf)) -ceq '0.1')
    'IPF ordinaire, ADF, SCP, IPF illisible ou absent, sans image : aucune' = ((Get-IpfProtectedKeys $ccIpfOk).Count -eq 0 -and (Get-IpfProtectedKeys $ccAdf).Count -eq 0 -and (Get-IpfProtectedKeys $ccScp).Count -eq 0 -and
        (Get-IpfProtectedKeys $ccIpfX).Count -eq 0 -and (Get-IpfProtectedKeys (Join-Path $imgDir 'absente.ipf')).Count -eq 0 -and (Get-IpfProtectedKeys '').Count -eq 0)
    'Set-WriteIpfIgnore, Ignore vide : Ignore et IpfProt poses' = ($pNa -eq 4 -and (& $kS $pRa.Ignore) -ceq '0.1,1.0,1.1,2.0' -and (& $kS $pRa.IpfProt) -ceq '0.1,1.0,1.1,2.0')
    'Set-WriteIpfIgnore, Ignore deja pose : complete par une copie' = ($pNb -eq 4 -and (& $kS $pRb.Ignore) -ceq '0.1,1.0,1.1,2.0,5.0' -and -not [object]::ReferenceEquals($pRb.Ignore, $pIg) -and (& $kS $pIg) -ceq '5.0' -and (& $kS $pRb.IpfProt) -ceq '0.1,1.0,1.1,2.0')
    'Set-WriteIpfIgnore, autre image ou IPF sans protection : rien' = ($pNc -eq 0 -and [object]::ReferenceEquals($pRc.Ignore, $pIg) -and $null -eq $pRc.IpfProt -and $pNd -eq 0 -and $null -eq $pRd.Ignore -and $null -eq $pRd.IpfProt -and (Set-WriteIpfIgnore $null $ccIpfP) -eq 0)
}
$siw = if ($all.ContainsKey('Start-ImageWrite')) { [string]$all['Start-ImageWrite'].Extent.Text } else { '' }
$siwN = $siw.IndexOf('New-WriteCheck $base'); $siwI = $siw.IndexOf('$null = Set-WriteIpfIgnore $script:Rep ([string]$txtWFile.Text)'); $siwS = $siw.IndexOf('$script:Rep.SrcOver = $script:ImageSrcOver')
$p1['cablage : Start-ImageWrite pose les pistes protegees apres New-WriteCheck et Rep.Ignore de l image flux'] = ($siwN -gt 0 -and $siwS -gt $siwN -and $siwI -gt $siwS -and $siw.Split([string[]]@('= Set-WriteIpfIgnore '), [System.StringSplitOptions]::None).Count -eq 2)
$p1Bad = @($p1.Keys | Where-Object { -not $p1[$_] })
Chk 'P1' ($p1Bad.Count -eq 0) "pistes protegees d un IPF : $(& $kS (Get-IpfProtectedKeys $ccIpfP)) sur 6 (densites 2, 3, 1, 4, 0, 2) ; ecarts : $(if ($p1Bad.Count) { $p1Bad -join ', ' } else { 'aucun' })"

# P2 (12.13, version finale) : ligne de la verification du contenu (Get-ContentCheckText) : pistes protegees d un IPF
# (Rep.IpfProt) ni comparees, ni differentes, ni non comparees ; leur nombre a part. Comparaisons posees ici
function New-CcTxtRep($done, $skip, $sure, $prot) { return @{ IpfProt = $prot; Content = @{ Why = ''; Done = $done; Skip = $skip; Sure = $sure; By = $false } } }
$ccCmp = "au flux que gw tire de l'image"
$ccPrt = " ; {0} piste(s) protégée(s) contre la copie de l'image IPF, non jugée(s)"
$ccD = @{ '0.0' = 0; '0.1' = 7; '1.0' = 0; '1.1' = 2 }
$p2 = [ordered]@{}
$p2['temoin sans Rep.IpfProt'] = ((Get-ContentCheckText (New-CcTxtRep $ccD @{ '2.0' = $true } $null $null)) -ceq "Vérification du contenu (à l'essai) : 4 piste(s) comparée(s) $ccCmp, 2 différente(s) : 0.1, 1.1 ; 1 piste(s) non comparée(s). Ce constat ne change ni l'état des pistes ni les réécritures.")
$p2['protegee differente : hors de la liste'] = ((Get-ContentCheckText (New-CcTxtRep $ccD @{ '2.0' = $true } $null @{ '0.1' = $true })) -ceq ("Vérification du contenu (à l'essai) : 3 piste(s) comparée(s) $ccCmp, 1 différente(s) : 1.1 ; 1 piste(s) non comparée(s)" + ($ccPrt -f '1') + ". Ce constat ne change ni l'état des pistes ni les réécritures."))
$p2['seule differente protegee : aucune difference'] = ((Get-ContentCheckText (New-CcTxtRep @{ '0.0' = 0; '0.1' = 7 } @{} $null @{ '0.1' = $true })) -ceq ("Vérification du contenu (à l'essai) : 1 piste(s) comparée(s) $ccCmp, aucune différence" + ($ccPrt -f '1') + '.'))
$p2['sures : protegees comparee et non comparee comptees a part'] = ((Get-ContentCheckText (New-CcTxtRep @{ '0.0' = 0; '0.1' = 7; '1.1' = 2 } @{ '2.0' = $true } @{ '0.0' = $true; '0.1' = $true; '1.1' = $true } @{ '0.1' = $true; '2.0' = $true })) -ceq
    ("Vérification du contenu : 2 piste(s) comparée(s) $ccCmp, 1 différente(s) : 1.1" + ($ccPrt -f '2') + '.'))
$p2['protegees seules : ligne vide'] = ((Get-ContentCheckText (New-CcTxtRep @{ '0.1' = 7 } @{} $null @{ '0.1' = $true })) -ceq '')
$p2Bad = @($p2.Keys | Where-Object { -not $p2[$_] })
Chk 'P2' ($p2Bad.Count -eq 0) "ligne de la verification du contenu avec des pistes protegees d un IPF ; ecarts : $(if ($p2Bad.Count) { $p2Bad -join ', ' } else { 'aucun' })"
foreach ($p in @($ccIpfP, $ccIpfX)) { if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Force } }

# G3 : decision de la verification de gw
$script:ScpStatsOk = $true; $script:Restore = $null; $script:ContentOff = @{}
$cpOk = @{ Post = $true; Blocker = $null; Forced = $false }
$opt = @('write', '--drive=0', '--erase-empty')
$pl = { param($img, $slow, $cp, $em, $ts, $o) $x = Get-WriteContentPlan $img $slow $cp $em $ts $o; "$([bool]$x.On)/$($x.Sure)/$($x.N)" }
$g3 = [ordered]@{
    'ADF, ecriture lente, controle : remplacee' = ((& $pl $ccAdf $true $cpOk 'hfreq' '' $opt) -ceq 'True/160/160')
    'champ Pistes c=0-39:h=0' = ((& $pl $ccAdf $true $cpOk 'hfreq' 'c=0-39:h=0' $opt) -ceq 'True/40/40')
    'IPF aux pistes toutes ordinaires' = ((& $pl $ccIpfOk $true $cpOk 'hfreq' '' $opt) -ceq 'True/4/4')
    'IPF dont une partie des pistes est sure : gardee' = ((& $pl $ccIpf $true $cpOk 'hfreq' '' $opt) -ceq 'False/3/10')
    'IPF, champ Pistes limite a ses pistes sures' = ((& $pl $ccIpf $true $cpOk 'hfreq' 'c=4' $opt) -ceq 'True/2/2')
    'ecriture rapide' = ((& $pl $ccAdf $false $cpOk 'hfreq' '' $opt) -ceq 'False/0/0')
    'controle non demande' = ((& $pl $ccAdf $true @{ Post = $false; Blocker = $null } 'hfreq' '' $opt) -ceq 'False/0/0')
    'controle non applicable' = ((& $pl $ccAdf $true @{ Post = $true; Blocker = 'haute densité' } 'hfreq' '' $opt) -ceq 'False/0/0')
    'sans plan du controle' = ((& $pl $ccAdf $true $null 'hfreq' '' $opt) -ceq 'False/0/0')
    'haute densite' = ((& $pl $ccAdf $true $cpOk 'pre' '' $opt) -ceq 'False/0/0')
    'face retournee' = ((& $pl $ccAdf $true $cpOk 'hfreq' '' ($opt + '--reverse')) -ceq 'False/0/0')
    'index simule' = ((& $pl $ccAdf $true $cpOk 'hfreq' '' ($opt + '--fake-index=300rpm')) -ceq 'False/0/0')
    'hswap' = ((& $pl $ccAdf $true $cpOk 'hfreq' 'c=0-79:hswap' $opt) -ceq 'False/0/0')
    'autre format' = ((& $pl $ccAdf $true $cpOk 'hfreq' '' ($opt + '--format=ibm.720')) -ceq 'False/0/160')
    'flux SCP' = ((& $pl $ccScp $true $cpOk 'hfreq' '' $opt) -ceq 'False/0/0')
}
$script:ScpStatsOk = $false; $g3['module d analyse SCP absent'] = ((& $pl $ccAdf $true $cpOk 'hfreq' '' $opt) -ceq 'False/0/0'); $script:ScpStatsOk = $true
$script:Restore = @{ Step = 1 }; $g3['restauration'] = ((& $pl $ccAdf $true $cpOk 'hfreq' '' $opt) -ceq 'False/0/0'); $script:Restore = $null
$script:ContentCheckOn = $false; $g3['constante ContentCheckOn fausse'] = ((& $pl $ccAdf $true $cpOk 'hfreq' '' $opt) -ceq 'False/0/0'); $script:ContentCheckOn = $true
$script:ContentOff = @{ '*' = $true }; $g3['comparaison en defaut pendant la seance, toute image'] = ((& $pl $ccAdf $true $cpOk 'hfreq' '' $opt) -ceq 'False/0/0')
$script:ContentOff = @{}; $script:ContentOff[$ccAdf.ToLower()] = $true
$g3['comparaison en defaut pour cette image seulement'] = ((& $pl $ccAdf $true $cpOk 'hfreq' '' $opt) -ceq 'False/0/0' -and (& $pl $ccIpfOk $true $cpOk 'hfreq' '' $opt) -ceq 'True/4/4' -and (Test-ContentOff $ccAdf.ToUpper()) -and -not (Test-ContentOff $ccIpfOk))
$script:ContentOff = @{}
$g3Bad = @($g3.Keys | Where-Object { -not $g3[$_] })
Chk 'G3' ($g3Bad.Count -eq 0) "la verification du contenu remplace celle de gw : ecriture lente, controle de toutes les pistes applique, double densite, toutes les pistes retenues par le champ Pistes sures (ADF : 160 sur 160 ; IPF ordinaire : 4 sur 4 ; IPF melange : 3 sur 10, gardee) ; gardee : $(@($g3.Keys | Select-Object -Skip 5) -join ', ') ; ecarts : $(if ($g3Bad.Count) { $g3Bad -join ', ' } else { 'aucun' })"

'--- D. etape 2 : etat du contenu des pistes et verdict, sur des fichiers SCP ecrits par le test'
function Add-CcIndexGap([int[]]$cls, [int]$n = 450) { $c = [int[]]$cls.Clone(); for ($i = 0; $i -lt $n; $i++) { $c[$i] = 2; $c[$c.Length - 1 - $i] = 2 }; return , $c }
$uA = Add-CcIndexGap (New-CcClasses $m); $uB = Add-CcIndexGap (New-CcClasses $m); $uD = Add-CcIndexGap (New-CcClasses $m); $uE = New-CcClasses $m; $uC = Add-CcIndexGap (New-CcClasses $m)
$uBx = [int[]]$uB.Clone(); $uBx[9000] = if ($uBx[9000] -eq 4) { 2 } else { 4 }
$ref2 = Join-Path $script:TempDir 'contenu-ref-etape2.scp'
# reference : pistes 0.0 (0), 0.1 (1), 2.0 (4) avec le blanc de piste a l index ; 3.0 (6) sans blanc a l index
Write-CcScp $ref2 @{ 0 = @((ConvertTo-CcRev25 $uA), (ConvertTo-CcRev25 $uA)); 1 = @((ConvertTo-CcRev25 $uB), (ConvertTo-CcRev25 $uB)); 4 = @((ConvertTo-CcRev25 $uD), (ConvertTo-CcRev25 $uD)); 6 = @((ConvertTo-CcRev25 $uE), (ConvertTo-CcRev25 $uE)) } 2
$rd2 = Join-Path $script:TempDir 'check-etape2-r0.scp'
# relecture : 0.0 identique, 0.1 avec un intervalle change, 1.0 (2) absente de la reference, 2.0 et 3.0 identiques
$three = { param($c) @((ConvertTo-CcRev25 $c 1.01 150), (ConvertTo-CcRev25 $c 1.01 150), (ConvertTo-CcRev25 $c 1.01 150)) }
Write-CcScp $rd2 @{ 0 = (& $three $uA); 1 = (& $three $uBx); 2 = (& $three $uC); 4 = (& $three $uD); 6 = (& $three $uE) } 3
$rd3 = Join-Path $script:TempDir 'check-etape2-r1.scp'
Write-CcScp $rd3 @{ 1 = (& $three $uB) } 3
$keys2 = @('0.0', '0.1', '1.0', '2.0', '3.0')
function New-CcRep2([bool]$by, $proc = $null) {
    $r = New-CcRep @{ Image = $ccAdf; Scps = @($rd2); Ignore = $null }
    foreach ($k in $keys2) { $r.State[$k] = @{ Cell = 2020.0; Missing = $false; Bad = $false; Level = 0 } }
    $sure = @{}; foreach ($k in $keys2) { $sure[$k] = $true }
    $r.Content = @{ Path = $ref2; Proc = $(if ($null -ne $proc) { $proc } else { New-CcProc }); Why = ''; Ref = $null; Done = @{}; Skip = @{}; Sure = $sure; Guard = @{}; Unsure = @{}; By = $by }
    $r.ByContent = $by
    return $r
}
$stOf = { param($r) (@($keys2 | ForEach-Object { "$_=$(if ($r.State[$_].Content) { $r.State[$_].Content } else { '-' })$($r.State[$_].Level)" }) -join ' ') }
$tl = { param($a) Format-TrackList (Sort-TrackKeys @($a)) }

# D1 : verification de gw gardee (By faux) : la piste sure differente devient critique ; rien d autre
$r1d = New-CcRep2 $false
Add-ContentCheck $r1d $keys2
$df1 = @(Set-ContentVerdicts $r1d $keys2)
$v1 = Get-ContentVerdict $r1d $false
$t1d = Get-ContentCheckText $r1d
$w1d = "Vérification du contenu : 4 piste(s) comparée(s) au flux que gw tire de l'image, 1 différente(s) : 0.1 ; 1 piste(s) non comparée(s). Sur 3 piste(s), une différence déclenche une réécriture ; sur les 1 autre(s) (pistes particulières de l'image), elle est seulement signalée."
$wv1 = " ; 1 piste(s) illisible(s), contenu différent de l'image : 0.1  ->  n'utilisez pas cette disquette telle quelle, écrivez l'image sur une autre disquette"
Set-ContentOff $r1d
Chk 'D1' (($df1 -join ',') -ceq '0.1' -and (& $stOf $r1d) -ceq '0.0=-0 0.1=diff2 1.0=-0 2.0=-0 3.0=-0' -and $r1d.Content.Unsure.ContainsKey('3.0') -and -not $r1d.Content.Sure.ContainsKey('3.0') -and $r1d.Content.Sure.ContainsKey('0.0') -and $t1d -ceq $w1d -and $v1.Text -ceq $wv1 -and $v1.Level -eq 3 -and $v1.Short -ceq "1 piste(s) illisible(s) : 0.1" -and $script:ContentOff.Count -eq 0) "piste sure dont le contenu differe de l image : critique ($(& $stOf $r1d)) ; piste 3.0 : pas de blanc a l index sur le flux de reference, elle n est plus sure, son constat ne change rien ; piste 1.0 absente de la reference : rien ; ligne : $t1d ; verdict : $($v1.Text) ; rien de memorise pour la suite"

# D2 : passe de reecriture : la piste 0.1, relue identique, n est plus marquee ; le verdict n ajoute rien
$r1d.State['0.1'] = @{ Cell = 2020.0; Missing = $false; Bad = $false; Level = 0 }
$r1d.Scps = @($rd3); $r1d.Round = 1
Add-ContentCheck $r1d @('0.1')
$df2 = @(Set-ContentVerdicts $r1d @('0.1'))
$v2 = Get-ContentVerdict $r1d $false
$t2d = Get-ContentCheckText $r1d
$w2d = "Vérification du contenu : 4 piste(s) comparée(s) au flux que gw tire de l'image, aucune différence ; 1 piste(s) non comparée(s). Sur 3 piste(s), une différence déclenche une réécriture ; sur les 1 autre(s) (pistes particulières de l'image), elle est seulement signalée."
Chk 'D2' ($df2.Count -eq 0 -and (& $stOf $r1d) -ceq '0.0=-0 0.1=-0 1.0=-0 2.0=-0 3.0=-0' -and $v2.Text -ceq '' -and $v2.Level -eq 0 -and $t2d -ceq $w2d) "piste reecrite puis relue identique : plus d etat du contenu, verdict sans ajout ; ligne : $t2d"

# D3 : ecriture sans la verification de gw (By) : pistes non comparees = erreur ; memorise pour l image
$r3d = New-CcRep2 $true
$r3d.Ignore = @{ '2.0' = $true }
Add-ContentCheck $r3d $keys2
$df3 = @(Set-ContentVerdicts $r3d $keys2)
$v3 = Get-ContentVerdict $r3d $false
$v3g = Get-ContentVerdict $r3d $true
$wv3 = $wv1 + " ; contenu non vérifié sur 2 piste(s) : $(& $tl @('1.0', '3.0')), alors que la vérification de gw n'était pas demandée  ->  réécrivez l'image : la vérification de gw sera gardée"
$script:ContentOff = @{}; Set-ContentOff $r3d
$off3 = "$($script:ContentOff.Count)/$([bool](Test-ContentOff $ccAdf))/$([bool](Test-ContentOff $ccIpfOk))"
# piste illisible (Bad) non comparee : deja critique, pas d etat « non verifie »
$r3b = New-CcRep2 $true; $r3b.State['1.0'].Bad = $true; $r3b.State['1.0'].Level = 2
Add-ContentCheck $r3b $keys2; [void](Set-ContentVerdicts $r3b $keys2)
Chk 'D3' (($df3 -join ',') -ceq '0.1' -and (& $stOf $r3d) -ceq '0.0=-0 0.1=diff2 1.0=none0 2.0=-0 3.0=none0' -and $v3.Text -ceq $wv3 -and $v3.Level -eq 3 -and $v3g.Text -ceq '' -and $v3g.Level -eq 0 -and $off3 -ceq '1/True/False' -and -not $r3b.State['1.0'].Content) "ecriture sans la verification de gw : piste differente critique, pistes non comparees dites « non verifiees » ($(& $stOf $r3d)), sans changer leur niveau ; piste illisible non comparee : deja critique, rien de plus ; verdict : $($v3.Text) ; apres une erreur de gw : rien ; verification de gw gardee ensuite pour cette image seulement ($off3)"

# D4 : reference non obtenue. Verification de gw gardee : constat seul, comme a l etape 1 ; sans elle : erreur, et la
# verification de gw est gardee pour toute image ensuite
$r4a = New-CcRep2 $false (New-CcProc 1); Add-ContentCheck $r4a $keys2; $df4a = @(Set-ContentVerdicts $r4a $keys2); $v4a = Get-ContentVerdict $r4a $false; $t4a = Get-ContentCheckText $r4a
$script:ContentOff = @{}; Set-ContentOff $r4a; $off4a = $script:ContentOff.Count
$r4b = New-CcRep2 $true (New-CcProc 1); Add-ContentCheck $r4b $keys2; $df4b = @(Set-ContentVerdicts $r4b $keys2); $v4b = Get-ContentVerdict $r4b $false; $t4b = Get-ContentCheckText $r4b
Set-ContentOff $r4b; $off4b = "$($script:ContentOff.Count)/$([bool]$script:ContentOff.ContainsKey('*'))/$([bool](Test-ContentOff $ccIpfOk))"
$script:ContentOff = @{}
$wt4a = "Vérification du contenu (à l'essai) : non faite, gw convert a rendu le code 1. La vérification de gw et le contrôle n'en dépendent pas."
$wt4b = "Vérification du contenu : non faite, gw convert a rendu le code 1. La vérification de gw n'était pas demandée pour cette écriture : le contenu de la disquette n'est pas vérifié."
$wv4b = " ; contenu non vérifié (gw convert a rendu le code 1), alors que la vérification de gw n'était pas demandée  ->  réécrivez l'image : la vérification de gw sera gardée"
Chk 'D4' ($df4a.Count -eq 0 -and $v4a.Text -ceq '' -and $t4a -ceq $wt4a -and $off4a -eq 0 -and $df4b.Count -eq 0 -and (& $stOf $r4b) -ceq '0.0=-0 0.1=-0 1.0=-0 2.0=-0 3.0=-0' -and $v4b.Text -ceq $wv4b -and $v4b.Level -eq 3 -and $v4b.Short -ceq 'contenu de la disquette non vérifié' -and $t4b -ceq $wt4b -and $off4b -ceq '1/True/True') "reference non obtenue : avec la verification de gw, constat seul ($t4a) ; sans elle, erreur du verdict ($($v4b.Text)) et verification de gw gardee ensuite pour toute image ($off4b)"

# D5 (rc10) : la comparaison decide seule : une piste differente est illisible, meme avec l accord de gw de la rc9 a sa
# derniere reecriture (Rep.GwOk, pose ici a la main : plus lu)
$r5d = New-CcRep2 $true
$r5d.GwOk = @{ '0.1' = $true }; $r5d.State['1.0'].Bad = $true; $r5d.State['1.0'].Level = 2; $r5d.Content.Sure.Remove('3.0')
Add-ContentCheck $r5d $keys2
$df5 = @(Set-ContentVerdicts $r5d $keys2)
$v5 = Get-ContentVerdict $r5d $false
$t5d = Get-ContentCheckText $r5d
$w5d = "Vérification du contenu : 4 piste(s) comparée(s) au flux que gw tire de l'image, 1 différente(s) : 0.1 ; 1 piste(s) non comparée(s). Sur 3 piste(s), une différence déclenche une réécriture ; sur les 1 autre(s) (pistes particulières de l'image), elle est seulement signalée."
$dc5 = Get-ContentDiffCounts $r5d @('0.0', '0.1')
Chk 'D5' (($df5 -join ',') -ceq '0.1' -and "$($r5d.State['0.1'].Content)/$($r5d.State['0.1'].Level)" -ceq 'diff/2' -and $t5d -ceq $w5d -and $v5.Text -clike " ; 1 piste(s) illisible(s), contenu différent de l'image : 0.1  ->  *" -and $v5.Text -clike "* ; contenu non vérifié sur 1 piste(s) : 3.0, alors que*" -and $v5.Short -ceq '1 piste(s) illisible(s) : 0.1' -and $v5.Level -eq 3 -and $dc5 -clike '0.0 = 0, 0.1 = *' -and [int]$r5d.Content.Done['0.1'] -ge 1) "la comparaison decide seule : piste differente illisible ($($r5d.State['0.1'].Content)/$($r5d.State['0.1'].Level)) meme avec un accord de gw (rc9), citee par le verdict ; ligne : $t5d ; blocs au journal : $dc5"

# D6 : plus de la moitie des pistes differentes sous garde-fou : verdict propre ; la comparaison ne decide plus pour l image
$r6d = New-CcRep2 $false
foreach ($k in '0.0', '0.1', '1.0') { $r6d.State[$k].Content = 'diff'; $r6d.State[$k].Level = 2 }
$r6d.Safety = $true
$v6 = Get-ContentVerdict $r6d $false
$w6 = " ; contenu différent de l'image sur 3 piste(s) sur 5 : la comparaison de l'application ne convient sans doute pas à cette image  ->  réécrivez l'image : la vérification de gw sera gardée et la comparaison ne décidera plus pour elle"
$script:ContentOff = @{}; Set-ContentOff $r6d
$off6 = "$($script:ContentOff.Count)/$([bool](Test-ContentOff $ccAdf))"
$rsOff = New-CcRep @{ Image = $ccAdf }; Start-ContentRef $rsOff; $sureOff = $rsOff.Content.Sure.Count
$script:ContentOff = @{}
$rsOn = New-CcRep @{ Image = $ccAdf }; Start-ContentRef $rsOn; $sureOn = $rsOn.Content.Sure.Count
$r6e = New-CcRep2 $false; foreach ($k in '0.0', '0.1') { $r6e.State[$k].Content = 'diff' }; $r6e.Safety = $true; Set-ContentOff $r6e; $off6e = $script:ContentOff.Count
$r6f = New-CcRep2 $false; foreach ($k in '0.0', '0.1', '1.0') { $r6f.State[$k].Content = 'diff' }; Set-ContentOff $r6f; $off6f = $script:ContentOff.Count
Chk 'D6' ($v6.Text -ceq $w6 -and $v6.Level -eq 3 -and $v6.Short -ceq "contenu différent de l'image sur 3 piste(s) sur 5" -and $off6 -ceq '1/True' -and $sureOff -eq 0 -and $sureOn -eq 160 -and $off6e -eq 0 -and $off6f -eq 0) "plus de la moitie des pistes differentes sous garde-fou (3 sur 5) : verdict : $($v6.Text) ; la comparaison ne decide plus pour cette image pendant la seance ($off6 ; pistes sures au lancement suivant : $sureOff, contre $sureOn sans cela) ; 2 sur 5, ou sans garde-fou : rien de memorise ($off6e, $off6f)"

# G4 (rc10) : plus de passe confiee a la verification de gw : ni Get-GwVerifyBase, ni accord de gw (GwOk, PassGw), ni
# essais de gw du controle (GwRetries) dans les modules ; plus d etat « gw » d une piste
$srcAll = (@(Get-ChildItem -LiteralPath $mods -Filter '*.ps1' -File) | ForEach-Object { [System.IO.File]::ReadAllText($_.FullName) }) -join "`n"
$g4Hits = @([regex]::Matches($srcAll, 'Get-GwVerifyBase|GwOk|PassGw|GwRetries|Content -ceq ''gw''') | ForEach-Object { $_.Value } | Sort-Object -Unique)
Chk 'G4' (-not $all.ContainsKey('Get-GwVerifyBase') -and $g4Hits.Count -eq 0) "la comparaison decide seule : aucune passe reecrite avec la verification de gw ni accord de gw dans les modules (restes : $(if ($g4Hits.Count) { $g4Hits -join ', ' } else { 'aucun' }))"

# G5 (rc10) : facteur extrapole de la 4e passe de la mesure sur l image, au journal (Format-ContentKGuess, 276)
$g5f = Join-Path $here 'gen-facteur-extrapole.ps1'
[System.IO.File]::WriteAllText($g5f, [string]$all['Format-ContentKGuess'].Extent.Text, (New-Object System.Text.UTF8Encoding($true)))
. $g5f
Remove-Item -LiteralPath $g5f -Force
$ci5 = [System.Globalization.CultureInfo]::CurrentCulture
$g5 = @((Format-ContentKGuess 1.234), (Format-ContentKGuess 3.0), (Format-ContentKGuess 3.01), (Format-ContentKGuess 500.0), (Format-ContentKGuess ([double]::NaN)), (Format-ContentKGuess ([double]::PositiveInfinity)))
$w5 = @(('k ≈ ' + (1.234).ToString('0.00', $ci5)), ('k ≈ ' + (3.0).ToString('0.00', $ci5)), 'k au-delà de 3', 'k au-delà de 3', 'k au-delà de 3', 'k au-delà de 3')
Chk 'G5' (($g5 -join ' | ') -ceq ($w5 -join ' | ')) "facteur estime au journal de la 4e passe : $($g5 -join ' | ')"

# D7 : ecriture sans la verification de gw, comparaison non lancee (Rep.Content absent) : erreur, et la verification de gw
# est gardee ensuite pour toute image ; avec la verification de gw : rien
$r7a = New-CcRep @{ Image = $ccAdf; ByContent = $true }; $r7a.Content = $null
$v7a = Get-ContentVerdict $r7a $false; $v7g = Get-ContentVerdict $r7a $true
$script:ContentOff = @{}; Set-ContentOff $r7a; $off7 = "$($script:ContentOff.Count)/$([bool]$script:ContentOff.ContainsKey('*'))"
$r7b = New-CcRep @{ Image = $ccAdf; ByContent = $false }; $r7b.Content = $null
$v7b = Get-ContentVerdict $r7b $false
$script:ContentOff = @{}; Set-ContentOff $r7b; $off7b = $script:ContentOff.Count; $script:ContentOff = @{}
$w7 = " ; contenu non vérifié (comparaison non lancée), alors que la vérification de gw n'était pas demandée  ->  réécrivez l'image : la vérification de gw sera gardée"
Chk 'D7' ($v7a.Text -ceq $w7 -and $v7a.Level -eq 3 -and $v7a.Short -ceq 'contenu de la disquette non vérifié' -and $v7g.Text -ceq '' -and $off7 -ceq '1/True' -and $v7b.Text -ceq '' -and $v7b.Level -eq 0 -and $off7b -eq 0) "ecriture sans la verification de gw, comparaison non lancee : verdict d erreur ($($v7a.Text)), verification de gw gardee ensuite pour toute image ($off7) ; apres une erreur de gw, ou avec la verification de gw : rien"

# D8 : arret du controle (vraie Stop-WriteCheck, bouchons autour) : pistes encore differentes dites ; ecriture sans la
# verification de gw arretee avant toute comparaison : dit
$stopFn = $all['Stop-WriteCheck'].Extent.Text
$gen8 = Join-Path $here 'gen-arret.ps1'
[System.IO.File]::WriteAllText($gen8, ((@($stopFn) + @('Get-RepBlankText', 'Set-RestoreRepRules' | ForEach-Object { $all[$_].Extent.Text })) -join "`r`n`r`n"), (New-Object System.Text.UTF8Encoding($true)))
function Exit-CheckTab { }
function Set-WCalVerdict($t, $i) { }
function Complete-TargetWriteMemory($ok, $rep = $null) { }
function Set-QualityStale($w) { }
function Update-RepPartial { }
function Complete-WriteCheck([switch]$GwError) { }
. $gen8
$script:EraseLog = $null
$script:RLog.Clear()
$script:Rep = New-CcRep2 $true
$script:Rep.State['0.1'].Content = 'diff'; $script:Rep.State['2.0'].Content = 'diff'; $script:Rep.Content.Done['0.1'] = 3
Stop-WriteCheck
$l8a = @($script:RLog)
$script:RLog.Clear()
$script:Rep = New-CcRep2 $true
Stop-WriteCheck
$l8b = @($script:RLog)
$script:RLog.Clear()
$script:Rep = New-CcRep2 $false
Stop-WriteCheck
$l8c = @($script:RLog)
$want8a = @('Contrôle après écriture interrompu.', "Contrôle interrompu : le contenu de 2 piste(s) diffère encore de l'image : $(& $tl @('0.1', '2.0')). Réécrivez l'image.")
$want8b = @('Contrôle après écriture interrompu.', "La vérification de gw n'était pas demandée pour cette écriture : le contenu de la disquette n'est pas vérifié. Réécrivez l'image.")
Chk 'D8' (($l8a -join ' | ') -ceq ($want8a -join ' | ') -and ($l8b -join ' | ') -ceq ($want8b -join ' | ') -and ($l8c -join ' | ') -ceq 'Contrôle après écriture interrompu.' -and $null -eq $script:Rep) "arret du controle : pistes encore differentes dites ($($l8a[-1])) ; ecriture sans la verification de gw arretee avant toute comparaison : $($l8b[-1]) ; avec la verification de gw et rien de different : la ligne d arret seule"
# D8b (12.15, etape 12p) : copie d une restauration : comparee a l original ; sur l original lui-meme, relancer n est pas conseille.
# Etat reel d « Arreter » (540) : Stop-Restore est passe, $script:Restore est deja nul ; la vraie Set-RestoreRepRules (300) a note
# la restauration dans le controle (Rep.Rst). Pistes effacees et non reecrites de la passe : jamais « reecrivez l image »
$e8b = @()
function Stop-Restore([string]$why) { }
foreach ($c in @(@('fr', $false, "Contrôle interrompu : le contenu de 2 piste(s) diffère encore de l'original : {0}. Relancez la restauration."), @('en', $false, 'Check interrupted: the content of 2 track(s) still differs from the original: {0}. Start the restoration again.'), @('fr', $true, "Contrôle interrompu : le contenu de 2 piste(s) diffère encore de l'original : {0}."))) {
    $script:RLog.Clear(); $script:Lang = $c[0]; $script:Rep = New-CcRep2 $false; $script:Rep.Content.Orig = 'original.scp'; $script:Restore = @{ OnOriginal = $c[1]; Mode = 'sector' }; Set-RestoreRepRules; $script:Restore = $null
    $script:Rep.Round = 1; $script:Rep.Weak = @('0.1', '2.0'); $script:EraseLog = @{ Owner = 'check'; Round = 1; Erased = @{ '0.1' = $true; '2.0' = $true }; Written = @{ '0.1' = $true } }; $script:Rep.HardPass = ($c[0] -ceq 'en')
    $bl = $(if ($c[0] -ceq 'en') { 'Check after writing: track(s) erased and not rewritten after gw stopped: 2.0. They are blank on the disk. Start the restoration again.' } else { "Contrôle après écriture : piste(s) effacée(s) en haute fréquence et non réécrite(s) après l'arrêt de gw : 2.0. Elles sont vierges sur la disquette." + $(if (-not $c[1]) { ' Relancez la restauration.' }) })
    $script:Rep.State['0.1'].Content = 'diff'; $script:Rep.State['2.0'].Content = 'diff'
    Stop-WriteCheck; $script:Lang = 'fr'; $script:EraseLog = $null
    if (@($script:RLog | Where-Object { $_ -ceq $bl }).Count -ne 1 -or @($script:RLog | Where-Object { $_ -ceq ($c[2] -f (& $tl @('0.1', '2.0'))) }).Count -ne 1 -or @($script:RLog | Where-Object { $_.Contains('image') }).Count -ne 0) { $e8b += "$($c[0]) $($c[1]) : $(@($script:RLog) -join ' | ')" }
}
Chk 'D8b' ($e8b.Count -eq 0) "arret du controle d une copie : contenu different de l original, « Relancez la restauration » sauf sur la disquette d origine ; piste effacee et non reecrite citee sans « reecrivez l image » ; ecarts : $(if ($e8b.Count) { $e8b -join ' // ' } else { 'aucun' })"
if (Test-Path -LiteralPath $gen8) { Remove-Item -LiteralPath $gen8 -Force }

'--- W2. cablage de l etape 2'
$siw = $all['Start-ImageWrite'].Extent.Text; $stw = $all['Stop-WriteCheck'].Extent.Text; $urp = $all['Update-RepPartial'].Extent.Text; $swt = $all['Show-WriteCheckTable'].Extent.Text
$ia = $iwa.IndexOf('Add-ContentCheck $rep $expected'); $ib = $iwa.IndexOf('try { $cdiff = @(Set-ContentVerdicts $rep $expected) }'); $ic = $iwa.IndexOf('if ($m.Bad -or $m.Level -ge 2) { $crit += $k }')
$ja = $cwc.IndexOf('$cv = Get-ContentVerdict $rep ([bool]$GwError)'); $jb = $cwc.IndexOf('$stx = Get-TargetStrictText $rep ([bool]$GwError)')
$ka = $siw.IndexOf('$script:Rep.ByContent = [bool]$vp.ByCheck'); $kb = $siw.IndexOf('try { Start-ContentRef $script:Rep } catch { $script:Rep.Content = $null }'); $kc = $siw.IndexOf('$script:Chain.Enqueue({ Start-WriteCheck })')
$w2 = [ordered]@{
    'analyse : comparaison, etat du contenu, puis classement' = ($ia -gt 0 -and $ib -gt $ia -and $ic -gt $ib)
    'garde-fou : les pistes differentes comptent' = $iwa.Contains("`$s.Bad -or [string]`$s.Content -ceq 'diff' -or (Get-HealthLevel")
    'verdict : contenu avant le critere renforce, niveau releve, bilan court' = ($ja -gt 0 -and $jb -gt $ja -and $cwc.Contains('if ($cv.Text) { $txt += $cv.Text; if ([int]$cv.Level -gt $lvl) { $lvl = [int]$cv.Level } }') -and $cwc.Contains('if ($cv.Short) { $short = [string]$cv.Short }') -and $cwc.Contains('if (-not $GwError) { Set-ContentOff $rep }'))
    'controle abandonne avant toute comparaison, sans la verification de gw : dit' = ($stw.Contains('if (-not $Erasing -and $rep.ByContent -and (-not $rep.Content -or $rep.Content.Done.Count -eq 0)) { Append-Log (T "La vérification de gw n''était pas demandée pour cette écriture : le contenu de la disquette n''est pas vérifié. Réécrivez l''image.") }'.Replace("''", "'")))
    'passe d une piste differente : options de l ecriture, sans la verification de gw (rc10)' = (-not $iwa.Contains('Get-GwVerifyBase') -and -not $iwa.Contains('PassGw') -and -not $siw.Contains('GwRetries') -and $iwa.Contains('# 12.12 rc10 : une piste dont le contenu differe de l image est reecrite avec les options de l ecriture'))
    'etat du contenu sous garde : une erreur arrete la comparaison, pas le controle' = $iwa.Contains('try { $cdiff = @(Set-ContentVerdicts $rep $expected) } catch { if ($rep.Content) { $rep.Content.Why = "$($_.Exception.Message)" } }')
    'passe interrompue : la piste differente reste critique' = $urp.Contains("if (`$rep.State[`$k] -and [string]`$rep.State[`$k].Content -ceq 'diff') { `$mm.Content = 'diff'; if ([int]`$mm.Level -lt 2) { `$mm.Level = 2 } }")
    'tableau : etat du contenu a la suite de l etat (illisible)' = ($swt.Contains("if ([string]`$m.Content -ceq 'diff') { `$mark += (T `", illisible : contenu différent de l'image`") }") -and $swt.Contains("elseif ([string]`$m.Content -ceq 'none') { `$mark += (T ', contenu non vérifié') }") -and -not $swt.Contains('accepté par la vérification de gw'))
    'ecriture : reference lancee des le clic, avant la chaine' = ($ka -gt 0 -and $kb -gt $ka -and $kc -gt $kb)
    'debut du controle : reference seulement si elle n est pas lancee' = $swc.Contains('if (-not $rep.Content) { Start-ContentRef $rep }')
}
# aucune fonction de l etape 2 ne lance gw ni ne touche a la chaine, aux pistes faibles ou a la file ; seule
# Set-ContentVerdicts ecrit l etat d une piste (Content, Level)
$w2b = @($new2 | Where-Object {
    $fd = $all[$_]
    $calls = @($fd.Body.FindAll({ param($x) $x -is $tCmd }, $true) | ForEach-Object { [string]$_.GetCommandName() })
    $code = (@($fd.Extent.Text -split "`r?`n" | Where-Object { $_ -notmatch '^\s*#' }) -join "`n")
    @($calls | Where-Object { @('Start-Gw', 'Invoke-NextChainStep', 'Stop-WriteCheck', 'Complete-WriteCheck', 'Reset-GwSequence', 'Start-RepPending', 'Add-RepReads', 'Append-Log') -contains $_ }).Count -gt 0 -or
    $code -match '\$script:Chain|\.Pending|\.Weak\b|\.Rewrites|\.State\[[^\]]+\]\s*=|\.Round\s*(=|\+\+)' -or ($_ -cne 'Set-ContentVerdicts' -and $code -match '\$m+\.(Level|Content)\s*=|\.State\[[^\]]+\]\.(Level|Content)\s*=')
})
$w2Bad = @($w2.Keys | Where-Object { -not $w2[$_] })
Chk 'W2' ($w2Bad.Count -eq 0 -and $w2b.Count -eq 0) "etape 2 : Invoke-WriteCheckAnalysis compare, pose l etat du contenu puis classe les pistes ; garde-fou ; verdict complete avant le critere renforce ; controle abandonne et passe interrompue ; tableau ; reference lancee des le clic ; les $($new2.Count) fonctions ajoutees ne lancent pas gw, n ecrivent ni journal, ni pistes faibles, ni file, et seule Set-ContentVerdicts ecrit l etat d une piste (en defaut : $(if ($w2b.Count) { $w2b -join ', ' } else { 'aucune' })) ; ecarts : $(if ($w2Bad.Count) { $w2Bad -join ', ' } else { 'aucun' })"

# =====================================================================================================================
'--- R. blanc de piste d un IPF ecarte de la comparaison (raccord d ecriture de gw, 12.13)'
# R1 : fenetres tirees de l image : moitie centrale du blanc de piste, en fractions du tour ; elle passe sur l index quand
# le blanc y est ; aucune sans blanc connu, pour une piste vide, un blanc de moins de 2 ms ou de plus d un demi-tour, avec
# --format ou --diskdefs, pour une autre image
$q5Ipf = Join-Path $imgDir 'fenetres.ipf'
New-CcIpf $q5Ipf @(
    (New-CcTrk 0 0 2 100000 11 50000 4250),            # blanc au milieu du tour
    (New-CcTrk 0 1 2 100000 11 50000 999),             # blanc de 1,998 ms
    (New-CcTrk 1 0 2 100000 11 50000 1000),            # blanc de 2 ms juste
    (New-CcTrk 1 1 2 100000 11 50000 50001),           # blanc de plus d un demi-tour
    (New-CcTrk 2 0 3 100000 5 20000 4000))             # piste de protection : fenetre aussi
$script:FileMemo = $null
$q5W = Get-ContentGapWindows $ccIpf @('write', '--drive=0', '--retries=10')
$q5W2 = Get-ContentGapWindows $q5Ipf @('write')
$q5Near = { param($w, [double]$f0, [double]$f1) ($null -ne $w -and [math]::Abs([double]$w.F0 - $f0) -lt 1e-9 -and [math]::Abs([double]$w.F1 - $f1) -lt 1e-9) }
$r1 = [ordered]@{
    'blanc a l index : fenetre qui passe sur l index' = (& $q5Near $q5W['0.0'] 0.99 0.012)
    'blanc apres l index' = (& $q5Near $q5W['2.1'] 0.007 0.029)
    'blanc de 3 ms centre sur l index' = (& $q5Near $q5W['4.0'] 0.99625 0.00375)
    'piste de protection' = ((& $q5Near $q5W['0.1'] 0.99 0.012) -and (& $q5Near $q5W2['2.0'] 0.17 0.19))
    'blanc inconnu, piste vide : aucune' = (-not $q5W.ContainsKey('3.0') -and -not $q5W.ContainsKey('3.1'))
    'blanc au milieu du tour' = (& $q5Near $q5W2['0.0'] 0.468125 0.489375)
    'blanc de 2 ms juste : fenetre ; un bit de moins : aucune' = ((& $q5Near $q5W2['1.0'] 0.4925 0.4975) -and -not $q5W2.ContainsKey('0.1'))
    'blanc de plus d un demi-tour : aucune' = (-not $q5W2.ContainsKey('1.1'))
    '--format, --diskdefs : aucune' = ((Get-ContentGapWindows $q5Ipf @('write', '--format=amiga.amigados')).Count -eq 0 -and (Get-ContentGapWindows $q5Ipf @('write', '--diskdefs="d:\defs.cfg"')).Count -eq 0)
    'ADF, flux SCP, image absente, sans image : aucune' = ((Get-ContentGapWindows $ccAdf @('write')).Count -eq 0 -and (Get-ContentGapWindows $ccScp @('write')).Count -eq 0 -and (Get-ContentGapWindows (Join-Path $imgDir 'absente.ipf') @('write')).Count -eq 0 -and (Get-ContentGapWindows '' @('write')).Count -eq 0)
}
$q5Rs = New-CcRep @{ Image = $q5Ipf }; Start-ContentRef $q5Rs
$q5Ra = New-CcRep @{ Image = $ccAdf }; Start-ContentRef $q5Ra
$r1['Start-ContentRef garde les fenetres de l image'] = ($q5Rs.Content -and $q5Rs.Content.Gap.Count -eq 3 -and $q5Rs.Content.Gap.ContainsKey('0.0') -and $q5Ra.Content -and $q5Ra.Content.Gap.Count -eq 0)
$r1Bad = @($r1.Keys | Where-Object { -not $r1[$_] })
Chk 'R1' ($r1Bad.Count -eq 0 -and [double]$script:ContentCheckGapMinNs -eq 2000000) "fenetres du blanc de piste : $(@($r1.Keys) -join ' ; ') (en defaut : $(if ($r1Bad.Count) { $r1Bad -join ', ' } else { 'aucun' }))"

# R2 : rang d un intervalle au temps cumule, contre un parcours simple ; R3 : segments d un tour
$q5Cls = New-CcClasses 46000
$q5Ref = ConvertTo-CcRev $q5Cls
function Get-Q5Time($rev, [int]$i) { [double]$t = 0; for ($j = 0; $j -lt $i; $j++) { $t += $rev.Flux[$j] }; return $t }
function Get-Q5Index([int[]]$f, [double]$ns) { [double]$t = 0; for ($j = 0; $j -lt $f.Length; $j++) { if ($t + $f[$j] -gt $ns) { return $j }; $t += $f[$j] }; return $f.Length }
$q5Dur = [double]$q5Ref.DurNs
$q5Ns = @(-5.0, 0.0, 1999.0, ((Get-Q5Time $q5Ref 1) + 0.0), ((Get-Q5Time $q5Ref 33) - 1), ((Get-Q5Time $q5Ref 16750) + 2000), ((Get-Q5Time $q5Ref 30011) + 1), ($q5Dur / 3), ($q5Dur - 1), $q5Dur, ($q5Dur + 1000000))
$q5IdxBad = @($q5Ns | Where-Object { (Get-FluxIndexAt ([int[]]$q5Ref.Flux) $_) -ne (Get-Q5Index ([int[]]$q5Ref.Flux) $_) })
$r2 = ($q5IdxBad.Count -eq 0 -and (Get-FluxIndexAt ([int[]]$q5Ref.Flux) ((Get-Q5Time $q5Ref 16750) + 2000)) -eq 16750 -and (Get-FluxIndexAt ([int[]]$q5Ref.Flux) ($q5Dur + 1)) -eq 46000 -and
       (Get-FluxIndexAt $null 1000.0) -eq 0 -and (Get-FluxIndexAt ([int[]]@(4000, 4000, 4000)) 8000.0) -eq 2 -and (Get-FluxIndexAt ([int[]]@(4000, 4000, 4000)) 7999.0) -eq 1)
Chk 'R2' $r2 "rang de l intervalle au temps cumule : $($q5Ns.Count) instants compares a un parcours simple (en defaut : $($q5IdxBad.Count)) ; avant le debut : 0 ; apres la fin : le nombre d intervalles ; tour absent : 0"
# fenetre : moitie centrale de la zone de remplissage (intervalles 16 000 a 19 000), bornes au milieu d un intervalle
$q5Win = @{ F0 = ((Get-Q5Time $q5Ref 16750) + 2000) / $q5Dur; F1 = ((Get-Q5Time $q5Ref 18250) + 2000) / $q5Dur }
$q5Cut = [int][math]::Ceiling(46000 * $zone / $q5Dur)
$q5S0 = Get-FluxSegments ([int[]]$q5Ref.Flux) $q5Dur $zone
$q5T0 = Get-FluxTrimmed ([int[]]$q5Ref.Flux) $q5Dur $zone
$q5S1 = Get-FluxSegments ([int[]]$q5Ref.Flux) $q5Dur $zone $q5Win
$q5S2 = Get-FluxSegments ([int[]]$q5Ref.Flux) $q5Dur $zone @{ F0 = $q5Win.F1; F1 = $q5Win.F0 }
$q5S3 = Get-FluxSegments $null 0.0 $zone $q5Win
$r3 = ($q5S0.Count -eq 1 -and $q5S0[0].Length -eq $q5T0.Length -and $q5S0[0][0] -eq $q5T0[0] -and $q5S0[0][$q5T0.Length - 1] -eq $q5T0[$q5T0.Length - 1] -and
       $q5S1.Count -eq 2 -and $q5S1[0].Length -eq (16750 - $q5Cut) -and $q5S1[1].Length -eq (46000 - $q5Cut - 18250) -and $q5S1[0][0] -eq $q5Ref.Flux[$q5Cut] -and $q5S1[1][0] -eq $q5Ref.Flux[18250] -and
       $q5S2.Count -eq 1 -and $q5S2[0].Length -eq 1500 -and $q5S2[0][0] -eq $q5Ref.Flux[16750] -and $q5S3.Count -eq 2 -and $q5S3[0].Length -eq 0 -and $q5S3[1].Length -eq 0)
Chk 'R3' $r3 "segments : sans fenetre, le tour sans la zone de l index ($($q5S0[0].Length) intervalles, comme Get-FluxTrimmed) ; fenetre au milieu du tour : $($q5S1[0].Length) + $($q5S1[1].Length) intervalles de part et d autre ; fenetre qui passe sur l index : un segment de $($q5S2[0].Length) ; tour absent : segments vides"

# R4 : raccord d ecriture au milieu du blanc (un intervalle de trois cellules, deux intervalles perdus) : compte sans la
# fenetre, ecarte avec elle ; une difference dans les donnees, avant ou apres le blanc, ou dans le quart du blanc garde
# de chaque cote, compte toujours ; blanc a l index et raccord 1,6 ms apres lui : fenetre qui passe sur l index
$q5Spl = [int[]](@($q5Cls[0..17499]) + @(3) + @($q5Cls[17503..45999]))
$q5Three = { param($c) New-CcRevs (ConvertTo-CcRev $c 1.012 200) (ConvertTo-CcRev $c 1.012 200) (ConvertTo-CcRev $c 1.011 200) }
$q5Chg = { param($c, [int]$i) $x = [int[]]$c.Clone(); $x[$i] = $(if ($x[$i] -eq 4) { 2 } else { 4 }); , $x }
$q5a = Compare-TrackContent $q5Ref (& $q5Three $q5Spl) ($cell * 1.012) $zone
$q5b = Compare-TrackContent $q5Ref (& $q5Three $q5Spl) ($cell * 1.012) $zone $q5Win
$q5c = Compare-TrackContent $q5Ref (& $q5Three (& $q5Chg $q5Spl 9000)) ($cell * 1.012) $zone $q5Win
$q5d = Compare-TrackContent $q5Ref (& $q5Three (& $q5Chg $q5Spl 30000)) ($cell * 1.012) $zone $q5Win
$q5e = Compare-TrackContent $q5Ref (& $q5Three (& $q5Chg $q5Spl 16300)) ($cell * 1.012) $zone $q5Win
$q5f = Compare-TrackContent $q5Ref (& $q5Three $q5Cls) ($cell * 1.012) $zone $q5Win
$q5ClsI = Add-CcIndexGap (New-CcClasses 46000) 1000
$q5RefI = ConvertTo-CcRev $q5ClsI
$q5SplI = [int[]]$q5ClsI.Clone(); $q5SplI[400] = 3
$q5WinI = @{ F0 = ((Get-Q5Time $q5RefI 45250) + 2000) / [double]$q5RefI.DurNs; F1 = ((Get-Q5Time $q5RefI 750) + 2000) / [double]$q5RefI.DurNs }
$q5g = Compare-TrackContent $q5RefI (& $q5Three $q5SplI) ($cell * 1.012) $zone
$q5h = Compare-TrackContent $q5RefI (& $q5Three $q5SplI) ($cell * 1.012) $zone $q5WinI
$q5i = Compare-TrackContent $q5RefI (& $q5Three (& $q5Chg $q5SplI 20000)) ($cell * 1.012) $zone $q5WinI
$r4 = ($q5a -and [int]$q5a.Miss -ge 1 -and $q5b -and [int]$q5b.Miss -eq 0 -and [int]$q5b.Blocks -gt 1000 -and [int]$q5c.Miss -ge 1 -and [int]$q5d.Miss -ge 1 -and [int]$q5e.Miss -ge 1 -and [int]$q5f.Miss -eq 0 -and
       [int]$q5g.Miss -ge 1 -and [int]$q5h.Miss -eq 0 -and [int]$q5i.Miss -ge 1)
Chk 'R4' $r4 "raccord au milieu du blanc : sans la fenetre $(Get-CcText $q5a), avec $(Get-CcText $q5b) sur $($q5b.Blocks) blocs ; difference dans les donnees avant le blanc $(Get-CcText $q5c), apres $(Get-CcText $q5d), dans le quart garde du blanc $(Get-CcText $q5e) ; piste sans raccord $(Get-CcText $q5f) ; blanc a l index, raccord 1,6 ms apres lui : sans $(Get-CcText $q5g), avec la fenetre qui passe sur l index $(Get-CcText $q5h), donnees differentes $(Get-CcText $q5i)"

# R5 : vraie Add-ContentCheck sur des fichiers SCP : la piste dont la fenetre est connue (Rep.Content.Gap) n est plus
# donnee differente par son raccord ; sans fenetre, ou avec un Rep.Content sans la cle Gap : comme avant
$q5RefScp = Join-Path $script:TempDir 'contenu-ref-raccord.scp'
$q5RdScp = Join-Path $script:TempDir 'check-raccord-r0.scp'
Write-CcScp $q5RefScp @{ 6 = @((ConvertTo-CcRev25 $q5Cls), (ConvertTo-CcRev25 $q5Cls)) } 2
Write-CcScp $q5RdScp @{ 6 = @((ConvertTo-CcRev25 $q5Spl 1.01 150), (ConvertTo-CcRev25 $q5Spl 1.01 150), (ConvertTo-CcRev25 $q5Spl 1.01 150)) } 3
function New-Q5Rep($gap, [bool]$noKey = $false) {
    $r = New-CcRep @{ Image = $q5Ipf; Scps = @($q5RdScp); Ignore = $null }
    $r.State['3.0'] = @{ Cell = 2020.0; Missing = $false; Bad = $false; Level = 0 }
    $r.Content = @{ Path = $q5RefScp; Proc = (New-CcProc); Why = ''; Ref = $null; Done = @{}; Skip = @{}; Sure = @{}; Guard = @{}; Unsure = @{}; By = $false }
    if (-not $noKey) { $r.Content.Gap = $gap }
    return $r
}
$q5R1 = New-Q5Rep @{ '3.0' = $q5Win }; Add-ContentCheck $q5R1 @('3.0')
$q5R2 = New-Q5Rep @{}; Add-ContentCheck $q5R2 @('3.0')
$q5R3 = New-Q5Rep $null $true; Add-ContentCheck $q5R3 @('3.0')
$q5R4 = New-Q5Rep @{ '2.0' = $q5Win }; Add-ContentCheck $q5R4 @('3.0')
$r5 = (-not $q5R1.Content.Why -and $q5R1.Content.Done.ContainsKey('3.0') -and [int]$q5R1.Content.Done['3.0'] -eq 0 -and [int]$q5R2.Content.Done['3.0'] -ge 1 -and -not $q5R3.Content.Why -and [int]$q5R3.Content.Done['3.0'] -ge 1 -and [int]$q5R4.Content.Done['3.0'] -ge 1 -and
       (Get-ContentCheckText $q5R1) -clike "*1 piste(s) comparée(s) au flux que gw tire de l'image, aucune différence*" -and (Get-ContentCheckText $q5R2) -clike '*1 différente(s) : 3.0*')
Chk 'R5' $r5 "Add-ContentCheck : piste 3.0 au raccord dans le blanc : $($q5R1.Content.Done['3.0']) bloc(s) different(s) avec sa fenetre, $($q5R2.Content.Done['3.0']) sans fenetre, $($q5R3.Content.Done['3.0']) sans la cle Gap, $($q5R4.Content.Done['3.0']) avec la fenetre d une autre piste ; ligne du journal : « $(Get-ContentCheckText $q5R1) »"
foreach ($p in @($q5Ipf, $q5RefScp, $q5RdScp)) { if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Force } }

foreach ($p in @($gen, $refFile, $rd0, $rd1, $bad, $ref2, $rd2, $rd3, $ccAdf, $ccIpf, $ccIpfOk, $ccScp)) { if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Force } }
$nk = if ($script:Fail) { ' ; NON CONFORMES : ' + (@($script:FailIds) -join ', ') } else { '' }
"=== bilan logic-controle-contenu : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$nk ; $([int]$sw.Elapsed.TotalSeconds) s"
if ($script:Fail) { exit 1 }
exit 0
