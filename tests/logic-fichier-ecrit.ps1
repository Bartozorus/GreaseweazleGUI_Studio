param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci)
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.15 rc2 (etape 5 : A1, A5, B4, B5, D6) : fichier ecrit d une copie de flux SCP, « <original> - ecriture.scp ».
# Fonctions reelles des modules (toutes les fonctions des modules 1xx a 3xx, chargees par dot-source d un fichier de travail),
# etat de 040, bloc C# de 030 (ScpStats, ScpSplice : le bloc tel quel, aucun type nouveau), SCP factices fabriques ici
# (aucune donnee reelle), relus par une transcription de gw 1.23 (SCP.from_bytes, get_track, flux_for_writeout, ligne
# « Writing Track ») ecrite ici, independante des fonctions testees.
#  F1  Get-ScpByteSum : somme des octets egale a une boucle (longueurs 0 a 70 001, tranches de 32 768, octets 0 et 255).
#  F2  ConvertTo-ScpBe16 : mots gros-boutistes.
#  F3  Get-ScpExtBlock : sans bloc, bloc WRSP lu, bloc plus long que la place avant la premiere piste (ignore par gw).
#  F4  New-FluxWriteImage, aucun fichier : image non SCP, bloc deja present, aucun point ni piste regularisee, un seul tour,
#      fichier non indexe (bloc WRSP impossible).
#  F5  A1 seul : decalages +692, pistes identiques octet pour octet, pied de page decale, somme de controle ; relecture par
#      la transcription de gw : « Write all » et fin d ecriture sur la transition du point (reste 0) aux pistes avec un
#      point, « Terminate at index » ailleurs ; valeurs du plan.
#  F6  B4 seul : meme taille, aucun bloc, classes identiques tour par tour, duree a un tic pres, 1 ms brute a chaque bout,
#      tour 2 brut, pistes gardees identiques, « Terminate at index » partout.
#  F7  B4, gardes : cellule absente ou hors double densite, intervalle de 65 536 tics ou plus : pistes brutes.
#  F8  B4 puis A1 : valeur recalculee sur le flux ecrit, a 64 cellules au plus de celle de l original, meme transition ;
#      point decale de plus de 64 cellules : 0 (« Terminate at index »).
#  F9  nom et dossier du fichier derive ; F10 options exclues ; F11 Test-RestoreRegularWanted ; F12 Get-ImageFamily d un
#      SCP : 'std' (meme a cellule haute densite : la garde de cellule de chaque piste s applique).
#  F13 Invoke-FluxWritePrep : chemin de la rc1 (P-2, P-1) : ADF, format choisi, reglages decoches, option exclue, bloc deja
#      present, SCP sans point ; fichier derive avec un plan : chemin rendu, FluxWrite, journal, rien a cote de l image de
#      l onglet ; restauration regularisee : fichier a cote de l original, pistes gardees, ligne sans courbe.
#  F14 B3b : ligne du facteur non applique effacee quand le flux est regularise.
#  F15 Get-WriteErasePasses (soignee, rapide, restauration, original) ; 12.15 rc3 : restauration, 1 (attendu change).
#  F16 D6 : Format-CalDuration ; duree du rapport avant les lignes « Fin d ecriture » ; mesure sur l image comptee.
#  F17 Read-GwOutput : ligne « Writing Track » lue (Write all, Terminate at index, autre).
#  F18 Test-FluxWriteGwSplice : pistes ou gw n a pas suivi le point.
#  F19 Get-SlipNoRewrite et Get-ContentSpliceLines : une reecriture au plus pour un decalage seul ; trois cas.
#  F20 Get-RestoreSpliceView et Update-RestoreSpliceWarn : points ecrits seulement.
#  F21 Start-ImageWrite (arbre syntaxique) : chemin de l image remplace par celui que rend Invoke-FluxWritePrep, appel
#      seulement pour un SCP ; reecritures du controle sur Rep.WriteImage.
#  F22 Octets de l image jamais affectes par une instruction « = if (...) { ... } » dans les fonctions qui les lisent
#      (la sortie de l instruction deroule le tableau d octets en object[] : rejeu du 20/12/2026, plus de 15 min pour une
#      image de 68 Mo regularisee au lieu de quelques secondes).
#  F16b (etape 7) Get-WrModeMinutes : flux brut sans cout de verification de gw (Test-RawFluxWrite reelle).
#  F23 (etape 7) instruction reelle de Start-ImageWrite apres la vraie Invoke-FluxWritePrep : Restore.Regular faux quand
#      aucune piste n est regularisee (ligne du facteur gardee), vrai sinon (ligne effacee).
#  F24 (12.15 rc3) piste au raccord du duplicateur (Restore.Read.JoinKeys) : regularisee, trou et bouts de 1 ms intacts, suite
#      des classes et duree gardees ; intervalles ambigus (dans leur classe, a plus de 0,30 cellule) : plus de 4 dans le tour
#      0 ou le tour 1, hors des bouts, piste brute et motif au journal ; 4, ou seulement dans les bouts : regularisee.
#  F25 (12.15 rc3) piste au raccord ET dans un autre ensemble (dont ZoneFail, zones non cherchees) : brute.
#  F26 (12.15 rc3) bouts bruts plus courts que la zone de l index : pistes au raccord brutes, motif au journal.
#  F27 (12.15 rc3) analyse d une image SCP par Start-ImageWrite (instruction reelle) : pistes deja au-dela du jitter « bon »
#      (ImageSrcJit), gardees avec les pistes faibles de l image (ScpWeakCache.Jit), rien pour une image ecrite avec un format.
# Non couvert : ScpSplice.Plan sur un vrai flux (rejeu hors depot, et logic-csharp-raccord), gw et le materiel, l ecriture
# physique d un bloc WRSP, Start-ImageWrite execute avec un SCP.
$ErrorActionPreference = 'Stop'
Import-TestWinForms
$here = Get-TestWorkDir $MyInvocation.MyCommand.Path $Work
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$mods = Join-Path $Wt 'src\modules'
$script:NChk = 0; $script:Fail = 0; $script:FailIds = @()
function Chk([string]$id, [bool]$ok, [string]$d) {
    $script:NChk++
    $v = 'conforme'; if (-not $ok) { $script:Fail++; $script:FailIds += $id; $v = 'NON CONFORME' }
    '{0,-8} {1,-12} {2}' -f $id, $v, $d
}
function Get-List($a) { $x = @($a); if ($x.Count -eq 0) { return 'aucun' }; return ($x -join ' ; ') }
$tFn = [System.Management.Automation.Language.FunctionDefinitionAst]
$tCmd = [System.Management.Automation.Language.CommandAst]
function Get-FeAst([string]$path) {
    $tk = $null; $er = $null
    $a = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tk, [ref]$er)
    if (@($er).Count) { throw "erreurs de syntaxe dans $path : $(@($er)[0].Message)" }
    return $a
}
foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '01*-i18n*.ps1' | Sort-Object Name)) { . $f.FullName }
$script:Lang = 'fr'
. (Join-Path $mods '040-etat-formats.ps1')
$cs = @((Get-FeAst (Join-Path $mods '030-csharp.ps1')).FindAll({ param($x) $x -is $tCmd -and $x.GetCommandName() -eq 'Add-Type' -and $x.Extent.Text -like '*class ScpStats*' }, $true))
if ($cs.Count -ne 1) { throw "statement Add-Type ScpStats : $($cs.Count)" }
$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine($cs[0].Extent.Text)
$fnAst = @{}
foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '*.ps1' -File | Where-Object { $_.Name -match '^[1-3]\d\d-fn-' } | Sort-Object Name)) {
    foreach ($fd in (Get-FeAst $f.FullName).FindAll({ param($x) $x -is $tFn }, $false)) { [void]$sb.AppendLine($fd.Extent.Text); $fnAst[$fd.Name] = $fd }
}
# B3b : instruction reelle de Get-WriteFactorPlan, rejouee seule
$b3 = @($fnAst['Get-WriteFactorPlan'].Body.FindAll({ param($x) $x -is [System.Management.Automation.Language.IfStatementAst] -and $x.Extent.Text.StartsWith('if ($r.Line -and $script:Restore') }, $true))
if ($b3.Count -ne 1) { throw "instruction B3b de Get-WriteFactorPlan : $($b3.Count)" }
[void]$sb.AppendLine("function Invoke-FeB3b(`$r, [string]`$img, [string]`$fmt) {`r`n" + $b3[0].Extent.Text + "`r`nreturn `$r`r`n}")
# F17 : instruction reelle de Read-GwOutput (lecture de la ligne « Writing Track »)
$g17 = @($fnAst['Read-GwOutput'].Body.FindAll({ param($x) $x -is [System.Management.Automation.Language.IfStatementAst] -and $x.Extent.Text.StartsWith('if ($null -ne $script:WriteSplice') }, $true))
if ($g17.Count -ne 1) { throw "instruction WriteSplice de Read-GwOutput : $($g17.Count)" }
[void]$sb.AppendLine("function Invoke-FeGwLine([string]`$l) {`r`n" + $g17[0].Extent.Text + "`r`n}")
# F23 (etape 7) : instruction reelle de Start-ImageWrite qui remet Restore.Regular a faux quand rien n est regularise
$r23 = @($fnAst['Start-ImageWrite'].Body.FindAll({ param($x) $x -is [System.Management.Automation.Language.IfStatementAst] -and $x.Extent.Text.StartsWith('if ($script:Restore -and $script:Restore.Regular -and -not') }, $true))
if ($r23.Count -ne 1) { throw "instruction Restore.Regular de Start-ImageWrite : $($r23.Count)" }
[void]$sb.AppendLine("function Invoke-FeRegReset {`r`n" + $r23[0].Extent.Text + "`r`n}")
# F27 (12.15 rc3) : instruction reelle de Start-ImageWrite qui analyse l image SCP de l onglet
$a27 = @($fnAst['Start-ImageWrite'].Body.FindAll({ param($x) $x -is [System.Management.Automation.Language.IfStatementAst] -and $x.Extent.Text.StartsWith('if (-not $script:Restore -and $script:ScpStatsOk -and [System.IO.Path]::GetExtension($txtWFile.Text)') }, $true))
if ($a27.Count -ne 1) { throw "analyse SCP de Start-ImageWrite : $($a27.Count)" }
[void]$sb.AppendLine("function Invoke-FeScpScan {`r`n" + $a27[0].Extent.Text + "`r`n}")
# Instruction reelle qui remet la liste a vide au debut de chaque ecriture, avant cette analyse
$z27 = @($fnAst['Start-ImageWrite'].Body.FindAll({ param($x) $x -is [System.Management.Automation.Language.AssignmentStatementAst] -and $x.Extent.Text -ceq '$script:ImageSrcJit = $null' }, $true))
if ($z27.Count -ne 1 -or $z27[0].Extent.StartOffset -gt $a27[0].Extent.StartOffset) { throw "remise a vide d ImageSrcJit dans Start-ImageWrite : $($z27.Count)" }
[void]$sb.AppendLine("function Invoke-FeScpReset {`r`n" + $z27[0].Extent.Text + "`r`n}")
$gen = Join-Path $here 'gen-fichier-ecrit.ps1'
[System.IO.File]::WriteAllText($gen, $sb.ToString(), (New-Object System.Text.UTF8Encoding($true)))
. $gen
Remove-Item -LiteralPath $gen -Force
$script:FeLog = New-Object System.Collections.Generic.List[string]
function Append-Log([string]$text, $raw = $false) { $script:FeLog.Add($text) }
function Add-UiTiming([string]$what, [double]$ms) { }
$stOp = New-Object System.Windows.Forms.Label; $status = New-Object System.Windows.Forms.Label
$cmbDrive = New-Object System.Windows.Forms.ComboBox; $cmbDrive.Text = 'A'
$script:TempDir = Join-Path $here 'tmp'
if (-not (Test-Path -LiteralPath $script:TempDir)) { [void](New-Item -ItemType Directory -Path $script:TempDir -Force) }
$script:Settings = @{}; foreach ($k in @($script:SettingDefs.Keys)) { if (-not $script:SettingDefs[$k].Var) { $script:Settings[$k] = $script:SettingDefs[$k].Def } }
$script:DriveCurves = @{}; $script:DriveReg = [ordered]@{}; $script:Restore = $null; $script:ScpStatsOk = $true
$img = Join-Path $here 'img'
if (Test-Path -LiteralPath $img) { Remove-Item -LiteralPath $img -Recurse -Force }
[void](New-Item -ItemType Directory -Path $img -Force)
"logic-fichier-ecrit : $Wt ; $($PSVersionTable.PSEdition) $($PSVersionTable.PSVersion)"

# ---------------------------------------------------------------- SCP factices
# Flux en tics de 25 ns : intervalles de 2, 3 ou 4 cellules de 80 tics (2 000 ns), ecart de -8 a +8 tics (graine fixe)
$script:Rnd = New-Object System.Random 1215
function New-FeFlux([int]$n, [int]$cell = 80, [int]$jit = 8) {
    $a = New-Object int[] $n
    for ($i = 0; $i -lt $n; $i++) { $a[$i] = $script:Rnd.Next(2, 5) * $cell + $script:Rnd.Next(-$jit, $jit + 1) }
    return , $a
}
function ConvertTo-FeBe([int[]]$v) {
    # Encodage SCP independant de ConvertTo-ScpBe16 : mot nul pour chaque tranche de 65 536 tics
    $l = New-Object System.Collections.Generic.List[byte]
    foreach ($x in $v) {
        $r = $x
        while ($r -ge 65536) { $l.Add(0); $l.Add(0); $r -= 65536 }
        $l.Add([byte][math]::Floor($r / 256)); $l.Add([byte]($r % 256))
    }
    return , $l.ToArray()
}
function Get-FeSum([int[]]$v) { [long]$s = 0; foreach ($x in $v) { $s += $x }; return $s }
function Set-FeU32([byte[]]$b, [int]$at, [long]$v) { [Array]::Copy([BitConverter]::GetBytes([uint32]$v), 0, $b, $at, 4) }
function New-FeScp([hashtable]$trk, [int]$revs, [int]$flags = 1, [switch]$Footer, [hashtable]$idxDelta = @{}, [byte[]]$ext = $null) {
    # $trk : numero de piste -> tableau de tours (int[] en tics) ; index de chaque tour = sa duree (+ $idxDelta[tn] au tour 0)
    $body = New-Object System.Collections.Generic.List[byte]
    $base = 0x2b0; if ($ext) { $base += $ext.Length }
    $table = @{}
    foreach ($tn in @($trk.Keys | Sort-Object)) {
        $rv = $trk[$tn]; $th = New-Object byte[] (4 + 12 * $revs)
        [Array]::Copy([System.Text.Encoding]::ASCII.GetBytes('TRK'), 0, $th, 0, 3); $th[3] = [byte]$tn
        $o = 4 + 12 * $revs; $datas = @()
        for ($r = 0; $r -lt $revs; $r++) {
            $dd = ConvertTo-FeBe $rv[$r]; $datas += , $dd
            $ix = Get-FeSum $rv[$r]; if ($r -eq 0 -and $idxDelta.ContainsKey($tn)) { $ix += [long]$idxDelta[$tn] }
            Set-FeU32 $th (4 + 12 * $r) $ix; Set-FeU32 $th (8 + 12 * $r) ($dd.Length / 2); Set-FeU32 $th (12 + 12 * $r) $o
            $o += $dd.Length
        }
        $table[$tn] = $base + $body.Count
        $body.AddRange($th); foreach ($dd in $datas) { $body.AddRange([byte[]]$dd) }
    }
    $foot = $null
    if ($Footer) {
        # Pied de page : chaine de 8 octets puis 48 octets (6 decalages absolus, dates, versions, « FPCS »)
        $strAt = $base + $body.Count
        $body.AddRange([byte[]]@(6, 0)); $body.AddRange([System.Text.Encoding]::ASCII.GetBytes('Studio'))
        $foot = New-Object byte[] 48
        Set-FeU32 $foot 0 $strAt
        [Array]::Copy([System.Text.Encoding]::ASCII.GetBytes('FPCS'), 0, $foot, 44, 4)
        $flags = $flags -bor 0x20
    }
    $n = $base + $body.Count; if ($foot) { $n += 48 }
    $out = New-Object byte[] $n
    [Array]::Copy([System.Text.Encoding]::ASCII.GetBytes('SCP'), 0, $out, 0, 3); $out[3] = 0x19; $out[4] = 0x04; $out[5] = [byte]$revs
    $out[6] = [byte](@($trk.Keys | Sort-Object)[0]); $out[7] = [byte](@($trk.Keys | Sort-Object)[-1]); $out[8] = [byte]$flags
    foreach ($tn in @($table.Keys)) { Set-FeU32 $out (16 + 4 * $tn) $table[$tn] }
    if ($ext) { [Array]::Copy($ext, 0, $out, 0x2b0, $ext.Length) }
    $body.CopyTo($out, $base)
    if ($foot) { [Array]::Copy($foot, 0, $out, $n - 48, 48) }
    Set-FeU32 $out 12 (Get-FeLoopSum $out 16 ($n - 16))
    return , $out
}
function Get-FeLoopSum([byte[]]$d, [int]$off, [int]$len) { [long]$s = 0; for ($i = $off; $i -lt $off + $len; $i++) { $s += $d[$i] }; return ($s % 4294967296) }

# ---------------------------------------------------------------- transcription de gw 1.23 (relecture et ecriture d un SCP)
function Read-FeGw([byte[]]$dat) {
    # SCP.from_bytes, SCP.get_track, Flux.flux_for_writeout (cue_at_index = True : « gw write » sans --fake-index) et la
    # fin de la ligne « Writing Track » : 'Write all' ou 'Terminate at index'. Rend @{ CsOk ; ExtOk ; Tracks : numero ->
    # @{ Splice ; Line ; N (intervalles ecrits) ; Remain (reste final) ; Revs } }
    $res = @{ CsOk = ((Get-FeLoopSum $dat 16 ($dat.Length - 16)) -eq [long][BitConverter]::ToUInt32($dat, 12)); ExtOk = $false; Tracks = @{} }
    $nrRevs = [int]$dat[5]; $cued = ((([int]$dat[8]) -band 1) -eq 1) -or $nrRevs -eq 1
    $offs = New-Object long[] 168; for ($i = 0; $i -lt 168; $i++) { $offs[$i] = [long][BitConverter]::ToUInt32($dat, 16 + 4 * $i) }
    $nT = 168
    for ($i = 0; $i -lt $nT; $i++) { $o = $offs[$i]; if ($o -eq 0 -or $o -ge 0x2b0) { continue }; $nT = [int]([math]::Floor($o / 4) - 4) }
    $minT = [long]::MaxValue; for ($i = 0; $i -lt $nT; $i++) { if ($offs[$i] -ne 0 -and $offs[$i] -lt $minT) { $minT = $offs[$i] } }
    $spl = $null
    if ($dat.Length -ge 0x2b8 -and [System.Text.Encoding]::ASCII.GetString($dat, 0x2b0, 4) -ceq 'EXTS') {
        $el = [long][BitConverter]::ToUInt32($dat, 0x2b4)
        if (0x2b8 + $el -le $minT) {
            $res.ExtOk = $true
            $pos = 0x2b8; $end = 0x2b8 + $el
            while ($end - $pos -ge 8) {
                $cs4 = [System.Text.Encoding]::ASCII.GetString($dat, $pos, 4); $cl = [long][BitConverter]::ToUInt32($dat, $pos + 4); $pos += 8
                if ($cs4 -ceq 'WRSP' -and $cl -ge 169 * 4) { $spl = New-Object long[] 168; for ($t = 0; $t -lt 168; $t++) { $spl[$t] = [long][BitConverter]::ToUInt32($dat, $pos + 4 + 4 * $t) } }
                $pos += $cl
            }
        }
    }
    for ($tn = 0; $tn -lt $nT; $tn++) {
        $to = $offs[$tn]; if ($to -eq 0) { continue }
        $il = @(); $last = -1
        for ($r = 0; $r -lt $nrRevs; $r++) { $tk = [long][BitConverter]::ToUInt32($dat, [int]($to + 4 + 12 * $r)); $nr = [long][BitConverter]::ToUInt32($dat, [int]($to + 8 + 12 * $r)); if ($tk -ne 0 -and $nr -ne 0) { $last = $r } }
        if ($last -lt 0) { continue }
        $first = 0; if (-not $cued -and $last -gt 0) { $first = 1 }
        for ($r = $first; $r -le $last; $r++) { $il += [long][BitConverter]::ToUInt32($dat, [int]($to + 4 + 12 * $r)) }
        $sOff = [long][BitConverter]::ToUInt32($dat, [int]($to + 12 + 12 * $first))
        $eOff = [long][BitConverter]::ToUInt32($dat, [int]($to + 12 + 12 * $last)) + 2 * [long][BitConverter]::ToUInt32($dat, [int]($to + 8 + 12 * $last))
        $fl = New-Object System.Collections.Generic.List[long]; [long]$val = 0
        for ($i = $to + $sOff; $i -lt $to + $eOff; $i += 2) { $x = 256 * [long]$dat[$i] + [long]$dat[$i + 1]; if ($x -eq 0) { $val += 65536; continue }; $fl.Add($val + $x); $val = 0 }
        $sp = [long]0; if ($null -ne $spl) { $sp = $spl[$tn] }
        [long]$remain = $il[0] + $sp; $n = 0
        foreach ($f in $fl) { if ($f -gt $remain) { break }; $n++; $remain -= $f }
        $line = if ($sp -eq 0) { 'Terminate at index' } else { 'Write all' }
        $res.Tracks[$tn] = @{ Splice = $sp; Line = $line; N = $n; Remain = $remain; Revs = $il.Count }
    }
    return $res
}
function Get-FeRev([byte[]]$d, [int]$tn, [int]$r) {
    # Tour $r de la piste $tn, en tics, et sa place (decodage independant)
    [long]$to = [BitConverter]::ToUInt32($d, 16 + 4 * $tn)
    $n = [int][BitConverter]::ToUInt32($d, [int]($to + 8 + 12 * $r)); [long]$o = $to + [BitConverter]::ToUInt32($d, [int]($to + 12 + 12 * $r))
    $l = New-Object System.Collections.Generic.List[int]; $val = 0
    for ($i = 0; $i -lt $n; $i++) { $x = 256 * [int]$d[$o + 2 * $i] + [int]$d[$o + 2 * $i + 1]; if ($x -eq 0) { $val += 65536; continue }; $l.Add($val + $x); $val = 0 }
    return @{ Flux = $l.ToArray(); Off = $o; Bytes = 2 * $n; Idx = [long][BitConverter]::ToUInt32($d, [int]($to + 4 + 12 * $r)) }
}
function Test-FeSame([byte[]]$a, [long]$ao, [byte[]]$b, [long]$bo, [long]$n) {
    for ($i = 0; $i -lt $n; $i++) { if ($a[$ao + $i] -ne $b[$bo + $i]) { return $false } }
    return $true
}
function New-FePlanTrack([int]$tn, [double]$cell, [long]$splice, [int]$trans, [string]$state = 'DONNEES_SYNCHRO') {
    return [pscustomobject]@{ Tn = $tn; State = $state; Cell = $cell; BeforeSync = 40; Splice = $splice; Trans = $trans; PointNs = 0 }
}
function Get-FeKey([int]$tn) { return "$([math]::Floor($tn / 2)).$($tn % 2)" }

# =====================================================================================================================
'--- F1, F2, F3 : somme, mots gros-boutistes, bloc d extension'
$e1 = @()
foreach ($len in @(0, 1, 2, 3, 7, 32767, 32768, 32769, 65537, 70001)) {
    foreach ($pat in 'alea', 'zero', 'plein') {
        $b = New-Object byte[] ($len + 5)
        if ($pat -eq 'alea') { $script:Rnd.NextBytes($b) } elseif ($pat -eq 'plein') { for ($i = 0; $i -lt $b.Length; $i++) { $b[$i] = 255 } }
        [long]$want = 0; for ($i = 3; $i -lt 3 + $len; $i++) { $want += $b[$i] }
        $got = Get-ScpByteSum $b 3 $len
        if ($got -ne $want) { $e1 += "$len $pat : $got au lieu de $want" }
    }
}
Chk 'F1' ($e1.Count -eq 0) "Get-ScpByteSum egale a la somme d une boucle sur 30 plages (longueurs 0 a 70 001, decalage 3, octets aleatoires, nuls, a 255) ; ecarts : $(Get-List $e1)"
$be = ConvertTo-ScpBe16 ([int[]]@(1, 255, 256, 65535, 4660))
# Cloture de l etape 5 : comparaison element par element (sans chaine faite des octets)
$beW = @(0, 1, 0, 255, 1, 0, 255, 255, 18, 52); $beBad = 0
if (@($be).Count -ne $beW.Count) { $beBad = 1 } else { for ($i = 0; $i -lt $beW.Count; $i++) { if ([int]$be[$i] -ne $beW[$i]) { $beBad++ } } }
Chk 'F2' ($beBad -eq 0) "ConvertTo-ScpBe16 (1, 255, 256, 65 535, 0x1234) : $(@($be).Count) octets, $beBad different(s) de l attendu (0 1 / 0 255 / 1 0 / 255 255 / 18 52)"
$t3 = @{}; for ($tn = 0; $tn -lt 2; $tn++) { $t3[$tn] = @((New-FeFlux 50), (New-FeFlux 50)) }
$s3a = New-FeScp $t3 2
$ext3 = New-Object byte[] 692
[Array]::Copy([System.Text.Encoding]::ASCII.GetBytes('EXTS'), 0, $ext3, 0, 4); Set-FeU32 $ext3 4 684
[Array]::Copy([System.Text.Encoding]::ASCII.GetBytes('WRSP'), 0, $ext3, 8, 4); Set-FeU32 $ext3 12 676; Set-FeU32 $ext3 (20 + 4) 1234
$s3b = New-FeScp $t3 2 -ext $ext3
$s3c = [byte[]]$s3b.Clone(); Set-FeU32 $s3c 0x2b4 5000
$x3a = Get-ScpExtBlock $s3a; $x3b = Get-ScpExtBlock $s3b; $x3c = Get-ScpExtBlock $s3c
$g3b = Read-FeGw $s3b
Chk 'F3' ($null -eq $x3a -and $x3b.Valid -and $x3b.Len -eq 684 -and $x3b.Wrsp[1] -eq 1234 -and $g3b.ExtOk -and $g3b.Tracks[1].Splice -eq 1234 -and $x3c -and -not $x3c.Valid -and $null -eq $x3c.Wrsp) "Get-ScpExtBlock : sans bloc `$null ; bloc WRSP de 684 octets lu (piste 1 : $($x3b.Wrsp[1]), gw : $($g3b.Tracks[1].Splice)) ; bloc plus long que la place avant la premiere piste : non valide, comme gw ($($x3c.Valid))"

# =====================================================================================================================
'--- F4 : aucun fichier derive'
$t4 = @{}; foreach ($tn in 0, 1, 2) { $t4[$tn] = @((New-FeFlux 400), (New-FeFlux 400), (New-FeFlux 400)) }
$p4 = @{ Tracks = @{}; Points = @() }
foreach ($tn in 0, 1, 2) { $p4.Tracks[(Get-FeKey $tn)] = New-FePlanTrack $tn 2000 0 -1 'VIDE' }
$p4.Tracks['0.0'] = New-FePlanTrack 0 2000 ((Get-FeSum $t4[0][0]) + (Get-FeSum $t4[0][1][0..99]) - (Get-FeSum $t4[0][0])) 99; $p4.Points = @('0.0')
$f4 = @{}
$adf = New-Object byte[] 901120
$f4['adf'] = New-FluxWriteImage 'x.adf' (Join-Path $img 'f4a.scp') $p4 $true $true $null $null $adf
$f4['exts'] = New-FluxWriteImage 'x.scp' (Join-Path $img 'f4b.scp') $p4 $true $true $null $null $s3b
$s4 = New-FeScp $t4 3
$f4['rien'] = New-FluxWriteImage 'x.scp' (Join-Path $img 'f4c.scp') @{ Tracks = $p4.Tracks; Points = @() } $true $false $null $null $s4
$t4u = @{}; foreach ($tn in 0, 1, 2) { $t4u[$tn] = @(, $t4[$tn][0]) }
$f4['un tour'] = New-FluxWriteImage 'x.scp' (Join-Path $img 'f4d.scp') $p4 $true $true $null $null (New-FeScp $t4u 1)
$f4['non indexe'] = New-FluxWriteImage 'x.scp' (Join-Path $img 'f4e.scp') $p4 $true $false $null $null (New-FeScp $t4 3 0)
$why = [ordered]@{ 'adf' = 'scp'; 'exts' = 'exts'; 'rien' = 'none'; 'un tour' = 'none'; 'non indexe' = 'none' }
$e4 = @(foreach ($k in @($why.Keys)) { if ($f4[$k].Ok -or [string]$f4[$k].Why -cne $why[$k] -or $f4[$k].Path) { "$k : $($f4[$k].Ok) $($f4[$k].Why)" } })
$e4 += @(Get-ChildItem -LiteralPath $img -Filter 'f4*' | ForEach-Object { "fichier $($_.Name)" })
Chk 'F4' ($e4.Count -eq 0) "aucun fichier ecrit : image non SCP ('scp'), bloc d extension deja present ('exts'), aucun point ni regularisation, un seul tour, fichier non indexe ('none') ; ecarts : $(Get-List $e4)"

# =====================================================================================================================
'--- F5 : A1 seul (bloc WRSP)'
# 4 pistes de 3 tours ; tour 0 dont l index differe de sa duree (+37 tics, piste 2) ; points sur les pistes 0 et 2
$t5 = @{}; foreach ($tn in 0, 1, 2, 3) { $t5[$tn] = @((New-FeFlux 900), (New-FeFlux 900), (New-FeFlux 900)) }
$s5 = New-FeScp $t5 3 -Footer -idxDelta @{ 2 = 37 }
$p5 = @{ Tracks = @{}; Points = @() }
foreach ($tn in 0, 1, 2, 3) {
    $i0 = (Get-FeRev $s5 $tn 0).Idx
    $tr = 300 + 50 * $tn
    $sp = (Get-FeSum $t5[$tn][0]) + (Get-FeSum $t5[$tn][1][0..$tr]) - $i0
    if ($tn -eq 0 -or $tn -eq 2) { $p5.Tracks[(Get-FeKey $tn)] = New-FePlanTrack $tn 2000 $sp $tr; $p5.Points += (Get-FeKey $tn) }
    else { $p5.Tracks[(Get-FeKey $tn)] = New-FePlanTrack $tn 2000 0 -1 'VIDE' }
}
$d5 = Join-Path $img 'f5 - écriture.scp'
$r5 = New-FluxWriteImage (Join-Path $img 'f5.scp') $d5 $p5 $true $false $null $null $s5
$o5 = if ($r5.Ok) { [System.IO.File]::ReadAllBytes($d5) } else { New-Object byte[] 0 }
$e5 = @()
if (-not $r5.Ok) { $e5 += "echec : $($r5.Why)" }
else {
    if ($o5.Length -ne $s5.Length + 692) { $e5 += "taille $($o5.Length) au lieu de $($s5.Length + 692)" }
    if (-not (Test-FeSame $o5 0 $s5 0 12)) { $e5 += 'en-tete change' }
    foreach ($tn in 0, 1, 2, 3) {
        $oa = [long][BitConverter]::ToUInt32($s5, 16 + 4 * $tn); $ob = [long][BitConverter]::ToUInt32($o5, 16 + 4 * $tn)
        if ($ob -ne $oa + 692) { $e5 += "piste $tn : decalage $ob au lieu de $($oa + 692)" }
    }
    [long]$t0 = [BitConverter]::ToUInt32($s5, 16)
    if (-not (Test-FeSame $o5 ($t0 + 692) $s5 $t0 ($s5.Length - $t0 - 48))) { $e5 += 'pistes differentes' }
    [long]$fs = [BitConverter]::ToUInt32($s5, $s5.Length - 48); [long]$fo = [BitConverter]::ToUInt32($o5, $o5.Length - 48)
    if ($fo -ne $fs + 692 -or [System.Text.Encoding]::ASCII.GetString($o5, $o5.Length - 4, 4) -cne 'FPCS' -or [BitConverter]::ToUInt32($o5, $o5.Length - 44) -ne 0) { $e5 += "pied de page : $fs -> $fo" }
    $g5 = Read-FeGw $o5
    if (-not $g5.CsOk) { $e5 += 'somme de controle' }
    if (-not $g5.ExtOk) { $e5 += 'bloc ignore par gw' }
    foreach ($tn in 0, 1, 2, 3) {
        $gt = $g5.Tracks[$tn]; $k = Get-FeKey $tn; $pt = $p5.Tracks[$k]
        if ($p5.Points -contains $k) {
            if ($gt.Line -cne 'Write all' -or $gt.Splice -ne $pt.Splice -or $gt.Remain -ne 0 -or $gt.N -ne $t5[$tn][0].Length + $pt.Trans + 1) { $e5 += "piste $k : $($gt.Line), $($gt.Splice), reste $($gt.Remain), $($gt.N) intervalles" }
        } elseif ($gt.Line -cne 'Terminate at index' -or $gt.Splice -ne 0) { $e5 += "piste $k : $($gt.Line)" }
        if ($gt.Revs -ne 3) { $e5 += "piste $k : $($gt.Revs) tours" }
    }
    if ((@($r5.Points) -join ',') -cne '0.0,1.0' -or @($r5.Reg).Count -ne 0 -or @($r5.Zeroed).Count -ne 0) { $e5 += "rendu : points $(@($r5.Points) -join ',')" }
}
$g5o = Read-FeGw $s5
Chk 'F5' ($e5.Count -eq 0 -and $g5o.CsOk -and -not $g5o.ExtOk) "fichier derive de $($s5.Length) + 692 octets : decalages de la table et du pied de page augmentes de 692, pistes et tours identiques, somme de controle juste ; relu par la transcription de gw : « Write all » aux pistes 0.0 et 1.0 (point sur la transition du plan, reste 0, tour 0 entier puis le tour 1 jusqu au point), « Terminate at index » aux autres ; original sans bloc ; ecarts : $(Get-List $e5)"

# F5b (relecture de la rc3) : enregistrement interrompu apres une partie du fichier : rien ne reste, la raison est rendue ;
# echec avant l enregistrement : fichier deja la non touche ; chemin d un dossier : dossier garde ; puis ecriture normale
$d5b = Join-Path $img 'f5b - écriture.scp'; $dir5 = Join-Path $img 'f5b dossier - écriture.scp'; $null = New-Item -ItemType Directory -Path $dir5
[System.IO.File]::WriteAllText($d5b, 'avant'); $n5a = New-FluxWriteImage (Join-Path $img 'f5b-absent.scp') $d5b $p5 $true $false $null $null $null
$k5 = (Test-Path -LiteralPath $d5b) -and [System.IO.File]::ReadAllText($d5b) -ceq 'avant'
$real5 = ${function:Write-FluxFileBytes}; $script:Part5 = $false
function Write-FluxFileBytes([string]$dst, [byte[]]$data) { [System.IO.File]::WriteAllText($dst, 'debut'); $script:Part5 = (Test-Path -LiteralPath $dst); throw 'disque plein' }
$n5b = New-FluxWriteImage (Join-Path $img 'f5.scp') $d5b $p5 $true $false $null $null $s5
$g5b = Test-Path -LiteralPath $d5b
${function:Write-FluxFileBytes} = $real5
$n5c = New-FluxWriteImage (Join-Path $img 'f5.scp') $dir5 $p5 $true $false $null $null $s5
$n5d = New-FluxWriteImage (Join-Path $img 'f5.scp') $d5b $p5 $true $false $null $null $s5
Chk 'F5b' (-not $n5a.Ok -and $k5 -and $script:Part5 -and -not $n5b.Ok -and [string]$n5b.Why -ceq 'disque plein' -and [string]$n5b.Path -ceq '' -and -not $g5b -and -not $n5c.Ok -and [string]$n5c.Why -and (Test-Path -LiteralPath $dir5 -PathType Container) -and $n5d.Ok -and (Test-FeSame ([System.IO.File]::ReadAllBytes($d5b)) 0 $o5 0 $o5.Length)) "enregistrement interrompu : debut ecrit $($script:Part5), reste $g5b, raison « $($n5b.Why) » ; source absente : fichier d avant garde $k5 ; dossier au meme nom garde ; ecriture suivante identique a F5 ($($n5d.Ok))"

# =====================================================================================================================
'--- F6 : B4 seul (flux regularise)'
# Pistes de 3 tours de 7 000 intervalles (environ 42 ms) : 1 ms brute a chaque bout de chaque tour ; piste 3 gardee
$t6 = @{}; foreach ($tn in 0, 1, 2, 3) { $t6[$tn] = @((New-FeFlux 7000), (New-FeFlux 7000), (New-FeFlux 7000)) }
$s6 = New-FeScp $t6 3 -Footer
$p6 = @{ Tracks = @{}; Points = @() }
foreach ($tn in 0, 1, 2, 3) { $p6.Tracks[(Get-FeKey $tn)] = New-FePlanTrack $tn 2000 0 -1 'VIDE' }
$d6 = Join-Path $img 'f6.scp'
$r6 = New-FluxWriteImage (Join-Path $img 'f6o.scp') $d6 $p6 $false $true @{ '1.1' = $true } @{ '0.0' = 40; '0.1' = 40; '1.0' = 0 } $s6
$o6 = if ($r6.Ok) { [System.IO.File]::ReadAllBytes($d6) } else { New-Object byte[] 0 }
$e6 = @(); $keepT = [int]($script:FluxRegularKeepNs / 25)
if (-not $r6.Ok) { $e6 += "echec : $($r6.Why)" }
else {
    if ($o6.Length -ne $s6.Length -or $null -ne (Get-ScpExtBlock $o6)) { $e6 += "taille $($o6.Length) ou bloc" }
    if ((@($r6.Reg | Sort-Object) -join ',') -cne '0.0,0.1,1.0' -or (@($r6.Kept) -join ',') -cne '1.1' -or $r6.Guard.Count -ne 0) { $e6 += "regularisees $(@($r6.Reg) -join ',') ; gardees $(@($r6.Kept) -join ',') ; gardes $(@($r6.Guard.Keys) -join ',')" }
    $nChanged = 0
    foreach ($tn in 0, 1, 2) {
        for ($r = 0; $r -lt 2; $r++) {
            $a = Get-FeRev $s6 $tn $r; $b = Get-FeRev $o6 $tn $r
            if ($b.Flux.Length -ne $a.Flux.Length) { $e6 += "piste $tn tour $r : $($b.Flux.Length) intervalles"; continue }
            if ([ScpStats]::Classes([int[]]$b.Flux, 80.0) -cne [ScpStats]::Classes([int[]]$a.Flux, 80.0)) { $e6 += "piste $tn tour $r : classes changees" }
            if ([math]::Abs((Get-FeSum $b.Flux) - (Get-FeSum $a.Flux)) -gt 1) { $e6 += "piste $tn tour $r : duree $((Get-FeSum $b.Flux) - (Get-FeSum $a.Flux)) tics" }
            # Bouts bruts : intervalles du premier et du dernier tiers de milliseconde
            $h = 0; [long]$acc = 0; while ($acc -lt $keepT / 3) { $acc += $a.Flux[$h]; $h++ }
            for ($i = 0; $i -lt $h; $i++) { if ($b.Flux[$i] -ne $a.Flux[$i] -or $b.Flux[$b.Flux.Length - 1 - $i] -ne $a.Flux[$a.Flux.Length - 1 - $i]) { $e6 += "piste $tn tour $r : bout change ($i)"; break } }
            for ($i = 0; $i -lt $a.Flux.Length; $i++) { if ($b.Flux[$i] -ne $a.Flux[$i]) { $nChanged++ } }
            if ($b.Off -ne $a.Off -or $b.Idx -ne $a.Idx) { $e6 += "piste $tn tour $r : place ou index" }
        }
        $a2 = Get-FeRev $s6 $tn 2
        if (-not (Test-FeSame $o6 $a2.Off $s6 $a2.Off $a2.Bytes)) { $e6 += "piste $tn : tour 2 change" }
    }
    $k3 = Get-FeRev $s6 3 0; [long]$k3e = [BitConverter]::ToUInt32($s6, 16 + 4 * 3)
    if (-not (Test-FeSame $o6 $k3e $s6 $k3e ($s6.Length - 48 - 8 - $k3e))) { $e6 += 'piste gardee changee' }
    if ($nChanged -lt 1000) { $e6 += "$nChanged intervalles changes seulement" }
    $g6 = Read-FeGw $o6
    if (-not $g6.CsOk -or $g6.ExtOk -or @($g6.Tracks.Values | Where-Object { $_.Line -cne 'Terminate at index' -or $_.Revs -ne 3 }).Count) { $e6 += 'relecture gw' }
}
Chk 'F6' ($e6.Count -eq 0) "flux regularise ($($r6.Reg.Count) pistes, $nChanged intervalles ramenes) : meme taille, aucun bloc, memes classes et meme duree (1 tic) a chaque tour, bouts bruts, tours a la meme place et index inchanges, tour 2 brut, piste gardee (1.1) identique ; gw : « Terminate at index », 3 tours ; ecarts : $(Get-List $e6)"

# =====================================================================================================================
'--- F7 : gardes de B4'
$t7 = @{}; foreach ($tn in 0, 1, 2, 3) { $t7[$tn] = @((New-FeFlux 3000), (New-FeFlux 3000)) }
$t7[2][1][1500] = 70000
$s7 = New-FeScp $t7 2
$p7 = @{ Tracks = @{ '0.0' = (New-FePlanTrack 0 ([double]::NaN) 0 -1 'VIDE'); '0.1' = (New-FePlanTrack 1 1000 0 -1 'HORS_DD_OU_VIDE'); '1.0' = (New-FePlanTrack 2 2000 0 -1 'VIDE'); '1.1' = (New-FePlanTrack 3 2000 0 -1 'VIDE') }; Points = @() }
$r7 = New-FluxWriteImage (Join-Path $img 'f7o.scp') (Join-Path $img 'f7.scp') $p7 $false $true $null $null $s7
$o7 = if ($r7.Ok) { [System.IO.File]::ReadAllBytes((Join-Path $img 'f7.scp')) } else { New-Object byte[] 0 }
$e7 = @()
if (-not $r7.Ok) { $e7 += "echec : $($r7.Why)" }
else {
    $gw7 = (@($r7.Guard.Keys | Sort-Object) | ForEach-Object { "$_=$($r7.Guard[$_])" }) -join ','
    if ($gw7 -cne '0.0=cell,0.1=cell,1.0=carry' -or (@($r7.Reg) -join ',') -cne '1.1') { $e7 += "gardes $gw7 ; regularisees $(@($r7.Reg) -join ',')" }
    foreach ($tn in 0, 1, 2) { for ($r = 0; $r -lt 2; $r++) { $a = Get-FeRev $s7 $tn $r; if (-not (Test-FeSame $o7 $a.Off $s7 $a.Off $a.Bytes)) { $e7 += "piste $tn tour $r changee" } } }
}
Chk 'F7' ($e7.Count -eq 0) "gardes : cellule absente (0.0) et haute densite (0.1, 1 000 ns) : 'cell' ; intervalle de 70 000 tics (1.0) : 'carry' ; ces pistes recopiees octet pour octet, 1.1 regularisee ; ecarts : $(Get-List $e7)"

# =====================================================================================================================
'--- F8 : B4 puis A1 (valeur recalculee, garde de 64 cellules)'
$t8 = @{}; foreach ($tn in 0, 1, 2, 3) { $t8[$tn] = @((New-FeFlux 7000), (New-FeFlux 7000)) }
$s8 = New-FeScp $t8 2 -idxDelta @{ 0 = -21 }
$p8 = @{ Tracks = @{}; Points = @() }
foreach ($tn in 0, 1, 2, 3) {
    $tr = 3000 + 100 * $tn; $i0 = (Get-FeRev $s8 $tn 0).Idx
    $sp = (Get-FeSum $t8[$tn][0]) + (Get-FeSum $t8[$tn][1][0..$tr]) - $i0
    if ($tn -eq 1) { $sp += 100 * 80 }   # point du plan a 100 cellules du flux : garde
    $p8.Tracks[(Get-FeKey $tn)] = New-FePlanTrack $tn 2000 $sp $tr; $p8.Points += (Get-FeKey $tn)
}
$r8 = New-FluxWriteImage (Join-Path $img 'f8o.scp') (Join-Path $img 'f8.scp') $p8 $true $true @{ '1.1' = $true } @{ '0.0' = 60; '1.0' = 60 } $s8
$o8 = if ($r8.Ok) { [System.IO.File]::ReadAllBytes((Join-Path $img 'f8.scp')) } else { New-Object byte[] 0 }
$e8 = @(); $dev = @()
if (-not $r8.Ok) { $e8 += "echec : $($r8.Why)" }
else {
    if ((@($r8.Points) -join ',') -cne '0.0,1.0,1.1' -or (@($r8.Zeroed) -join ',') -cne '0.1') { $e8 += "points $(@($r8.Points) -join ',') ; a l index $(@($r8.Zeroed) -join ',')" }
    $g8 = Read-FeGw $o8
    if (-not $g8.CsOk -or -not $g8.ExtOk) { $e8 += 'somme ou bloc' }
    foreach ($tn in 0, 2, 3) {
        $k = Get-FeKey $tn; $pt = $p8.Tracks[$k]; $gt = $g8.Tracks[$tn]
        $b0 = (Get-FeRev $o8 $tn 0).Flux; $b1 = (Get-FeRev $o8 $tn 1).Flux; $i0 = (Get-FeRev $o8 $tn 0).Idx
        $want = (Get-FeSum $b0) + (Get-FeSum $b1[0..$pt.Trans]) - $i0
        $dev += [math]::Abs($gt.Splice - $pt.Splice)
        if ($gt.Line -cne 'Write all' -or $gt.Splice -ne $want -or $gt.Remain -ne 0 -or $gt.N -ne $b0.Length + $pt.Trans + 1) { $e8 += "piste $k : $($gt.Line), $($gt.Splice) (flux ecrit : $want), reste $($gt.Remain)" }
        if ([math]::Abs($gt.Splice - $pt.Splice) * 25 -gt 64 * 2000) { $e8 += "piste $k : ecart de $([math]::Abs($gt.Splice - $pt.Splice)) tics" }
    }
    if ($g8.Tracks[3].Splice -ne $p8.Tracks['1.1'].Splice) { $e8 += 'piste gardee : valeur du plan attendue' }
    if ($g8.Tracks[1].Line -cne 'Terminate at index' -or $g8.Tracks[1].Splice -ne 0) { $e8 += "piste 0.1 : $($g8.Tracks[1].Line)" }
}
Chk 'F8' ($e8.Count -eq 0) "flux regularise puis bloc WRSP : valeur de chaque piste regularisee recalculee sur le flux ecrit (ecarts au plan de l original : $(Get-List $dev) tics, 64 cellules = 5 120), fin d ecriture sur la transition du plan (« Write all », reste 0) ; piste gardee : valeur du plan ; point a 100 cellules du flux (0.1) : 0, « Terminate at index » ; ecarts : $(Get-List $e8)"

# =====================================================================================================================
'--- F9, F10, F11, F12 : nom, options, decision de B4, famille'
$script:Restore = $null; $n9a = Get-FluxWriteDst (Join-Path $img 'Jeu (Disk 1).scp')
$script:Restore = @{ Mode = 'flux' }; $n9b = Get-FluxWriteDst (Join-Path $img 'Jeu (Disk 1).scp')
$script:Lang = 'en'; $n9c = [System.IO.Path]::GetFileName((Get-FluxWriteDst (Join-Path $img 'Jeu.scp'))); $script:Lang = 'fr'; $script:Restore = $null
# Cloture de l etape 5 (attendu change) : nom fixe quelle que soit la langue (plan : « <original> - écriture.scp » ; un
# changement de langue laissait deux fichiers a cote de l original d une restauration)
Chk 'F9' ($n9a -ceq (Join-Path $script:TempDir 'Jeu (Disk 1) - écriture.scp') -and $n9b -ceq (Join-Path $img 'Jeu (Disk 1) - écriture.scp') -and $n9c -ceq 'Jeu - écriture.scp') "fichier derive : « <original> - écriture.scp » dans le dossier temporaire (onglet Ecriture), a cote de l original (restauration) ; en anglais aussi : $n9c"
$o10 = [ordered]@{ 'aucune' = @(@('--drive=A', '--no-verify'), '', ''); 'reverse' = @(@('--reverse'), '', '--reverse'); 'fake' = @(@('--fake-index=300'), '', '--fake-index=300')
                   'densel' = @(@('--densel=on'), '', '--densel=on'); 'hard' = @(@('--hard-sectors'), '', '--hard-sectors'); 'tg43' = @(@('--gen-tg43'), '', '--gen-tg43')
                   'hswap' = @(@(), 'c=0-79:hswap', 'hswap'); 'step' = @(@(), 'c=0-39:step=2', 'step=2'); 'c seul' = @(@(), 'c=0-79', '') }
$e10 = @(foreach ($k in @($o10.Keys)) { $g = Test-FluxWriteOpts $o10[$k][0] $o10[$k][1]; if ($g -cne $o10[$k][2]) { "$k : « $g »" } })
Chk 'F10' ($e10.Count -eq 0) "options qui excluent le fichier derive : --reverse, --fake-index=, --densel=, --hard-sectors, --gen-tg43, hswap et step du champ Pistes ; aucune pour --no-verify et c= ; ecarts : $(Get-List $e10)"
$c11 = [ordered]@{ 'sans restauration' = @($null, $true, $false); 'image' = @(@{ Mode = 'image'; OnOriginal = $false }, $true, $false); 'original' = @(@{ Mode = 'flux'; OnOriginal = $true }, $true, $false)
                   'decoche' = @(@{ Mode = 'flux'; OnOriginal = $false }, $false, $false); 'coche' = @(@{ Mode = 'flux'; OnOriginal = $false }, $true, $true) }
$e11 = @(foreach ($k in @($c11.Keys)) { $script:Restore = $c11[$k][0]; $script:Settings['restoreRegular'] = $c11[$k][1]; $g = [bool](Test-RestoreRegularWanted); if ($g -ne $c11[$k][2]) { "$k : $g" } })
$script:Restore = $null; $script:Settings['restoreRegular'] = $false
Chk 'F11' ($e11.Count -eq 0 -and $script:SettingDefs['restoreRegular'].Def -eq $false -and $script:SettingDefs['fluxSplice'].Def -eq $true -and $script:FluxSpliceOn -eq $true) "flux regularise seulement en restauration de flux, hors original, reglage coche (defaut decoche) ; fluxSplice coche par defaut (FluxSpliceOn) ; ecarts : $(Get-List $e11)"
$f12a = Join-Path $img 'dd.scp'; [System.IO.File]::WriteAllBytes($f12a, $s6)
$t12 = @{ 0 = @((New-FeFlux 2000 40 4), (New-FeFlux 2000 40 4)) }; $f12b = Join-Path $img 'hd.scp'; [System.IO.File]::WriteAllBytes($f12b, (New-FeScp $t12 2))
$g12 = "$(Get-ImageFamily $f12a '')/$(Get-ImageFamily $f12a '(auto)')/$(Get-ImageFamily $f12b '')"
Chk 'F12' ($g12 -ceq 'std/std/std') "Get-ImageFamily d un SCP : $g12 (double densite, format auto, cellule haute densite) : la regularisation demande 'std' et la garde de cellule de chaque piste (1 700 a 2 300 ns, F7) ecarte une piste haute densite"

# =====================================================================================================================
'--- F13 : Invoke-FluxWritePrep (chemin de la rc1, fichier derive)'
$f13 = Join-Path $img 'flux13.scp'; [System.IO.File]::WriteAllBytes($f13, $s5)
$f13x = Join-Path $img 'ext13.scp'; [System.IO.File]::WriteAllBytes($f13x, $s3b)
$f13a = Join-Path $img 'img13.adf'; [System.IO.File]::WriteAllBytes($f13a, $adf)
function Invoke-Fe13([string]$path, [string]$fmt, $opts, [string]$ts) {
    $script:FeLog.Clear(); $before = @(Get-ChildItem -LiteralPath $script:TempDir).Count + @(Get-ChildItem -LiteralPath $img).Count
    $r = Invoke-FluxWritePrep $path $fmt $opts $ts
    return @{ R = $r; FW = $script:FluxWrite; WS = $script:WriteSplice; Log = @($script:FeLog); New = @(Get-ChildItem -LiteralPath $script:TempDir).Count + @(Get-ChildItem -LiteralPath $img).Count - $before }
}
$e13 = @()
$script:Restore = $null; $script:FluxSpliceOn = $true
$c13 = [ordered]@{ 'adf' = (Invoke-Fe13 $f13a '' @('write') ''); 'format choisi' = (Invoke-Fe13 $f13 'amiga.amigados' @('write') ''); 'option exclue' = (Invoke-Fe13 $f13 '' @('write', '--reverse') '') }
$script:FluxSpliceOn = $false; $c13['reglages decoches'] = Invoke-Fe13 $f13 '' @('write') ''; $script:FluxSpliceOn = $true
$c13['sans point (SCP sans synchro)'] = Invoke-Fe13 $f13 '' @('write') ''
$c13['bloc deja present'] = Invoke-Fe13 $f13x '' @('write') ''
foreach ($k in @($c13.Keys)) {
    $c = $c13[$k]; $src = if ($k -eq 'adf') { $f13a } elseif ($k -eq 'bloc deja present') { $f13x } else { $f13 }
    if ([string]$c.R -cne $src -or $null -ne $c.FW -or $c.New -ne 0) { $e13 += "$k : $($c.R), FluxWrite $($null -ne $c.FW), $($c.New) fichier(s)" }
}
if (@($c13['bloc deja present'].Log | Where-Object { $_ -like "Écriture du flux : l'image ext13.scp porte déjà un bloc d'extension*" }).Count -ne 1) { $e13 += 'ligne du bloc deja present' }
# SCP sans point : rien, ou la seule ligne des pistes dont l index tombe dans des donnees sans espace vide sur (constat :
# commandes de la rc1)
if (@($c13['sans point (SCP sans synchro)'].Log | Where-Object { $_ -notlike "Écriture du flux : sur * piste(s) (*), l'index tombe au milieu des données, sans espace vide sûr : leur écriture finira à l'index." }).Count -ne 0) { $e13 += "sans point : $(Get-List $c13['sans point (SCP sans synchro)'].Log)" }
# Plan impose (ScpSplice.Plan d un vrai flux : rejeu hors depot) : fichier derive dans le dossier temporaire
$realPlan = ${function:Get-FluxSplicePlan}
Set-Item -Path function:Get-FluxSplicePlan -Value { param([string]$path, [byte[]]$data = $null) return $script:FePlan }
$script:FePlan = @{ Tracks = $p5.Tracks; Points = @($p5.Points); Data = @('0.0', '1.0', '1.1'); Risk = @('1.1') }
$c13b = Invoke-Fe13 $f13 '' @('write') ''
$want13 = Join-Path $script:TempDir 'flux13 - écriture.scp'
if ([string]$c13b.R -cne $want13 -or -not (Test-Path -LiteralPath $want13) -or -not $c13b.FW -or -not $c13b.FW.Splice -or (@($c13b.FW.Points) -join ',') -cne '0.0,1.0' -or $c13b.FW.Regular -or [string]$c13b.FW.Src -cne $f13 -or $null -eq $c13b.WS) { $e13 += "derive : $($c13b.R)" }
if (@($c13b.Log | Where-Object { $_ -like "Écriture du flux : sur 2 piste(s) (0.0, 1.0), l'index tombe au milieu des données. La fin de leur écriture est placée dans un espace vide*" }).Count -ne 1 -or @($c13b.Log | Where-Object { $_ -like "Écriture du flux : sur 1 piste(s) (1.1), l'index tombe au milieu des données, sans espace vide sûr*" }).Count -ne 1) { $e13 += "journal : $(Get-List $c13b.Log)" }
if (@(Get-ChildItem -LiteralPath $img -Filter 'flux13 - *').Count -ne 0) { $e13 += 'fichier a cote de l image de l onglet' }
# Restauration regularisee : fichier a cote de l original, pistes de zones gardees, aucune courbe du lecteur
$f13r = Join-Path $img 'orig13.scp'; [System.IO.File]::WriteAllBytes($f13r, $s6)
$script:FePlan = @{ Tracks = $p6.Tracks; Points = @(); Data = @(); Risk = @() }
$script:Restore = @{ Mode = 'flux'; OnOriginal = $false; Orig = $f13r; Read = @{ ZoneKeys = @{ '1.0' = $true }; CritKeys = @{ '1.1' = $true } } }
$script:Settings['restoreRegular'] = $true; $script:DriveCurves = @{}
$c13r = Invoke-Fe13 $f13r '' @('write') ''
$want13r = Join-Path $img 'orig13 - écriture.scp'
if ([string]$c13r.R -cne $want13r -or -not (Test-Path -LiteralPath $want13r) -or -not $c13r.FW.Regular -or $c13r.FW.Splice -or (@($c13r.FW.Reg | Sort-Object) -join ',') -cne '0.0,0.1' -or (@($c13r.FW.Raw) -join ',') -cne '1.0,1.1' -or $c13r.FW.Prec) { $e13 += "restauration : $($c13r.R) ; regularisees $(@($c13r.FW.Reg) -join ',')" }
if (@($c13r.Log | Where-Object { $_ -ceq 'Restauration : aucune courbe de précompensation du lecteur A : flux régularisé écrit sans précompensation.' }).Count -ne 1 -or @($c13r.Log | Where-Object { $_ -like 'Restauration : flux préparé pour l''écriture : 2 piste(s) régularisée(s)*, 2 piste(s) recopiée(s) telles quelles (protection, zones de vitesse non cherchées, zone instable, piste critique, hors norme, non mesurée ou non formatée, garde de la régularisation : 1.0, 1.1).' }).Count -ne 1 -or @($c13r.Log | Where-Object { $_ -like "Écriture du flux : fichier écrit : *orig13 - écriture.scp. L'original n'est pas modifié." }).Count -ne 1) { $e13 += "journal de la restauration : $(Get-List $c13r.Log)" }
# Original reconnu : aucune regularisation, aucun fichier (aucun point)
$script:Restore.OnOriginal = $true; Remove-Item -LiteralPath $want13r -Force
$c13o = Invoke-Fe13 $f13r '' @('write') ''
if ([string]$c13o.R -cne $f13r -or $null -ne $c13o.FW -or $c13o.New -ne 0) { $e13 += "original : $($c13o.R)" }
$script:Restore = $null; $script:Settings['restoreRegular'] = $false
Set-Item -Path function:Get-FluxSplicePlan -Value $realPlan
Chk 'F13' ($e13.Count -eq 0) "chemin de la rc1 (image ecrite, aucun fichier, FluxWrite vide) : ADF, format choisi, option exclue, reglages decoches, SCP sans point (vrai ScpSplice.Plan), bloc deja present (une ligne) ; avec des points : « flux13 - écriture.scp » dans le dossier temporaire, FluxWrite (points 0.0, 1.0), journal ; restauration regularisee : fichier a cote de l original, zone et piste critique recopiees, ligne sans courbe ; sur l original : rien ; ecarts : $(Get-List $e13)"

# =====================================================================================================================
'--- F14, F15 : ligne du facteur (B3b), passes d effacement (B5)'
$ln = 'Lecteur cible : facteur non applique (flux ecrit tel quel).'
$script:Restore = @{ Mode = 'flux'; Regular = $true }; $a14 = (Invoke-FeB3b @{ Line = $ln } $f13 '').Line
$script:Restore = @{ Mode = 'flux'; Regular = $false }; $b14 = (Invoke-FeB3b @{ Line = $ln } $f13 '').Line
$script:Restore = $null; $c14 = (Invoke-FeB3b @{ Line = $ln } $f13 '').Line
$script:Restore = @{ Mode = 'flux'; Regular = $true }; $d14 = (Invoke-FeB3b @{ Line = $ln } $f13 'amiga.amigados').Line; $script:Restore = $null
Chk 'F14' ($a14 -ceq '' -and $b14 -ceq $ln -and $c14 -ceq $ln -and $d14 -ceq $ln) "ligne du facteur non applique : effacee quand la restauration ecrit le flux regularise ($([bool]$a14)), gardee sinon (non regularise, onglet Ecriture, flux decode par --format)"
$script:Settings['eraseHfreqPasses'] = 16
$g15 = @("$(Get-WriteErasePasses $true)", "$(Get-WriteErasePasses $false)")
$script:Restore = @{ OnOriginal = $false }; $g15 += "$(Get-WriteErasePasses $true)"; $g15 += "$(Get-WriteErasePasses $false)"
$script:Restore = @{ OnOriginal = $true }; $g15 += "$(Get-WriteErasePasses $true)"
$script:Restore = $null; $script:Settings['eraseHfreqPasses'] = 8; $g15 += "$(Get-WriteErasePasses $true)"
Chk 'F15' (($g15 -join '/') -ceq '16/1/1/1/1/8') "passes d effacement (soignee, rapide, restauration soignee, restauration rapide, restauration sur l original, defaut) : $($g15 -join '/') (attendu 16/1/1/1/1/8)"

# =====================================================================================================================
'--- F16 : durees (D6)'
$e16 = @()
foreach ($c in @(@(954, '15 min 54 s'), @(59.4, '59 s'), @(779.6, '13 min 00 s'), @(-3, '0 s'))) { $g = Format-CalDuration $c[0]; if ($g -cne $c[1]) { $e16 += "$($c[0]) : $g" } }
$wr = [string]$fnAst['Write-RestoreReport'].Extent.Text
$iD = $wr.IndexOf('(T "Date        : {0}, durée {1}") -f (Get-Date -Format ''dd/MM/yyyy HH:mm''), (Format-CalDuration'); $iF = $wr.IndexOf("Fin d'écriture")
if ($iD -lt 0 -or $iF -lt 0 -or $iD -gt $iF -or $wr.Contains('durée {1} min"')) { $e16 += "rapport : $iD / $iF" }
if (-not $script:I18n.ContainsKey('Date        : {0}, durée {1}') -or -not $script:I18n.ContainsKey("Date        : {0}, durée {1} (dont {2} d'attente du changement de disquette)")) { $e16 += 'cle anglaise de la date' }
# Mesure sur l image comptee dans la duree de la soignee (Test-WrModeMeasure) : bouchons de la decision
$txtWFile = New-Object System.Windows.Forms.TextBox; $txtWFile.Text = $f13a
$cmbWFmt = New-Object System.Windows.Forms.ComboBox; $chkWWarm = $null; $numWWarmMin = $null
function Get-ImageTrackSet([string]$p) { $s = @{}; for ($c = 0; $c -lt 80; $c++) { $s["$c.0"] = $true; $s["$c.1"] = $true }; return $s }
function Test-ImageHighDensity([string]$i, [string]$f) { return $false }
function Get-CommonArgs { return @('--drive=A') }
function Get-WriteFormatArgs { return @() }
function Get-WriteCheckBlocker([string]$i, [string]$f) { return $null }
function Get-EraseMode([bool]$hd) { return 'hfreq' }
function Get-WriteContentPlan { return @{ On = $true } }
# Etape 12u : decisions du plan (Get-WriteLevelPlan, Get-LevelBeforeWritePlan), lues par la carte ; vraies : logic-ecriture-plan, P11
function Get-WriteLevelPlan { return @{ Kind = $(if ($script:FeMeas) { 'measure' } else { 'none' }); LbMode = 'slow'; LbMeasure = $true } }
function Get-LevelBeforeWritePlan { return @{ Kind = $script:FeKind } }
function Get-WrNoMeasureWhy { return $script:FeNo }      # calibration a jour ('') ou non
$script:FeNo = ''
function Get-WritePlanSig { throw 'bouchon' }      # aucune reponse gardee d un cas a l autre
$script:FeKind = 'content'
$script:Settings['eraseHfreqPasses'] = 1
$script:FeMeas = $false; $m0 = Get-WrModeMinutes 'slow'; $mf0 = Get-WrModeMinutes 'fast'
$script:FeMeas = $true; $m1 = Get-WrModeMinutes 'slow'; $mf1 = Get-WrModeMinutes 'fast'
$script:Settings['measureAsk'] = 'nomeasure'; $m2 = Get-WrModeMinutes 'slow'; $script:Settings['measureAsk'] = 'ask'
$script:Restore = @{ Mode = 'flux'; OnOriginal = $false }; $m3 = Get-WrModeMinutes 'slow'; $script:Restore = $null
$m4 = @(foreach ($k in 'quick', 'complete', 'none') { $script:FeKind = $k; Get-WrModeMinutes 'slow' }); $script:FeKind = 'content'
$script:FeNo = 'calibration'; $m4 += Get-WrModeMinutes 'slow'; $script:FeNo = ''
$mm = [double](Get-ContentMeasureMinutes 80 3 -NoWarmup)
$script:FeMeas = $false; $script:Settings['eraseHfreqPasses'] = 8
if ($m1 -lt $m0 + [math]::Floor($mm) -or $m1 -gt $m0 + [math]::Ceiling($mm) + 1 -or $mf1 -ne $mf0 -or $m2 -ne $m0 -or $m3 -ne $m0 -or @($m4 | Where-Object { $_ -ne $m0 }).Count) { $e16 += "soignee $m0 puis $m1 min avec la mesure ($mm min), rapide $mf0/$mf1, measureAsk nomeasure $m2, restauration $m3, autre mesure, aucune ou calibration a refaire $($m4 -join '/')" }
# F16b (etape 7, reste de l etape 5) : flux brut (SCP sans format, vraie Test-RawFluxWrite) : la « Soignee » ne compte pas la
# verification de gw, meme quand la verification du contenu ne la remplace pas (Get-WriteContentPlan inactif) : meme
# duree qu une image verifiee par le contenu, moins qu une image verifiee par gw ; rapide : inchangee
$e16b = @()
function Get-WriteContentPlan { return @{ On = $script:FeBy } }
$script:FeBy = $false; $txtWFile.Text = $f13a; $a16v = Get-WrModeMinutes 'slow'; $a16f = Get-WrModeMinutes 'fast'
$script:FeBy = $true; $a16b = Get-WrModeMinutes 'slow'
$script:FeBy = $false; $txtWFile.Text = $f13; $r16 = Get-WrModeMinutes 'slow'; $r16f = Get-WrModeMinutes 'fast'
$cmbWFmt.Text = 'amiga.amigados'; $r16d = Get-WrModeMinutes 'slow'; $cmbWFmt.Text = ''
$txtWFile.Text = $f13a; function Get-WriteContentPlan { return @{ On = $true } }
if (-not (Test-RawFluxWrite $f13 '') -or (Test-RawFluxWrite $f13a '') -or $r16 -ne $a16b -or $r16 -ge $a16v -or $r16f -ne $a16f -or $r16d -ne $a16v) { $e16b += "flux brut $r16 min, decode par un format $r16d min, ADF verifiee par gw $a16v min, par le contenu $a16b min, rapides $r16f / $a16f" }
Chk 'F16b' ($e16b.Count -eq 0) "soignee : flux brut $r16 min (sans verification de gw) = ADF verifiee par le contenu $a16b min < ADF verifiee par gw $a16v min ; flux decode par un format : $r16d min ; rapide $r16f min ; ecarts : $(Get-List $e16b)"
Chk 'F16' ($e16.Count -eq 0) "Format-CalDuration (954 s : « 15 min 54 s ») ; rapport : « durée » en minutes et secondes avant les lignes « Fin d'écriture » ; soignee : $m0 min, $m1 min avec la mesure sur l image ($([math]::Round($mm, 1)) min), rapide inchangee ; ecarts : $(Get-List $e16)"

# =====================================================================================================================
'--- F17, F18 : ligne de gw, point non suivi'
$script:WriteSplice = @{}
foreach ($l in @('T74.0: Writing Track (Flux: 200.1ms period, 397.6 ms total, Write all)', 'T0.1: Writing Track (Flux: 200.0ms period, 210.0 ms total, Terminate at index)',
                 'T3.0: Writing Track (Bitcell: 2.000us, 101.0ms total)', 'T5.1 -> 5.1: Writing Track (Flux: 199.9ms period, 380.2 ms total, Write all)', 'Writing Track (Flux: Write all)')) { Invoke-FeGwLine $l }
$g17 = (@($script:WriteSplice.Keys | Sort-Object) | ForEach-Object { "$_=$($script:WriteSplice[$_])" }) -join ','
$script:WriteSplice = $null; Invoke-FeGwLine 'T74.0: Writing Track (Flux: 200.1ms period, 397.6 ms total, Write all)'; $n17 = ($null -eq $script:WriteSplice)
Chk 'F17' ($g17 -ceq '0.1=Terminate at index,5.1=Write all,74.0=Write all' -and $n17) "ligne « Writing Track » de gw lue : $g17 ; autre format et ligne sans piste ignores ; sans fichier derive (WriteSplice nul) : rien"
$script:FeLog.Clear()
$script:FluxWrite = @{ Src = 'o.scp'; Path = 'o - écriture.scp'; Splice = $true; Points = @('74.0', '75.0', '76.1', '77.0'); Zeroed = @('78.0'); Regular = $false; Reg = @(); NoFollow = @() }
$script:WriteTracks = @{ '74.0' = $true; '75.0' = $true; '76.1' = $true }
$script:WriteSplice = @{ '74.0' = 'Write all'; '75.0' = 'Terminate at index' }
$rep18 = @{ SpliceWin = @{ '74.0' = 1; '75.0' = 1; '76.1' = 1; '77.0' = 1 } }
$sp18 = @{ Tracks = @{}; Points = @('74.0', '75.0', '76.1', '77.0'); Data = @('74.0', '75.0', '76.1', '77.0', '78.0', '79.0'); Risk = @('78.0', '79.0') }
$script:Restore = @{ Orig = 'o.scp'; Read = @{ Splice = $sp18; CritKeys = @{ '79.0' = $true } }; SpliceWarn = @() }
$nf = Test-FluxWriteGwSplice $rep18
$ok18 = ((@($nf) -join ',') -ceq '75.0,76.1' -and (@($script:FluxWrite.NoFollow) -join ',') -ceq '75.0,76.1' -and (@($rep18.SpliceWin.Keys | Sort-Object) -join ',') -ceq '74.0,77.0' -and (@($script:Restore.SpliceWarn) -join ',') -ceq '75.0,76.1,78.0' -and $script:FeLog.Count -eq 1 -and $script:FeLog[0].StartsWith("gw n'a pas suivi le point de fin d'écriture sur 2 piste(s) (75.0, 76.1)"))
$script:FluxWrite.Splice = $false; $nf2 = @(Test-FluxWriteGwSplice $rep18)
# F18b (cloture de l etape 5, constat de la relecture) : ecriture lente, une commande par tete : WriteTracks ne garde que
# les pistes de la derniere commande (tete 1), Rep.Written celles des deux ; 74.0 ecrite par la premiere commande avec
# « Terminate at index » : non suivie (l etape 5 ne la voyait pas)
$script:FeLog.Clear(); $script:Restore.SpliceWarn = @()
$script:FluxWrite = @{ Src = 'o.scp'; Path = 'o - écriture.scp'; Splice = $true; Points = @('74.0', '76.1'); Zeroed = @(); Regular = $false; Reg = @(); NoFollow = @() }
$script:WriteTracks = @{ '76.1' = $true }
$script:WriteSplice = @{ '74.0' = 'Terminate at index'; '76.1' = 'Write all' }
$rep18b = @{ SpliceWin = @{ '74.0' = 1; '76.1' = 1 }; Written = @{ '74.0' = $true; '76.1' = $true } }
$nf18b = @(Test-FluxWriteGwSplice $rep18b)
Chk 'F18b' ((@($nf18b) -join ',') -ceq '74.0' -and (@($script:FluxWrite.NoFollow) -join ',') -ceq '74.0' -and (@($rep18b.SpliceWin.Keys) -join ',') -ceq '76.1') "deux commandes : non suivie(s) « $(@($nf18b) -join ',') » (74.0, ecrite par la premiere commande) ; fenetre gardee pour $(@($rep18b.SpliceWin.Keys) -join ',')"
# F18c (12.15, etape 12p) : hors restauration, le controle ne cherche pas ce decalage : le journal ne le promet pas
$t18c = @(); $rs18 = $script:Restore; $script:Restore = $null
foreach ($l in 'fr', 'en') {
    $script:Lang = $l; $script:FeLog.Clear(); $script:FluxWrite = @{ Src = 'o.scp'; Path = 'c.scp'; Splice = $true; Points = @('74.0'); NoFollow = @() }; $script:WriteSplice = @{ '74.0' = 'Terminate at index' }
    $null = Test-FluxWriteGwSplice @{ SpliceWin = @{ '74.0' = 1 }; Written = @{ '74.0' = $true } }; $t18c += @($script:FeLog)
}
$script:Lang = 'fr'; $script:FeLog.Clear(); $script:Restore = $rs18
$null = Test-FluxWriteGwSplice @{ SpliceWin = @{ '74.0' = 1 }; Written = @{ '74.0' = $true } }; $t18r = @($script:FeLog)
$x18 = "gw n'a pas suivi le point de fin d'écriture sur 1 piste(s) (74.0) : la fin de l'écriture est restée à l'index. Ces pistes peuvent être décalées"
Chk 'F18c' (($t18c -join '|') -ceq "$x18 près de l'index : le contrôle ne cherche pas ce décalage.|gw did not follow the write end point on 1 track(s) (74.0): the write end stayed at the index. These tracks may be shifted near the index: the check does not look for this shift." -and ($t18r -join '|') -ceq "$x18 : le contrôle les compare à l'original.") "point non suivi : hors restauration « $($t18c -join ' / ') » ; restauration « $($t18r -join ' / ') »"
Chk 'F18' ($ok18 -and $nf2.Count -eq 0) "points ecrits 74.0 a 77.0 : gw « Write all » sur 74.0, « Terminate at index » sur 75.0, aucune ligne sur 76.1 (77.0 non ecrite) : non suivis $(@($nf) -join ', ') ; fenetre retiree, pistes a verifier $(@($script:Restore.SpliceWarn) -join ', ') (78.0 remise a l index par la garde, 79.0 critique jamais citee), une ligne ; sans bloc : rien"

# =====================================================================================================================
'--- F19 : decalage seul : une reecriture au plus'
# 10.0 : decalee seulement, ecrite sans point (Rep.Content.SlipOnly, niveau d avant 0) ; 11.0 : decalee et faible par
# ailleurs (niveau d avant 1) ; 12.0 : decalee, ecrite avec un point (absente de SlipOnly)
$rep19 = @{ Round = 1; State = @{ '10.0' = @{ Level = 1 }; '11.0' = @{ Level = 1 }; '12.0' = @{ Level = 1 } }
            Content = @{ Orig = $true; Why = ''; SlipOnly = @{ '10.0' = 0; '11.0' = 1 }; Done = @{ '10.0' = 0; '11.0' = 0; '12.0' = 0 }; Slip = @{ '10.0' = 1; '11.0' = 1; '12.0' = 1 }; Excl = @{}; Skip = @{}; WinOnly = @{} } }
$w19 = @('10.0', '11.0', '12.0')
$n1 = @(Get-SlipNoRewrite $rep19 $w19); $n2 = @(Get-SlipNoRewrite $rep19 $w19); $n3 = @(Get-SlipNoRewrite $rep19 $w19)
$cnt = (@($rep19.Content.SlipRew.Keys | Sort-Object) | ForEach-Object { "$_=$($rep19.Content.SlipRew[$_])" }) -join ','
$lines = @(Get-ContentSpliceLines $rep19 $w19 $w19 $true $n2)
$lines0 = @(Get-ContentSpliceLines $rep19 $w19 $w19 $true @())
$rep19.State['10.0'].Bad = $true; $n4 = @(Get-SlipNoRewrite $rep19 $w19)
$e19 = @()
if ($n1.Count -ne 0 -or (@($n2) -join ',') -cne '10.0' -or (@($n3) -join ',') -cne '10.0' -or $cnt -cne '10.0=1' -or $n4.Count -ne 0) { $e19 += "appels : '$(@($n1) -join ',')' '$(@($n2) -join ',')' '$(@($n3) -join ',')' compteur $cnt ; erreur : '$(@($n4) -join ',')'" }
# Cloture de l etape 5 (attendu change : 2 lignes -> 3) : les autres pistes differentes (11.0, 12.0), reecrites a la passe
# suivante, sont citees dans une ligne a part
if ($lines.Count -ne 3 -or $lines[0].Contains('seront réécrites') -or $lines[1] -cne "Contrôle de la copie : 1 piste(s) seulement décalée(s) près de l'index, écrite(s) sans point de fin d'écriture et déjà réécrite(s) une fois pour cela : 10.0. L'écriture y finit à l'index, au milieu des données : une nouvelle réécriture risque de les décaler encore. Elles ne sont plus réécrites pour ce décalage." -or   # 12.15 rc3 : ligne entiere
    $lines[2] -cne "Contrôle de la copie : 2 autre(s) piste(s) au contenu différent de l'original seront réécrites : 11.0, 12.0.") { $e19 += "lignes : $(Get-List $lines)" }
if ($lines0.Count -ne 1 -or -not $lines0[0].Contains('seront réécrites')) { $e19 += "sans piste arretee : $(Get-List $lines0)" }
Chk 'F19' ($e19.Count -eq 0) "decalee seule, sans point : reecrite une fois (compteur $cnt) puis plus ; decalee et faible par ailleurs, decalee avec un point, piste en erreur : reecritures gardees ; journal : plus de « seront réécrites » et une ligne qui la cite ; ecarts : $(Get-List $e19)"
# F19c (cloture de l etape 5) : vraie Set-ContentVerdicts : 20.0 differente par (b) seule, ecrite sans point : SlipOnly ;
# 21.0 meme chose ecrite avec un point (Win) : pas SlipOnly ; 22.0 differente par (a) et (b) : pas SlipOnly ; 23.0 ecrite
# avec un point, (a) seulement aux bords (WinRaw 2, compte tolerant nul) : constat seul (WinOnly), non differente ; 24.0
# meme chose, (a) tolerant 1 : differente, pas de constat. Puis vraie Get-ContentVerdict apres deux reecritures, 20.0
# deja reecrite pour son decalage (SlipRew) : bilan court en deux parties ; 20.0 seule : seulement la seconde
$rep19c = @{ Round = 2; State = @{ '20.0' = @{ Level = 0 }; '21.0' = @{ Level = 0 }; '22.0' = @{ Level = 0 }; '23.0' = @{ Level = 0 }; '24.0' = @{ Level = 0 } }
             Content = @{ Orig = $true; Why = ''; Done = @{ '20.0' = 0; '21.0' = 0; '22.0' = 1; '23.0' = 0; '24.0' = 1 }; Slip = @{ '20.0' = 2; '21.0' = 2; '22.0' = 2; '23.0' = 0; '24.0' = 0 }
                          Win = @{ '21.0' = 1; '23.0' = 1; '24.0' = 1 }; WinRaw = @{ '23.0' = 2; '24.0' = 3 }; WinOnly = @{}; Excl = @{}; Skip = @{}; SlipRew = @{ '20.0' = 1 } } }
$k19c = @('20.0', '21.0', '22.0', '23.0', '24.0')
$d19c = @(Set-ContentVerdicts $rep19c $k19c)
$v19c = Get-ContentVerdict $rep19c
$rep19d = @{ Round = 2; State = @{ '20.0' = @{ Level = 0 } }; Content = @{ Orig = $true; Why = ''; Done = @{ '20.0' = 0 }; Slip = @{ '20.0' = 2 }; Win = @{}; WinRaw = @{}; WinOnly = @{}; Excl = @{}; Skip = @{}; SlipRew = @{ '20.0' = 1 } } }
$null = Set-ContentVerdicts $rep19d @('20.0'); $v19d = Get-ContentVerdict $rep19d
$c19c = $rep19c.Content
Chk 'F19c' (($d19c -join ',') -ceq '20.0,21.0,22.0,24.0' -and (@($c19c.SlipOnly.Keys) -join ',') -ceq '20.0' -and (@($c19c.WinOnly.Keys) -join ',') -ceq '23.0' -and [int]$c19c.WinOnly['23.0'] -eq 2 -and [string]$rep19c.State['23.0'].Content -cne 'diff' -and
    [string]$v19c.Short -ceq "3 piste(s) au contenu différent de l'original après 2 réécriture(s) : 21.0, 22.0, 24.0 ; 1 piste(s) seulement décalée(s) près de l'index : 20.0" -and [string]$v19d.Short -ceq "1 piste(s) seulement décalée(s) près de l'index : 20.0") "differentes « $($d19c -join ',') » ; SlipOnly « $(@($c19c.SlipOnly.Keys) -join ',') » ; WinOnly « $(@($c19c.WinOnly.Keys) -join ',') » ; bilan « $($v19c.Short) » ; seule « $($v19d.Short) »"
$s19 = [string]$fnAst['Set-ContentVerdicts'].Extent.Text; $a19 = [string]$fnAst['Invoke-WriteCheckAnalysis'].Extent.Text
Chk 'F19b' ($s19.Contains('$c.SlipOnly[') -and $a19.Contains('$noRew = @(Get-SlipNoRewrite $rep $weak)') -and ([regex]::Matches($a19, 'Get-ContentSpliceLines \$rep \$expected \$cdiff \$(true|false) \$noRew')).Count -eq 3) "Set-ContentVerdicts note le niveau d avant des pistes decalees seulement, ecrites sans point ; Invoke-WriteCheckAnalysis retire de la passe suivante les pistes de Get-SlipNoRewrite et passe la liste aux 3 appels de Get-ContentSpliceLines"

# =====================================================================================================================
'--- F20 : vue des points ecrits (restauration)'
$script:FluxWrite = @{ Src = 'o.scp'; Splice = $true; Points = @('74.0', '75.0', '76.1'); NoFollow = @('75.0') }
$rr = @{ Orig = 'o.scp'; Read = @{ Splice = $sp18; CritKeys = @{ '79.0' = $true } }; SpliceWarn = @() }
$v1 = Get-RestoreSpliceView $rr; Update-RestoreSpliceWarn $rr; $w1 = @($rr.SpliceWarn) -join ','
$script:FluxWrite.Src = 'autre.scp'; $v2 = Get-RestoreSpliceView $rr; Update-RestoreSpliceWarn $rr; $w2 = @($rr.SpliceWarn) -join ','
$script:FluxWrite = $null; $v3 = Get-RestoreSpliceView $rr
# Relecture de la rc3 : disquette identique a l original : pistes des cylindres preserves non citees (74 et 77 ici) ; hors
# de ce cas, Preserved sans effet
$w20 = @(foreach ($on in $true, $false) { $rr.OnOriginal = $on; $rr.Preserved = @(74, 77); Update-RestoreSpliceWarn $rr; @($rr.SpliceWarn) -join ',' }); $rr.OnOriginal = $true; $rr.Preserved = @(); Update-RestoreSpliceWarn $rr; $w20 += @($rr.SpliceWarn) -join ','
Chk 'F20b' (($w20 -join '/') -ceq '75.0,76.1,78.0/74.0,75.0,76.1,77.0,78.0/74.0,75.0,76.1,77.0,78.0') "a verifier : sur l original, cylindres 74 et 77 preserves ; autre disquette ; sur l original, aucun preserve : $($w20 -join ' / ')"
Chk 'F20' ((@($v1.Points) -join ',') -ceq '74.0,76.1' -and (@($v1.Risk) -join ',') -ceq '75.0,77.0,78.0,79.0' -and $w1 -ceq '75.0,77.0,78.0' -and $null -eq $v2 -and $w2 -ceq '74.0,75.0,76.1,77.0,78.0' -and $null -eq $v3) "points ecrits et suivis : $(@($v1.Points) -join ', ') ; a l index : $(@($v1.Risk) -join ', ') ; a verifier : $w1 (critique jamais citee) ; fichier d un autre original ou aucun : toutes les pistes de Data a l index ($w2)"

# =====================================================================================================================
'--- F21 : Start-ImageWrite (arbre syntaxique, P-1)'
$siw = [string]$fnAst['Start-ImageWrite'].Extent.Text
$e21 = @()
if (-not $siw.Contains('$wImg = [string]$txtWFile.Text; $script:FluxWrite = $null; $script:WriteSplice = $null')) { $e21 += 'chemin de depart' }
if (-not $siw.Contains("if ([System.IO.Path]::GetExtension(`$wImg).ToLower() -eq '.scp') { `$wImg = Invoke-FluxWritePrep")) { $e21 += 'appel hors SCP' }
if ([regex]::Matches($siw, '"`"\$txtWFile\.Text`""').Count -ne 0 -or [regex]::Matches($siw, '"`"\$wImg`""').Count -ne 3) { $e21 += 'image des commandes' }
if (-not $siw.Contains('$script:Rep.WriteImage = $wImg')) { $e21 += 'Rep.WriteImage' }
$cw = [string]$fnAst['Start-WriteCheck'].Extent.Text; $rw = @($fnAst.Keys | Where-Object { ([string]$fnAst[$_].Extent.Text).Contains('$rep.WriteImage') })
if (-not $cw.Contains('if ($script:FluxWrite) { $null = Test-FluxWriteGwSplice $rep }') -or $rw.Count -lt 1) { $e21 += "controle : $($rw -join ',')" }
Chk 'F21' ($e21.Count -eq 0) "Start-ImageWrite : image de gw = chemin de l onglet, remplace seulement pour un SCP par celui d Invoke-FluxWritePrep (qui le rend inchange sur le chemin de la rc1 : F13) ; trois commandes l emploient (la troisieme : pistes ecrites depuis l image avec la table par motif) ; Rep.WriteImage pour les reecritures ; ecarts : $(Get-List $e21)"

'--- F22 : octets de l image jamais deroules en object[]'
$e22 = @()
foreach ($fn in @('New-FluxWriteImage', 'Get-ScpExtBlock', 'Get-ScpByteSum', 'Invoke-FluxWritePrep', 'Get-FluxSplicePlan')) {
    if (-not $fnAst.ContainsKey($fn)) { $e22 += "$fn absente"; continue }
    $as = @($fnAst[$fn].Body.FindAll({ param($x) $x -is [System.Management.Automation.Language.AssignmentStatementAst] -and $x.Right -is [System.Management.Automation.Language.IfStatementAst] -and $x.Right.Extent.Text -match '\$data|ReadAllBytes' }, $true))
    if ($as.Count -gt 0) { $e22 += "$fn : $($as[0].Extent.Text)" }
}
Chk 'F22' ($e22.Count -eq 0) "aucune affectation « = if (...) » des octets de l image (New-FluxWriteImage, Get-ScpExtBlock, Get-ScpByteSum, Invoke-FluxWritePrep, Get-FluxSplicePlan) ; ecarts : $(Get-List $e22)"

# =====================================================================================================================
'--- F23 : Restore.Regular remis a faux quand rien n est regularise'
# Instruction reelle de Start-ImageWrite (apres Invoke-FluxWritePrep, avant Get-WriteFactorPlan), apres la vraie
# Invoke-FluxWritePrep : restauration regularisee demandee mais toutes les pistes recopiees telles quelles (zones, piste
# critique) : Restore.Regular faux, ligne du facteur gardee (B3b) ; restauration regularisee faite : vrai, ligne effacee ;
# hors restauration : rien
$e23 = @()
$siw23 = [string]$fnAst['Start-ImageWrite'].Extent.Text
$i23p = $siw23.IndexOf('$wImg = Invoke-FluxWritePrep'); $i23r = $siw23.IndexOf('if ($script:Restore -and $script:Restore.Regular -and -not'); $i23f = $siw23.IndexOf('$wf = Get-WriteFactorPlan $txtWFile.Text')
if ($i23p -lt 0 -or $i23r -lt $i23p -or $i23f -lt $i23r) { $e23 += "ordre dans Start-ImageWrite : $i23p / $i23r / $i23f" }
$realPlan23 = ${function:Get-FluxSplicePlan}
Set-Item -Path function:Get-FluxSplicePlan -Value { param([string]$path, [byte[]]$data = $null) return $script:FePlan }
$script:FePlan = @{ Tracks = $p6.Tracks; Points = @(); Data = @(); Risk = @() }
$script:Settings['restoreRegular'] = $true; $script:DriveCurves = @{}
$want23 = Join-Path $img 'orig13 - écriture.scp'
if (Test-Path -LiteralPath $want23) { Remove-Item -LiteralPath $want23 -Force }
$script:Restore = @{ Mode = 'flux'; Regular = $true; OnOriginal = $false; Orig = $f13r; Read = @{ ZoneKeys = @{ '0.0' = $true; '0.1' = $true; '1.0' = $true }; CritKeys = @{ '1.1' = $true } } }
$c23a = Invoke-Fe13 $f13r '' @('write') ''; Invoke-FeRegReset
$g23a = [bool]$script:Restore.Regular; $n23a = [string]$script:Restore.RegNo; $l23a = (Invoke-FeB3b @{ Line = $ln } $f13r '').Line
if (Test-Path -LiteralPath $want23) { Remove-Item -LiteralPath $want23 -Force }
$script:Restore = @{ Mode = 'flux'; Regular = $true; OnOriginal = $false; Orig = $f13r; Read = @{ ZoneKeys = @{ '1.0' = $true }; CritKeys = @{ '1.1' = $true } } }
$c23b = Invoke-Fe13 $f13r '' @('write') ''; Invoke-FeRegReset
$g23b = [bool]$script:Restore.Regular; $l23b = (Invoke-FeB3b @{ Line = $ln } $f13r '').Line
if (Test-Path -LiteralPath $want23) { Remove-Item -LiteralPath $want23 -Force }
$script:Restore = $null; $script:FluxWrite = $null; $n23 = $true; try { Invoke-FeRegReset } catch { $n23 = $false }
$script:Settings['restoreRegular'] = $false
Set-Item -Path function:Get-FluxSplicePlan -Value $realPlan23
if ($g23a -or $n23a -cne 'none' -or $l23a -cne $ln -or ($c23a.FW -and $c23a.FW.Regular)) { $e23 += "rien de regularise : Regular $g23a, ligne « $l23a »" }
if (-not $g23b -or $l23b -cne '' -or -not ($c23b.FW -and $c23b.FW.Regular)) { $e23 += "regularise : Regular $g23b, ligne « $l23b »" }
if (-not $n23) { $e23 += 'hors restauration : erreur' }
Chk 'F23' ($e23.Count -eq 0) "toutes les pistes gardees brutes : Restore.Regular $g23a, ligne du facteur gardee ($($l23a -ceq $ln)) ; pistes regularisees : $g23b, ligne effacee ($($l23b -ceq '')) ; hors restauration sans erreur ($n23) ; ecarts : $(Get-List $e23)"

# =====================================================================================================================
'--- F24, F25, F26 : pistes au raccord du duplicateur, intervalles ambigus (12.15 rc3)'
# Tours de 7 000 intervalles (environ 42 ms). Trou de 25 us (1 000 tics) a 240 us environ de l index, avant (0.0) ou apres
# (0.1) ; intervalles de 2,325 cellules (186 tics) : dans leur classe, a plus de 0,30 cellule de sa valeur
function Set-FeHole([int[]]$f, [bool]$end) {
    [long]$acc = 0; $i = 0
    if ($end) { $i = $f.Length - 1; while ($acc -lt 9600) { $acc += $f[$i]; $i-- } } else { while ($acc -lt 9600) { $acc += $f[$i]; $i++ } }
    $f[$i] = 1000
}
function Set-FeFuzzy([int[]]$f, [int]$from, [int]$n, [int]$step) { for ($j = 0; $j -lt $n; $j++) { $f[$from + $j * $step] = 186 } }
$t24 = @{}; foreach ($tn in 0..7) { $t24[$tn] = @((New-FeFlux 7000), (New-FeFlux 7000)) }
foreach ($r in 0, 1) {
    Set-FeHole $t24[0][$r] $true; Set-FeHole $t24[1][$r] $false                 # 0.0, 0.1 : raccord ordinaire
    Set-FeHole $t24[2][$r] $true; Set-FeFuzzy $t24[2][$r] 2000 10 40            # 1.0 : raccord et 10 intervalles ambigus
    Set-FeFuzzy $t24[4][$r] 2000 4 40                                           # 2.0 : 4 ambigus, pas plus
    Set-FeFuzzy $t24[6][$r] 5 20 3; Set-FeFuzzy $t24[6][$r] 6930 20 3           # 3.0 : ambigus dans les seuls bouts bruts
}
Set-FeFuzzy $t24[5][1] 2000 5 40                                                # 2.1 : 5 ambigus, tour 1 seulement
$s24 = New-FeScp $t24 2; $f24 = Join-Path $img 'orig24.scp'; [System.IO.File]::WriteAllBytes($f24, $s24)
$realPlan24 = ${function:Get-FluxSplicePlan}
Set-Item -Path function:Get-FluxSplicePlan -Value { param([string]$path, [byte[]]$data = $null) return $script:FePlan }
$script:FePlan = @{ Tracks = @{}; Points = @(); Data = @(); Risk = @() }
foreach ($tn in 0..7) { $script:FePlan.Tracks[(Get-FeKey $tn)] = New-FePlanTrack $tn 2000 0 -1 'VIDE' }
$script:Settings['restoreRegular'] = $true; $script:DriveCurves = @{}
function Invoke-Fe24($read) {
    $script:Restore = @{ Mode = 'flux'; Regular = $true; OnOriginal = $false; Orig = $f24; Read = $read }
    $c = Invoke-Fe13 $f24 '' @('write') ''
    $o = if ([string]$c.R -cne $f24) { [System.IO.File]::ReadAllBytes([string]$c.R) } else { $s24 }
    return @{ Reg = ((Sort-TrackKeys @($c.FW.Reg)) -join ','); Raw = (@($c.FW.Raw) -join ','); Log = $c.Log; Out = $o; FW = $c.FW }
}
function Get-Fe24Diff($o, [int]$tn) {
    # Ecarts d une piste regularisee : bouts de 1 ms, trous, classes, duree ; milieu reellement change
    $e = @(); $chg = 0; $holes = 0
    foreach ($r in 0, 1) {
        $a = (Get-FeRev $s24 $tn $r).Flux; $b = (Get-FeRev $o $tn $r).Flux
        if ($a.Length -ne $b.Length) { return @('nombre d intervalles') }
        if ([ScpStats]::Classes([int[]]$b, 80.0) -cne [ScpStats]::Classes([int[]]$a, 80.0)) { $e += "tour $r : classes" }
        $tot = Get-FeSum $a; if ([math]::Abs((Get-FeSum $b) - $tot) -gt 1) { $e += "tour $r : duree" }
        [long]$t = 0
        for ($i = 0; $i -lt $a.Length; $i++) {
            $st = $t; $t += $a[$i]
            if ($b[$i] -ne $a[$i]) { $chg++; if ($st -lt 40000 -or $t -gt $tot - 40000) { $e += "tour $r : bout change ($i)" } }
            if ($a[$i] -ge 800) { $holes++; if ($b[$i] -ne $a[$i]) { $e += "tour $r : trou change" } }
        }
    }
    if ($chg -lt 5000) { $e += "$chg intervalles changes seulement" }
    if ($tn -lt 2 -and $holes -ne 2) { $e += "$holes trou(s) dans le flux d essai" }
    return $e
}
$jk24 = @{ '0.0' = $true; '0.1' = $true; '1.0' = $true }
$c24 = Invoke-Fe24 @{ JoinKeys = $jk24 }
$e24 = @()
if ($c24.Reg -cne '0.0,0.1,1.1,2.0,3.0,3.1' -or $c24.Raw -cne '1.0,2.1') { $e24 += "regularisees $($c24.Reg) ; brutes $($c24.Raw)" }
foreach ($tn in 0, 1, 3, 4, 6, 7) { $e24 += @(Get-Fe24Diff $c24.Out $tn | ForEach-Object { "piste $(Get-FeKey $tn), $_" }) }
foreach ($tn in 2, 5) { foreach ($r in 0, 1) { $a = Get-FeRev $s24 $tn $r; if (-not (Test-FeSame $c24.Out $a.Off $s24 $a.Off $a.Bytes)) { $e24 += "piste brute $(Get-FeKey $tn) changee" } } }
if (@($c24.Log | Where-Object { $_ -like "Restauration : flux préparé pour l'écriture : 6 piste(s) régularisée(s)*, 2 piste(s) recopiée(s) telles quelles (*garde de la régularisation : 1.0, 2.1)." }).Count -ne 1 -or
    @($c24.Log | Where-Object { $_ -ceq "Restauration : 2 piste(s) recopiée(s) telles quelles : plusieurs intervalles y tombent entre deux longueurs, et leur donner une longueur exacte pourrait changer une protection (1.0, 2.1)." }).Count -ne 1 -or
    @($c24.Log | Where-Object { $_ -like "Restauration : *raccord d'écriture*" -or $_ -like '*suite des classes*' }).Count -ne 0) { $e24 += "journal : $(Get-List $c24.Log)" }
# Temoin : sans la garde, ces deux pistes seraient regularisees (aucune autre garde ne les retient)
$am = $script:FluxAmbigMax; $script:FluxAmbigMax = 1000; $w24 = Invoke-Fe24 @{ JoinKeys = $jk24 }; $script:FluxAmbigMax = $am
if ($w24.Raw -cne '') { $e24 += "temoin sans la garde : brutes $($w24.Raw)" }
Chk 'F24' ($e24.Count -eq 0) "pistes au raccord 0.0 (trou avant l index) et 0.1 (apres) regularisees, trous et bouts de 1 ms intacts, classes et duree gardees ; 10 intervalles ambigus (1.0, au raccord) et 5 dans le seul tour 1 (2.1) : brutes, motif au journal ; 4 (2.0) ou dans les seuls bouts (3.0) : regularisees ; sans la garde, tout serait regularise ; ecarts : $(Get-List $e24)"
# Piste au raccord regularisee ET point de fin d ecriture (0.0 et 0.1) : valeur WRSP recalculee sur le flux ecrit, a la
# transition du plan ; trou et bouts intacts
$plan24 = $script:FePlan; $script:FePlan = @{ Tracks = @{}; Points = @('0.0', '0.1'); Data = @(); Risk = @() }
foreach ($tn in 0..7) {
    $sp = 0; $tr = -1
    if ($tn -lt 2) { $tr = 3000 + 100 * $tn; $sp = (Get-FeSum $t24[$tn][0]) + (Get-FeSum $t24[$tn][1][0..$tr]) - (Get-FeRev $s24 $tn 0).Idx }
    $script:FePlan.Tracks[(Get-FeKey $tn)] = New-FePlanTrack $tn 2000 $sp $tr
}
$c24p = Invoke-Fe24 @{ JoinKeys = $jk24 }; $e24p = @(); $g24 = Read-FeGw $c24p.Out
if ($c24p.Reg -cne '0.0,0.1,1.1,2.0,3.0,3.1' -or (@($c24p.FW.Points) -join ',') -cne '0.0,0.1' -or @($c24p.FW.Zeroed).Count -ne 0) { $e24p += "regularisees $($c24p.Reg) ; points $(@($c24p.FW.Points) -join ',') ; a l index $(@($c24p.FW.Zeroed) -join ',')" }
if (-not $g24.CsOk -or -not $g24.ExtOk) { $e24p += 'somme ou bloc' }
foreach ($tn in 0, 1) {
    $k = Get-FeKey $tn; $gt = $g24.Tracks[$tn]; $pt = $script:FePlan.Tracks[$k]
    $b0 = (Get-FeRev $c24p.Out $tn 0).Flux; $b1 = (Get-FeRev $c24p.Out $tn 1).Flux
    $want = (Get-FeSum $b0) + (Get-FeSum $b1[0..$pt.Trans]) - (Get-FeRev $c24p.Out $tn 0).Idx
    if ($gt.Line -cne 'Write all' -or $gt.Splice -ne $want -or $gt.Remain -ne 0 -or $gt.N -ne $b0.Length + $pt.Trans + 1) { $e24p += "piste $k : $($gt.Line), $($gt.Splice) (flux ecrit : $want), reste $($gt.Remain)" }
    $e24p += @(Get-Fe24Diff $c24p.Out $tn | ForEach-Object { "piste $k, $_" })
}
$script:FePlan = $plan24
Chk 'F24b' ($e24p.Count -eq 0) "pistes au raccord regularisees avec un point de fin d ecriture : valeur recalculee sur le flux ecrit ($($g24.Tracks[0].Splice) et $($g24.Tracks[1].Splice) tics), meme transition, trous et bouts intacts ; ecarts : $(Get-List $e24p)"
$e25 = @(foreach ($n in 'CritKeys', 'WeakKeys', 'UnstKeys', 'NoMeas', 'OverKeys', 'ZoneKeys', 'UnfKeys', 'ZoneFail') {
    $c = Invoke-Fe24 @{ JoinKeys = $jk24; $n = @{ '0.0' = $true } }
    if ($c.Raw -cne '0.0,1.0,2.1' -or $c.Reg -cne '0.1,1.1,2.0,3.0,3.1') { "$n : brutes $($c.Raw)" }
})
Chk 'F25' ($e25.Count -eq 0) "piste au raccord et critique, faible, instable, non mesuree, hors norme, a zones, non formatee ou aux zones non cherchees (ZoneFail) : recopiee telle quelle ; ecarts : $(Get-List $e25)"
$kn = $script:FluxRegularKeepNs; $e26 = @()
$script:FluxRegularKeepNs = [int]$script:ScpIdxZoneNs - 1; $c26 = Invoke-Fe24 @{ JoinKeys = $jk24; CritKeys = @{ '0.1' = $true } }
$script:Lang = 'en'; $c26e = Invoke-Fe24 @{ JoinKeys = $jk24; CritKeys = @{ '0.1' = $true } }; $script:Lang = 'fr'
$script:FluxRegularKeepNs = [int]$script:ScpIdxZoneNs; $c26b = Invoke-Fe24 @{ JoinKeys = $jk24 }
$script:FluxRegularKeepNs = $kn
$l26 = "Restauration : 2 piste(s) avec un raccord d'écriture près de l'index recopiée(s) telles quelles : les bouts de tour laissés intacts sont plus courts que la zone où ce raccord est cherché (0.0, 1.0)."
if ($c26.Raw -cne '0.0,0.1,1.0,2.1' -or @($c26.Log | Where-Object { $_ -ceq $l26 }).Count -ne 1) { $e26 += "bouts plus courts : brutes $($c26.Raw) ; $(Get-List $c26.Log)" }
if (@($c26e.Log | Where-Object { $_ -ceq 'Restore: 2 track(s) with a write splice near the index copied as is: the revolution ends left untouched are shorter than the area where this splice is searched (0.0, 1.0).' }).Count -ne 1 -or @($c26e.Log | Where-Object { $_ -ceq 'Restore: 1 track(s) copied as is: several of their intervals fall between two lengths, and giving them an exact length could change a protection (2.1).' }).Count -ne 1) { $e26 += "anglais : $(Get-List $c26e.Log)" }
if ($c26b.Raw -cne '1.0,2.1') { $e26 += "bouts egaux a la zone : brutes $($c26b.Raw)" }
if ($kn -ne 1000000 -or $kn -lt $script:ScpIdxZoneNs -or [double]$script:FluxAmbigCells -ne 0.3 -or [int]$script:FluxAmbigMax -ne 4) { $e26 += 'constantes de 040' }
$script:Restore = $null; $script:FluxWrite = $null; $script:Settings['restoreRegular'] = $false
Set-Item -Path function:Get-FluxSplicePlan -Value $realPlan24
Chk 'F26' ($e26.Count -eq 0) "bouts bruts plus courts que la zone de l index : pistes au raccord brutes, motif au journal pour celles qui n ont que ce motif (0.0, 1.0), en francais et en anglais ; bouts egaux a la zone (valeurs de 040) : regularisees ; ecarts : $(Get-List $e26)"

# =====================================================================================================================
'--- F27 : pistes deja au-dela du jitter « bon » dans l image de l onglet (12.15 rc3)'
# Ecarts tires de facon uniforme : +/- 4 tics (environ 65 ns), +/- 10 tics (environ 150 ns) ; 1.0 : +/- 10 tics et 12
# intervalles hors classe (deja hors norme, donc hors de cette liste) ; trois tours identiques
$a27x = New-FeFlux 30000 80 4; $a27y = New-FeFlux 30000 80 10; $a27z = New-FeFlux 30000 80 10
for ($i = 0; $i -lt 12; $i++) { $a27z[9000 + 100 * $i] = 200 }
$f27 = Join-Path $img 'orig27.scp'; [System.IO.File]::WriteAllBytes($f27, (New-FeScp @{ 0 = @($a27x, $a27x, $a27x); 1 = @($a27y, $a27y, $a27y); 2 = @($a27z, $a27z, $a27z) } 3))
$script:Restore = $null; $form = @{ Cursor = $null }; $cmbWFmt = New-Object System.Windows.Forms.ComboBox; $txtWFile.Text = $f27
function Get-Fe27([string]$fmt) {
    $script:ImageSrcJit = $null; $script:ImageSrcOver = $null; $cmbWFmt.Text = $fmt; Invoke-FeScpScan
    $k = 'rien'; if ($null -ne $script:ImageSrcJit) { $k = @($script:ImageSrcJit.Keys | Sort-Object) -join ',' }
    return "$k/$(@($script:ImageSrcOver.Keys) -join ',')"
}
$script:ScpWeakCache = $null; $g27 = @((Get-Fe27 '')); $j27 = [double]$script:ImageSrcJit['0.1']
$script:ScpWeakCache.Jit['0.1'] = 999.0; $g27 += (Get-Fe27 '(auto)'); $c27 = [double]$script:ImageSrcJit['0.1']      # relue du cache
$script:ScpWeakCache.Jit = $null; $g27 += (Get-Fe27 ''); $n27 = [double]$script:ImageSrcJit['0.1']                    # cache sans la liste : image relue
$g27 += (Get-Fe27 'amiga.amigados')
Chk 'F27' (($g27 -join ' ') -ceq '0.1/1.0 0.1/1.0 0.1/1.0 rien/1.0' -and $j27 -gt 120 -and $j27 -lt 200 -and $c27 -eq 999 -and $n27 -eq $j27) "image ecrite telle quelle, du cache, cache incomplet, avec un format : $($g27 -join ' ; ') (jitter eleve / hors norme) ; jitter garde $('{0:0.0}' -f $j27) ns"
# Image IPF ecrite apres une capture au jitter eleve : liste remise a vide, aucune piste attribuee a la source
$script:ScpWeakCache = $null; $cmbWFmt.Text = ''; $txtWFile.Text = $f27; Invoke-FeScpReset; Invoke-FeScpScan; $h27 = ($null -ne $script:ImageSrcJit -and $script:ImageSrcJit.Count -eq 1)
$i27 = Join-Path $img 'orig27.ipf'; [System.IO.File]::WriteAllBytes($i27, (New-Object byte[] 64)); $txtWFile.Text = $i27; Invoke-FeScpReset; Invoke-FeScpScan
Chk 'F27b' ($h27 -and $null -eq $script:ImageSrcJit) "capture, puis image IPF : liste des pistes au jitter eleve remplie ($h27), puis vide ($($null -eq $script:ImageSrcJit))"
$txtWFile.Text = $f13a

# =====================================================================================================================
'--- F28, F29 : fenetres des points d une image ecrite telle quelle ; fenetre « Image protegee » et champ Pistes (12.15, etape 12p)'
$e28 = @(); $script:Restore = $null; $script:Settings['restoreRegular'] = $false
Set-Item -Path function:Get-FluxSplicePlan -Value { param([string]$path, [byte[]]$data = $null) return $script:FePlan }
$tr28 = @{}; foreach ($k in @($p5.Tracks.Keys)) { $q = $p5.Tracks[$k].PSObject.Copy(); $q.PointNs = 30000000; $q | Add-Member -NotePropertyName ZoneLen -NotePropertyValue 640; $tr28[$k] = $q }
$script:FePlan = @{ Tracks = $tr28; Points = @($p5.Points); Data = @('0.0', '1.0', '1.1'); Risk = @() }
$c28 = Invoke-Fe13 $f13 '' @('write') ''; $w28 = $c28.FW.Win; $mg = [double]$script:ContentSpliceWrspMarginNs
if (-not $w28 -or (@($w28.Keys | Sort-Object) -join ',') -cne '0.0,1.0' -or [double]$w28['0.0'].Ns0 -ne (30000000 - 600 * 2000 - $mg) -or [double]$w28['0.0'].Ns1 -ne (30000000 + 40 * 2000 + $mg)) { $e28 += 'fenetres des points ecrits' }
$iw = $siw.IndexOf('if (-not $script:Restore -and $script:FluxWrite -and $script:FluxWrite.Win) { $script:Rep.SpliceWin = $script:FluxWrite.Win }')
if ($iw -lt $siw.IndexOf('$script:Rep.WriteImage = $wImg') -or $iw -lt 0) { $e28 += 'Rep.SpliceWin (Start-ImageWrite)' }
$script:Restore = @{ Mode = 'flux'; OnOriginal = $false; Orig = $f13; Read = @{} }; $c28r = Invoke-Fe13 $f13 '' @('write') ''; $script:Restore = $null
if (-not $c28r.FW -or $null -ne $c28r.FW.Win) { $e28 += 'restauration : Set-RestoreRepRules pose les siennes' }
Set-Item -Path function:Get-FluxSplicePlan -Value $realPlan
Chk 'F28' ($e28.Count -eq 0) "image ecrite telle quelle avec des points : fenetre de chaque point ecrit, donnee au controle ; restauration : aucune ici ; ecarts : $(Get-List $e28)"
# F29 : la fenetre ne se tait que si le champ ecarte a coup sur toutes les pistes ; dans le doute, elle s ouvre
$e29 = @(); $script:FeAsk = 0; $script:FeAns = $true
function Show-AppConfirm { $script:FeAsk++; return $script:FeAns }
$txtWTracks = New-Object System.Windows.Forms.TextBox; $form = @{ Cursor = $null }; $cmbWFmt.Text = ''; $txtWFile.Text = $f27; $fi29 = Get-Item -LiteralPath $f27
function Invoke-Fe29([string]$ts, $weak) {
    $script:ScpWeakCache = @{ Key = "$($fi29.FullName)|$($fi29.Length)|$($fi29.LastWriteTimeUtc.Ticks)"; Weak = $weak; Crit = @{}; NoJudge = @{}; Over = @{}; Jit = @{}; Failed = $false }
    $txtWTracks.Text = $ts; $script:FeAsk = 0; $script:FeLog.Clear(); $script:ImageUnstable = $null; Invoke-FeScpScan
    return [int]$script:FeAsk
}
$wk29 = @{ '40.0' = $true; '41.1' = $true }
foreach ($ts in 'c=0-39,42-79', 'c=0-39', ' c=0-39 : h=0-1 ', 'c=0-78/2:h=1', 'c=0-41:h=0;40.1', 'c=5') {
    $p = $ts -split ';'; $w = $wk29; if ($p.Count -gt 1) { $w = @{ $p[1] = $true } }
    if ((Invoke-Fe29 $p[0] $w) -ne 0) { $e29 += "ouverte : $ts" }
    if (@($script:FeLog | Where-Object { $_.Contains("Le champ Pistes (« $($p[0].Trim()) ») les écarte toutes : elles ne sont pas écrites.") }).Count -ne 1 -or $script:FeLog.Count -ne 1 -or -not $script:ImageUnstable) { $e29 += "journal : $ts : $(Get-List $script:FeLog)" }
}
foreach ($ts in '', 'h=0', 'c=0-79', 'c=0-40', 'c=41', 'c=', 'c=abc', 'c=0-39,x', 'c=39-0', 'c=0-39:h=2', 'c=0-39:h=', 'c=0-39:h=0:h=1', 'c=0-39:c=40', 'c=0-39:step=2', 'c=0-39:hswap', 'c=0-39:h1.off=-8', 'c=0-39;x') {
    $p = ($ts -split ';')[0]; if ($ts.Contains(';')) { $p += ':x' }
    if ((Invoke-Fe29 $p $wk29) -ne 1 -or @($script:FeLog | Where-Object { $_.EndsWith('Ces pistes ne sont pas réécrites par le contrôle.') }).Count -ne 1) { $e29 += "non ouverte : « $p »" }
}
$script:FeAns = $false; $null = Invoke-Fe29 'c=0-40' $wk29; if ($script:ImageUnstable -or -not $script:FeLog.Contains('Écriture annulée : image protégée non écrite.')) { $e29 += 'refus : ecriture non annulee' }
$script:Lang = 'en'; $null = Invoke-Fe29 'c=0-39' $wk29; $en29 = [string]$script:FeLog[0]; $script:Lang = 'fr'
if ($en29 -cne 'Flux image: 2 track(s) change from one revolution to the next (40.0, 41.1): weak bits of a probable copy protection. The Tracks field ("c=0-39") leaves them all out: they are not written.') { $e29 += "anglais : $en29" }
Chk 'F29' ($e29.Count -eq 0) "fenetre « Image protegee contre la copie » : tue seulement quand le champ Pistes ecarte toutes les pistes en cause (une ligne au journal) ; sans c=, illisible, une piste retenue, step, hswap, decalage de tete, element inconnu : elle s ouvre ; ecarts : $(Get-List $e29)"

$nk = if ($script:Fail) { ' ; non conformes : ' + (@($script:FailIds) -join ', ') } else { '' }
"=== bilan logic-fichier-ecrit : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$nk ; $([int]$sw.Elapsed.TotalSeconds) s"
if ($script:Fail) { exit 1 }
exit 0
