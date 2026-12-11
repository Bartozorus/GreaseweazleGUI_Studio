param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci)
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.14 : assistant d alignement du lecteur (030 ScpStats.SectorIds, 040, 196, 532).
#  S1 a S12  en-tetes de secteurs d un tour ([ScpStats]::SectorIds) sur des flux MFM fabriques par le test : piste
#            AmigaDOS de 11 secteurs (synchros 0x4489 non codees, mot « info » impair / pair), piste IBM MFM de 9 secteurs
#            (trois synchros, FE, C H R N), cellule de 2 000 et de 1 000 ns, gigue deterministe (suite arithmetique) ;
#            bonne piste, tete 1, cylindre 79, piste vide, bruit, cellule estimee (0) ou donnee, lecteur lent de 3 %, haute
#            densite (IBM 18 secteurs, AmigaDOS 22 secteurs), marque de donnees FB ignoree, resynchronisation sur un
#            intervalle hors plage, faux positifs refuses (format, piste, secteur, intervalle, cylindre, tete, taille).
#  I1 a I6   Get-AlignTrackId : majorite, moins de AlignIdMin en-tetes, partage 50/50, seuil de 60 %, genre et tete.
#  V1 a V8   Get-AlignHomeVerdict : ok, +1, -1 avec le cylindre 0 vide, mixte, aucun en-tete, une seule piste, piste sans
#            en-tete signalee ; conseil dit par le sens de deplacement de la tete.
#  F1 a F7   Get-AlignGwFault : les trois textes de gw, code non nul sans texte connu, code 0, « Command Failed » avec le
#            code 0 ; Get-AlignFaultVerdict.
#  P1 a P4, C1 a C5  Get-AlignAssistPlan (home, repeat, final) et Get-AlignAssistCmds : ordre seek, reset, read,
#            arguments exacts, --device present ou absent, jamais --force.
#  R1 a R6   Get-AlignRepeatVerdict (stable, instable, decale, echec, incomplet) et New-AlignAssistPass.
#  Z1 a Z3   Get-AlignFinalVerdict ; T1 a T5 : resultat, tableau, ligne du journal, compteur.
#  Relecture 12.14 (mutations survivantes et corrections) : S13 arrondi au nombre de cellules le plus proche sous une
#            forte gigue ; F8 sens du conseil des echecs de gw (capteur introuvable, signal actif pres ou loin de la
#            piste 0) ; F9 meme sens dans les deux langues (015) ; R7 neuf retours ne font pas un capteur repetable ;
#            Z4 en-tetes de l autre tete au controle final ; U7 conseils de la relecture entiers a l ecran.
#  L1 a L3   Read-AlignAssistRows sur un fichier SCP ecrit par le test (AnalyzeFile reelle) : cylindres lus, piste
#            absente, jitter en double densite seulement, fichier invalide.
#  U1 a U5   page reelle (instructions de 532, fonctions d affichage de 196) sur de vrais controles jamais affiches :
#            etat de depart, etapes, resultat garde par etape, places a quatre tailles de page, lecteur regle.
#  E1 a E13  moteur (Start-AlignAssist, etapes, analyse, pause du mode continu, arret) avec la vraie chaine d etapes
#            (Invoke-NextChainStep, Get-AppBusy, 110) et un gw simule : Start-Gw remplace par un bouchon qui note la
#            commande et, pour « read », ecrit le SCP attendu ; fin de commande jouee dans l ordre du minuteur principal
#            (600 : fin de gw, etape suivante, puis Update-AlignAssistRun).
#  G1 a G3   branchements lus dans les sources : listes des pages (540), minuteur (600), zone des pages active (110, 147),
#            acces (149, 532), aucun --force, aucun reglage enregistre.
# Fonctions reelles extraites par l arbre syntaxique (bloc C# ScpStats de 030 recopie tel quel, comme
# logic-contenu-asymetrie), bouchons : T, Append-Log, Show-AppMessage, Start-Gw, Set-Busy, Get-CommonArgs, Invoke-WrStop,
# Set-Btn, Get-DlgButtonWidth, Show-Tab, Update-NavRail. Aucun gw, aucune fenetre affichee, aucun hasard.
# Non couvert ici : le rendu de la page (couleurs, coupures de texte), le minuteur principal (600) et Start-Gw eux-memes,
# le bouton « Arreter » du bas (540), la reponse d un vrai lecteur : essais sur le materiel et banc GUI.
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
$here = Get-TestWorkDir $MyInvocation.MyCommand.Path $Work
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$mods = Join-Path $Wt 'src\modules'
$script:NChk = 0; $script:Fail = 0; $script:FailIds = @()
function Chk([string]$id, [bool]$ok, [string]$d) {
    $script:NChk++
    $v = 'conforme'; if (-not $ok) { $script:Fail++; $script:FailIds += $id; $v = 'NON CONFORME' }
    '{0,-8} {1,-12} {2}' -f $id, $v, $d
}
function Get-AaAst([string]$path) {
    $tk = $null; $er = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tk, [ref]$er)
    if (@($er).Count) { throw "erreurs de syntaxe dans $path : $(@($er)[0].Message)" }
    return $ast
}
$tFn = [System.Management.Automation.Language.FunctionDefinitionAst]
$sb = New-Object System.Text.StringBuilder
$ast030 = Get-AaAst (Join-Path $mods '030-csharp.ps1')
$cmd = @($ast030.FindAll({ param($x) $x -is [System.Management.Automation.Language.CommandAst] -and $x.GetCommandName() -eq 'Add-Type' -and $x.Extent.Text -like '*class ScpStats*' }, $true))
if ($cmd.Count -ne 1) { throw "instruction Add-Type ScpStats : $($cmd.Count)" }
[void]$sb.AppendLine($cmd[0].Extent.Text)
# 196 : toutes ses fonctions ; 110 : chaine d etapes et test « operation en cours »
$fn196 = @((Get-AaAst (Join-Path $mods '196-fn-alignement-assistant.ps1')).FindAll({ param($x) $x -is $tFn }, $false))
foreach ($fd in $fn196) { [void]$sb.AppendLine($fd.Extent.Text) }
$want110 = @('Invoke-NextChainStep', 'Get-AppBusy')
$got110 = @()
foreach ($fd in (Get-AaAst (Join-Path $mods '110-fn-coeur-gw.ps1')).FindAll({ param($x) $x -is $tFn }, $false)) { if ($want110 -contains $fd.Name) { [void]$sb.AppendLine($fd.Extent.Text); $got110 += $fd.Name } }
if ($got110.Count -ne $want110.Count) { throw "fonctions de 110 introuvables : $(@($want110 | Where-Object { $got110 -notcontains $_ }) -join ', ')" }
# 040 : constantes et etat de l assistant
$n040 = 0
foreach ($st in (Get-AaAst (Join-Path $mods '040-etat-formats.ps1')).EndBlock.Statements) {
    if ($st.Extent.Text -match '^\$script:(Align(IdMin|IdShare|HomeDepart|HomeCyls|RepeatN|RepeatDeparts|FinalCyls|PauseDef|PauseMax|Trk0Far)|AlAssist) = ') { [void]$sb.AppendLine($st.Extent.Text); $n040++ }
}
if ($n040 -ne 11) { throw "constantes de l assistant dans 040 : $n040 sur 11" }
$gen = Join-Path $here 'gen-aa-fonctions.ps1'
[System.IO.File]::WriteAllText($gen, $sb.ToString(), (New-Object System.Text.UTF8Encoding($true)))
function T([string]$s) { return $s }
$script:Lang = 'fr'
$script:ALog = New-Object System.Collections.Generic.List[string]
function Append-Log([string]$text, [bool]$cmd = $false) { $script:ALog.Add($text) }
. $gen
Set-TestCulture 'fr-FR'

# --- Flux MFM fabriques : cellules (0 / 1) puis intervalles ----------------------------------------------------------------
$script:AaPrev = 0
function Add-AaRaw($cells, [int]$word) {
    # 16 cellules brutes, poids fort d abord : synchro 0x4489, non codee (son dernier bit de donnees vaut 1)
    for ($i = 15; $i -ge 0; $i--) { $cells.Add([byte](($word -shr $i) -band 1)) }
    $script:AaPrev = ($word -band 1)
}
function Add-AaBits($cells, [int[]]$bits) {
    # Bits de donnees codes en MFM : cellule d horloge a 1 seulement quand ni le bit precedent ni le bit courant ne sont a 1
    $p = $script:AaPrev
    foreach ($b in $bits) {
        if ($p -eq 0 -and $b -eq 0) { $cells.Add([byte]1) } else { $cells.Add([byte]0) }
        $cells.Add([byte]$b); $p = $b
    }
    $script:AaPrev = $p
}
function Add-AaBytes($cells, [int[]]$bytes) {
    $bits = New-Object 'int[]' (8 * $bytes.Length)
    for ($i = 0; $i -lt $bytes.Length; $i++) { $v = $bytes[$i]; for ($j = 0; $j -lt 8; $j++) { $bits[8 * $i + $j] = ($v -shr (7 - $j)) -band 1 } }
    Add-AaBits $cells $bits
}
function Add-AaLongOE($cells, [long]$v) {
    # Mot long AmigaDOS : les 16 bits impairs (31, 29, ..., 1) puis les 16 bits pairs (30, 28, ..., 0)
    $bits = New-Object 'int[]' 32
    for ($i = 0; $i -lt 16; $i++) { $bits[$i] = [int](($v -shr (31 - 2 * $i)) -band 1); $bits[16 + $i] = [int](($v -shr (30 - 2 * $i)) -band 1) }
    Add-AaBits $cells $bits
}
function New-AaAmigaCells([int]$track, [int]$nsec, [int]$dataBytes, $bad = $null) {
    # Piste AmigaDOS : par secteur deux octets nuls, deux synchros, mot « info » (format 0xFF, piste, secteur, secteurs
    # avant l intervalle), etiquette et sommes factices, donnees (suite arithmetique). $bad : champs d un secteur changes
    # (@{ Sec ; Fmt ; Track ; SecNo ; Gap }) pour les faux positifs
    $cells = New-Object 'System.Collections.Generic.List[byte]'
    $script:AaPrev = 0
    Add-AaBytes $cells (@(0) * 40)
    for ($s = 0; $s -lt $nsec; $s++) {
        Add-AaBytes $cells @(0, 0)
        Add-AaRaw $cells 0x4489; Add-AaRaw $cells 0x4489
        $fmt = 0xFF; $tk = $track; $sn = $s; $gap = $nsec - $s
        if ($bad -and [int]$bad.Sec -eq $s) {
            if ($bad.ContainsKey('Fmt')) { $fmt = [int]$bad.Fmt }
            if ($bad.ContainsKey('Track')) { $tk = [int]$bad.Track }
            if ($bad.ContainsKey('SecNo')) { $sn = [int]$bad.SecNo }
            if ($bad.ContainsKey('Gap')) { $gap = [int]$bad.Gap }
        }
        Add-AaLongOE $cells (([long]$fmt -shl 24) -bor ([long]$tk -shl 16) -bor ([long]$sn -shl 8) -bor [long]$gap)
        $pay = New-Object 'int[]' (24 + $dataBytes)
        for ($i = 16; $i -lt $pay.Length; $i++) { $pay[$i] = ($i * 7 + $s * 13 + $track * 3) % 256 }
        Add-AaBytes $cells $pay
    }
    Add-AaBytes $cells (@(0) * 60)
    return , $cells
}
function New-AaIbmCells([int]$cyl, [int]$head, [int]$nsec, [int]$dataBytes, $bad = $null) {
    # Piste IBM MFM : par secteur 12 octets nuls, trois synchros (A1 a horloge manquante), FE, C H R N, deux octets de
    # CRC factices, intervalle, puis le champ de donnees (trois synchros, FB, donnees). $bad : @{ Sec ; C ; H ; R ; N }
    $cells = New-Object 'System.Collections.Generic.List[byte]'
    $script:AaPrev = 0
    Add-AaBytes $cells (@(0x4E) * 32)
    for ($s = 1; $s -le $nsec; $s++) {
        Add-AaBytes $cells (@(0) * 12)
        Add-AaRaw $cells 0x4489; Add-AaRaw $cells 0x4489; Add-AaRaw $cells 0x4489
        $c = $cyl; $h = $head; $r = $s; $n = 2
        if ($bad -and [int]$bad.Sec -eq $s) {
            if ($bad.ContainsKey('C')) { $c = [int]$bad.C }
            if ($bad.ContainsKey('H')) { $h = [int]$bad.H }
            if ($bad.ContainsKey('R')) { $r = [int]$bad.R }
            if ($bad.ContainsKey('N')) { $n = [int]$bad.N }
        }
        Add-AaBytes $cells @(0xFE, $c, $h, $r, $n, 0x5A, 0xC3)
        Add-AaBytes $cells (@(0x4E) * 22)
        Add-AaBytes $cells (@(0) * 12)
        Add-AaRaw $cells 0x4489; Add-AaRaw $cells 0x4489; Add-AaRaw $cells 0x4489
        $pay = New-Object 'int[]' (3 + $dataBytes)
        $pay[0] = 0xFB
        for ($i = 1; $i -le $dataBytes; $i++) { $pay[$i] = ($i * 11 + $s * 5 + $cyl) % 256 }
        $pay[$dataBytes + 1] = 0x11; $pay[$dataBytes + 2] = 0x22
        Add-AaBytes $cells $pay
        Add-AaBytes $cells (@(0x4E) * 24)
    }
    Add-AaBytes $cells (@(0x4E) * 40)
    return , $cells
}
function ConvertTo-AaFlux($cells, [double]$cell, [int]$jit, [int]$res = 1) {
    # Intervalles en ns entre deux cellules a 1. Gigue deterministe : suite arithmetique ((k x 37) mod (2 jit + 1)) - jit ;
    # $res : arrondi a la resolution d un fichier SCP (25 ns)
    $out = New-Object 'System.Collections.Generic.List[int]'
    $last = -1; $k = 0; $m = 2 * $jit + 1
    for ($i = 0; $i -lt $cells.Count; $i++) {
        if ($cells[$i] -ne 1) { continue }
        if ($last -ge 0) {
            $v = [int][math]::Round(($i - $last) * $cell) + $(if ($jit -gt 0) { (($k * 37) % $m) - $jit } else { 0 })
            if ($res -gt 1) { $v = $res * [int][math]::Round($v / $res) }
            $out.Add($v); $k++
        }
        $last = $i
    }
    return , $out.ToArray()
}
function Get-AaIds([int[]]$flux, [double]$cell) {
    # Quadruplets de SectorIds en textes « genre/cylindre/tete/secteur »
    $r = [ScpStats]::SectorIds($flux, $cell)
    $o = @()
    for ($i = 0; $i + 3 -lt $r.Length; $i += 4) { $o += "$($r[$i])/$($r[$i + 1])/$($r[$i + 2])/$($r[$i + 3])" }
    return , $o
}
function Get-AaWant([int]$kind, [int]$cyl, [int]$head, [int[]]$secs) { return (@($secs | ForEach-Object { "$kind/$cyl/$head/$_" }) -join ' ') }

'--- S. en-tetes de secteurs (ScpStats.SectorIds)'
$cA0 = New-AaAmigaCells 0 11 512
$fA0 = ConvertTo-AaFlux $cA0 2000 80
$s1 = Get-AaIds $fA0 2000
Chk 'S1' (($s1 -join ' ') -ceq (Get-AaWant 1 0 0 @(0..10))) "piste AmigaDOS entiere (11 secteurs de 512 octets, $($fA0.Length) intervalles, cellule 2 000 ns, gigue de +/- 80 ns), cellule donnee : $($s1.Count) en-tetes, cylindre 0, tete 0, secteurs 0 a 10 dans l ordre"
$s2 = Get-AaIds (ConvertTo-AaFlux (New-AaAmigaCells 11 11 48) 2000 80) 2000
Chk 'S2' (($s2 -join ' ') -ceq (Get-AaWant 1 5 1 @(0..10))) "tete 1 (piste AmigaDOS 11 = cylindre 5, tete 1) : $($s2.Count) en-tetes « $($s2[0]) »"
$s3a = Get-AaIds (ConvertTo-AaFlux (New-AaAmigaCells 158 11 48) 2000 80) 2000
$s3b = Get-AaIds (ConvertTo-AaFlux (New-AaAmigaCells 159 11 48) 2000 80) 0
Chk 'S3' (($s3a -join ' ') -ceq (Get-AaWant 1 79 0 @(0..10)) -and ($s3b -join ' ') -ceq (Get-AaWant 1 79 1 @(0..10))) "cylindre 79 : tete 0 « $($s3a[0]) », tete 1 « $($s3b[0]) », $($s3a.Count) et $($s3b.Count) en-tetes"
$cEmpty = New-Object 'System.Collections.Generic.List[byte]'; $script:AaPrev = 0; Add-AaBytes $cEmpty (@(0) * 3000)
$s4a = Get-AaIds (ConvertTo-AaFlux $cEmpty 2000 80) 0
$flat = New-Object 'int[]' 20000; for ($i = 0; $i -lt $flat.Length; $i++) { $flat[$i] = 4000 }
$s4b = Get-AaIds $flat 0
$s4c = [ScpStats]::SectorIds($null, 0); $s4d = [ScpStats]::SectorIds([int[]]@(4000, 6000, 8000), 0)
Chk 'S4' ($s4a.Count -eq 0 -and $s4b.Count -eq 0 -and $s4c.Length -eq 0 -and $s4d.Length -eq 0) "piste vide (zeros codes en MFM, puis intervalles tous egaux), flux absent, flux de 3 intervalles : aucun en-tete ($($s4a.Count), $($s4b.Count), $($s4c.Length), $($s4d.Length))"
$noise = New-Object 'int[]' 40000; for ($i = 0; $i -lt $noise.Length; $i++) { $noise[$i] = 1500 + (($i * 7919) % 10500) }
$s5a = Get-AaIds $noise 0; $s5b = Get-AaIds $noise 2000; $s5c = Get-AaIds $fA0 5000
Chk 'S5' ($s5a.Count -eq 0 -and $s5b.Count -eq 0 -and $s5c.Count -eq 0) "bruit (40 000 intervalles de 1,5 a 12 us, suite arithmetique), cellule estimee puis donnee, et bonne piste lue avec une cellule fausse (5 000 ns) : aucun en-tete ($($s5a.Count), $($s5b.Count), $($s5c.Count))"
$s6a = Get-AaIds $fA0 0
$fSlow = ConvertTo-AaFlux $cA0 2060 80
$s6b = Get-AaIds $fSlow 0; $s6c = Get-AaIds $fSlow 2000
Chk 'S6' (($s6a -join ' ') -ceq ($s1 -join ' ') -and ($s6b -join ' ') -ceq ($s1 -join ' ') -and ($s6c -join ' ') -ceq ($s1 -join ' ')) "cellule estimee du flux (cellNs = 0) : memes 11 en-tetes ($($s6a.Count)) ; lecteur lent de 3 % (cellule 2 060 ns) : $($s6b.Count) en-tetes avec la cellule estimee, $($s6c.Count) avec la cellule nominale donnee"
$fHd = ConvertTo-AaFlux (New-AaIbmCells 40 1 18 48) 1000 40
$s7a = Get-AaIds $fHd 0; $s7b = Get-AaIds $fHd 1000
$s7c = Get-AaIds (ConvertTo-AaFlux (New-AaAmigaCells 80 22 32) 1000 40) 0
$s7d = Get-AaIds $fHd 2000
Chk 'S7' (($s7a -join ' ') -ceq (Get-AaWant 2 40 1 @(1..18)) -and ($s7b -join ' ') -ceq ($s7a -join ' ') -and ($s7c -join ' ') -ceq (Get-AaWant 1 40 0 @(0..21)) -and $s7d.Count -eq 0) "haute densite (cellule 1 000 ns, gigue de +/- 40 ns) : IBM 18 secteurs, cellule estimee $($s7a.Count) en-tetes « $($s7a[0]) », donnee $($s7b.Count) ; AmigaDOS 22 secteurs (secteur 21, 1 secteur avant l intervalle) : $($s7c.Count) ; piste haute densite lue avec la cellule de la double densite : $($s7d.Count)"
$fPc = ConvertTo-AaFlux (New-AaIbmCells 2 0 9 512) 2000 80
$s8 = Get-AaIds $fPc 0
Chk 'S8' (($s8 -join ' ') -ceq (Get-AaWant 2 2 0 @(1..9))) "piste IBM MFM entiere (9 secteurs de 512 octets, $($fPc.Length) intervalles) : $($s8.Count) en-tetes « $($s8[0]) » ; les neuf marques de donnees (trois synchros puis FB) ne comptent pas"
$s9 = @(); $s9n = 0
foreach ($b in @(@{ Sec = 1; Fmt = 0xFE }, @{ Sec = 1; Fmt = 0x7F }, @{ Sec = 1; Track = 168 }, @{ Sec = 1; SecNo = 22 }, @{ Sec = 1; Gap = 0 }, @{ Sec = 1; Gap = 23 })) {
    $got = Get-AaIds (ConvertTo-AaFlux (New-AaAmigaCells 4 4 24 $b) 2000 80) 0
    $s9n++
    if (($got -join ' ') -cne '1/2/0/0 1/2/0/2 1/2/0/3') { $s9 += "AmigaDOS $(@($b.Keys | Where-Object { $_ -ne 'Sec' }) -join ',') : $($got -join ' ')" }
}
foreach ($b in @(@{ Sec = 2; C = 86 }, @{ Sec = 2; H = 2 }, @{ Sec = 2; R = 41 }, @{ Sec = 2; N = 7 })) {
    $got = Get-AaIds (ConvertTo-AaFlux (New-AaIbmCells 3 1 4 24 $b) 2000 80) 0
    $s9n++
    if (($got -join ' ') -cne '2/3/1/1 2/3/1/3 2/3/1/4') { $s9 += "IBM $(@($b.Keys | Where-Object { $_ -ne 'Sec' }) -join ',') : $($got -join ' ')" }
}
Chk 'S9' ($s9.Count -eq 0 -and $s9n -eq 10) "faux positifs refuses, $s9n pistes de 4 secteurs dont un seul en-tete est hors bornes (AmigaDOS : format 0xFE et 0x7F, piste 168, secteur 22, 0 et 23 secteurs avant l intervalle ; IBM : cylindre 86, tete 2, secteur 41, taille 7) : les trois autres en-tetes seuls ; ecarts : $(if ($s9.Count) { $s9 -join ' ; ' } else { 'aucun' })"
$s10a = Get-AaIds (ConvertTo-AaFlux (New-AaIbmCells 85 1 4 24 @{ Sec = 2; R = 0; N = 6 }) 2000 80) 0
$s10b = Get-AaIds (ConvertTo-AaFlux (New-AaAmigaCells 167 3 24) 2000 80) 0
Chk 'S10' (($s10a -join ' ') -ceq '2/85/1/1 2/85/1/0 2/85/1/3 2/85/1/4' -and ($s10b -join ' ') -ceq (Get-AaWant 1 83 1 @(0..2))) "bornes admises : IBM cylindre 85, secteur 0, taille 6 ($($s10a -join ' ')) ; AmigaDOS piste 167 ($($s10b -join ' '))"
# Intervalle hors plage (12 us) pose dans le mot « info » du secteur 2, puis dans les donnees du secteur 2. Un secteur de
# la piste fabriquee : 2 octets nuls, 2 synchros, 4 octets de mot « info », 24 + 24 octets, a 16 cellules par octet
$cR = New-AaAmigaCells 6 4 24
$fR = ConvertTo-AaFlux $cR 2000 0
$ones = New-Object 'System.Collections.Generic.List[int]'; for ($i = 0; $i -lt $cR.Count; $i++) { if ($cR[$i] -eq 1) { $ones.Add($i) } }
$secCells = 16 * (2 + 2 + 4 + 24 + 24)
$infoAt = 16 * 40 + 2 * $secCells + 16 * 4
$kInfo = -1; $kData = -1
for ($i = 1; $i -lt $ones.Count; $i++) { if ($kInfo -lt 0 -and $ones[$i] -gt $infoAt + 8) { $kInfo = $i - 1 }; if ($kData -lt 0 -and $ones[$i] -gt $infoAt + 16 * 30) { $kData = $i - 1 } }
$fR1 = [int[]]$fR.Clone(); $fR1[$kInfo] = 12000
$fR2 = [int[]]$fR.Clone(); $fR2[$kData] = 12000
$s11a = Get-AaIds $fR1 2000; $s11b = Get-AaIds $fR2 2000
Chk 'S11' (($s11a -join ' ') -ceq '1/3/0/0 1/3/0/1 1/3/0/3' -and ($s11b -join ' ') -ceq (Get-AaWant 1 3 0 @(0..3))) "resynchronisation : intervalle hors plage dans le mot « info » du secteur 2 : cet en-tete seul est perdu ($($s11a -join ' ')) ; dans ses donnees : les 4 en-tetes sont lus ($($s11b.Count))"
$mix = [int[]](@($fA0[0..9999]) + @($fPc[0..9999]))
$s12 = Get-AaIds $mix 0
$s12a = @($s12 | Where-Object { $_ -like '1/*' }).Count; $s12p = @($s12 | Where-Object { $_ -like '2/*' }).Count
Chk 'S12' ($s12a -ge 1 -and $s12p -ge 1 -and @($s12 | Where-Object { $_ -notmatch '^(1/0/0|2/2/0)/' }).Count -eq 0) "morceau de piste AmigaDOS suivi d un morceau de piste IBM dans le meme tour : les deux genres sont reconnus ($s12a AmigaDOS, $s12p IBM), sans en-tete d un autre cylindre"

# Relecture 12.14 (mutation survivante : seuil de l arrondi) : chaque intervalle va au nombre de cellules le plus proche ;
# gigue de +/- 780 ns, soit 0,39 cellule de 2 000 ns, cellule donnee (la cellule estimee demande une gigue plus faible)
$s13a = Get-AaIds (ConvertTo-AaFlux $cA0 2000 780) 2000
$s13b = Get-AaIds (ConvertTo-AaFlux (New-AaIbmCells 2 0 9 64) 2000 780) 2000
Chk 'S13' (($s13a -join ' ') -ceq (Get-AaWant 1 0 0 @(0..10)) -and ($s13b -join ' ') -ceq (Get-AaWant 2 2 0 @(1..9))) "arrondi au nombre de cellules le plus proche, gigue de +/- 780 ns (0,39 cellule), cellule donnee : $($s13a.Count) en-tetes AmigaDOS sur 11, $($s13b.Count) en-tetes IBM sur 9"

'--- I. cylindre lu d une piste (Get-AlignTrackId)'
function New-AaIdList($groups) {
    # $groups : liste de @(nombre, genre, cylindre, tete) -> quadruplets a plat
    $o = New-Object 'System.Collections.Generic.List[int]'
    foreach ($g in $groups) { for ($i = 0; $i -lt [int]$g[0]; $i++) { $o.Add([int]$g[1]); $o.Add([int]$g[2]); $o.Add([int]$g[3]); $o.Add($i) } }
    return , $o.ToArray()
}
$i1 = Get-AlignTrackId (New-AaIdList @(, @(11, 1, 1, 0))) 0 0
Chk 'I1' ($i1.N -eq 11 -and $i1.Cyl -eq 1 -and $i1.Offset -eq 1 -and $i1.Kind -eq 1 -and $i1.Head -eq 0 -and $i1.Share -eq 1) "11 en-tetes du cylindre 1 pour le cylindre demande 0 : cylindre lu $($i1.Cyl), ecart $($i1.Offset), part $($i1.Share)"
$i2 = Get-AlignTrackId (New-AaIdList @(@(8, 1, 2, 0), @(3, 1, 40, 0))) 2 0
Chk 'I2' ($i2.N -eq 11 -and $i2.Cyl -eq 2 -and $i2.Offset -eq 0 -and [math]::Abs($i2.Share - 8 / 11) -lt 1e-9) "majorite : 8 en-tetes du cylindre 2 et 3 du cylindre 40 : cylindre $($i2.Cyl), part $([math]::Round($i2.Share, 3))"
$i3 = Get-AlignTrackId (New-AaIdList @(, @(2, 1, 5, 0))) 5 0
$i3b = Get-AlignTrackId $null 5 0; $i3c = Get-AlignTrackId ([int[]]@()) 5 0
Chk 'I3' ($i3.N -eq 2 -and $null -eq $i3.Cyl -and $null -eq $i3.Offset -and $i3b.N -eq 0 -and $null -eq $i3b.Cyl -and $i3c.N -eq 0 -and $null -eq $i3c.Cyl) "moins de $($script:AlignIdMin) en-tetes d accord (2) : cylindre non dit, N = $($i3.N) ; aucun en-tete (liste absente ou vide) : N = 0"
$i4 = Get-AlignTrackId (New-AaIdList @(@(5, 1, 0, 0), @(5, 1, 1, 0))) 0 0
Chk 'I4' ($i4.N -eq 10 -and $null -eq $i4.Cyl -and $i4.Share -eq 0.5) "partage 50/50 (5 en-tetes du cylindre 0, 5 du cylindre 1) : cylindre non dit, part $($i4.Share)"
$i5a = Get-AlignTrackId (New-AaIdList @(@(3, 1, 7, 0), @(2, 1, 9, 0))) 7 0
$i5b = Get-AlignTrackId (New-AaIdList @(@(3, 1, 7, 0), @(3, 1, 9, 0))) 7 0
$i5c = Get-AlignTrackId (New-AaIdList @(@(4, 1, 7, 0), @(3, 1, 9, 0))) 7 0
Chk 'I5' ($i5a.Cyl -eq 7 -and $null -eq $i5b.Cyl -and $null -eq $i5c.Cyl) "seuil de 60 % : 3 sur 5 (60 %) admis ; 3 sur 6 (50 %) et 4 sur 7 (57 %) refuses"
$i6 = Get-AlignTrackId (New-AaIdList @(@(9, 2, 40, 1), @(1, 1, 3, 0))) 39 1
Chk 'I6' ($i6.Cyl -eq 40 -and $i6.Offset -eq 1 -and $i6.Kind -eq 2 -and $i6.Head -eq 1) "genre et tete des en-tetes du cylindre majoritaire : IBM (genre $($i6.Kind)), tete $($i6.Head), ecart $($i6.Offset)"

'--- V. verdict d un retour au capteur (Get-AlignHomeVerdict)'
function New-AaRow([int]$cyl, [int]$head, $read, [int]$n = 11) {
    # Ligne d une piste : $read = cylindre lu ($null : aucun en-tete)
    $ids = if ($null -eq $read) { $null } else { New-AaIdList @(, @($n, 1, [int]$read, $head)) }
    return @{ Cyl = $cyl; Head = $head; Id = (Get-AlignTrackId $ids $cyl $head); Jitter = $null }
}
function New-AaRows([int[]]$cyls, [int]$off, [int[]]$heads = @(0)) {
    # Pistes lues avec un ecart : cylindre lu = demande + ecart ; avant la piste 0 : rien a lire
    $o = @()
    foreach ($c in $cyls) { foreach ($h in $heads) { $o += , (New-AaRow $c $h $(if ($c + $off -lt 0) { $null } else { $c + $off })) } }
    return $o
}
$v1 = Get-AlignHomeVerdict (New-AaRows @(0, 1, 2, 3) 0)
Chk 'V1' ($v1.State -ceq 'ok' -and $v1.Offset -eq 0 -and $v1.Level -ceq 'ok' -and $v1.Big -ceq '0' -and $v1.Read -eq 4 -and $v1.Blank -eq 0 -and $v1.Text -ceq 'Capteur correct : retour au cylindre 0' -and $v1.Advice.Contains('sur 4 piste(s)')) "ecart 0 sur 4 pistes : $($v1.State), « $($v1.Text) »"
$v2 = Get-AlignHomeVerdict (New-AaRows @(0, 1, 2, 3) 1)
Chk 'V2' ($v2.State -ceq 'offset' -and $v2.Offset -eq 1 -and $v2.Level -ceq 'bad' -and $v2.Big -ceq '+1' -and $v2.Text -ceq 'Capteur décalé de 1 cylindre(s) : tête trop près du centre' -and $v2.Advice.Contains("dans le sens où la tête s'éloigne du centre de la disquette (vers la piste 0)") -and $v2.Advice.Contains('trop tôt') -and $v2.Advice.Contains('1 cylindre(s)')) "ecart +1 partout : $($v2.State), « $($v2.Text) » ; conseil : capteur a deplacer dans le sens ou la tete s eloigne du centre"
$v3 = Get-AlignHomeVerdict (New-AaRows @(0, 1, 2, 3) -1)
$minus1 = [string][char]0x2212 + '1'
Chk 'V3' ($v3.State -ceq 'offset' -and $v3.Offset -eq -1 -and $v3.Big -ceq $minus1 -and $v3.Read -eq 3 -and $v3.Blank -eq 0 -and $v3.Text -ceq 'Capteur décalé de 1 cylindre(s) : tête au-delà de la piste 0' -and $v3.Advice.Contains('dans le sens où la tête se rapproche du centre de la disquette') -and $v3.Advice.Contains('trop tard') -and -not $v3.Advice.Contains('sans en-tête')) "ecart -1 avec le cylindre 0 sans en-tete (avant la piste 0, admis) : $($v3.State), $($v3.Read) pistes lues, « $($v3.Text) » ; conseil : sens ou la tete se rapproche du centre"
$v4 = Get-AlignHomeVerdict (@(New-AaRows @(0, 1) 0) + @(New-AaRows @(2, 3) 1))
Chk 'V4' ($v4.State -ceq 'mixed' -and $null -eq $v4.Offset -and $v4.Level -ceq 'warn' -and $v4.Big -ceq '?' -and $v4.Advice.Contains('(0, +1)')) "ecarts differents (0 et +1) : $($v4.State), « $($v4.Text) »"
$v5 = Get-AlignHomeVerdict @((New-AaRow 0 0 $null), (New-AaRow 1 0 $null), (New-AaRow 2 0 5 2), (New-AaRow 3 0 $null))
$v5b = Get-AlignHomeVerdict @()
Chk 'V5' ($v5.State -ceq 'noid' -and $v5.Level -ceq 'warn' -and $v5.Read -eq 0 -and $v5.Text -ceq 'Aucun en-tête de secteur reconnu' -and $v5b.State -ceq 'noid') "aucun en-tete reconnu (dont une piste a 2 en-tetes seulement), ou aucune piste : $($v5.State)"
$v6 = Get-AlignHomeVerdict @((New-AaRow 0 0 $null), (New-AaRow 1 0 $null), (New-AaRow 2 0 $null), (New-AaRow 3 0 0))
Chk 'V6' ($v6.State -ceq 'few' -and $v6.Offset -eq -3 -and $v6.Level -ceq 'warn' -and $v6.Read -eq 1 -and $v6.Text -ceq 'Une seule piste lue : résultat à confirmer' -and $v6.Advice.Contains('cylindre demandé 3') -and $v6.Advice.Contains('se rapproche du centre')) "une seule piste exploitable (cylindre demande 3, cylindre lu 0) : $($v6.State), ecart $($v6.Offset) a confirmer"
$v7 = Get-AlignHomeVerdict @((New-AaRow 0 0 $null), (New-AaRow 1 0 1), (New-AaRow 2 0 2), (New-AaRow 3 0 3))
Chk 'V7' ($v7.State -ceq 'ok' -and $v7.Read -eq 3 -and $v7.Blank -eq 1 -and $v7.Advice.Contains('1 piste(s) lue(s) sans en-tête reconnu.')) "ecart 0 sur 3 pistes, cylindre 0 sans en-tete : $($v7.State), piste sans en-tete signalee"
$allAdv = @($v1, $v2, $v3, $v4, $v5, $v6, $v7 | ForEach-Object { "$($_.Text) $($_.Advice)" }) -join ' '
Chk 'V8' ($allAdv -notmatch "arrière|l'avant") "les textes ne parlent jamais de l avant ni de l arriere du lecteur (sens de deplacement de la tete seulement)"

'--- F. echec d une commande gw (Get-AlignGwFault)'
$f1 = Get-AlignGwFault @('Command Failed: Seek: Track 0 not found') 0
$f1b = Get-AlignGwFault @('', '  Track 0 not found  ') 1
Chk 'F1' ($f1.Kind -ceq 'notrk0' -and $null -eq $f1.Cyl -and $f1b.Kind -ceq 'notrk0' -and $f1b.Text -ceq 'Track 0 not found') "« Track 0 not found » (code 0 ou 1) : $($f1.Kind)"
$f2 = Get-AlignGwFault @('** FATAL ERROR:', 'Track0 signal absent after seek to cylinder 0') 1
Chk 'F2' ($f2.Kind -ceq 'trk0absent' -and $f2.Cyl -eq 0) "« Track0 signal absent after seek to cylinder 0 » : $($f2.Kind), cylindre $($f2.Cyl)"
$f3 = Get-AlignGwFault @('** FATAL ERROR:', 'Track0 signal asserted after seek to cylinder 3') 1
Chk 'F3' ($f3.Kind -ceq 'trk0asserted' -and $f3.Cyl -eq 3) "« Track0 signal asserted after seek to cylinder 3 » : $($f3.Kind), cylindre $($f3.Cyl)"
$f4 = Get-AlignGwFault @('Reading c=0-3:h=0 revs=1', '** FATAL ERROR:', 'Autre erreur de gw') 1
Chk 'F4' ($f4.Kind -ceq 'other' -and $f4.Text -ceq 'Autre erreur de gw') "code non nul sans texte connu : $($f4.Kind), derniere ligne utile « $($f4.Text) »"
$f5 = Get-AlignGwFault @('Reading c=0-3:h=0 revs=1', 'T0.0: Raw Flux (41000 flux in 199.98ms)') 0
$f5b = Get-AlignGwFault @() 0
Chk 'F5' ($null -eq $f5 -and $null -eq $f5b) "code 0 sans ligne d echec : aucun defaut"
$f6 = Get-AlignGwFault @('Command Failed: Essai: texte inconnu') 0
$f7 = Get-AlignGwFault @() 3
Chk 'F6' ($f6.Kind -ceq 'other' -and $f6.Text -ceq 'Command Failed: Essai: texte inconnu' -and $f7.Kind -ceq 'other' -and $f7.Text -ceq '') "« Command Failed » avec le code 0 : $($f6.Kind) ; code 3 sans aucune ligne : $($f7.Kind)"
$fv1 = Get-AlignFaultVerdict $f1; $fv2 = Get-AlignFaultVerdict $f2; $fv3 = Get-AlignFaultVerdict $f3; $fv4 = Get-AlignFaultVerdict $f4
Chk 'F7' ($fv1.Level -ceq 'bad' -and $fv1.Big -ceq '!' -and $fv1.Text -ceq 'Capteur de piste 0 introuvable' -and $fv1.Advice.StartsWith("Le capteur de piste 0 ne se déclenche pas : il est trop loin dans le sens où la tête s'éloigne du centre, débranché ou en panne.") -and $fv2.Text -ceq 'Signal de piste 0 absent au cylindre 0' -and $fv3.Text -ceq 'Signal de piste 0 actif au cylindre 3' -and $fv4.Text -ceq 'gw a échoué' -and $fv4.Advice.Contains('Autre erreur de gw') -and @($fv1, $fv2, $fv3, $fv4 | Where-Object { $_.Level -cne 'bad' }).Count -eq 0) "diagnostics du bandeau, tous rouges : « $($fv1.Text) », « $($fv2.Text) », « $($fv3.Text) », « $($fv4.Text) » avec la derniere ligne de gw"

# Relecture 12.14 : sens du conseil des echecs de gw. Capteur introuvable : faire d abord verifier que la tete se deplace
# (gw rend la meme erreur sans lecteur), puis sens ou la tete se rapproche du centre, jamais l autre. Signal de piste 0
# actif a AlignTrk0Far cylindres ou plus (texte entier de gw, avec ses lignes d aide) : capteur declenche bien trop tot,
# sens ou la tete s eloigne du centre. Plus pres (limite de declenchement) et signal absent : aucun sens dit
$away = "dans le sens où la tête s'éloigne du centre de la disquette"; $toward = 'dans le sens où la tête se rapproche du centre de la disquette'
$f3far = Get-AlignGwFault @('** FATAL ERROR:', 'Track0 signal asserted after seek to cylinder 6', ' 1. Try "gw reset" to re-calibrate the drive-head position', ' 2. If the error persists try slowing down seek operations') 1
$fvFar = Get-AlignFaultVerdict $f3far
$fvC1 = Get-AlignFaultVerdict (Get-AlignGwFault @('Track0 signal asserted after seek to cylinder 1') 1)
$fvC4 = Get-AlignFaultVerdict @{ Kind = 'trk0asserted'; Cyl = 4; Text = '' }; $fvC5 = Get-AlignFaultVerdict @{ Kind = 'trk0asserted'; Cyl = 5; Text = '' }
$f8a = ($fv1.Advice.Contains("vérifiez d'abord que la tête se déplace") -and $fv1.Advice.Contains("déplacez le capteur $toward") -and -not $fv1.Advice.Contains($away))
$f8b = ($f3far.Kind -ceq 'trk0asserted' -and $f3far.Cyl -eq 6 -and $fvFar.Level -ceq 'bad' -and $fvFar.Text -ceq 'Signal de piste 0 actif au cylindre 6' -and $fvFar.Advice.Contains('encore actif à 6 cylindres') -and $fvFar.Advice.Contains('beaucoup trop tôt') -and $fvFar.Advice.Contains("Déplacez le capteur $away (vers la piste 0)") -and -not $fvFar.Advice.Contains($toward) -and $fvC5.Advice.Contains($away) -and $script:AlignTrk0Far -eq 5)
$f8c = (@($fvC1, $fvC4, $fv2, $fv3 | Where-Object { $_.Advice.Contains('dans le sens où la tête') -or -not $_.Advice.Contains('très légèrement') }).Count -eq 0)
Chk 'F8' ($f8a -and $f8b -and $f8c) "sens du conseil des echecs de gw : capteur introuvable, tete a verifier d abord puis sens ou elle se rapproche du centre ($f8a) ; signal actif au cylindre 6 (texte entier de gw) et au cylindre $($script:AlignTrk0Far) : capteur declenche bien trop tot, sens ou la tete s eloigne du centre ($f8b) ; signal actif aux cylindres 1, 3 et 4, signal absent : deplacement tres leger, aucun sens dit ($f8c)"
# Les deux langues (015) : chaque texte francais qui dit un sens porte le meme sens en anglais, jamais l autre ; les quatre
# conseils rendus par le code (ecart positif, ecart negatif, capteur introuvable, signal actif loin de la piste 0) en sont
$script:I18n = @{}
. (Join-Path $mods '015-i18n-qualite-index.ps1')
$awayEn = 'in the direction in which the head moves away from the centre of the disk'; $towardEn = 'in the direction in which the head moves towards the centre of the disk'
$kAway = @($script:I18n.Keys | Where-Object { ([string]$_).Contains($away) }); $kToward = @($script:I18n.Keys | Where-Object { ([string]$_).Contains($toward) })
$f9bad = @()
foreach ($k in $kAway) { $e = [string]$script:I18n[$k]; if ($k.Contains($toward) -or -not $e.Contains($awayEn) -or $e.Contains($towardEn)) { $f9bad += $k.Substring(0, 50) } }
foreach ($k in $kToward) { $e = [string]$script:I18n[$k]; if ($k.Contains($away) -or -not $e.Contains($towardEn) -or $e.Contains($awayEn)) { $f9bad += $k.Substring(0, 50) } }
$f9use = (@($kAway | Where-Object { ($_ -f '1') -ceq (Get-AlignOffsetAdvice 1) }).Count -eq 1 -and @($kToward | Where-Object { ($_ -f '1') -ceq (Get-AlignOffsetAdvice -1) }).Count -eq 1 -and @($kToward | Where-Object { $_ -ceq $fv1.Advice }).Count -eq 1 -and @($kAway | Where-Object { ($_ -f '6') -ceq $fvFar.Advice }).Count -eq 1)
Chk 'F9' ($f9bad.Count -eq 0 -and $kAway.Count -ge 2 -and $kToward.Count -ge 2 -and $f9use) "deux langues (015) : $($kAway.Count) texte(s) « la tete s eloigne du centre » et $($kToward.Count) texte(s) « la tete se rapproche du centre », meme sens en anglais, jamais l autre ($(if ($f9bad.Count) { $f9bad -join ' ; ' } else { 'aucun ecart' })) ; les quatre conseils rendus par le code sont de ces textes ($f9use)"

'--- P, C. plan et commandes gw'
$p1 = Get-AlignAssistPlan 'home' 1
Chk 'P1' ($p1.Depart -eq 6 -and (@($p1.Cyls) -join ',') -ceq '0,1,2,3' -and (@($p1.Heads) -join ',') -ceq '0' -and $p1.Revs -eq 1 -and $p1.Reset -eq $true) "controle du capteur : depart $($p1.Depart), gw reset, cylindres $(@($p1.Cyls) -join ','), tete 0, 1 tour"
$deps = @(1..10 | ForEach-Object { (Get-AlignAssistPlan 'repeat' $_).Depart }) -join ','
$p2 = Get-AlignAssistPlan 'repeat' 4
Chk 'P2' ($deps -ceq '2,5,10,20,40,79,1,3,60,30' -and $script:AlignRepeatN -eq 10 -and (@($p2.Cyls) -join ',') -ceq '0,1' -and (@($p2.Heads) -join ',') -ceq '0' -and $p2.Pass -eq 4 -and $p2.Reset -eq $true -and (Get-AlignAssistPlan 'repeat' 11).Pass -eq 10 -and (Get-AlignAssistPlan 'repeat' 0).Pass -eq 1) "repetabilite : $($script:AlignRepeatN) retours, departs $deps, cylindres 0 et 1, tete 0 ; passe bornee de 1 a 10"
$p3 = Get-AlignAssistPlan 'final' 1
Chk 'P3' ($p3.Depart -eq 6 -and (@($p3.Cyls) -join ',') -ceq '0,1,2,39,40,41,78,79' -and (@($p3.Heads) -join ',') -ceq '0,1' -and $p3.Revs -eq 2 -and $p3.Reset -eq $true) "controle final : depart $($p3.Depart), cylindres $(@($p3.Cyls) -join ','), tetes 0 et 1, 2 tours"
Chk 'P4' ($null -eq (Get-AlignAssistPlan 'autre' 1) -and $script:AlignIdMin -eq 3 -and $script:AlignIdShare -eq 0.6 -and @($script:AlignRepeatDeparts | Where-Object { $_ -lt 1 -or $_ -gt 79 }).Count -eq 0 -and $script:AlignHomeDepart -gt 3) "mode inconnu : aucun plan ; AlignIdMin = $($script:AlignIdMin), part minimale $($script:AlignIdShare) ; departs de 1 a 79, depart du controle au-dela des cylindres lus"
$scpName = 'essai\align-assist.scp'
$c1 = @(Get-AlignAssistCmds $p1 @('--drive=A', '--device=COM7') $scpName)
Chk 'C1' ($c1.Count -eq 3 -and ($c1[0] -join ' ') -ceq 'seek --drive=A --device=COM7 6' -and ($c1[1] -join ' ') -ceq 'reset --device=COM7' -and ($c1[2] -join ' ') -ceq "read --drive=A --device=COM7 --revs=1 --tracks=c=0,1,2,3:h=0 `"$scpName`"") "controle du capteur, avec --device : « gw $($c1[0] -join ' ') », « gw $($c1[1] -join ' ') », « gw $($c1[2] -join ' ') »"
$c2 = @(Get-AlignAssistCmds $p1 @('--drive=0') $scpName)
Chk 'C2' ($c2.Count -eq 3 -and ($c2[0] -join ' ') -ceq 'seek --drive=0 6' -and $c2[1].Count -eq 1 -and $c2[1][0] -ceq 'reset' -and ($c2[2] -join ' ') -ceq "read --drive=0 --revs=1 --tracks=c=0,1,2,3:h=0 `"$scpName`"") "sans --device : « gw $($c2[0] -join ' ') », « gw reset » seul, « gw $($c2[2] -join ' ') »"
$c3 = @(Get-AlignAssistCmds $p3 @('--drive=B', '--device=COM7') $scpName)
Chk 'C3' (($c3[2] -join ' ') -ceq "read --drive=B --device=COM7 --revs=2 --tracks=c=0,1,2,39,40,41,78,79:h=0-1 `"$scpName`"" -and ($c3[0] -join ' ') -ceq 'seek --drive=B --device=COM7 6') "controle final : « gw $($c3[2] -join ' ') »"
$c4 = @(Get-AlignAssistCmds (Get-AlignAssistPlan 'repeat' 6) @('--drive=A') $scpName)
Chk 'C4' (($c4[0] -join ' ') -ceq 'seek --drive=A 79' -and ($c4[2] -join ' ') -ceq "read --drive=A --revs=1 --tracks=c=0,1:h=0 `"$scpName`"") "repetabilite, retour 6 : « gw $($c4[0] -join ' ') », lecture des cylindres 0 et 1"
$allC = @($c1 + $c2 + $c3 + $c4 | ForEach-Object { $_ -join ' ' })
Chk 'C5' ($allC.Count -eq 12 -and @($allC | Where-Object { $_ -match '--force' }).Count -eq 0 -and @($c1, $c2, $c3, $c4 | Where-Object { $_[0][0] -cne 'seek' -or $_[1][0] -cne 'reset' -or $_[2][0] -cne 'read' }).Count -eq 0 -and @($allC | Where-Object { $_ -match '^reset' -and $_ -match '--drive' }).Count -eq 0) "ordre seek, reset, read dans les quatre plans ; jamais --force ; gw reset sans --drive"

'--- R. test de repetabilite'
function New-AaPasses([object[]]$offs) {
    # Retours : ecart de chacun ($null : lecture non concluante ; 'F' : echec de gw « Track 0 not found »)
    $o = @(); $k = 0
    foreach ($x in $offs) {
        $k++; $pl = Get-AlignAssistPlan 'repeat' $k
        if ("$x" -ceq 'F') { $o += , (New-AlignAssistPass $pl @() (Get-AlignGwFault @('Track 0 not found') 0)) }
        elseif ($null -eq $x) { $o += , (New-AlignAssistPass $pl @((New-AaRow 0 0 $null), (New-AaRow 1 0 $null)) $null) }
        else { $o += , (New-AlignAssistPass $pl (New-AaRows @(0, 1) ([int]$x)) $null) }
    }
    return $o
}
$r1 = Get-AlignRepeatVerdict (New-AaPasses @(0, 0, 0, 0, 0, 0, 0, 0, 0, 0))
Chk 'R1' ($r1.State -ceq 'stable' -and $r1.Level -ceq 'ok' -and $r1.Big -ceq '10/10' -and $r1.Offset -eq 0 -and $r1.Text -ceq 'Capteur répétable : 10 retours sur 10 au cylindre 0') "10 retours a l ecart 0 : $($r1.State), « $($r1.Text) »"
$r2 = Get-AlignRepeatVerdict (New-AaPasses @(0, 0, -1, 0, 0, 0, -1, 0, 0, 0))
Chk 'R2' ($r2.State -ceq 'unstable' -and $r2.Level -ceq 'bad' -and $r2.Big -ceq '8/10' -and $r2.Advice.Contains('Le capteur est en limite de déclenchement') -and $r2.Advice.Contains("0 0 $minus1 0")) "retours differents (8 a l ecart 0, 2 a -1) : $($r2.State), « $($r2.Text) », capteur en limite de declenchement"
$r3 = Get-AlignRepeatVerdict (New-AaPasses @(1, 1, 1, 1, 1, 1, 1, 1, 1, 1))
Chk 'R3' ($r3.State -ceq 'offset' -and $r3.Offset -eq 1 -and $r3.Level -ceq 'bad' -and $r3.Big -ceq '0/10' -and $r3.Text -ceq 'Capteur décalé à chaque retour : +1 cylindre(s)' -and $r3.Advice.Contains("s'éloigne du centre")) "10 retours a l ecart +1 : $($r3.State), « $($r3.Text) »"
$r4 = Get-AlignRepeatVerdict (New-AaPasses @(0, 0, 'F'))
Chk 'R4' ($r4.State -ceq 'fail' -and $r4.Level -ceq 'bad' -and $r4.Big -ceq '!' -and $r4.Text -ceq 'Capteur de piste 0 introuvable' -and $r4.Advice.StartsWith('Retour 3 sur 10 (départ du cylindre 10) : test interrompu.')) "echec de gw au retour 3 : $($r4.State), « $($r4.Text) », retour et depart dits"
$r5a = Get-AlignRepeatVerdict (New-AaPasses @(0, 0, 0, 0))
$r5b = Get-AlignRepeatVerdict (New-AaPasses @(0, 0, $null, 0, 0, 0, 0, 0, 0, 0))
$r5c = Get-AlignRepeatVerdict (New-AaPasses @($null, $null, $null, $null, $null, $null, $null, $null, $null, $null))
Chk 'R5' ($r5a.State -ceq 'fail' -and $r5a.Level -ceq 'warn' -and $r5a.Advice.StartsWith('4 retour(s) exploitable(s) sur 10 attendus') -and $r5b.State -ceq 'fail' -and $r5b.Advice.StartsWith('9 retour(s) exploitable(s) sur 10') -and $r5c.State -ceq 'fail' -and $r5c.Text -ceq 'Test de répétabilité non concluant') "test incomplet (4 retours), un retour sans lecture exploitable, aucun retour exploitable : non concluant ($($r5a.State), $($r5b.State), $($r5c.State))"
$ps = New-AaPasses @(0, -1, $null, 'F')
Chk 'R6' ($ps[0].State -ceq 'ok' -and $ps[0].Offset -eq 0 -and $ps[0].Cyl0 -eq 0 -and $ps[0].N0 -eq 11 -and $ps[0].Depart -eq 2 -and $ps[1].State -ceq 'few' -and $ps[1].Offset -eq -1 -and $null -eq $ps[1].Cyl0 -and $ps[2].State -ceq 'noid' -and $null -eq $ps[2].Offset -and $ps[3].State -ceq 'fault' -and $ps[3].Fault.Kind -ceq 'notrk0' -and $ps[3].Depart -eq 20) "bilan d un retour : ecart 0 ; ecart -1 (cylindre 0 vide, une seule piste : ecart garde) ; lecture non concluante ; echec de gw"

# Relecture 12.14 (mutation survivante : borne du nombre de retours) : neuf retours a l ecart 0, un de moins que
# AlignRepeatN : jamais « repetable »
$r7 = Get-AlignRepeatVerdict (New-AaPasses @(0, 0, 0, 0, 0, 0, 0, 0, 0))
Chk 'R7' ($r7.State -ceq 'fail' -and $r7.Level -ceq 'warn' -and $r7.Big -ceq '9/10' -and $r7.Text -ceq 'Test de répétabilité non concluant' -and $r7.Advice.StartsWith('9 retour(s) exploitable(s) sur 10 attendus')) "9 retours a l ecart 0 sur 10 attendus : $($r7.State), « $($r7.Text) » ($($r7.Big))"

'--- Z, T. controle final, resultat, tableau, journal'
$z1 = Get-AlignFinalVerdict (New-AaRows @(0, 1, 2, 39, 40, 41, 78, 79) 0 @(0, 1))
Chk 'Z1' ($z1.State -ceq 'ok' -and $z1.Level -ceq 'ok' -and $z1.Big -ceq 'OK' -and $z1.Text -ceq 'Capteur correct, têtes 0 et 1 lues sur les bons cylindres' -and $z1.Advice.StartsWith('Les 16 pistes contrôlées') -and $z1.Advice.Contains('pas la marge de lecture')) "16 pistes a l ecart 0 : $($z1.State), « $($z1.Text) » ; le texte dit que la marge de lecture n est pas mesuree"
$rz = @(New-AaRows @(0, 1, 2, 39, 40, 41) 0 @(0, 1)) + @((New-AaRow 78 0 78), (New-AaRow 78 1 $null), (New-AaRow 79 0 79), (New-AaRow 79 1 $null))
$z2 = Get-AlignFinalVerdict $rz
Chk 'Z2' ($z2.State -ceq 'partial' -and $z2.Level -ceq 'warn' -and $z2.Big -ceq '14/16' -and $z2.Text -ceq 'Capteur correct, mais 2 piste(s) sans en-tête reconnu' -and $z2.Advice.Contains('78.1, 79.1')) "capteur correct, deux pistes de la tete 1 sans en-tete : $($z2.State), $($z2.Big), pistes nommees"
$z3 = Get-AlignFinalVerdict (New-AaRows @(0, 1, 2, 39, 40, 41, 78, 79) 1 @(0, 1))
Chk 'Z3' ($z3.State -ceq 'offset' -and $z3.Offset -eq 1 -and $z3.Level -ceq 'bad') "controle final avec un ecart +1 partout : verdict du capteur ($($z3.State), +1)"
# Relecture 12.14 : pistes de la tete 1 aux en-tetes de la tete 0 (le lecteur n a lu qu une tete) : le controle final ne
# dit pas « tetes 0 et 1 lues », lignes du tableau a verifier ; le verdict du capteur (cylindres) n en depend pas
$rz4 = @(New-AaRows @(0, 1, 2, 39, 40, 41, 78, 79) 0 @(0, 1))
foreach ($w in @($rz4 | Where-Object { $_.Head -eq 1 })) { $w.Id = Get-AlignTrackId (New-AaIdList @(, @(11, 1, [int]$w.Cyl, 0))) ([int]$w.Cyl) 1 }
$z4 = Get-AlignFinalVerdict $rz4
$tb4 = @(Get-AlignAssistTable (Get-AlignAssistResult 'final' $p3 $rz4 $null @() 1))
$z4h = Get-AlignHomeVerdict $rz4
$tb4h = @(Get-AlignAssistTable (Get-AlignAssistResult 'home' $p1 $rz4 $null @() 1))
Chk 'Z4' ($z4.State -ceq 'head' -and $z4.Level -ceq 'warn' -and $z4.Big -ceq '8/16' -and $z4.Text -ceq "Capteur correct, mais 8 piste(s) aux en-têtes de l'autre tête" -and $z4.Advice.Contains('0.1, 1.1, 2.1, 39.1, 40.1, 41.1, 78.1, 79.1') -and $tb4.Count -eq 16 -and $tb4[0].Level -ceq 'ok' -and $tb4[1].Level -ceq 'warn' -and ($tb4[1].C -join '|') -ceq '0|1|0|11 AmigaDOS|0|' -and $z4h.State -ceq 'ok' -and $tb4h[1].Level -ceq 'ok') "controle final, 8 pistes de la tete 1 aux en-tetes de la tete 0 : $($z4.State), $($z4.Big), « $($z4.Text) », pistes nommees, lignes a verifier dans le tableau ; verdict du capteur seul : $($z4h.State)"
$t1 = Get-AlignAssistResult 'home' $p1 (New-AaRows @(0, 1, 2, 3) 1) $null @() 4
$tb1 = @(Get-AlignAssistTable $t1)
Chk 'T1' ($t1.Mode -ceq 'home' -and $t1.State -ceq 'offset' -and $t1.Level -ceq 'bad' -and $t1.Big -ceq '+1' -and $t1.Done -and $t1.Cycle -eq 4 -and $t1.At -is [datetime] -and $tb1.Count -eq 4 -and ($tb1[0].C -join '|') -ceq '0|0|1|11 AmigaDOS|+1|' -and $tb1[0].Level -ceq 'bad' -and ($tb1[3].C -join '|') -ceq '3|0|4|11 AmigaDOS|+1|') "resultat d un controle du capteur decale : niveau $($t1.Level), $($tb1.Count) lignes, premiere « $($tb1[0].C -join ' | ') »"
$rowsJ = @(New-AaRows @(0, 1) 0 @(0, 1)); $rowsJ[0].Jitter = 131.6; $rowsJ += , (New-AaRow 2 0 $null); $rowsJ += , (New-AaRow 2 1 9 2)
$rowsJ[5].Id = Get-AlignTrackId (New-AaIdList @(, @(2, 2, 9, 1))) 2 1
$tb2 = @(Get-AlignAssistTable (Get-AlignAssistResult 'final' $p3 $rowsJ $null @() 1))
$dash = [string][char]0x2013
Chk 'T2' ($tb2.Count -eq 6 -and ($tb2[0].C -join '|') -ceq '0|0|0|11 AmigaDOS|0|132' -and $tb2[0].Level -ceq 'ok' -and ($tb2[1].C -join '|') -ceq '0|1|0|11 AmigaDOS|0|' -and ($tb2[4].C -join '|') -ceq "2|0|$dash|0|$dash|" -and $tb2[4].Level -ceq 'warn' -and ($tb2[5].C -join '|') -ceq "2|1|?|2 PC|$dash|") "tableau du controle final : jitter arrondi quand il est mesure, piste sans en-tete (tiret), piste a 2 en-tetes IBM seulement (« ? », 2 PC)"
$pas3 = New-AaPasses @(0, 0, 0)
$t3 = Get-AlignAssistResult 'repeat' (Get-AlignAssistPlan 'repeat' 3) (New-AaRows @(0, 1) 0) $null $pas3 3
$t3b = Get-AlignAssistResult 'repeat' (Get-AlignAssistPlan 'repeat' 10) (New-AaRows @(0, 1) 0) $null (New-AaPasses @(0, 0, 0, 0, 0, 0, 0, 0, 0, 0)) 10
$pasF = New-AaPasses @(0, 'F')
$t3c = Get-AlignAssistResult 'repeat' (Get-AlignAssistPlan 'repeat' 2) @() $pasF[1].Fault $pasF 2
$tb3 = @(Get-AlignAssistTable $t3c)
Chk 'T3' (-not $t3.Done -and $t3.State -ceq 'run' -and $t3.Level -ceq 'none' -and $t3.Big -ceq '3/10' -and $t3.Text -ceq 'Test de répétabilité : retour 3 sur 10' -and $t3.Advice -ceq 'Dernier retour (départ du cylindre 10) : écart 0.' -and $t3b.Done -and $t3b.State -ceq 'stable' -and $t3c.Done -and $t3c.State -ceq 'fail' -and $tb3.Count -eq 2 -and ($tb3[0].C -join '|') -ceq '1|2|0|11|0|' -and ($tb3[1].C -join '|') -ceq "2|5|$dash|0|échec de gw|" -and $tb3[1].Level -ceq 'bad') "repetabilite : retour 3 sur 10 en cours (non fini, $($t3.Big)), 10 retours (fini, $($t3b.State)), echec au retour 2 (fini, $($t3c.State)) ; tableau par retour « $($tb3[0].C -join ' | ') »"
$t4 = Get-AlignAssistResult 'home' $p1 @() $f2 @() 7
$l4 = Get-AlignAssistLogLine $t4
$l1 = Get-AlignAssistLogLine $t1
$l3 = Get-AlignAssistLogLine $t3
Chk 'T4' ($t4.Level -ceq 'bad' -and $t4.Big -ceq '!' -and $t4.State -ceq 'fault' -and @(Get-AlignAssistTable $t4).Count -eq 0 -and $l4 -ceq "Assistant d'alignement, contrôle du capteur n° 7 : Signal de piste 0 absent au cylindre 0 (Track0 signal absent after seek to cylinder 0)" -and $l1 -ceq "Assistant d'alignement, contrôle du capteur n° 4 : Capteur décalé de 1 cylindre(s) : tête trop près du centre [0.0>1 1.0>2 2.0>3 3.0>4]" -and $l3.StartsWith("Assistant d'alignement, répétabilité, retour 3 sur 10 (départ du cylindre 10) : ")) "ligne du journal par cycle : « $l1 » ; echec de gw : texte de gw entre parentheses"
$ct1 = Get-AlignAssistCountText $t1 $false; $ct3 = Get-AlignAssistCountText $t3 $true
Chk 'T5' ((Get-AlignAssistCountText $null $false) -ceq 'Aucun contrôle lancé.' -and (Get-AlignAssistCountText $null $true) -ceq 'Contrôle en cours…' -and $ct1 -ceq ("Contrôle n° 4 · dernier résultat à " + $t1.At.ToString('HH:mm:ss')) -and $ct3 -ceq ("Retour 3 sur 10 · dernier résultat à " + $t3.At.ToString('HH:mm:ss') + ' · contrôle en cours…') -and (Format-AlignOffset $null) -ceq $dash -and (Format-AlignOffset -2) -ceq ([string][char]0x2212 + '2')) "compteur des cycles et heure du dernier resultat : « $ct1 »"

'--- L. pistes lues dans un fichier SCP (Read-AlignAssistRows)'
function New-AaScpBytes($tracks, [int]$revs) {
    # SCP minimal (comme logic-scp-lecture-parallele) : en-tete de 16 octets, table de 168 decalages, par piste « TRK »,
    # numero, puis par tour duree (tics de 25 ns), nombre d intervalles et decalage des donnees ; intervalles en mots de
    # 16 bits, poids fort d abord. $tracks : @{ numero de piste = intervalles en ns, multiples de 25 } ; le meme tour est
    # ecrit $revs fois
    $ms = New-Object System.IO.MemoryStream
    $bw = New-Object System.IO.BinaryWriter($ms)
    $hd = New-Object 'byte[]' (16 + 4 * 168); $hd[0] = 0x53; $hd[1] = 0x43; $hd[2] = 0x50; $hd[5] = [byte]$revs
    $bw.Write($hd)
    $offs = @{}
    foreach ($tn in @($tracks.Keys | Sort-Object)) {
        $f = [int[]]$tracks[$tn]
        $offs[[int]$tn] = [int]$ms.Position
        $bw.Write([byte[]]@(0x54, 0x52, 0x4B, [byte]$tn))
        [long]$dur = 0; foreach ($v in $f) { $dur += $v }
        [int]$doff = 4 + 12 * $revs
        for ($r = 0; $r -lt $revs; $r++) { $bw.Write([uint32]($dur / 25)); $bw.Write([uint32]$f.Length); $bw.Write([uint32]$doff); $doff += 2 * $f.Length }
        $b = New-Object 'byte[]' (2 * $f.Length)
        for ($i = 0; $i -lt $f.Length; $i++) { $v = [int]($f[$i] / 25); $b[2 * $i] = [byte]($v -shr 8); $b[2 * $i + 1] = [byte]($v -band 255) }
        for ($r = 0; $r -lt $revs; $r++) { $bw.Write($b) }
    }
    $bw.Flush(); $d = $ms.ToArray(); $bw.Dispose()
    foreach ($tn in @($offs.Keys)) { [array]::Copy([BitConverter]::GetBytes([uint32]$offs[$tn]), 0, $d, 16 + 4 * $tn, 4) }
    return , $d
}
function New-AaPlanScp([string]$mode, [int]$off, $skip = @()) {
    # Fichier SCP du plan d un mode, lu par un lecteur dont le capteur est decale de $off cylindres : chaque piste porte
    # les en-tetes AmigaDOS du cylindre demande + $off (5 secteurs courts, cellule 2 000 ns, gigue de +/- 60 ns) ; avant
    # la piste 0 : piste vide. $skip : numeros de pistes absentes du fichier
    $pl = Get-AlignAssistPlan $mode 1
    $tracks = @{}
    foreach ($c in @($pl.Cyls)) {
        foreach ($h in @($pl.Heads)) {
            $tn = 2 * [int]$c + [int]$h
            if (@($skip) -contains $tn) { continue }
            if ($c + $off -lt 0) { $cells = New-Object 'System.Collections.Generic.List[byte]'; $script:AaPrev = 0; Add-AaBytes $cells (@(0) * 400) }
            else { $cells = New-AaAmigaCells (2 * ($c + $off) + $h) 5 24 }
            $tracks[$tn] = ConvertTo-AaFlux $cells 2000 60 25
        }
    }
    return , (New-AaScpBytes $tracks ([int]$pl.Revs))
}
$scpHome1 = New-AaPlanScp 'home' 1 @(6)
$fL1 = Join-Path $here 'aa-l1.scp'; [System.IO.File]::WriteAllBytes($fL1, $scpHome1)
$l1r = @(Read-AlignAssistRows $fL1 $p1)
$l1v = Get-AlignHomeVerdict $l1r
Chk 'L1' ($l1r.Count -eq 4 -and (@($l1r | ForEach-Object { "$($_.Cyl).$($_.Head)>$($_.Id.Cyl)/$($_.Id.N)" }) -join ' ') -ceq '0.0>1/5 1.0>2/5 2.0>3/5 3.0>/0' -and $l1v.State -ceq 'offset' -and $l1v.Offset -eq 1 -and $l1v.Blank -eq 1 -and @($l1r[0..2] | Where-Object { $null -eq $_.Jitter -or $_.Jitter -le 0 -or $_.Jitter -gt 200 }).Count -eq 0 -and $null -eq $l1r[3].Jitter) "plan du controle du capteur, fichier de 3 pistes aux en-tetes du cylindre suivant, piste du cylindre 3 absente : $(@($l1r | ForEach-Object { "$($_.Cyl).$($_.Head)>$($_.Id.Cyl)/$($_.Id.N)" }) -join ' ') ; verdict $($l1v.State) +1 ; jitter du tour 0 en double densite : $([int]$l1r[0].Jitter) ns"
$scpFinal0 = New-AaPlanScp 'final' 0
$fL2 = Join-Path $here 'aa-l2.scp'; [System.IO.File]::WriteAllBytes($fL2, $scpFinal0)
$l2r = @(Read-AlignAssistRows $fL2 $p3)
$l2v = Get-AlignFinalVerdict $l2r
Chk 'L2' ($l2r.Count -eq 16 -and @($l2r | Where-Object { $_.Id.Cyl -ne $_.Cyl -or $_.Id.Head -ne $_.Head -or $_.Id.Kind -ne 1 }).Count -eq 0 -and "$($l2r[0].Cyl).$($l2r[0].Head) $($l2r[1].Cyl).$($l2r[1].Head) $($l2r[15].Cyl).$($l2r[15].Head)" -ceq '0.0 0.1 79.1' -and $l2v.State -ceq 'ok' -and $l2v.Big -ceq 'OK') "plan du controle final (16 pistes, 2 tours) : cylindre et tete lus = demandes sur les 16 pistes, dans l ordre cylindre puis tete ; verdict $($l2v.State)"
# Haute densite : en-tetes IBM lus (cellule estimee du flux), jitter non rendu ; fichier qui n est pas un SCP : erreur
$hdTracks = @{}
foreach ($c in 0, 1, 2, 3) { $hdTracks[2 * $c] = ConvertTo-AaFlux (New-AaIbmCells $c 0 6 24) 1000 30 25 }
$fL3 = Join-Path $here 'aa-l3.scp'; [System.IO.File]::WriteAllBytes($fL3, (New-AaScpBytes $hdTracks 1))
$l3r = @(Read-AlignAssistRows $fL3 $p1)
$fL3b = Join-Path $here 'aa-l3b.scp'; [System.IO.File]::WriteAllText($fL3b, 'ceci n est pas un fichier SCP')
$l3e = ''; try { [void](Read-AlignAssistRows $fL3b $p1) } catch { $l3e = "$($_.Exception.Message)" }
Chk 'L3' ($l3r.Count -eq 4 -and @($l3r | Where-Object { $_.Id.Cyl -ne $_.Cyl -or $_.Id.Kind -ne 2 -or $_.Id.N -ne 6 -or $null -ne $_.Jitter }).Count -eq 0 -and (Get-AlignHomeVerdict $l3r).State -ceq 'ok' -and $l3e -ceq 'Fichier SCP invalide') "disquette PC haute densite (cellule 1 000 ns) : en-tetes IBM lus sur les 4 pistes ($(@($l3r | ForEach-Object { "$($_.Id.Cyl)/$($_.Id.N)" }) -join ' ')), jitter non rendu ; fichier qui n est pas un SCP : « $l3e »"

'--- U. page reelle (instructions de 532), jamais affichee'
Import-TestWinForms
# Bouchons de l interface (100) et etat lu par 532 et 196 ; $tabs : objet a la seule propriete SelectedTab (un vrai
# TabControl imposerait sa taille a la page)
$script:BtnStyle = @{}; $script:UiCalls = New-Object System.Collections.Generic.List[string]
$script:Msgs = New-Object System.Collections.Generic.List[string]
function New-TabPage($text) { $p = New-Object System.Windows.Forms.TabPage; $p.Text = $text; $p.Size = New-Object System.Drawing.Size(782, 340); return $p }
function Set-Btn($btn, [string]$glyph, [string]$style = 'normal') { $script:BtnStyle[[string]$btn.Name] = $style }
function Get-DlgButtonWidth([string]$text, [string]$glyph = '', [int]$min = 110) { return [math]::Max($min, [System.Windows.Forms.TextRenderer]::MeasureText($text, $form.Font).Width + 44) }
function Show-Tab($page) { $script:UiCalls.Add('Show-Tab ' + [string]$page.Name); $tabs.SelectedTab = $page }
function Update-NavRail { $script:UiCalls.Add('Update-NavRail') }
function Show-AppMessage([string]$text, [string]$title, [string]$buttons, [string]$icon) { $script:Msgs.Add("$title | $text"); return 'OK' }
$form = New-Object System.Windows.Forms.Form
$form.Font = New-Object System.Drawing.Font('Segoe UI', 9.75)
$bold = New-Object System.Drawing.Font('Segoe UI', 9.75, [System.Drawing.FontStyle]::Bold)
$script:WrFontSmall = New-Object System.Drawing.Font('Segoe UI', 9)
$tip = New-Object System.Windows.Forms.ToolTip
$script:Theme = @{ Accent = [System.Drawing.Color]::FromArgb(30, 100, 200); Accent2 = [System.Drawing.Color]::FromArgb(20, 60, 140); Muted = [System.Drawing.Color]::FromArgb(110, 116, 128); Page = [System.Drawing.Color]::White }
$script:AlColors = @([System.Drawing.Color]::FromArgb(200, 240, 200), [System.Drawing.Color]::FromArgb(240, 240, 190), [System.Drawing.Color]::FromArgb(250, 220, 170), [System.Drawing.Color]::FromArgb(250, 190, 190))
$script:AlFg = @([System.Drawing.Color]::FromArgb(0, 90, 0), [System.Drawing.Color]::FromArgb(90, 90, 0), [System.Drawing.Color]::FromArgb(120, 70, 0), [System.Drawing.Color]::FromArgb(140, 0, 0))
$tabs = New-Object psobject -Property @{ SelectedTab = $null }
Add-Member -InputObject $tabs -MemberType ScriptMethod -Name Add_SelectedIndexChanged -Value { param($h) }
$tabAl = New-Object System.Windows.Forms.TabPage; $tabAl.Name = 'tabAl'
$chkAlGuide = New-Object System.Windows.Forms.CheckBox
$cmbDrive = New-Object System.Windows.Forms.ComboBox; $cmbDrive.Text = 'ALPHA'
$stOp = New-Object System.Windows.Forms.Label
. (Join-Path $mods '532-ui-alignement.ps1')
# Page sans parent : marquee visible pour que la propriete Visible de ses controles dise leur propre etat (aucune
# poignee de fenetre n est creee, rien n est affiche)
$tabAlign.Visible = $true
function Get-AaVisible { return (@($tabAlign.Controls | Where-Object { $_.Visible } | ForEach-Object { [string]$_.Name } | Sort-Object) -join ' ') }
function Get-AaLayoutIssues([int]$w, [int]$h) {
    # Places de la page a une taille donnee (l evenement Resize appelle la vraie Update-AlignAssistLayout) pour les trois
    # etapes : aucun controle visible hors de la page, aucun chevauchement, colonnes du tableau dans le tableau
    $bad = @()
    $tabAlign.Size = New-Object System.Drawing.Size($w, $h)
    foreach ($step in 1, 2, 3) {
        Set-AlignAssistStepView $step
        $W = [int]$tabAlign.ClientSize.Width; $H = [int]$tabAlign.ClientSize.Height
        $vis = @($tabAlign.Controls | Where-Object { $_.Visible })
        foreach ($c in $vis) { if ($c.Left -lt 0 -or $c.Top -lt 0 -or $c.Right -gt $W -or $c.Bottom -gt $H -or $c.Width -lt 20 -or $c.Height -lt 13) { $bad += "$w x $h etape $step : $($c.Name) $($c.Left),$($c.Top) $($c.Width)x$($c.Height)" } }
        for ($i = 0; $i -lt $vis.Count; $i++) { for ($j = $i + 1; $j -lt $vis.Count; $j++) { if ($vis[$i].Bounds.IntersectsWith($vis[$j].Bounds)) { $bad += "$w x $h etape $step : $($vis[$i].Name) sur $($vis[$j].Name)" } } }
        if ($step -ne 2) {
            $sum = 0; foreach ($col in $lvAs.Columns) { $sum += $col.Width }
            if ($sum -gt $lvAs.ClientSize.Width -or $lvAs.Height -lt 44 -or $lblAsTitle.Right -gt $pnlAsBanner.Width -or $lblAsText.Width -gt $pnlAsText.Width) { $bad += "$w x $h etape $step : colonnes $sum pour $($lvAs.ClientSize.Width), tableau haut de $($lvAs.Height)" }
        }
    }
    return $bad
}
$u1v = Get-AaVisible
Chk 'U1' ($tabAlign.Name -ceq 'tabAlign' -and $tabAlign.Text -ceq "Assistant d'alignement" -and $script:AlAssist.StepNo -eq 1 -and $u1v -ceq 'btnAsHome btnAsRepeat btnAsStep1 btnAsStep2 btnAsStep3 btnAsStop chkAsLoop lblAsAdvice lblAsCount lblAsDisk lblAsDrive lblAsDriveHint lblAsHow lblAsMethodT lblAsPause lvAs numAsPause pnlAsBanner pnlAsText' -and $script:BtnStyle['btnAsStep1'] -ceq 'primary' -and $script:BtnStyle['btnAsStep2'] -ceq 'normal' -and $script:BtnStyle['btnAsStep3'] -ceq 'normal' -and $lblAsHow.Text -ceq $script:AsTexts.How1 -and $lblAsText.Text -ceq $script:AsTexts.Method -and $lblAsTitle.Text -ceq 'Aucun contrôle lancé' -and $lblAsCount.Text -ceq 'Aucun contrôle lancé.' -and $lblAsBig.Text -ceq '' -and $lvAs.Items.Count -eq 0 -and $lvAs.Columns.Count -eq 6 -and -not $btnAsStop.Enabled -and -not $btnAsStop.TabStop -and $btnAsHome.Enabled -and -not $chkAsLoop.Checked -and $numAsPause.Value -eq $script:AlignPauseDef -and $numAsPause.Maximum -eq $script:AlignPauseMax -and $script:BtnStyle['btnAsStop'] -ceq 'danger' -and $lnkAlAssist.Parent -eq $tabAl) "page a sa creation : etape 1 en evidence, controles de l etape 1 ($(@($u1v -split ' ').Count) visibles), « Arreter » inactif et hors de la navigation au clavier, aucun resultat, pause de $($numAsPause.Value) s, lien d acces pose sur la page « Qualite & alignement »"

'--- E. moteur : chaine d etapes reelle, gw simule'
# Etat lu par Invoke-NextChainStep et Get-AppBusy (110), gw simule. Start-Gw : note la commande, ecrit le SCP prepare
# pour « read », pose un processus en cours. Complete-AaGw : fin de la commande dans l ordre du minuteur principal (600) :
# lignes et code gardes, $script:GwProc vide, Set-Busy, etape suivante (commande -Soft : toujours), puis
# Update-AlignAssistRun tant qu un controle de l assistant est en cours
$script:Chain = New-Object 'System.Collections.Generic.Queue[scriptblock]'
$script:WriteQueue = New-Object System.Collections.Queue
$script:Restore = $null; $script:Cal = $null; $script:Rep = $null; $script:WriteWarm = $null; $script:Detect = $null
$script:GwProc = $null; $script:GwPortRetry = $null; $script:AlignLoop = $false; $script:TargetWritePending = $null
$script:QualView = @{ State = ''; Kind = '' }; $script:AfterCalib = ''; $script:GwCapture = $null; $script:GwLastCode = 0
$txtCmpResult = New-Object psobject -Property @{ Text = '' }
$script:TempDir = Join-Path $here 'aa-temp'; $script:ScpStatsOk = $true
$script:GwCalls = New-Object System.Collections.Generic.List[string]
$script:GwSoftAll = $true; $script:GwNoLaunch = $false; $script:GwScpBytes = $null; $script:BusyState = $false; $script:StopCalls = 0
function Stop-WriteWarmup { }
function Get-CommonArgs { return @('--drive=A', '--device=COM9') }
function Set-Busy([bool]$busy) { $script:BusyState = $busy }
function Start-Gw([string[]]$gwArgs, [switch]$Soft) {
    $script:GwCalls.Add($gwArgs -join ' ')
    if (-not $Soft) { $script:GwSoftAll = $false }
    if ($script:GwNoLaunch) { $script:Chain.Clear(); return }          # gw non lance : sequence abandonnee (Reset-GwSequence)
    if ($gwArgs[0] -ceq 'read' -and $script:GwScpBytes) { [System.IO.File]::WriteAllBytes(([string]$gwArgs[$gwArgs.Count - 1]).Trim('"'), $script:GwScpBytes) }
    $script:GwProc = New-Object psobject -Property @{ HasExited = $false }
    $stOp.Text = 'Préchauffage en cours...'
    Set-Busy $true
}
function Complete-AaGw([string[]]$lines = @(), [int]$code = 0) {
    if ($null -ne $script:GwCapture) { foreach ($l in @($lines)) { $script:GwCapture.Add([string]$l) } }
    $script:GwLastCode = $code
    $script:GwProc = $null
    Set-Busy $false
    if ($script:Chain.Count -gt 0) { Invoke-NextChainStep }
    if ($script:AlAssist -and $script:AlAssist.Run) { Update-AlignAssistRun }
}
function Invoke-AaCycle([string[]]$lines = @(), [int]$code = 0, [int]$failAt = 0) {
    # Fin des commandes gw d un cycle (seek, reset, read) ; $failAt : rang de la commande qui finit avec $lines et $code
    for ($k = 1; $k -le 3; $k++) {
        if (-not $script:GwProc) { break }
        if ($k -eq $failAt) { Complete-AaGw $lines $code; break }
        Complete-AaGw @('ok') 0
    }
}
function Invoke-WrStop {
    # Bouton « Arreter » du bas (540) : chaine videe, gw arrete (sa fin est vue plus tard par le minuteur), journal
    $script:StopCalls++
    $script:Chain.Clear()
    Append-Log '*** Interrompu par l''utilisateur ***'
}
function Get-AaLogHas([string]$start) { return (@($script:ALog | Where-Object { ([string]$_).StartsWith($start) }).Count -gt 0) }
$tabs.SelectedTab = $tabAlign
$scpHome1f = New-AaPlanScp 'home' 1
$scpHome0 = New-AaPlanScp 'home' 0
$scpRep0 = New-AaPlanScp 'repeat' 0
$scpRepM1 = New-AaPlanScp 'repeat' -1
$scpPath = Join-Path $script:TempDir 'align-assist.scp'
$red = $script:AlColors[3].ToArgb(); $green = $script:AlColors[0].ToArgb()

# E1 : controle du capteur, une fois, capteur decale de +1
$script:GwScpBytes = $scpHome1f
$e1r = Start-AlignAssist 'home'
$e1a = ($e1r -eq $true -and $script:AlAssist.Run -and $script:GwCalls.Count -eq 1 -and $script:GwCalls[0] -ceq 'seek --drive=A --device=COM9 6' -and $stOp.Text -ceq 'Contrôle du capteur en cours...' -and -not $btnAsHome.Enabled -and -not $btnAsRepeat.Enabled -and -not $btnAsStep3.Enabled -and $btnAsStop.Enabled -and (Test-AlignAssistShown) -and $lblAsTitle.Text -ceq 'Contrôle en cours…' -and (Get-AppBusy) -ceq 'gw')
Invoke-AaCycle
$e1b = ($script:GwCalls.Count -eq 3 -and $script:GwCalls[1] -ceq 'reset --device=COM9' -and $script:GwCalls[2] -ceq "read --drive=A --device=COM9 --revs=1 --tracks=c=0,1,2,3:h=0 `"$scpPath`"" -and $script:GwSoftAll)
$e1c = (-not $script:AlAssist.Run -and $lblAsBig.Text -ceq '+1' -and $lblAsTitle.Text -ceq 'Capteur décalé de 1 cylindre(s) : tête trop près du centre' -and $lblAsAdvice.Text.Contains("s'éloigne du centre") -and $lvAs.Items.Count -eq 4 -and $lvAs.Items[0].SubItems[2].Text -ceq '1' -and $lvAs.Items[3].SubItems[4].Text -ceq '+1' -and $pnlAsBanner.BackColor.ToArgb() -eq $red -and $btnAsHome.Enabled -and -not $btnAsStop.Enabled -and -not (Test-AlignAssistShown) -and $script:BusyState -eq $false -and $script:Chain.Count -eq 0 -and (Get-AppBusy) -ceq '' -and $lblAsCount.Text.StartsWith('Contrôle n° 1 · dernier résultat à ') -and -not $lblAsCount.Text.Contains('en cours') -and $script:AlAssist.Res[1].Big -ceq '+1')
$e1d = ($script:ALog[0] -ceq "Assistant d'alignement : contrôle du capteur de piste 0 (lecteur ALPHA)." -and $script:ALog[$script:ALog.Count - 1] -ceq "Assistant d'alignement, contrôle du capteur n° 1 : Capteur décalé de 1 cylindre(s) : tête trop près du centre [0.0>1 1.0>2 2.0>3 3.0>4]")
Chk 'E1' ($e1a -and $e1b -and $e1c -and $e1d) "controle du capteur : $($script:GwCalls.Count) commandes -Soft dans l ordre (« gw $($script:GwCalls[0]) », « gw $($script:GwCalls[1]) », « gw read ... »), page active et boutons de lancement inactifs pendant le controle ($e1a), commandes ($e1b), bandeau rouge « $($lblAsBig.Text) » et tableau de $($lvAs.Items.Count) lignes, retour au repos ($e1c), journal ($e1d)"

# E2 : capteur introuvable au deplacement (« Command Failed » avec le code 0) : reset et read non lances
$n0 = $script:GwCalls.Count
[void](Start-AlignAssist 'home'); Invoke-AaCycle @('Command Failed: Seek: Track 0 not found') 0 1
Chk 'E2' ($script:GwCalls.Count -eq $n0 + 1 -and -not $script:AlAssist.Run -and $lblAsBig.Text -ceq '!' -and $lblAsTitle.Text -ceq 'Capteur de piste 0 introuvable' -and $lvAs.Items.Count -eq 0 -and $pnlAsBanner.BackColor.ToArgb() -eq $red -and $script:Chain.Count -eq 0 -and (Get-AaLogHas "Assistant d'alignement, contrôle du capteur n° 1 : Capteur de piste 0 introuvable (Command Failed: Seek: Track 0 not found)")) "« Track 0 not found » au deplacement : $($script:GwCalls.Count - $n0) commande lancee (reset et read sautes), bandeau « $($lblAsTitle.Text) », tableau vide"

# E3 : echec a la lecture (controle de la broche 26 par l hote), puis echec de gw reset sans texte connu
$n0 = $script:GwCalls.Count
[void](Start-AlignAssist 'home'); Invoke-AaCycle @('** FATAL ERROR:', 'Track0 signal absent after seek to cylinder 0') 1 3
$e3a = ($script:GwCalls.Count -eq $n0 + 3 -and -not $script:AlAssist.Run -and $lblAsTitle.Text -ceq 'Signal de piste 0 absent au cylindre 0' -and $lblAsBig.Text -ceq '!')
$n0 = $script:GwCalls.Count
[void](Start-AlignAssist 'home'); Invoke-AaCycle @('** FATAL ERROR:', 'Erreur inconnue du test') 2 2
$e3b = ($script:GwCalls.Count -eq $n0 + 2 -and -not $script:AlAssist.Run -and $lblAsTitle.Text -ceq 'gw a échoué' -and $lblAsAdvice.Text.Contains('Erreur inconnue du test'))
Chk 'E3' ($e3a -and $e3b) "« Track0 signal absent after seek to cylinder 0 » a la lecture : diagnostic du bandeau ($e3a) ; echec de gw reset sans texte connu : « gw a échoué », derniere ligne de gw dans le conseil, lecture non lancee ($e3b)"

# E4 : mode continu : pause entre deux cycles (application occupee), cycle suivant a son heure, capteur introuvable sans
# arret de la boucle, fin quand la case est decochee
$script:ALog.Clear(); $script:Msgs.Clear()
$chkAsLoop.Checked = $true; $numAsPause.Value = 30
$script:GwScpBytes = $scpHome1f
[void](Start-AlignAssist 'home'); Invoke-AaCycle
$e4a = ($script:AlAssist.Run -and $script:Chain.Count -eq 1 -and (Get-AppBusy) -ceq 'chain' -and $script:BusyState -eq $true -and -not $script:GwProc -and $lblAsBig.Text -ceq '+1' -and $lblAsCount.Text.EndsWith('contrôle en cours…') -and $btnAsStop.Enabled -and -not $btnAsHome.Enabled -and (Test-AlignAssistShown) -and $script:ALog[0].EndsWith('En continu : « Arrêter » pour finir.'))
$n0 = $script:GwCalls.Count
$e4r = Start-AlignAssist 'final'
$e4b = ($e4r -eq $false -and $script:GwCalls.Count -eq $n0 -and $script:AlAssist.Mode -ceq 'home' -and $script:Msgs.Count -eq 1 -and $script:Msgs[0].Contains("séquence d'étapes"))
Update-AlignAssistRun
$e4c = ($script:GwCalls.Count -eq $n0 -and $script:AlAssist.Run -and $script:Chain.Count -eq 1)
$script:AlAssist.NextAt = (Get-Date).AddSeconds(-1); $script:GwScpBytes = $scpHome0
Update-AlignAssistRun
$e4d1 = ($script:GwCalls.Count -eq $n0 + 1 -and $script:GwCalls[$n0] -ceq 'seek --drive=A --device=COM9 6' -and $lblAsBig.Text -ceq '+1' -and $lblAsCount.Text.EndsWith('contrôle en cours…'))
Invoke-AaCycle
$e4d = ($e4d1 -and $script:GwCalls.Count -eq $n0 + 3 -and $lblAsBig.Text -ceq '0' -and $lblAsTitle.Text -ceq 'Capteur correct : retour au cylindre 0' -and $pnlAsBanner.BackColor.ToArgb() -eq $green -and $lblAsCount.Text.StartsWith('Contrôle n° 2 · ') -and $script:AlAssist.Run -and $script:Chain.Count -eq 1)
$script:AlAssist.NextAt = (Get-Date).AddSeconds(-1)
Update-AlignAssistRun; Invoke-AaCycle @('Track 0 not found') 1 1
$e4e = ($lblAsBig.Text -ceq '!' -and $lblAsTitle.Text -ceq 'Capteur de piste 0 introuvable' -and $script:AlAssist.Run -and $script:Chain.Count -eq 1 -and $lblAsCount.Text.StartsWith('Contrôle n° 3 · '))
$chkAsLoop.Checked = $false
Update-AlignAssistRun
$e4f = (-not $script:AlAssist.Run -and $script:Chain.Count -eq 0 -and $script:BusyState -eq $false -and (Get-AppBusy) -ceq '' -and $btnAsHome.Enabled -and -not $btnAsStop.Enabled -and -not $lblAsCount.Text.Contains('en cours') -and -not (Get-AaLogHas "Assistant d'alignement : contrôle arrêté.") -and $lblAsBig.Text -ceq '!')
Chk 'E4' ($e4a -and $e4b -and $e4c -and $e4d -and $e4e -and $e4f) "mode continu : pause avec l application occupee, « Arreter » actif et le dernier resultat affiche ($e4a) ; autre controle refuse pendant la pause ($e4b) ; rien avant l heure ($e4c) ; cycle suivant a l heure, bandeau vert « 0 », controle n° 2 ($e4d) ; capteur introuvable : bandeau rouge, la boucle continue ($e4e) ; case decochee : fin, au repos ($e4f)"

# E5 : mode continu, erreur de gw sans texte connu : la boucle s arrete
$chkAsLoop.Checked = $true
[void](Start-AlignAssist 'home'); Invoke-AaCycle @('** FATAL ERROR:', 'Port du test introuvable') 1 1
$e5 = (-not $script:AlAssist.Run -and $script:Chain.Count -eq 0 -and $lblAsTitle.Text -ceq 'gw a échoué' -and $script:BusyState -eq $false -and $btnAsHome.Enabled)
Chk 'E5' $e5 "mode continu, erreur de gw sans texte connu : boucle arretee, « $($lblAsTitle.Text) », au repos"

# E6 : « Arreter » pendant la pause du mode continu
$script:ALog.Clear(); $script:StopCalls = 0; $script:GwScpBytes = $scpHome1f
[void](Start-AlignAssist 'home'); Invoke-AaCycle
$e6a = ($script:AlAssist.Run -and $script:Chain.Count -eq 1)
Stop-AlignAssist
$e6 = ($e6a -and $script:StopCalls -eq 1 -and -not $script:AlAssist.Run -and $script:Chain.Count -eq 0 -and $script:BusyState -eq $false -and (Get-AaLogHas "Assistant d'alignement : contrôle arrêté.") -and $lblAsCount.Text.StartsWith('Contrôle arrêté à ') -and $lblAsBig.Text -ceq '+1' -and $btnAsHome.Enabled -and -not $btnAsStop.Enabled)
Chk 'E6' $e6 "« Arreter » pendant la pause : arret du bas appele une fois, assistant au repos tout de suite, « $($lblAsCount.Text) », dernier resultat garde a l ecran"
$chkAsLoop.Checked = $false

# E7 : « Arreter » pendant une commande gw : l assistant revient au repos quand le minuteur a vu la fin de gw
$script:ALog.Clear(); $script:StopCalls = 0; $n0 = $script:GwCalls.Count
[void](Start-AlignAssist 'home')
Stop-AlignAssist
$e7a = ($script:StopCalls -eq 1 -and $script:AlAssist.Run -and $script:Chain.Count -eq 0 -and $btnAsStop.Enabled)
Complete-AaGw @() 1
$e7 = ($e7a -and -not $script:AlAssist.Run -and $script:GwCalls.Count -eq $n0 + 1 -and (Get-AaLogHas "Assistant d'alignement : contrôle arrêté.") -and $btnAsHome.Enabled -and -not $btnAsStop.Enabled -and $script:BusyState -eq $false)
Stop-AlignAssist
Chk 'E7' ($e7 -and $script:StopCalls -eq 1) "« Arreter » pendant une commande : chaine videe, controle encore en cours tant que gw n a pas rendu la main ($e7a), puis au repos sans autre commande ; « Arreter » sans controle en cours : sans effet"

# E8 : gw non lance, puis lecture finie sans fichier SCP (celui du cycle precedent a ete supprime)
$script:GwNoLaunch = $true; $n0 = $script:GwCalls.Count
$e8r = Start-AlignAssist 'home'
$e8a = ($e8r -eq $false -and $script:GwCalls.Count -eq $n0 + 1 -and -not $script:AlAssist.Run -and $lblAsTitle.Text -ceq 'gw a échoué' -and $lblAsAdvice.Text.Contains("gw n'a pas pu être lancé.") -and $btnAsHome.Enabled)
$script:GwNoLaunch = $false; $script:GwScpBytes = $null
[System.IO.File]::WriteAllBytes($scpPath, $scpHome0)          # fichier reste d un cycle precedent (capteur correct)
$hadScp = Test-Path -LiteralPath $scpPath
[void](Start-AlignAssist 'home')
$goneScp = -not (Test-Path -LiteralPath $scpPath)
Invoke-AaCycle
$e8b = ($hadScp -and $goneScp -and -not $script:AlAssist.Run -and $lblAsTitle.Text -ceq 'gw a échoué' -and $lblAsAdvice.Text.Contains('lecture du fichier SCP impossible'))
Chk 'E8' ($e8a -and $e8b) "gw non lance : « gw a échoué », cause dite, au repos ($e8a) ; fichier SCP du cycle precedent supprime avant le cycle, lecture finie sans fichier : « lecture du fichier SCP impossible » ($e8b)"

# E9 : refus : commande gw en cours, analyse SCP non compilee, mode inconnu
$script:Msgs.Clear(); $n0 = $script:GwCalls.Count
$script:GwProc = New-Object psobject -Property @{ HasExited = $false }
$e9a = ((Start-AlignAssist 'home') -eq $false -and $script:Msgs.Count -eq 1 -and $script:Msgs[0].Contains('commande gw') -and $script:Msgs[0].StartsWith("Assistant d'alignement | "))
$script:GwProc = $null; $script:ScpStatsOk = $false
$e9b = ((Start-AlignAssist 'repeat') -eq $false -and $script:Msgs.Count -eq 2)
$script:ScpStatsOk = $true
$e9c = ((Start-AlignAssist 'autre') -eq $false -and $script:Msgs.Count -eq 2)
Chk 'E9' ($e9a -and $e9b -and $e9c -and $script:GwCalls.Count -eq $n0 -and -not $script:AlAssist.Run -and $btnAsHome.Enabled) "refus sans rien lancer : commande gw en cours (message), analyse SCP non compilee (message), mode inconnu (sans message)"

# E10 : test de repetabilite, 10 retours au cylindre 0
$script:ALog.Clear(); $n0 = $script:GwCalls.Count; $script:GwScpBytes = $scpRep0
$e10r = Start-AlignAssist 'repeat'
Invoke-AaCycle; Invoke-AaCycle; Invoke-AaCycle
$e10a = ($e10r -eq $true -and $script:AlAssist.Run -and $lblAsBig.Text -ceq '3/10' -and $lblAsTitle.Text -ceq 'Test de répétabilité : retour 3 sur 10' -and $lvAs.Items.Count -eq 3 -and $lvAs.Columns[0].Text -ceq 'Retour' -and $lvAs.Columns[1].Text -ceq 'Départ' -and $script:GwCalls.Count -eq $n0 + 10 -and [bool]$script:GwProc -and $stOp.Text -ceq 'Test de répétabilité en cours...' -and $lblAsCount.Text.StartsWith('Retour 3 sur 10 · ') -and $lblAsCount.Text.EndsWith('contrôle en cours…'))
for ($k = 4; $k -le 10; $k++) { Invoke-AaCycle }
$seeks = @($script:GwCalls[$n0..($script:GwCalls.Count - 1)] | Where-Object { $_ -like 'seek *' } | ForEach-Object { ($_ -split ' ')[-1] }) -join ','
$e10b = ($script:GwCalls.Count -eq $n0 + 30 -and $seeks -ceq '2,5,10,20,40,79,1,3,60,30' -and -not $script:AlAssist.Run -and -not $script:GwProc -and $lblAsBig.Text -ceq '10/10' -and $lblAsTitle.Text -ceq 'Capteur répétable : 10 retours sur 10 au cylindre 0' -and $pnlAsBanner.BackColor.ToArgb() -eq $green -and $lvAs.Items.Count -eq 10 -and $lvAs.Items[9].SubItems[1].Text -ceq '30' -and $lvAs.Items[9].SubItems[4].Text -ceq '0' -and $script:Chain.Count -eq 0 -and $btnAsRepeat.Enabled -and $script:ALog[$script:ALog.Count - 1] -ceq "Assistant d'alignement, répétabilité : Capteur répétable : 10 retours sur 10 au cylindre 0" -and @($script:ALog | Where-Object { $_ -like "Assistant d'alignement, répétabilité, retour * sur 10 (départ du cylindre *" }).Count -eq 10 -and @($script:GwCalls[$n0..($script:GwCalls.Count - 1)] | Where-Object { $_ -like 'read *' -and $_ -notlike '*--tracks=c=0,1:h=0 *' }).Count -eq 0)
Chk 'E10' ($e10a -and $e10b) "repetabilite : retour 3 sur 10 affiche pendant le test, tableau par retour ($e10a) ; 30 commandes, departs $seeks, bandeau vert « $($lblAsBig.Text) », 10 lignes, une ligne de journal par retour puis le verdict ($e10b)"

# E11 : repetabilite interrompue par un echec de gw au retour 3 ; E12 : un retour au cylindre -1 : capteur instable
$n0 = $script:GwCalls.Count
[void](Start-AlignAssist 'repeat'); Invoke-AaCycle; Invoke-AaCycle; Invoke-AaCycle @('Track 0 not found') 1 1
$e11 = ($script:GwCalls.Count -eq $n0 + 7 -and -not $script:AlAssist.Run -and $lblAsBig.Text -ceq '!' -and $lblAsTitle.Text -ceq 'Capteur de piste 0 introuvable' -and $lblAsAdvice.Text.StartsWith('Retour 3 sur 10 (départ du cylindre 10) : test interrompu.') -and $lvAs.Items.Count -eq 3 -and $lvAs.Items[2].SubItems[4].Text -ceq 'échec de gw' -and $script:Chain.Count -eq 0)
Chk 'E11' $e11 "repetabilite, « Track 0 not found » au retour 3 : test arrete apres $($script:GwCalls.Count - $n0) commandes, « $($lblAsTitle.Text) », 3 lignes dont l echec"
[void](Start-AlignAssist 'repeat')
for ($k = 1; $k -le 10; $k++) { $script:GwScpBytes = $(if ($k -eq 4) { $scpRepM1 } else { $scpRep0 }); Invoke-AaCycle }
$e12 = (-not $script:AlAssist.Run -and $lblAsBig.Text -ceq '9/10' -and $lblAsTitle.Text -ceq "Capteur instable : le retour change d'une fois à l'autre" -and $pnlAsBanner.BackColor.ToArgb() -eq $red -and $lvAs.Items.Count -eq 10 -and $lvAs.Items[3].SubItems[4].Text -ceq $minus1 -and $lvAs.Items[3].SubItems[2].Text -ceq $dash)
Chk 'E12' $e12 "repetabilite, retour 4 un cylindre au-dela de la piste 0 : « $($lblAsTitle.Text) », $($lblAsBig.Text), bandeau rouge, ligne du retour 4 a l ecart $($lvAs.Items[3].SubItems[4].Text)"

# E13 : controle final lance de l etape 3 : deux tetes, deux tours, colonne du jitter
Show-AlignAssistStep 3
$n0 = $script:GwCalls.Count; $script:GwScpBytes = $scpFinal0
[void](Start-AlignAssist 'final')
$e13a = ($lblAsTitle.Text -ceq 'Contrôle en cours…' -and $stOp.Text -ceq 'Contrôle final en cours...' -and -not $btnAsFinal.Enabled)
Invoke-AaCycle
$e13 = ($e13a -and $script:GwCalls.Count -eq $n0 + 3 -and $script:GwCalls[$n0 + 2] -ceq "read --drive=A --device=COM9 --revs=2 --tracks=c=0,1,2,39,40,41,78,79:h=0-1 `"$scpPath`"" -and -not $script:AlAssist.Run -and $script:AlAssist.StepNo -eq 3 -and $lblAsBig.Text -ceq 'OK' -and $lblAsTitle.Text -ceq 'Capteur correct, têtes 0 et 1 lues sur les bons cylindres' -and $pnlAsBanner.BackColor.ToArgb() -eq $green -and $lvAs.Items.Count -eq 16 -and $lvAs.Columns[0].Text -ceq 'Cylindre demandé' -and $lvAs.Columns[5].Width -gt 0 -and $lvAs.Items[0].SubItems[5].Text -match '^\d+$' -and $lvAs.Items[15].SubItems[0].Text -ceq '79' -and $lvAs.Items[15].SubItems[1].Text -ceq '1' -and $lblAsCount.Text.StartsWith('Contrôle final · résultat à ') -and $btnAsFinal.Enabled -and $script:GwSoftAll -and $script:AlAssist.Res[3].Big -ceq 'OK' -and $script:AlAssist.Res[1].Big -ceq '9/10')
Chk 'E13' $e13 "controle final : « gw $($script:GwCalls[$n0 + 2] -replace ' "[^"]*"$', ' ...') », bandeau vert « $($lblAsBig.Text) », $($lvAs.Items.Count) lignes, colonne « Jitter ns » montree ($($lvAs.Items[0].SubItems[5].Text) ns), resultat garde pour l etape 3 sans effacer celui de l etape 1"

'--- U (suite). etapes, resultat garde par etape, places'
Show-AlignAssistStep 2
$u2v = Get-AaVisible
$script:UiCalls.Clear()
Show-AlignAssistGuide
$u2 = ($script:AlAssist.StepNo -eq 2 -and $u2v -ceq 'btnAsGuide btnAsStep1 btnAsStep2 btnAsStep3 lblAsDisk lblAsDrive lblAsDriveHint pnlAsText' -and $lblAsText.Text -ceq $script:AsTexts.Heads -and $script:BtnStyle['btnAsStep2'] -ceq 'primary' -and $script:BtnStyle['btnAsStep1'] -ceq 'normal' -and $script:BtnStyle['btnAsStep3'] -ceq 'normal' -and $chkAlGuide.Checked -and ($script:UiCalls -join ' | ') -ceq 'Show-Tab tabAl | Update-NavRail' -and $script:AsTexts.Heads.Contains("l'application ne mesure pas l'alignement lui-même") -and $script:AsTexts.Heads.Contains('jamais sur une disquette écrite par le lecteur à régler') -and $script:AsTexts.Method.Contains("L'application ne mesure pas la marge du capteur à l'intérieur d'un pas"))
Chk 'U2' $u2 "etape 2 : texte et bouton du guide seuls ($u2v) ; « Ouvrir le guide de réglage » coche « Mode réglage du lecteur (guide) » et montre la page « Qualite & alignement » ; les textes disent ce que l application ne mesure pas"
$tabs.SelectedTab = $tabAlign
Show-AlignAssistStep 1
$u3a = ($script:AlAssist.StepNo -eq 1 -and (Get-AaVisible) -ceq $u1v -and $lblAsBig.Text -ceq '9/10' -and $lvAs.Items.Count -eq 10 -and $lvAs.Columns[0].Text -ceq 'Retour' -and $lvAs.Columns[5].Width -eq 0)
Show-AlignAssistStep 3
$u3v = Get-AaVisible
$u3b = ($script:AlAssist.StepNo -eq 3 -and $u3v -ceq 'btnAsFinal btnAsStep1 btnAsStep2 btnAsStep3 btnAsStop lblAsAdvice lblAsCount lblAsDisk lblAsDrive lblAsDriveHint lblAsHow lvAs pnlAsBanner pnlAsText' -and $lblAsHow.Text -ceq $script:AsTexts.How3 -and $lblAsText.Text -ceq $script:AsTexts.Final -and $lblAsBig.Text -ceq 'OK' -and $lvAs.Items.Count -eq 16 -and $lvAs.Columns[0].Text -ceq 'Cylindre demandé' -and $lvAs.Columns[5].Width -gt 0 -and $script:BtnStyle['btnAsStep3'] -ceq 'primary')
Show-AlignAssistResult $t1
$u3c = ($script:AlAssist.StepNo -eq 1 -and (Get-AaVisible) -ceq $u1v -and $lblAsBig.Text -ceq '+1' -and $lvAs.Items.Count -eq 4 -and $pnlAsBanner.BackColor.ToArgb() -eq $red -and $lblAsBig.ForeColor.ToArgb() -eq $script:AlFg[3].ToArgb() -and $script:AlAssist.Res[1].Cycle -eq 4 -and $script:AlAssist.Res[3].Big -ceq 'OK')
Show-AlignAssistResult (Get-AlignAssistResult 'home' $p1 $l1r[0..2] $null @() 5)
$u3d = ($lblAsBig.Text -ceq '+1' -and $lvAs.Items.Count -eq 3)
Show-AlignAssistResult (Get-AlignAssistResult 'home' $p1 @((New-AaRow 0 0 $null), (New-AaRow 1 0 $null)) $null @() 6)
$u3e = ($lblAsBig.Text -ceq '?' -and $pnlAsBanner.BackColor.ToArgb() -eq $script:AlColors[2].ToArgb() -and $lvAs.Items[0].SubItems[2].Text -ceq $dash)
$script:AlAssist.Run = $true; Show-AlignAssistStep 2; $u3f = ($script:AlAssist.StepNo -eq 1); $script:AlAssist.Run = $false
Chk 'U3' ($u3a -and $u3b -and $u3c -and $u3d -and $u3e -and $u3f) "retour a l etape 1 : son dernier resultat ($u3a) ; etape 3 : bouton du controle final et son resultat, colonne du jitter ($u3b) ; un resultat du controle du capteur montre par Show-AlignAssistResult ramene a l etape 1, bandeau rouge ($u3c), orange sans en-tete ($u3e) ; clic sur une etape sans effet pendant un controle ($u3f)"
$u4 = @()
foreach ($sz in @(@(782, 340), @(800, 415), @(836, 495), @(1772, 900))) { $u4 += @(Get-AaLayoutIssues $sz[0] $sz[1]) }
$tabAlign.Size = New-Object System.Drawing.Size(836, 495); Set-AlignAssistStepView 1
$u4g = ($btnAsHome.Left -eq 12 -and $btnAsStop.Right -eq 348 -and $btnAsRepeat.Width -eq 336 -and $pnlAsBanner.Left -eq 360 -and $pnlAsBanner.Right -eq 824 -and $pnlAsBanner.Width -eq 464 -and $pnlAsBanner.Height -eq 76 -and $lvAs.Bottom -eq 487 -and $pnlAsText.Bottom -eq 487 -and $btnAsStep3.Right -le 824 -and $chkAsLoop.Width -gt 40 -and $numAsPause.Right -le 348 -and $btnAsHome.Right -lt $btnAsStop.Left)
$tabAlign.Size = New-Object System.Drawing.Size(800, 415); $u4w1 = "$($btnAsRepeat.Width)/$($pnlAsBanner.Width)"
$tabAlign.Size = New-Object System.Drawing.Size(1000, 560); $u4w2 = "$($btnAsRepeat.Width)/$($pnlAsBanner.Width)"
$tabAlign.Size = New-Object System.Drawing.Size(836, 495)
$u4g = ($u4g -and $u4w1 -ceq '320/444' -and $u4w2 -ceq '340/624')
Set-AlignAssistStepView 2
$u4h = ($pnlAsText.Width -eq 812 -and $btnAsGuide.Top -eq $pnlAsText.Bottom + 10 -and $btnAsGuide.Bottom -le 495)
Set-AlignAssistStepView 1
Chk 'U4' ($u4.Count -eq 0 -and $u4g -and $u4h) "places (vraie Update-AlignAssistLayout) a 782 x 340, 800 x 415, 836 x 495 et 1 772 x 900, trois etapes : $(if ($u4.Count) { $u4 -join ' ; ' } else { 'rien hors de la page, aucun chevauchement, colonnes dans le tableau' }) ; a 836 x 495 : colonne de gauche de 336 px et 464 px pour le tableau (320 et 444 a 800 px de large, 340 et 624 a 1 000), bandeau et tableau jusqu au bord droit et au bas de la page ($u4g), etape 2 sur toute la largeur ($u4h)"
Update-AlignAssistPage; $u5a = [string]$lblAsDrive.Text
$cmbDrive.Text = ''; Update-AlignAssistPage; $u5b = [string]$lblAsDrive.Text
$cmbDrive.Text = 'BETA'; Update-AlignAssistPage; $u5c = [string]$lblAsDrive.Text
Chk 'U5' ($u5a -ceq 'Lecteur réglé : ALPHA' -and $u5b -ceq "Lecteur réglé : $dash" -and $u5c -ceq 'Lecteur réglé : BETA') "lecteur regle = lecteur du bandeau : « $u5a », sans lecteur « $u5b », apres un changement « $u5c »"

'--- G. branchements lus dans les sources'
function Get-AaFnText([string]$file, [string]$name) {
    $fd = @((Get-AaAst (Join-Path $mods $file)).FindAll({ param($x) $x -is $tFn -and $x.Name -eq $name }, $false))
    if ($fd.Count -ne 1) { return '' }
    return [string]$fd[0].Extent.Text
}
$t540 = [System.IO.File]::ReadAllText((Join-Path $mods '540-ui-accueil-restauration-barre.ps1'))
$names = @(Get-ChildItem -LiteralPath $mods -Filter '*.ps1' | ForEach-Object { $_.Name } | Sort-Object)
$iAl = [array]::IndexOf($names, '530-ui-ecriture-outils-qualite.ps1'); $i532 = [array]::IndexOf($names, '532-ui-alignement.ps1'); $i540 = [array]::IndexOf($names, '540-ui-accueil-restauration-barre.ps1')
$g1 = ($t540 -match '(?m)^\$script:AllTabs = @\([^)\r\n]*, \$tabAlign\)\s*$' -and $t540 -match '(?m)^\$script:NoviceTabs = @\([^)\r\n]*, \$tabAlign\)\s*$' -and $t540.Contains('Drives = @($tabDr, $tabT, $tabC, $tabAlign)') -and $i532 -gt 0 -and $i532 -lt $i540 -and @($names | Where-Object { $_ -like '53*' -and (Get-Content -LiteralPath (Join-Path $mods $_) -Raw) -match '(?m)^\$tabAl = New-TabPage ' }).Count -eq 1 -and $names[$i532 - 1] -like '53*')
Chk 'G1' $g1 "page dans les listes de 540 (toutes les pages, mode simple, rubrique « Lecteurs » du rail) ; module 532 assemble apres la page « Qualite & alignement » et avant 540"
$t600 = [System.IO.File]::ReadAllText((Join-Path $mods '600-minuteur-demarrage.ps1'))
$iHook = $t600.IndexOf('if ($script:AlAssist -and $script:AlAssist.Run) { Update-AlignAssistRun }'); $iNext = $t600.IndexOf('Invoke-NextChainStep')
$fnDrv = Get-AaFnText '149-fn-page-lecteurs.ps1' 'New-DrvPage'
$t532 = [System.IO.File]::ReadAllText((Join-Path $mods '532-ui-alignement.ps1'))
$g2 = ($iHook -gt 0 -and $iNext -gt 0 -and $iHook -gt $iNext -and (Get-AaFnText '110-fn-coeur-gw.ps1' 'Set-Busy').Contains('-or [bool](Test-AlignAssistShown)') -and (Get-AaFnText '147-fn-page-ecrire.ps1' 'Update-PagesEnabled').Contains('-or (Test-AlignAssistShown)') -and $fnDrv.Contains('$kAlign.Add_Click({ Show-Tab $tabAlign; Update-NavRail })') -and $fnDrv.Contains("New-DrvPageButton 'btnDrAlign'") -and (Get-AaFnText '149-fn-page-lecteurs.ps1' 'Update-DrvPageLayout').Contains('$s.Align') -and $t532.Contains('$lnkAlAssist.Add_LinkClicked({ Show-Tab $tabAlign; Update-NavRail })') -and $t532.Contains('$tabs.Add_SelectedIndexChanged({ if ($tabs.SelectedTab -eq $tabAlign) { Update-AlignAssistPage } })'))
Chk 'G2' $g2 "minuteur principal : Update-AlignAssistRun apres la fin de la commande gw ; zone des pages active pendant un controle (Set-Busy, Update-PagesEnabled) ; acces par la page « Lecteurs » (bouton) et la page « Qualite & alignement » (lien)"
$code196 = (@([System.IO.File]::ReadAllLines((Join-Path $mods '196-fn-alignement-assistant.ps1')) | Where-Object { $_ -notmatch '^\s*#' }) -join "`n")
$g3bad = @(@('Save-Config', 'Register-SettingCtl', '$script:Settings', "'write'", "'erase'") | Where-Object { $code196.Contains($_) -or $t532.Contains($_) })
$g3verbs = @([regex]::Matches($code196, "@\('(\w+)'\) \+ ") | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique) -join ','
$g3 = (-not $code196.Contains('--force') -and @([regex]::Matches($code196, '(?m)^\s*Start-Gw ')).Count -eq 1 -and $code196.Contains('Start-Gw $cmd -Soft') -and $g3bad.Count -eq 0 -and $g3verbs -ceq 'read,reset,seek')
Chk 'G3' $g3 "196 : gw lance par la seule Start-Gw -Soft, commandes $g3verbs seulement (ni ecriture ni effacement), jamais --force ; 196 et 532 : aucun reglage enregistre ($(if ($g3bad.Count) { $g3bad -join ', ' } else { 'aucun' }))"

'--- U (fin). conseil entier, colonnes du tableau'
function Get-AaAdviceFit([int]$w, [int]$h, $results) {
    # A une taille de page, pour chaque resultat montre par Show-AlignAssistResult : etiquette du conseil a la hauteur de
    # son texte (mesuree ici, six lignes au plus), tableau dessous sans chevauchement, haut d au moins 66 px, colonnes
    # dans le tableau
    $bad = @()
    $tabAlign.Size = New-Object System.Drawing.Size($w, $h)
    $flags = [System.Windows.Forms.TextFormatFlags]::WordBreak -bor [System.Windows.Forms.TextFormatFlags]::NoPrefix
    foreach ($r in $results) {
        Show-AlignAssistResult $r
        $need = [System.Windows.Forms.TextRenderer]::MeasureText([string]$lblAsAdvice.Text, $form.Font, (New-Object System.Drawing.Size(($lblAsAdvice.Width - 6), 4000)), $flags).Height
        $sum = 0; foreach ($col in $lvAs.Columns) { $sum += $col.Width }
        if ($lblAsAdvice.Height -lt [math]::Min($need, 102) -or $lblAsAdvice.Top -lt $pnlAsBanner.Bottom -or $lvAs.Top -lt $lblAsAdvice.Bottom -or $lvAs.Height -lt 66 -or $lvAs.Bottom -ne $h - 8 -or $sum -gt $lvAs.ClientSize.Width) {
            $bad += "$w x $h « $($r.Text) » : conseil de $($lblAsAdvice.Height) px pour $need, tableau de $($lvAs.Top) a $($lvAs.Bottom), colonnes $sum"
        }
    }
    return $bad
}
$resAll = @(
    (Get-AlignAssistResult 'home' $p1 (New-AaRows @(0, 1, 2, 3) 0) $null @() 1), $t1,
    (Get-AlignAssistResult 'home' $p1 @((New-AaRow 0 0 $null), (New-AaRow 1 0 $null)) $null @() 2),
    (Get-AlignAssistResult 'home' $p1 @((New-AaRow 0 0 $null), (New-AaRow 1 0 $null), (New-AaRow 2 0 $null), (New-AaRow 3 0 0)) $null @() 3),
    (Get-AlignAssistResult 'home' $p1 @() $f1 @() 4), $t4, (Get-AlignAssistResult 'home' $p1 @() $f3 @() 5), (Get-AlignAssistResult 'home' $p1 @() $f4 @() 6),
    $t3, $t3b, $t3c, (Get-AlignAssistResult 'repeat' (Get-AlignAssistPlan 'repeat' 10) @() $null (New-AaPasses @(0, 0, -1, 0, 0, 0, -1, 0, 0, 0)) 10),
    (Get-AlignAssistResult 'final' $p3 (New-AaRows @(0, 1, 2, 39, 40, 41, 78, 79) 0 @(0, 1)) $null @() 1), (Get-AlignAssistResult 'final' $p3 $rz $null @() 1)
)
$u6 = @()
foreach ($sz in @(@(800, 415), @(836, 495), @(1772, 900))) { $u6 += @(Get-AaAdviceFit $sz[0] $sz[1] $resAll) }
# Colonnes selon le mode, a 836 x 495 : controle final (colonne « Jitter ns », premiere colonne de 116 px au moins),
# controle du capteur (sans jitter), repetabilite (colonne de l ecart elargie pour « echec de gw »)
$tabAlign.Size = New-Object System.Drawing.Size(836, 495)
Show-AlignAssistResult $resAll[12]; $u6f = "$($lvAs.Columns[0].Width)/$($lvAs.Columns[5].Width)"; $u6fOk = ($lvAs.Columns[0].Width -ge 116 -and $lvAs.Columns[5].Width -ge 58)
Show-AlignAssistResult $resAll[10]; $u6r = "$($lvAs.Columns[0].Width)/$($lvAs.Columns[4].Width)/$($lvAs.Columns[5].Width)"; $u6rOk = ($lvAs.Columns[4].Width -ge 84 -and $lvAs.Columns[5].Width -eq 0 -and $lvAs.Columns[0].Text -ceq 'Retour')
Show-AlignAssistResult $resAll[1]; $u6h = "$($lvAs.Columns[0].Width)/$($lvAs.Columns[5].Width)"; $u6hOk = ($lvAs.Columns[0].Width -ge 116 -and $lvAs.Columns[5].Width -eq 0 -and $lvAs.Columns[0].Text -ceq 'Cylindre demandé')
Show-AlignAssistStep 3; Show-AlignAssistResult $null
$u6n = ($lvAs.Columns[5].Width -ge 58 -and $lblAsTitle.Text -ceq 'Aucun contrôle lancé' -and $lvAs.Items.Count -eq 0)
Show-AlignAssistStep 1
Chk 'U6' ($u6.Count -eq 0 -and $resAll.Count -eq 14 -and $u6fOk -and $u6rOk -and $u6hOk -and $u6n) "conseil entier sous le bandeau pour $($resAll.Count) resultats (capteur, echecs de gw, repetabilite, controle final) a 800 x 415, 836 x 495 et 1 772 x 900 : $(if ($u6.Count) { $u6 -join ' ; ' } else { 'etiquette a la hauteur du texte, tableau dessous jusqu au bas de la page' }) ; colonnes a 836 x 495 : controle final $u6f px (demande / jitter), repetabilite $u6r, capteur $u6h ; etape 3 sans resultat : colonne du jitter deja montree ($u6n)"
# Relecture 12.14 : conseils changes ou ajoutes par la relecture, entiers (sans coupure) dans l etiquette du conseil a
# 800 x 415 et 836 x 495, seuls et precedes du retour du test de repetabilite
$pasN = @(New-AaPasses @(0, 0, 'F'))
$pasFar = @(New-AaPasses @(0, 0)) + , (New-AlignAssistPass (Get-AlignAssistPlan 'repeat' 3) @() $f3far)
$resNew = @(
    (Get-AlignAssistResult 'home' $p1 @() $f1 @() 1), (Get-AlignAssistResult 'home' $p1 @() $f3far @() 2),
    (Get-AlignAssistResult 'repeat' (Get-AlignAssistPlan 'repeat' 3) @() $pasN[2].Fault $pasN 3),
    (Get-AlignAssistResult 'repeat' (Get-AlignAssistPlan 'repeat' 3) @() $f3far $pasFar 3),
    (Get-AlignAssistResult 'final' $p3 $rz4 $null @() 1)
)
$u7 = @(); $u7n = 0; $u7max = 0
$flagsU7 = [System.Windows.Forms.TextFormatFlags]::WordBreak -bor [System.Windows.Forms.TextFormatFlags]::NoPrefix
foreach ($sz in @(@(800, 415), @(836, 495))) {
    $tabAlign.Size = New-Object System.Drawing.Size($sz[0], $sz[1])
    foreach ($r in $resNew) {
        Show-AlignAssistResult $r; $u7n++
        $need = [System.Windows.Forms.TextRenderer]::MeasureText([string]$lblAsAdvice.Text, $form.Font, (New-Object System.Drawing.Size(($lblAsAdvice.Width - 6), 4000)), $flagsU7).Height
        $u7max = [math]::Max($u7max, $need)
        if ($need -gt $lblAsAdvice.Height) { $u7 += "$($sz[0]) x $($sz[1]) « $($r.Text) » : $need px pour $($lblAsAdvice.Height)" }
    }
}
Show-AlignAssistStep 1
Chk 'U7' ($u7.Count -eq 0 -and $u7n -eq 10) "conseils de la relecture (capteur introuvable, signal actif loin de la piste 0, seuls et apres un retour du test de repetabilite, en-tetes de l autre tete) a 800 x 415 et 836 x 495 : $(if ($u7.Count) { $u7 -join ' ; ' } else { "entiers dans l etiquette (au plus $u7max px de haut)" })"

''
"=== bilan logic-alignement-assistant : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$(if ($script:Fail) { ' ; NON CONFORMES : ' + ($script:FailIds -join ', ') }) ; $([int]$sw.Elapsed.TotalSeconds) s"
if ($script:Fail) { exit 1 }
