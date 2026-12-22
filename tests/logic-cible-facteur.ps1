param([string]$Wt = '', [string]$Wiki = '', [string]$Work = '', [switch]$Ci, [string]$Before = '')
. (Join-Path $PSScriptRoot 'commun.ps1')
$Wt = Get-TestRoot $Wt
# 12.11 rc2 : ecriture pour un lecteur cible avec le facteur par cylindre de la calibration croisee (spec-facteur-croise).
#  U  Get-TargetTransferSpec et Get-TargetTransferSummary (140) : D = Sp donne X a la chaine pres ; facteur uniforme k
#     (D = k.Sp) : k.X partout (rc5, R13 : sous XferMinNs, facteur du cylindre voisin repris) ; borne et zero ; cylindres au-dela de la longueur
#     d une courbe ; tete par tete (Get-TargetTransferPlan) ; resume (min, mediane, max, cylindres sous le seuil et facteur repris, rc5).
#     12.12 rc5 : regle unique des deux cotes de D = Sp (la 12.11 reportait une baisse en rapport et une hausse en ns) :
#     moyenne de la part en rapport et de la part en ns, celle-ci jamais plus loin de X que la part en rapport ; U8 :
#     baisse et hausse, continuite a k = 1, D = Sp -> X, X < Sp (rapport seul). U9 : sous le seuil, facteur repris et
#     D = Sp apres arrondi : a mi-chemin entre X et la part en rapport.
#     12.12 : U10, facteur de la disquette pris avant l arrondi au ns ($dBase, $dF, $dHard) : sans eux, courbe de la
#     12.11 ; courbe propre mise a l echelle : k x X en tout cylindre, aussi sous le seuil, sans reprise d un voisin ;
#     hausse (regle unique) ; base mesuree : rapport sur la valeur non arrondie, reprise du voisin sous le seuil ;
#     base qui ne donne pas D : D arrondi, comme avant ; borne ; cas ou les deux calculs different.
#  A  ecriture « meme lecteur » strictement inchangee : six scenarios (mesure sur l image, test rapide, mesure complete,
#     facteur de marque, ecriture rapide au test rapide, Bibliotheque), mesures simulees jusqu a l ecriture (bouchons qui
#     reprennent la fin reelle : Set-LevelFields, drapeau LevelPostForce, facteur mesure WriteFactorNext, puis la vraie
#     Start-ImageWrite) : commandes gw, demandes et journal identiques a ceux de 62b8ce2 (empreintes relevees sur l export
#     de 62b8ce2 ; avec -Before <export>, ligne a ligne).
#  B  ecriture pour le lecteur cible sans mesure : memes commandes gw qu en 62b8ce2 (D = Sp donne X exactement) ; sans
#     courbe propre du lecteur qui ecrit : courbe croisee telle quelle et ligne qui le dit.
#  C  ecriture pour le lecteur cible avec mesure (sur l image, test rapide, mesure complete), facteur de marque, ecriture
#     rapide, Bibliotheque : la courbe ecrite suit la formule de la specification, tete par tete et cylindre par cylindre,
#     bornee ; D est la courbe que le meme lecteur ecrit dans le scenario A correspondant (regle 1).
#  D  ligne « Ce qui va se passer », case de la mesure et journal tires de la meme decision (Get-TargetWriteInfo, Xfer) :
#     rien d annonce que le clic ne fait ; resume du journal recalcule ; francais et anglais, texte affiche entier.
#  E  aucune mesure ni commande ne fait intervenir le lecteur cible (commandes, mesures simulees, arbre syntaxique).
#  R  ecriture de la restauration pour un lecteur cible (vraie Start-PresetWrite 'slow' -NoCalib, l appel de
#     Start-RestoreWrite) : facteur de marque du lecteur qui ecrit puis facteur par cylindre, journal qui le dit.
#  X  12.11 rc4 (R10) : exces de precompensation memorise avec le controle apres ecriture, pour l asymetrie attendue a la
#     relecture par le lecteur qui ecrit. X1 Get-TargetTransferSpec rend, par cylindre, courbe ecrite - D (borne et zero
#     compris) ; X2 la vraie Start-ImageWrite le pose dans le controle (Rep.AsymExcess), par tete : courbe ecrite pour le
#     lecteur cible - courbe que le meme lecteur ecrit dans le scenario A correspondant, restauration comprise ; rien pour
#     le meme lecteur, ni sans courbe propre, ni avec des courbes chargees d un autre lecteur ; X3 hswap dans le champ
#     Pistes : exces de la tete qui ecrit chaque face. L asymetrie attendue elle-meme : logic-qualite-asymetrie (X1 a X9).
#     X5 (12.11, version finale) : la vraie Start-ImageWrite pose avec la correction par zones ce que peut demander son
#     conseil (Rep.ZoneAdvice, Get-TargetZoneAdvice) : origine du facteur par tete relue et consigne de mesure.
#     X10 (12.14) : precompensation adaptee a la longueur de chaque piste d un IPF (Get-TrackLenWrite, 142) par la vraie
#     Start-ImageWrite : profils ecrits pour le lecteur cible, exces des pistes adaptees (Rep.AsymMix), memoire de
#     l ecriture (Mix, courbe ecrite), hswap, meme lecteur ; reglage decoche : rien.
# Relecture de la rc2 : borne max(borne, X, D) (C1, C3 : aucun cylindre ecrit sous la courbe du meme lecteur quand X > Sp),
# cas R1, texte de la vraie fenetre de la mesure sur l image avec un lecteur cible (D5).
# Harnais de logic-ecriture-plan : fonctions reelles de tous les modules fn, etat, onglet construit par les instructions
# reelles de 500, 510, 520 et 540, controles jamais affiches, images factices. Aucun gw, aucune fenetre, aucun materiel.
# Non couvert : les mesures elles-memes (bouchons), la restauration elle-meme (sans mesure de la destination ; son
# ecriture, avec le facteur de marque, est couverte par le cas R1 ; l enveloppe Start-RestoreWrite n est pas jouee), le
# bouton « Calibrer » et la carte de l Accueil avec un lecteur cible (logic-cible-textes T1 et T6), l ecriture reelle sur
# disquette.
Import-TestWinForms
$here = Get-TestWorkDir $MyInvocation.MyCommand.Path $Work
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$script:NChk = 0; $script:Fail = 0; $script:FailIds = @()
function Chk([string]$id, [bool]$ok, [string]$d) {
    $script:NChk++
    $v = 'conforme'; if (-not $ok) { $script:Fail++; $script:FailIds += $id; $v = 'NON CONFORME' }
    '{0,-8} {1,-12} {2}' -f $id, $v, $d
}
function Get-Ast([string]$file) {
    $tk = $null; $er = $null
    $a = [System.Management.Automation.Language.Parser]::ParseFile($file, [ref]$tk, [ref]$er)
    if (@($er).Count) { throw "erreurs de syntaxe dans $file : $(@($er)[0].Message)" }
    return $a
}
function Get-List($a, [int]$max = 6) {
    $x = @($a); if ($x.Count -eq 0) { return 'aucun' }
    $t = (@($x | Select-Object -First $max) -join ' | '); if ($x.Count -gt $max) { $t += " | ... ($($x.Count))" }
    return $t
}
function Get-FkSha([string]$s, [int]$n = 16) {
    $h = [System.Security.Cryptography.SHA256]::Create()
    try { return ([System.BitConverter]::ToString($h.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($s))) -replace '-', '').ToLower().Substring(0, $n) } finally { $h.Dispose() }
}
function Get-FkMod([string]$root, [string]$px) {
    $f = @(Get-ChildItem -LiteralPath (Join-Path $root 'src\modules') -Filter "$px-*.ps1" -File)
    if ($f.Count -ne 1) { throw "module $px introuvable sous $root" }
    return $f[0].FullName
}
$utf8b = New-Object System.Text.UTF8Encoding($true)
$tAsgA = [System.Management.Automation.Language.AssignmentStatementAst]
$tFnA = [System.Management.Automation.Language.FunctionDefinitionAst]
$tCmdA = [System.Management.Automation.Language.CommandAst]
function Write-FkGen([string]$path, $parts) { [System.IO.File]::WriteAllText($path, ((@($parts) -join "`r`n`r`n") + "`r`n"), $utf8b) }
$mods = Join-Path $Wt 'src\modules'
foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '01*-i18n*.ps1' | Sort-Object Name)) { . $f.FullName }
$script:Lang = 'fr'

# Valeur d un profil --precomp au cylindre c, ecrite ici sans la fonction de l application : derniere entree c=ns dont
# le cylindre est au plus c (prolongement de gw), 0 avant la premiere
function Get-FkVal([string]$spec, [int]$c) {
    $v = 0
    foreach ($e in ([string]$spec -split ':')) { if ($e -match '^\s*(\d+)\s*=\s*(\d+)\s*$' -and [int]$Matches[1] -le $c) { $v = [int]$Matches[2] } }
    return $v
}
# Courbe attendue par la specification (regle 4), ecrite ici : cylindres 0 a $n - 1
# 12.11 rc5 (R13) : sous le seuil, X x D(c')/Sp(c') du cylindre c' le plus proche ou Sp >= seuil (a distance egale, le
# superieur) ; aucun : X x somme D / somme Sp ; somme Sp nulle : X + D - Sp
# 12.12 rc5 (regle unique) : moyenne de la valeur ci-dessus (part en rapport) et de la part en ns, X + (D - Sp) tenue du
# meme cote de X (hausse : X + max(0, D - Sp) ; baisse : X + min(0, D - Sp)), quand la part en ns est plus pres de X que
# la part en rapport ; sinon la part en rapport seule (X <= Sp). Cylindres ou la moyenne joue : $script:FkMixed
# 12.12 : $base, $f, $hard : D est $base mis a l echelle par $f ; la ou arrondi(min(f x base, max(hard, base))) = D, le
# rapport et la hausse sont calcules sur cette valeur non arrondie (De) ; la ou de plus base = Sp > 0 (courbe propre),
# De / Sp est applique aussi sous le seuil ($script:FkExact). Sans $base : regle de la 12.11
# 12.13 rc4 : seulement quand $base est la courbe propre Sp (meme valeur a chaque cylindre) et $f > 1 : sur les cylindres
# ou la valeur ci-dessus (avant arrondi) depasse X, la hausse h = w - X devient mediane + (h - mediane) / 3 (12.13 rc5,
# un tiers selon le cylindre ; rc4 : (h + mediane) / 2) ; mediane des hausses
# positives des cylindres 0 a 79, au-dela de la derniere entree des courbes la valeur de cette entree (celle que gw
# ecrit) ; ajout au plus 0,5 x X ; pas de baisse sous min(valeur ci-dessus, De). Ces cylindres : $script:FkHalf ; la
# mediane : $script:FkHalfNs ; ceux que le plafond ou le plancher tient : $script:FkHalfHeld
function Get-FkExpect([string]$d, [string]$sp, [string]$x, [int]$n, [int]$cap, [int]$min, [string]$base = '', [double]$f = 1.0, [int]$hard = 0) {
    $o = New-Object int[] $n; $script:FkMixed = @()   # rc5 : cylindres ou la part en rapport et la part en ns different
    $script:FkExact = @(); $script:FkBorrow = @(); $script:FkHalf = @(); $script:FkHalfNs = $null; $script:FkHalfHeld = @()
    $lastE = 0; foreach ($s in @($d, $sp, $x)) { foreach ($m in [regex]::Matches([string]$s, '(\d+)\s*=\s*(\d+)')) { if ([int]$m.Groups[1].Value -gt $lastE) { $lastE = [int]$m.Groups[1].Value } } }
    $ws = New-Object double[] $n
    $uni = ($base -and $f -gt 1 -and @(for ($c = 0; $c -lt $n; $c++) { if ((Get-FkVal $base $c) -ne (Get-FkVal $sp $c)) { $c } }).Count -eq 0)
    $ok = @(for ($c = 0; $c -lt $n; $c++) { if ((Get-FkVal $sp $c) -ge $min) { $c } })
    $de = New-Object double[] $n; $ow = New-Object bool[] $n
    for ($c = 0; $c -lt $n; $c++) {
        $de[$c] = [double](Get-FkVal $d $c)
        if ($base) {
            $bv = [double](Get-FkVal $base $c); $ev = $f * $bv; $bm = [math]::Max([double]$hard, $bv)
            if ($ev -gt $bm) { $ev = $bm }; if ($ev -lt 0) { $ev = 0.0 }
            if ([math]::Round($ev) -eq $de[$c]) { $de[$c] = $ev; $ow[$c] = ($bv -eq [double](Get-FkVal $sp $c) -and $bv -gt 0) }
        }
    }
    $sD = 0.0; $sS = 0.0; for ($c = 0; $c -lt $n; $c++) { $sD += $de[$c]; $sS += Get-FkVal $sp $c }
    for ($c = 0; $c -lt $n; $c++) {
        $dv = $de[$c]; $sv = [double](Get-FkVal $sp $c); $xv = [double](Get-FkVal $x $c)
        if ($sv -ge $min) { $w = $xv * $dv / $sv }
        elseif ($ow[$c]) { $w = $xv * $dv / $sv; $script:FkExact += $c }
        elseif ($ok.Count) {
            $best = $ok[0]; foreach ($q in $ok) { $dq = [math]::Abs($q - $c); $db = [math]::Abs($best - $c); if ($dq -lt $db -or ($dq -eq $db -and $q -gt $best)) { $best = $q } }
            $w = $xv * $de[$best] / [double](Get-FkVal $sp $best); $script:FkBorrow += $c
        }
        elseif ($sS -gt 0) { $w = $xv * $sD / $sS }
        else { $w = $xv + $dv - $sv }
        # 12.12 rc5 : regle unique
        if ($w -gt $xv) { $ns = $xv + [math]::Max(0.0, $dv - $sv); if ($ns -lt $w) { $w = ($w + $ns) / 2; $script:FkMixed += $c } }
        elseif ($w -lt $xv) { $ns = $xv + [math]::Min(0.0, $dv - $sv); if ($ns -gt $w) { $w = ($w + $ns) / 2; $script:FkMixed += $c } }
        $ws[$c] = $w
    }
    # 12.13 rc4 : mediane calculee a part (tri, milieu ou moyenne des deux du milieu), plafond et plancher ecrits ici
    if ($uni) {
        if ($n -lt $lastE + 1) { throw "Get-FkExpect : n $n sous la derniere entree $lastE + 1 (mediane incomplete)" }
        $hl = @(@(for ($c = 0; $c -lt 80; $c++) { $q = [math]::Min($c, $lastE); $hq = $ws[$q] - [double](Get-FkVal $x $q); if ($hq -gt 1e-9) { $hq } }) | Sort-Object)
        $up = @(for ($c = 0; $c -lt $n; $c++) { if ($ws[$c] - [double](Get-FkVal $x $c) -gt 1e-9) { $c } })
        if ($hl.Count) {
            $mid = [math]::Floor($hl.Count / 2); $hm = if ($hl.Count % 2) { $hl[$mid] } else { ($hl[$mid - 1] + $hl[$mid]) / 2 }
            foreach ($c in $up) {
                $xv = [double](Get-FkVal $x $c); $w2 = $ws[$c]; $wn = $xv + $hm + ($w2 - $xv - $hm) / 3
                if ($wn -gt $w2 + 0.5 * $xv) { $wn = $w2 + 0.5 * $xv; $script:FkHalfHeld += $c }
                elseif ($wn -lt [math]::Min($w2, $de[$c])) { $wn = [math]::Min($w2, $de[$c]); $script:FkHalfHeld += $c }
                $ws[$c] = $wn
            }
            $script:FkHalf = $up; $script:FkHalfNs = $hm
        }
    }
    for ($c = 0; $c -lt $n; $c++) {
        $xv = [double](Get-FkVal $x $c); $w = $ws[$c]
        $w = [math]::Round($w); if ($w -lt 0) { $w = 0 }; $b = [math]::Max([double]$cap, [math]::Max($xv, [double](Get-FkVal $d $c))); if ($w -gt $b) { $w = $b }
        $o[$c] = [int]$w
    }
    return ,$o
}
function Get-FkVals([string]$spec, [int]$n) { return ,[int[]]@(for ($c = 0; $c -lt $n; $c++) { Get-FkVal $spec $c }) }
# Cylindres ou deux courbes different, un par un dans le pipeline (l appelant les recueille par @())
function Get-FkDiff([int[]]$a, [int[]]$b) { for ($c = 0; $c -lt [math]::Max($a.Count, $b.Count); $c++) { if ($a[$c] -ne $b[$c]) { "c$c $($a[$c])/$($b[$c])" } } }

# =====================================================================================================================
# Construction (fonctions de tous les modules fn, etat, onglet, valeurs par defaut), comme logic-ecriture-plan
$fkCtl = @('txtWFile', 'btnWFile', 'cmbWFmt', 'chkWPreErase', 'chkWSlow', 'chkWPostCheck', 'chkWUnattended', 'chkWLevel', 'cmbWLevelMode', 'cmbWTarget', 'cmbWCalMode', 'btnWCalib', 'btnWCross', 'btnWCurve', 'btnWrite',
           'chkWEraseEmpty', 'chkWNoVerify', 'numWRetries', 'numWRepair', 'cmbWProfile', 'chkWPrecomp', 'txtWPrecomp', 'txtWPrecomp1', 'txtWTracks', 'cmbWDensel', 'txtWFakeIdx', 'chkWReverse', 'txtWDiskdefs', 'btnWDiskdefs',
           'chkWHard', 'chkWTG43', 'chkWWarm', 'chkWCalWarm', 'numWWarmMin', 'btnWCalReset', 'btnWCalBack')
function New-FkGen([string]$root, [string]$tag) {
    $g = @{ Root = $root; Tag = $tag }
    $fns = New-Object System.Collections.Generic.List[string]
    foreach ($f in @(Get-ChildItem -LiteralPath (Join-Path $root 'src\modules') -Filter '*.ps1' -File | Where-Object { $_.Name -match '^[1-4]\d\d-fn-' } | Sort-Object Name)) {
        foreach ($fd in (Get-Ast $f.FullName).FindAll({ param($x) $x -is $tFnA }, $false)) { $fns.Add($fd.Extent.Text) }
    }
    $g.Fn = Join-Path $here "gen-$tag-fonctions.ps1"; Write-FkGen $g.Fn $fns
    $st = New-Object System.Collections.Generic.List[string]
    foreach ($px in @('000', '020', '040', '550', '560', '565', '570', '580', '590')) {
        foreach ($s in (Get-Ast (Get-FkMod $root $px)).EndBlock.Statements) {
            $t = $s.Extent.Text
            if ($t -match 'Add-Type|EnableVisualStyles') { continue }
            if ($px -eq '020' -and -not ($s -is $tAsgA -and $t.StartsWith('$script:') -and -not $t.StartsWith('$script:AppDir'))) { continue }
            $st.Add($t)
        }
    }
    $g.State = Join-Path $here "gen-$tag-etat.ps1"; Write-FkGen $g.State $st
    $g.U500 = Join-Path $here "gen-$tag-500.ps1"
    Write-FkGen $g.U500 @((Get-Ast (Get-FkMod $root '500')).EndBlock.Statements | Where-Object { $_.Extent.Text -notmatch 'Add-Type' } | ForEach-Object { $_.Extent.Text })
    $ban = @(); $on = $false
    foreach ($s in (Get-Ast (Get-FkMod $root '510')).EndBlock.Statements) {
        $t = $s.Extent.Text
        if ($t.StartsWith('$pnlTop = ')) { $on = $true }
        if ($on) { $ban += $t }
        if ($t.StartsWith('$script:DriveBanner = ')) { $on = $false }
    }
    $g.U510 = Join-Path $here "gen-$tag-510.ps1"; Write-FkGen $g.U510 $ban
    $g.U520 = Join-Path $here "gen-$tag-520.ps1"; Write-FkGen $g.U520 @((Get-Ast (Get-FkMod $root '520')).EndBlock.Statements | ForEach-Object { $_.Extent.Text })
    $g.U540 = Join-Path $here "gen-$tag-540.ps1"
    Write-FkGen $g.U540 @((Get-Ast (Get-FkMod $root '540')).EndBlock.Statements | Where-Object { $_.Extent.Text -match '^(Set-Btn\s+|Set-Cue\s+|\$tip\.SetToolTip\()\$(\w+)\b' -and $fkCtl -contains $Matches[2] } | ForEach-Object { $_.Extent.Text })
    $sd = @((Get-Ast (Get-FkMod $root '120')).FindAll({ param($x) $x -is $tFnA -and $x.Name -eq 'Set-Defaults' }, $false))
    $ds = @($sd[0].Body.EndBlock.Statements | Where-Object { $_.Extent.Text -match '\$(txtW|cmbW|chkW|numW|lblW)' -or $_.Extent.Text -match '^(Reset-Settings|Update-SlowUi|Update-TargetDriveUi)$' } | ForEach-Object { $_.Extent.Text })
    $g.Def = Join-Path $here "gen-$tag-defauts.ps1"
    # 12.15 : effacement d une ecriture lente en une seule passe, comme en 12.14 (reglage eraseHfreqPasses, defaut 8) :
    # empreintes inchangees ; N passes : logic-effacement-passes
    Write-FkGen $g.Def @("function Invoke-FkDefaults {`r`n" + ($ds -join "`r`n") + "`r`nSet-Setting 'eraseHfreqPasses' 1`r`n}")
    return $g
}
function Set-FkStubs {
    # Bouchons : gw, fenetres, journal, prechauffage, controle, profil de l image et autres onglets ; mesures simulees
    # jusqu a l ecriture, comme leurs fins reelles (Complete-LevelCalib, Complete-DiskMeasure, Complete-ContentMeasure) :
    # enregistrements de LevelShifts du lecteur du bandeau, vraie Set-LevelFields, drapeau LevelPostForce, facteur mesure
    # WriteFactorNext, puis la vraie Start-ImageWrite
    function script:Start-Gw([string[]]$gwArgs, [switch]$Soft) { [void]$script:FkTrace.Add('gw ' + ($gwArgs -join ' ')) }
    function script:Invoke-NextChainStep {
        foreach ($q in @($script:WriteQueue.ToArray())) { [void]$script:FkTrace.Add('file ' + (@($q) -join ' ')) }
        if ($script:WriteArgs) { [void]$script:FkTrace.Add('ecriture ' + (@($script:WriteArgs) -join ' ')) }
        [void]$script:FkTrace.Add('etapes ' + $script:Chain.Count)
    }
    function script:Start-WriteWarmup([string]$tspec, [bool]$noWarm) {
        foreach ($q in @($script:WriteQueue.ToArray())) { [void]$script:FkTrace.Add('file ' + (@($q) -join ' ')) }
        [void]$script:FkTrace.Add("prechauffage $tspec $noWarm ; etapes $($script:Chain.Count)")
    }
    function script:New-WriteCheck([string[]]$base, [string]$image, [string]$userTSpec, [int]$max, [string[]]$readOpts, $headPrecomp, [string]$eraseMode = '') {
        $hp = if ($headPrecomp) { "$($headPrecomp[0])/$($headPrecomp[1])" } else { '-' }
        [void]$script:FkTrace.Add("controle base $($base -join ' ') ; relecture $($readOpts -join ' ') ; precomp $hp")
        $script:Rep = @{}
    }
    function script:New-FkRecs($lr, [string]$model, [scriptblock]$f) {
        $recs = @()
        foreach ($u in @($lr.Units)) {
            $h = if ($null -eq $u.Head) { 0 } else { [int]$u.Head }
            $v = [int[]]@(for ($c = 0; $c -lt @($u.V).Count; $c++) { [int][math]::Max(0, (& $f $h $c ([int]$u.V[$c]))) })
            $rec = @{ RefKey = [string]$u.RefKey; Tag = [string]$u.Tag; Head = $u.Head; Drive = [string]$cmbDrive.Text; Date = '14/11/2026 10:00'; RefDate = [string]$u.Cv.Date
                      Model = $model; Spec = (Build-CurveProfile $v); Values = $v }
            $script:LevelShifts["$($u.RefKey)|$($u.Tag)"] = $rec
            $recs += ,$rec
        }
        return ,$recs
    }
    function script:Start-LevelCalib($lr, [switch]$NoConfirm, [switch]$NoFallback, $Geom = $null) {
        [void]$script:FkTrace.Add("calibration rapide lecteur $($cmbDrive.Text) references $((@($lr.Units) | ForEach-Object { [string]$_.Cv.Drive }) -join ',')")
        $recs = New-FkRecs $lr 'M1' { param($h, $c, $v) if ($h -eq 0) { [math]::Round(1.10 * $v + 3) } else { [math]::Round(0.90 * $v - 2) } }
        Set-LevelFields $recs ([bool]$chkWSlow.Checked)
        $script:LevelPostForce = $true
        Append-Log 'bouchon : calibration rapide terminee'
        Start-ImageWrite -NoWarmup
    }
    function script:Start-DiskMeasure($lr, $brand) {
        [void]$script:FkTrace.Add("mesure complete lecteur $($cmbDrive.Text) references $((@($lr.Units) | ForEach-Object { [string]$_.Cv.Drive }) -join ',')")
        $recs = New-FkRecs $lr 'mesure' { param($h, $c, $v) if ($h -eq 0 -and $c -ge 70) { $v + 400 } elseif ($h -eq 0) { $v + 40 } else { $v + 20 } }
        Set-LevelFields $recs $true
        $script:LevelPostForce = $true
        Append-Log 'bouchon : mesure complete terminee'
        Start-ImageWrite -NoWarmup
    }
    function script:Start-ContentMeasure($chk) {
        [void]$script:FkTrace.Add("mesure sur l image lecteur $($chk.Drive) famille $($chk.Fam)")
        # 12.11 rc7 (R16) : pentes de l asymetrie relue des deux tetes (facteur par l asymetrie), comme la fin reelle les transmet
        # 12.13 rc6 : methode du facteur mesure par tete (By : 'asym' par l asymetrie, 'marge' par la marge seule, '' sinon),
        # comme la fin reelle (Complete-ContentMeasure, 276) la transmet
        $script:WriteFactorNext = @{ Drive = [string]$chk.Drive; Fam = [string]$chk.Fam; Img = [string]$chk.Img; K = @{ 0 = 1.10; 1 = 0.95 }; Src = @{ 0 = 'mesure'; 1 = 'mesure' }; Date = '14/11/2026 10:00'; Brand = ''; SRel = @{ 0 = 0.815; 1 = 0.765 }; By = @{ 0 = 'asym'; 1 = 'asym' } }
        # 12.13 (X7) : mesure qui n a determine que la tete 1 : facteur de la tete 0 repris d elle (origine 'tete'), sans pente
        # 12.13 (X8) : disquette a faible reponse : facteur non determine (k 1 par defaut), pentes de cette disquette gardees
        if ($script:FkNextWeak) { $script:WriteFactorNext.K = @{ 0 = 1.0; 1 = 1.0 }; $script:WriteFactorNext.Src = @{ 0 = 'defaut'; 1 = 'defaut' }; $script:WriteFactorNext.SRel = @{ 0 = 0.23; 1 = 0.26 }; $script:WriteFactorNext.By = @{ 0 = ''; 1 = '' } }
        if ($script:FkNextOther) { $script:WriteFactorNext.K = @{ 0 = 1.86; 1 = 1.72 }; $script:WriteFactorNext.Src = @{ 0 = 'tete'; 1 = 'mesure' }; $script:WriteFactorNext.SRel = @{ 0 = $null; 1 = 0.765 }; $script:WriteFactorNext.By = @{ 0 = ''; 1 = 'asym' } }
        # 12.13 rc6 (X9) : tete 0 mesuree par la marge seulement (sans pente), tete 1 par l asymetrie
        if ($script:FkNextMargin) { $script:WriteFactorNext.K = @{ 0 = 1.60; 1 = 1.72 }; $script:WriteFactorNext.Src = @{ 0 = 'mesure'; 1 = 'mesure' }; $script:WriteFactorNext.SRel = @{ 0 = $null; 1 = 0.765 }; $script:WriteFactorNext.By = @{ 0 = 'marge'; 1 = 'asym' } }
        Append-Log 'bouchon : mesure sur l image terminee'
        Start-ImageWrite -NoWarmup
    }
    function script:Start-PrecompCalib([switch]$ForceFine) { [void]$script:FkTrace.Add('calibration complete') }
    function script:Show-AppMessage([string]$text, [string]$title, [string]$buttons = 'OK', [string]$icon = 'Information') { [void]$script:FkTrace.Add("message $title $buttons"); [void]$script:FkLog.Add($text); if ($buttons -eq 'YesNo') { return 'No' }; return 'OK' }
    function script:Show-AppConfirm([string]$Title, [string]$Heading, [string]$Text, [string]$Check = '', [string]$GoText = '', [string]$GoGlyph = '', [string]$Level = 'warn', [string]$Picto = 'warn', [string]$AltText = '', $Combo = $null) { [void]$script:FkTrace.Add("confirmation $Title"); [void]$script:FkLog.Add($Text); return $true }
    function script:Show-Tab($t) { [void]$script:FkTrace.Add('onglet') }
    function script:Append-Log($t) { [void]$script:FkLog.Add([string]$t) }
    function script:Update-PrecompForImage($p) { [void]$script:FkTrace.Add('profil recalcule'); [void](Set-PrecompFields $script:PrecompStd 'std') }
    function script:Update-DriveChoice { }
    function script:Update-CurveButton($p) { }
    function script:Update-RsDrive { }
    function script:Update-RsRules { }
    function script:Update-RsFmtFound { }
    function script:Update-RsCalib { }
    function script:Update-CmpFmtFound { }
    function script:Reset-LibDat { }
    function script:Save-Config { return $true }
    function script:Set-QualityStale($w) { }
    function script:Render-Banner { }
}

# --- Images factices et courbes
$fkImg = Join-Path $here 'img'
if (-not (Test-Path -LiteralPath $fkImg)) { [void](New-Item -ItemType Directory -Path $fkImg -Force) }
$imAdf = Join-Path $fkImg 'jeu.adf'; [System.IO.File]::WriteAllBytes($imAdf, (New-Object byte[] 901120))
# 12.14 (X10) : IPF fabrique (enregistrement CAPS, un IMGE par piste, aucune donnee) : 80 cylindres, deux tetes, pistes de
# 101 344 bits (longueur du motif des courbes d ici) ; pistes 0.0 et 0.1 de 106 344 bits ; piste 10.1 de 103 844 bits
function Set-FkBE32([byte[]]$b, [int]$o, [int64]$v) { $b[$o] = [byte](($v -shr 24) -band 255); $b[$o + 1] = [byte](($v -shr 16) -band 255); $b[$o + 2] = [byte](($v -shr 8) -band 255); $b[$o + 3] = [byte]($v -band 255) }
function New-FkIpf([string]$path, $over) {
    # CAPS (12 octets), puis un IMGE (80 octets) par piste : cylindre (+12), tete (+16), densite 2 (+20), bits de la
    # piste (+48 : 101 344, ou la valeur de $over), 11 blocs (+52), cle des donnees (+64)
    $ms = New-Object System.IO.MemoryStream
    $hd = New-Object byte[] 12; [System.Text.Encoding]::ASCII.GetBytes('CAPS').CopyTo($hd, 0); Set-FkBE32 $hd 4 12; $ms.Write($hd, 0, 12)
    $n = 0
    for ($c = 0; $c -lt 80; $c++) {
        foreach ($s in 0, 1) {
            $n++; $nb = if ($over.ContainsKey("$c.$s")) { [int64]$over["$c.$s"] } else { [int64]101344 }
            $rec = New-Object byte[] 80; [System.Text.Encoding]::ASCII.GetBytes('IMGE').CopyTo($rec, 0); Set-FkBE32 $rec 4 80
            Set-FkBE32 $rec 12 $c; Set-FkBE32 $rec 16 $s; Set-FkBE32 $rec 20 2; Set-FkBE32 $rec 36 2300; Set-FkBE32 $rec 48 $nb; Set-FkBE32 $rec 52 11; Set-FkBE32 $rec 64 $n
            $ms.Write($rec, 0, 80)
        }
    }
    [System.IO.File]::WriteAllBytes($path, $ms.ToArray()); $ms.Dispose()
}
$imMix = Join-Path $fkImg 'jeu-longueurs.ipf'; New-FkIpf $imMix @{ '0.0' = 106344; '0.1' = 106344; '10.1' = 103844 }
# 12.15 rc3 (X10b) : pistes de part au-dela de 1 : 0.0, 1,3 ; 2.0 et 10.1, 2,2 ; 0.1, part 1
$imExt = Join-Path $fkImg 'jeu-tres-longues.ipf'; New-FkIpf $imExt @{ '0.0' = 107844; '0.1' = 106344; '2.0' = 112344; '10.1' = 112344 }
function New-FkCurve([string]$drive, [int[]]$v, [string]$date) {
    $cy = [int[]]@(for ($c = 0; $c -lt $v.Count; $c += 4) { $c })
    return @{ Values = $v; Cyls = $cy; Kinds = [string[]]@($cy | ForEach-Object { 'interp' }); Res = [double[]]@($cy | ForEach-Object { 0.5 }); Ys = [double[]]@($cy | ForEach-Object { [double]$v[$_] })
              Sig = [double[]]@($cy | ForEach-Object { 1.0 }); Breaks = @(); Date = $date; Test = 'fine'; Drive = $drive; Method = 'motif'; Bits = 101344; Slope = -1.0; Converged = $true; MaxNs = 400
              Spec = (Build-CurveProfile $v); Calc = [string]$script:CalibCalc }
}
function Get-FkLin([int]$a, [int]$b) { return ,[int[]]@(for ($c = 0; $c -lt 80; $c++) { $a + $b * $c }) }
function Set-FkCurves([bool]$own, [bool]$cross) {
    # Courbes propres de A (besoin sous XferMinNs aux cylindres 0 et 1) et courbes croisees A -> 0, communes et par tete
    $script:DriveCurves = @{}
    if ($own) {
        $script:DriveCurves['A|std'] = New-FkCurve 'A' (Get-FkLin 6 3) '01/11/2026 10:00'
        $script:DriveCurves['A|std_h0'] = New-FkCurve 'A' (Get-FkLin 4 3) '01/11/2026 11:00'
        $script:DriveCurves['A|std_h1'] = New-FkCurve 'A' (Get-FkLin 7 2) '01/11/2026 11:00'
    }
    if ($cross) {
        $script:DriveCurves['A>0|std'] = New-FkCurve 'A>0' (Get-FkLin 30 4) '02/11/2026 10:00'
        $script:DriveCurves['A>0|std_h0'] = New-FkCurve 'A>0' (Get-FkLin 25 5) '02/11/2026 11:00'
        $script:DriveCurves['A>0|std_h1'] = New-FkCurve 'A>0' (Get-FkLin 35 4) '02/11/2026 11:00'
    }
    Sync-PrecompCurves
}
function Reset-FkState {
    $script:Restore = $null; $script:GwProc = $null; $script:Cal = $null; $script:AfterCalib = ''; $script:LevelPostForce = $false; $script:WriteFactorNext = $null; $script:FkNextOther = $false; $script:FkNextWeak = $false; $script:FkNextMargin = $false
    $script:ScpStatsOk = $true; $script:ScpWeakCache = $null; $script:OpOverride = $null; $script:ContentMeasures = @(); $script:LevelBrand = ''
    $script:DriveReg = [ordered]@{}; $script:TargetDrives = @{}; $script:DriveCurves = @{}; $script:LevelShifts = @{}
    $cmbDrive.SelectedItem = 'A'
    Invoke-FkDefaults
    Sync-PrecompCurves
}
$fkNorm = { param($x) ([string]$x).Replace($fkImg, '<img>') }
function Set-FkBrand([double]$k) { $script:ContentMeasures = @(foreach ($h in 0, 1) { @{ Drive = 'A'; Family = 'std'; Head = $h; K = $k; Etat = 'mesure'; Brand = ''; Date = '01/11/2026 10:00'; ContentCalc = $script:ContentCalc; Calc = $script:CalibCalc } }) }

# Scenarios : A (meme lecteur) et leur pendant C (lecteur cible 0), B (lecteur cible sans mesure). Fn : 'tab' (bouton
# ECRIRE, vraie Start-WriteTabWrite), 'preset' (Bibliotheque, vraie Start-PresetWrite 'slow' ou 'fast')
$scA = @(
    @{ Id = 'A1'; T = 'lente, mesure sur l image'; Fn = 'tab'; Do = { $chkWSlow.Checked = $true; $chkWLevel.Checked = $true; $cmbWLevelMode.SelectedIndex = 0 } }
    @{ Id = 'A2'; T = 'lente, Test rapide (niveau et forme)'; Fn = 'tab'; Do = { $chkWSlow.Checked = $true; $cmbWCalMode.SelectedIndex = 2 } }
    @{ Id = 'A3'; T = 'lente, mesure complete'; Fn = 'tab'; Do = { $chkWSlow.Checked = $true; $chkWLevel.Checked = $true; $cmbWLevelMode.SelectedIndex = 2 } }
    @{ Id = 'A4'; T = 'lente, facteur de marque 1,25, sans mesure'; Fn = 'tab'; Do = { $chkWSlow.Checked = $true; $chkWLevel.Checked = $false; Set-FkBrand 1.25 } }
    @{ Id = 'A5'; T = 'rapide, Test rapide'; Fn = 'tab'; Do = { $chkWSlow.Checked = $false; $cmbWCalMode.SelectedIndex = 2 } }
    @{ Id = 'A6'; T = 'Bibliotheque, lente, mesure sur l image'; Fn = 'slow'; Do = { $chkWSlow.Checked = $true; $chkWLevel.Checked = $true; $cmbWLevelMode.SelectedIndex = 0 } }
)
$scB = @(
    @{ Id = 'B1'; T = 'lente, sans mesure, facteur 1'; Fn = 'tab'; Own = $true; Do = { $chkWSlow.Checked = $true; $chkWLevel.Checked = $false } }
    @{ Id = 'B2'; T = 'rapide, sans mesure, facteur 1'; Fn = 'tab'; Own = $true; Do = { $chkWSlow.Checked = $false; $chkWLevel.Checked = $false } }
    @{ Id = 'B3'; T = 'lente, mesure demandee, sans courbe propre de A'; Fn = 'tab'; Own = $false; Do = { $chkWSlow.Checked = $true; $chkWLevel.Checked = $true } }
    @{ Id = 'B4'; T = 'Bibliotheque, lente, sans mesure'; Fn = 'slow'; Own = $true; Do = { $chkWSlow.Checked = $true; $chkWLevel.Checked = $false } }
)
# Restauration pour le lecteur cible 0 : ecriture de Start-RestoreWrite (Start-PresetWrite 'slow' -NoCalib), sans mesure
$scR = @{ Id = 'R1'; T = 'restauration, facteur de marque 1,25'; Fn = 'restore'; Do = { $chkWSlow.Checked = $true; $chkWLevel.Checked = $false; Set-FkBrand 1.25 } }
# 12.11 rc4 (R10, cas X3) : hswap dans le champ Pistes : la face h est ecrite par la tete 1 - h, avec le profil de celle-ci
$scH = @{ Id = 'H1'; T = 'lente, facteur de marque 1,25, hswap'; Fn = 'tab'; Do = { $chkWSlow.Checked = $true; $chkWLevel.Checked = $false; Set-FkBrand 1.25; $txtWTracks.Text = 'hswap' } }
# Empreintes de 62b8ce2 (sortie de ce test lance avec -Before <export de 62b8ce2>) : A, commandes et demandes (T) et
# journal (J) ; B, commandes (T)
# 12.12 rc9 (adapte a dessein, verification du contenu par l application a la place de celle de gw) : ecritures lentes
# avec le controle de toutes les pistes sur l image ADF (A1 a A4, A6 ; B1, B3, B4) : commandes gw write et base du
# controle avec --no-verify, sans --retries (T), et une ligne « Verification du contenu par l application : ... » au
# journal (J) ; ecriture rapide (A5, B2) inchangee
# 12.12 rc10 (adapte a dessein, la comparaison decide seule) : texte de cette ligne de journal (A1 a A4, A6) ; releves
# compares ligne a ligne avec la rc9 (-Before) : aucune autre ligne ni commande ne change
$fkRef = @{
    A1 = '49da47cc2c13219f/d80cbb8fc5427711'; A2 = 'fb5bd7ff478f9c7c/3212651c86ccfb22'; A3 = '395461e032852bbd/eac0a58eced17aef'; A4 = 'a56f0dab51b8190f/685be1b930145a2d'
    A5 = '2c1217c5a7aaaf6f/dbd4f275b33fea04'; A6 = '49da47cc2c13219f/d80cbb8fc5427711'
    B1 = 'cfe5c21e858255c1'; B2 = '137929dfbaab410b'; B3 = 'cfe5c21e858255c1'; B4 = 'cfe5c21e858255c1'
}

function Invoke-FkScenario($sc, [bool]$tgt, [bool]$own, [bool]$withPlan, [scriptblock]$Desync = $null) {
    Reset-FkState
    $txtWFile.Text = $imAdf; $cmbWFmt.SelectedItem = 'amiga.amigados'
    Set-FkCurves $own $true
    if ($tgt) { $script:TargetDrives['A'] = '0' }
    & $sc.Do
    # 12.11 rc2.1 (cas G) : vue de travail desaccordee du magasin apres la mise en place ; decision relevee avant l ecriture
    if ($Desync) { & $Desync }
    $twx = Get-TargetWriteInfo ([string]$txtWFile.Text) ([string]$cmbWFmt.Text) ([bool]$chkWSlow.Checked)
    # Case de la mesure et ligne accordees au lecteur cible pose dans l etat (comme en sortie d Update-PrecompForImage)
    Update-WLevelUi
    $plan = $null; $chk = $null; $side = 0
    if ($withPlan) {
        $script:FkTrace.Clear(); $script:FkLog.Clear()
        $plan = Get-WritePlan
        $chk = @{ Enabled = [bool]$chkWLevel.Enabled; Text = [string]$chkWLevel.Text; Tip = [string]$tip.GetToolTip($chkWLevel) }
        $side = $script:FkTrace.Count + $script:FkLog.Count
    }
    $script:FkTrace.Clear(); $script:FkLog.Clear()
    $script:WriteQueue.Clear(); $script:Chain.Clear(); $script:WriteArgs = $null; $script:Rep = $null
    try {
        if ($sc.Fn -eq 'tab') { Start-WriteTabWrite } elseif ($sc.Fn -eq 'slow') { $chkWSlow.Checked = $true; Start-PresetWrite 'slow' }
        elseif ($sc.Fn -eq 'restore') { $chkWSlow.Checked = $true; Start-PresetWrite 'slow' -NoCalib } else { Start-PresetWrite 'fast' }
    } catch { [void]$script:FkTrace.Add("ERREUR $($_.Exception.Message)") }
    $tr = @($script:FkTrace | ForEach-Object { & $fkNorm $_ })
    $wr = @{}
    foreach ($t in $tr) {
        if ($t -notmatch '^(file|gw|ecriture) write ') { continue }
        $m = [regex]::Match($t, '--precomp (\S+)'); if (-not $m.Success) { continue }
        $hm = [regex]::Match($t, '--tracks=\S*h=(\d)(?![-,\d])')
        $k = if ($hm.Success) { [int]$hm.Groups[1].Value } else { 'r' }
        $wr[$k] = $m.Groups[1].Value
    }
    # 12.11 rc4 (R10) : Rep, controle apres ecriture tel que la vraie Start-ImageWrite le laisse (bouchon de New-WriteCheck :
    # table vide, que l ecriture complete : lecteur cible, exces memorise)
    return @{ Trace = $tr; Log = @($script:FkLog | ForEach-Object { & $fkNorm $_ }); Plan = $plan; Chk = $chk; Side = $side; W = $wr; Slow = [bool]$chkWSlow.Checked; Tw = $twx; Rep = $script:Rep }
}
function Add-FkLongCurves {
    # 12.14 (X10) : courbes long track du lecteur A et de la paire A -> 0, de rapport constant a la courbe standard de la
    # meme tete (Set-FkCurves) : croisees : tete 0 x 2, tete 1 x 3, commune x 2 ; propres : tete 0 x 3, tete 1 x 2,
    # commune x 3 ; motif de 106 344 bits
    $l = @{ 'A|long' = @('A', 18, 9, '01/11/2026 10:00'); 'A|long_h0' = @('A', 12, 9, '01/11/2026 11:00'); 'A|long_h1' = @('A', 14, 4, '01/11/2026 11:00')
            'A>0|long' = @('A>0', 60, 8, '02/11/2026 10:00'); 'A>0|long_h0' = @('A>0', 50, 10, '02/11/2026 11:00'); 'A>0|long_h1' = @('A>0', 105, 12, '02/11/2026 11:00') }
    foreach ($k in @($l.Keys)) { $cv = New-FkCurve ([string]$l[$k][0]) (Get-FkLin ([int]$l[$k][1]) ([int]$l[$k][2])) ([string]$l[$k][3]); $cv['Bits'] = 106344; $script:DriveCurves[$k] = $cv }
    Sync-PrecompCurves
}
function Invoke-FkLenScenario([bool]$tgt, [bool]$fix, [bool]$swap, [string]$im = $imMix) {
    # 12.14 (X10) : ecriture lente de l IPF aux pistes de deux longueurs, facteur de marque 1,25, sans mesure (vraie
    # Start-WriteTabWrite, comme Invoke-FkScenario) ; $fix : reglage trackLenFix ; $swap : hswap dans le champ Pistes.
    # Profils ecrits par face (W), controle (Rep) et memoire de l ecriture en attente (Mem)
    Reset-FkState
    $txtWFile.Text = $im; $cmbWFmt.SelectedIndex = 0
    Set-FkCurves $true $true
    Add-FkLongCurves
    if ($tgt) { $script:TargetDrives['A'] = '0' }
    $chkWSlow.Checked = $true; $chkWLevel.Checked = $false; Set-FkBrand 1.25
    $txtWTracks.Text = $(if ($swap) { 'hswap' } else { '' })
    Set-Setting 'trackLenFix' $fix
    Update-WLevelUi
    $script:FkTrace.Clear(); $script:FkLog.Clear()
    $script:WriteQueue.Clear(); $script:Chain.Clear(); $script:WriteArgs = $null; $script:Rep = $null; $script:TargetWritePending = $null
    try { Start-WriteTabWrite } catch { [void]$script:FkTrace.Add("ERREUR $($_.Exception.Message)") }
    $tr = @($script:FkTrace.ToArray()); $wr = @{}
    foreach ($t in $tr) {
        if ($t -notmatch '^(file|gw|ecriture) write ') { continue }
        $m = [regex]::Match($t, '--precomp (\S+)'); if (-not $m.Success) { continue }
        $hm = [regex]::Match($t, '--tracks=\S*h=(\d)(?![-,\d])')
        if ($hm.Success) { $wr[[int]$hm.Groups[1].Value] = $m.Groups[1].Value }
    }
    return @{ Trace = $tr; Log = @($script:FkLog.ToArray()); W = $wr; Rep = $script:Rep; Mem = $script:TargetWritePending; Fmt = [string]$cmbWFmt.Text }
}
function Get-FkPrint($r, [switch]$TOnly) {
    $t = Get-FkSha (@($r.Trace) -join "`n")
    if ($TOnly) { return $t }
    return "$t/$(Get-FkSha (@($r.Log) -join "`n"))"
}

# =====================================================================================================================
$script:FkTrace = New-Object System.Collections.Generic.List[string]
$script:FkLog = New-Object System.Collections.Generic.List[string]
$stOp = New-Object System.Windows.Forms.ToolStripStatusLabel; $status = New-Object System.Windows.Forms.StatusStrip
$fkRoots = @()
if ($Before) { $fkRoots += @{ Root = (Get-TestRoot $Before); Tag = 'avant'; New = $false } }
$fkRoots += @{ Root = $Wt; Tag = 'fk'; New = $true }
$res = @{}
foreach ($pr in $fkRoots) {
    "--- construction de l onglet : $(if ($pr.New) { 'source testee' } else { "source d avant ($($pr.Root))" })"
    $g = New-FkGen $pr.Root $pr.Tag
    $script:AppDir = $here
    . $g.State
    . $g.Fn
    # Vraie Start-ContentMeasure gardee avant son bouchon (D5 : texte de sa fenetre)
    if ($pr.New) { $fkRealCm = ${function:Start-ContentMeasure} }
    Set-FkStubs
    $script:Lang = 'fr'
    $script:UiReady = $false; $script:ScpStatsOk = $true
    . $g.U500
    . $g.U510
    . $g.U520
    . $g.U540
    . $g.Def
    $tabW.Font = $form.Font
    Fit-ControlText $tabW
    if ($pr.New) { Set-WriteTabLayout }
    Invoke-FkDefaults
    $script:UiReady = $true
    $tabW.Size = New-Object System.Drawing.Size(792, 516)
    $rr = @{}
    foreach ($sc in $scA) { $rr[$sc.Id] = Invoke-FkScenario $sc $false $true $false }
    foreach ($sc in $scB) { $rr[$sc.Id] = Invoke-FkScenario $sc $true ([bool]$sc.Own) $pr.New }
    if ($pr.New) {
        foreach ($sc in $scA) { $rr['C' + $sc.Id.Substring(1)] = Invoke-FkScenario $sc $true $true $true }
        # 12.12 (X4, X5) : memes ecritures que C1 a C6, case « Corriger les zones ecartees de l attendu (lecteur cible) »
        # changee apres la mise en place ; 12.13 rc3 : decochee (elle est cochee par defaut)
        foreach ($sc in $scA) { $rr['Z' + $sc.Id.Substring(1)] = Invoke-FkScenario $sc $true $true $true { $chkWZones.Checked = $false } }
        # 12.13 (X4, X5) : correction d une tete entiere active par defaut (reglage targetHeadFix, page « Parametres ») :
        # N1 a N4, memes ecritures que C1 a C4 avec le reglage desactive ; Y1 : reglage desactive, case des zones decochee
        foreach ($sc in @($scA | Select-Object -First 4)) { $rr['N' + $sc.Id.Substring(1)] = Invoke-FkScenario $sc $true $true $true { Set-Setting 'targetHeadFix' $false } }
        $rr['Y1'] = Invoke-FkScenario $scA[0] $true $true $true { $chkWZones.Checked = $false; Set-Setting 'targetHeadFix' $false }
        # 12.13 (X7) : meme ecriture que C1, mesure sur l image qui ne determine que la tete 1
        $rr['T1'] = Invoke-FkScenario $scA[0] $true $true $true { $script:FkNextOther = $true }
        # 12.13 (X8) : meme ecriture, mesure sur l image d une disquette a faible reponse
        $rr['W1'] = Invoke-FkScenario $scA[0] $true $true $true { $script:FkNextWeak = $true }
        # 12.13 rc6 (X9) : meme ecriture, mesure sur l image dont la tete 0 n est determinee que par la marge
        $rr['M1'] = Invoke-FkScenario $scA[0] $true $true $true { $script:FkNextMargin = $true }
        $rr['R1'] = Invoke-FkScenario $scR $true $true $false
        # 12.11 rc2.1 (cas G) : courbes propres de A au magasin, vue de travail vide (profil non calibre) ou portant les
        # courbes d un autre lecteur (memes valeurs, lecteur 0) ; G3 : vue accordee. Ecriture lente, mesure demandee (B3)
        $rr['G1'] = Invoke-FkScenario $scB[2] $true $true $true { foreach ($k in $script:CurveKeys) { $script:PrecompCurves[$k] = $null }; $script:PrecompStd = $script:PrecompStdDefault }
        $rr['G2'] = Invoke-FkScenario $scB[2] $true $true $true { foreach ($k in @('std', 'std_h0', 'std_h1')) { $o = $script:PrecompCurves[$k].Clone(); $o.Drive = '0'; $script:PrecompCurves[$k] = $o } }
        $rr['G3'] = Invoke-FkScenario $scB[2] $true $true $true
        # 12.14 (X10) : IPF aux pistes de deux longueurs, facteur de marque 1,25 : lecteur cible (L0 reglage decoche, L1
        # coche), avec hswap (L2, L3), meme lecteur (L4, L5)
        $rr['L0'] = Invoke-FkLenScenario $true $false $false; $rr['L1'] = Invoke-FkLenScenario $true $true $false
        $rr['L2'] = Invoke-FkLenScenario $true $false $true; $rr['L3'] = Invoke-FkLenScenario $true $true $true
        $rr['L4'] = Invoke-FkLenScenario $false $false $false; $rr['L5'] = Invoke-FkLenScenario $false $true $false
        # 12.15 rc3 (X10b) : pistes de part au-dela de 1 : lecteur cible (E0, E1), meme lecteur (E2, E3)
        $rr['E0'] = Invoke-FkLenScenario $true $false $false $imExt; $rr['E1'] = Invoke-FkLenScenario $true $true $false $imExt
        $rr['E2'] = Invoke-FkLenScenario $false $false $false $imExt; $rr['E3'] = Invoke-FkLenScenario $false $true $false $imExt
        # 12.11 rc4 (R10, cas X3) : hswap, meme lecteur puis lecteur cible
        $rr['H0'] = Invoke-FkScenario $scH $false $true $false
        $rr['H1'] = Invoke-FkScenario $scH $true $true $false
    }
    $res[$pr.Tag] = $rr
}
$cur = $res['fk']

# =====================================================================================================================
'--- U : Get-TargetTransferSpec, Get-TargetTransferSummary, Get-TargetTransferPlan'
$min = [int]$script:XferMinNs; $cap = 400
Chk 'U0' ($min -eq 10 -and [int]$script:XferHalfCyls -eq 80 -and [double]$script:XferHalfXShare -eq 0.5 -and [math]::Abs([double]$script:XferShapeShare - 1.0 / 3) -lt 1e-12) "seuil XferMinNs (040) : $min ns ; 12.13 rc4 : mediane de la hausse sur $($script:XferHalfCyls) cylindres, ajout au plus $(Format-UiNum $script:XferHalfXShare '0.0') x X ; rc5 : part selon le cylindre $(Format-UiNum $script:XferShapeShare '0.000')"
# U1 : D = Sp, profils quelconques (besoin propre sous 10 ns au bord, entrees non alignees) : X rendue telle quelle
$u1 = @(@('0=4:2=12:40=50:79=90', '0=40:30=80:79=150'), @('0=0:5=9:6=30', '0=12:3=13:9=500'), @('0=200', '0=7:1=8'))
$u1Bad = @()
foreach ($p in $u1) { $t = Get-TargetTransferSpec $p[0] $p[0] $p[1] 0 $cap; if ($t.Spec -cne $p[1] -or -not $t.Same) { $u1Bad += "$($p[0]) -> $($t.Spec)" } }
Chk 'U1' ($u1Bad.Count -eq 0) "regle 5 : D = Sp donne X a la chaine pres (meme profil transmis qu en rc1), $($u1.Count) jeux dont une courbe croisee au-dessus de la borne ; ecarts : $(Get-List $u1Bad)"
# U2 : facteur uniforme k = 1,5 (D = 1,5 Sp exactement), X > Sp. 12.12 rc5 (regle unique) : moyenne de 1,5 X et de
# X + 0,5 Sp, soit 26 + 3c sur les 80 cylindres (sous 10 ns aussi : facteur du cylindre 3 repris pour la part en
# rapport), sans marche au seuil
$sp2 = Build-CurveProfile ([int[]]@(for ($c = 0; $c -lt 80; $c++) { 4 + 2 * $c }))
$d2 = Build-CurveProfile ([int[]]@(for ($c = 0; $c -lt 80; $c++) { 6 + 3 * $c }))
$x2 = Build-CurveProfile ([int[]]@(for ($c = 0; $c -lt 80; $c++) { 20 + 2 * $c }))
$t2 = Get-TargetTransferSpec $d2 $sp2 $x2 0 1000
$e2 = [int[]]@(for ($c = 0; $c -lt 80; $c++) { 26 + 3 * $c })
$g2 = Get-FkVals $t2.Spec 80
$df2 = @(Get-FkDiff $g2 $e2)
$bw2 = @(foreach ($c in 0, 1, 2) { if ($t2.Borrow -and $t2.Borrow.ContainsKey($c)) { "$c>$($t2.Borrow[$c])" } }) -join ','
Chk 'U2' ($df2.Count -eq 0 -and @($t2.Added).Count -eq 0 -and $bw2 -eq '0>3,1>3,2>3' -and @($t2.Ratio.Keys).Count -eq 77 -and @($t2.Mixed).Count -eq 80) "facteur uniforme 1,5, X > Sp : moyenne de 1,5 X et de X + 0,5 Sp aux 80 cylindres ($(@($t2.Mixed).Count) cylindres marques), sans marche au seuil ; cylindres 0 a 2 (Sp < 10 ns) : facteur du cylindre 3 repris pour la part en rapport ($bw2) ; ecarts : $(Get-List $df2)"
# U8 (12.12 rc5) : regle unique, ecrite ici sans Get-FkExpect. Sp = 4 + 2c, X = 20 + 2c (X > Sp)
#  a) baisse k = 0,5 : moyenne de 0,5 X et de X - 0,5 Sp, soit 14 + c (12.11 : 0,5 X) ;
#  b) hausse k = 2 : moyenne de 2 X et de X + Sp, soit 32 + 4c (12.11 : X + Sp) ;
#  c) continuite autour de k = 1 : k 0,99 et 1,01 a 1 ns au plus de X ; k = 1 (D = Sp) : X a la chaine pres ;
#  d) X < Sp et baisse (Sp = 40 + 2c, X = 20 + c, k 0,5) : la part en ns (X - 0,5 Sp) serait plus loin de X que la
#     part en rapport : rapport seul, 0,5 X ;
#  e) X < Sp et hausse (k 1,5) : de meme, 1,5 X (sous X + 0,5 Sp), aucun cylindre marque
$u8Bad = @()
$sp8 = Build-CurveProfile ([int[]]@(for ($c = 0; $c -lt 80; $c++) { 4 + 2 * $c })); $x8 = $x2
foreach ($q in @(@(0.5, { param($c) 14 + $c }, 80), @(2.0, { param($c) 32 + 4 * $c }, 80))) {
    $dq = Build-CurveProfile ([int[]]@(for ($c = 0; $c -lt 80; $c++) { [int][math]::Round($q[0] * (4 + 2 * $c)) }))
    $tq = Get-TargetTransferSpec $dq $sp8 $x8 0 1000
    $gq = Get-FkVals $tq.Spec 80
    $bad = @(for ($c = 3; $c -lt 80; $c++) { if ([math]::Abs($gq[$c] - (& $q[1] $c)) -gt 1) { "c$c $($gq[$c])" } })
    if ($bad.Count -or @($tq.Mixed).Count -ne $q[2]) { $u8Bad += "k $($q[0]) : $(Get-List $bad 3), $(@($tq.Mixed).Count) marques" }
}
$g99 = Get-FkVals (Get-TargetTransferSpec (ConvertTo-ScaledSpec $sp8 0.99 1000) $sp8 $x8 0 1000).Spec 80
$g101 = Get-FkVals (Get-TargetTransferSpec (ConvertTo-ScaledSpec $sp8 1.01 1000) $sp8 $x8 0 1000).Spec 80
$t100 = Get-TargetTransferSpec $sp8 $sp8 $x8 0 1000
$cont = @(for ($c = 0; $c -lt 80; $c++) { if ([math]::Abs($g99[$c] - (20 + 2 * $c)) -gt 2 -or [math]::Abs($g101[$c] - (20 + 2 * $c)) -gt 2) { "c$c $($g99[$c])/$($g101[$c])" } })
if ($cont.Count -or $t100.Spec -cne $x8 -or @($t100.Mixed).Count) { $u8Bad += "continuite : $(Get-List $cont 3) ; D = Sp : $($t100.Spec -ceq $x8)" }
$spD = Build-CurveProfile ([int[]]@(for ($c = 0; $c -lt 80; $c++) { 40 + 2 * $c })); $xD = Build-CurveProfile ([int[]]@(for ($c = 0; $c -lt 80; $c++) { 20 + $c }))
$gD = Get-FkVals (Get-TargetTransferSpec (ConvertTo-ScaledSpec $spD 0.5 1000) $spD $xD 0 1000).Spec 80
$tDd = Get-TargetTransferSpec (ConvertTo-ScaledSpec $spD 0.5 1000) $spD $xD 0 1000
$tE = Get-TargetTransferSpec (ConvertTo-ScaledSpec $spD 1.5 1000) $spD $xD 0 1000; $gE = Get-FkVals $tE.Spec 80
$dE = @(for ($c = 0; $c -lt 80; $c++) { if ([math]::Abs($gD[$c] - 0.5 * (20 + $c)) -gt 1) { "d c$c $($gD[$c])" }; if ([math]::Abs($gE[$c] - 1.5 * (20 + $c)) -gt 1) { "e c$c $($gE[$c])" } })
if ($dE.Count -or @($tE.Mixed).Count -or @($tDd.Mixed).Count) { $u8Bad += "X < Sp : $(Get-List $dE 4) ; marques $(@($tDd.Mixed).Count) / $(@($tE.Mixed).Count)" }
Chk 'U8' ($u8Bad.Count -eq 0) "regle unique (12.12 rc5) : baisse k 0,5, moyenne de 0,5 X et de X - 0,5 Sp (c40 : $((Get-FkVals (Get-TargetTransferSpec (ConvertTo-ScaledSpec $sp8 0.5 1000) $sp8 $x8 0 1000).Spec 80)[40]) ns pour X 100) ; hausse k 2, moyenne de 2 X et de X + Sp ; continuite a k = 1 (c40 : $($g99[40]) / $($g101[40]) ns) ; D = Sp -> X ; X < Sp : baisse et hausse en rapport seul (c40 : $($gD[40]) / $($gE[40]) ns pour X 60) ; ecarts : $(Get-List $u8Bad)"
# U9 (12.12 rc5) : hausse faible (k 1,2) et Sp au bord sous 10 ns : D = round(1,2 Sp) vaut Sp a c0 (Sp 2) ; le facteur
# 1,2 repris du cylindre 8 donne la part en rapport, 1,2 X (48 ns), la part en ns est X (40 ns) : 44 ns, a mi-chemin
# (12.11 : X). Partout : au plus la moyenne de la part en rapport et de X + max(0, D - Sp) ; baisse k 0,8 : c0 a
# mi-chemin entre 0,8 X (32 ns) et X (D = Sp apres arrondi), 36 ns ; toute la courbe : regle ecrite dans Get-FkExpect
$sp9 = Build-CurveProfile ([int[]]@(for ($c = 0; $c -lt 80; $c++) { 2 + $c })); $x9 = Build-CurveProfile ([int[]]@(for ($c = 0; $c -lt 80; $c++) { 40 + 2 * $c }))
$d9 = ConvertTo-ScaledSpec $sp9 1.2 1000; $t9 = Get-TargetTransferSpec $d9 $sp9 $x9 0 1000; $g9 = Get-FkVals $t9.Spec 80
$o9 = @(for ($c = 0; $c -lt 80; $c++) { $xv = 40 + 2 * $c; $lim = [math]::Round((1.25 * $xv + $xv + [math]::Max(0, (Get-FkVal $d9 $c) - (2 + $c))) / 2); if ($g9[$c] -gt $lim -or $g9[$c] -lt $xv) { "c$c $($g9[$c])>$lim" } })
$e9 = Get-FkExpect $d9 $sp9 $x9 80 1000 $min; $df9 = @(Get-FkDiff $g9 $e9)
$t9b = Get-TargetTransferSpec (ConvertTo-ScaledSpec $sp9 0.8 1000) $sp9 $x9 0 1000; $g9b = Get-FkVals $t9b.Spec 80
$df9b = @(Get-FkDiff $g9b (Get-FkExpect (ConvertTo-ScaledSpec $sp9 0.8 1000) $sp9 $x9 80 1000 $min))
Chk 'U9' ($g9[0] -eq 44 -and $o9.Count -eq 0 -and $df9.Count -eq 0 -and @($t9.Mixed) -contains 0 -and $t9.Borrow[0] -eq 8 -and $g9b[0] -eq 36 -and $df9b.Count -eq 0 -and @($t9b.Mixed) -contains 0) "k 1,2, Sp 2 ns a c0 (D = Sp apres arrondi), facteur du cylindre $($t9.Borrow[0]) repris : c0 $($g9[0]) ns (X 40, part en rapport 48) ; hors de [X ; moyenne de la part en rapport et de X + max(0, D - Sp)] : $(Get-List $o9) ; baisse k 0,8 : c0 $($g9b[0]) ns (entre 0,8 X et X) ; ecarts a la regle ecrite ici : $(Get-List (@($df9) + $df9b))"
# U10 (12.12) : facteur de la disquette pris avant l arrondi au ns. Sp = 2 + c (sous le seuil de c0 a c7), X = 31 + 2c (impair : jamais de demi-ns a l arrondi de 0,83 x X)
$spU = (0..79 | ForEach-Object { "$_=$(2 + $_)" }) -join ':'; $xU = (0..79 | ForEach-Object { "$_=$(31 + 2 * $_)" }) -join ':'
$u10 = @()
# a. sans base (defaut) et base vide : meme resultat ; base = Sp et facteur 1 : courbe croisee telle quelle
$dU = ConvertTo-ScaledSpec $spU 0.83 $cap
$tA = Get-TargetTransferSpec $dU $spU $xU 80 $cap; $tB = Get-TargetTransferSpec $dU $spU $xU 80 $cap 0 '' 0.83 $cap
if ([string]$tA.Spec -cne [string]$tB.Spec -or (@($tA.Values) -join ',') -ne (@($tB.Values) -join ',') -or @($tB.Exact).Count -ne 0) { $u10 += 'a : base vide' }
$t1 = Get-TargetTransferSpec $spU $spU $xU 80 $cap 0 $spU 1.0 $cap
if ([string]$t1.Spec -cne $xU -or -not $t1.Same) { $u10 += 'a : facteur 1' }
# b. courbe propre x 0,83 : regle unique sur le facteur exact, arrondi((0,83 x X + X - 0,17 x Sp) / 2) en tout cylindre,
#    aucun facteur repris, cylindres sous le seuil dans Exact
$tN = Get-TargetTransferSpec $dU $spU $xU 80 $cap 0 $spU 0.83 $cap
$idU = @(for ($c = 0; $c -lt 80; $c++) { $xv = 31 + 2 * $c; $sv = 2 + $c; (0.83 * $xv + $xv - 0.17 * $sv) / 2 })
$bad = @(for ($c = 0; $c -lt 80; $c++) { if ([int]$tN.Values[$c] -ne [int][math]::Round($idU[$c])) { $c } })
if ($bad.Count -or $tN.Borrow.Count -ne 0 -or (@($tN.Exact) -join ',') -ne '0,1,2,3,4,5,6,7' -or $tN.Same) { $u10 += "b : $($bad.Count) cyl., repris $($tN.Borrow.Count), exacts $(@($tN.Exact) -join ',')" }
# c. le calcul sans base (D arrondi) s en ecarte : au moins un cylindre a plus de 0,5 ns de la valeur exacte, et repris sous le seuil
$far = @(for ($c = 0; $c -lt 80; $c++) { if ([math]::Abs([int]$tA.Values[$c] - $idU[$c]) -gt 0.5) { $c } })
$nDiff = @(for ($c = 0; $c -lt 80; $c++) { if ([int]$tA.Values[$c] -ne [int]$tN.Values[$c]) { $c } }).Count
if ($far.Count -eq 0 -or $nDiff -eq 0 -or $tA.Borrow.Count -ne 8) { $u10 += "c : $($far.Count) loin, $nDiff differents, repris $($tA.Borrow.Count)" }
# d. Excess reste compte sur D arrondi (ce que le meme lecteur ecrit)
$bad = @(for ($c = 0; $c -lt 80; $c++) { if ([int]$tN.Excess[$c] -ne [int]$tN.Values[$c] - (Get-FkVal $dU $c)) { $c } })
if ($bad.Count) { $u10 += "d : exces $($bad.Count) cyl." }
# e. courbe propre x 1,60 (hausse) : moyenne de 1,6 x X et de X + 0,6 x Sp en tout cylindre (X > Sp) ; 12.13 rc4 : sa
#    hausse 0,3 (X + Sp) = 9,9 + 0,9c, mediane 45,45 ns, reportee pour un tiers telle quelle et pour deux tiers a sa
#    mediane (rc5), ajout au plus 0,5 X (c0 a c5 tenus), plancher 1,6 Sp jamais atteint, arrondie ; la ou la valeur tombe sur un demi-ns
#    exact, l un ou l autre des deux entiers voisins
$dH = ConvertTo-ScaledSpec $spU 1.60 $cap
$tH = Get-TargetTransferSpec $dH $spU $xU 80 $cap 0 $spU 1.60 $cap
$hH = @(for ($c = 0; $c -lt 80; $c++) { $xv = 31 + 2 * $c; $sv = 2 + $c; (1.60 * $xv + $xv + 0.60 * $sv) / 2 - $xv }); $sH = @($hH | Sort-Object); $mH = ($sH[39] + $sH[40]) / 2
$bad = @(for ($c = 0; $c -lt 80; $c++) { $xv = 31 + 2 * $c; $id = [math]::Max([math]::Min($xv + $mH + ($hH[$c] - $mH) / 3, $xv + $hH[$c] + 0.5 * $xv), [math]::Min($xv + $hH[$c], 1.60 * (2 + $c))); $half = ([math]::Abs($id - [math]::Floor($id) - 0.5) -lt 1e-6); if ($(if ($half) { [math]::Abs([int]$tH.Values[$c] - $id) -gt 0.5 + 1e-6 } else { [int]$tH.Values[$c] -ne [int][math]::Round($id) })) { $c } })
if ($bad.Count -or @($tH.Mixed).Count -ne 80 -or @($tH.Half).Count -ne 80 -or [math]::Abs($mH - 45.45) -gt 1e-6 -or [math]::Abs([double]$tH.HalfNs - $mH) -gt 1e-9 -or (@($tH.HalfHeld) -join ',') -ne '0,1,2,3,4,5') { $u10 += "e : $($bad.Count) cyl., marques $(@($tH.Mixed).Count), a la mediane $(@($tH.Half).Count) ($($tH.HalfNs) ns), tenus $(@($tH.HalfHeld) -join ',')" }
# f. base mesuree (autre que Sp) x 0,90 : X x (0,9 x base) / Sp au-dessus du seuil ; dessous, facteur non arrondi du
#    cylindre c8 repris (Borrow) ; rien dans Exact
$bM = (0..79 | ForEach-Object { "$_=$(5 + 2 * $_)" }) -join ':'; $dM = ConvertTo-ScaledSpec $bM 0.90 $cap
$tM = Get-TargetTransferSpec $dM $spU $xU 80 $cap 0 $bM 0.90 $cap
$fHalf = @($tM.Half).Count   # 12.13 rc4 : base mesuree (autre que Sp) : aucune hausse reportee a la mediane
$eM = Get-FkExpect $dM $spU $xU 80 $cap $min $bM 0.90 $cap
$bad = @(Get-FkDiff ([int[]]$tM.Values) $eM)
$r8 = 0.90 * (5 + 2 * 8) / (2 + 8)
$lowBad = @(for ($c = 0; $c -lt 8; $c++) { $xv = 31 + 2 * $c; $w = $r8 * $xv; $lim = $xv + [math]::Max(0.0, 0.90 * (5 + 2 * $c) - (2 + $c)); if ($w -gt $xv -and $w -gt $lim) { $w = ($w + $lim) / 2 }; if ([int]$tM.Values[$c] -ne [int][math]::Round($w)) { $c } })
if ($fHalf -or $bad.Count -or $lowBad.Count -or $tM.Borrow.Count -ne 8 -or @($tM.Exact).Count -ne 0 -or @($script:FkExact).Count -ne 0) { $u10 += "f : $(Get-List $bad 3), sous le seuil $($lowBad -join ','), repris $($tM.Borrow.Count)" }
# g. base qui ne donne pas D (facteur annonce 0,5 pour un D fait a 0,83) : aucun cylindre pris sur la base, courbe de la 12.11
$tW = Get-TargetTransferSpec $dU $spU $xU 80 $cap 0 $spU 0.5 $cap
$same = @(for ($c = 0; $c -lt 80; $c++) { if ([math]::Round(0.5 * (2 + $c)) -eq (Get-FkVal $dU $c)) { $c } })
$bad = @(for ($c = 0; $c -lt 80; $c++) { if ($same -notcontains $c -and [int]$tW.Values[$c] -ne [int]$tA.Values[$c] -and $c -ge 8) { $c } })
if ($bad.Count -or $same.Count -gt 3) { $u10 += "g : $($bad.Count) cyl. (arrondis egaux par hasard : $($same -join ','))" }
# h. borne : base 300 x 1,5 = 450 > max(borne 400, 300) : De = 400 = D ; X 350, Sp 300 : moyenne de 350 x 400 / 300 et de
#    350 + 100, soit 458, ramene a max(borne, X, D) = 400
$tC = Get-TargetTransferSpec (ConvertTo-ScaledSpec '0=300' 1.5 400) '0=300' '0=350' 80 400 0 '0=300' 1.5 400
if ([int]$tC.Values[0] -ne 400 -or (ConvertTo-ScaledSpec '0=300' 1.5 400) -cne '0=400') { $u10 += "h : $($tC.Values[0])" }
# i. Sp nul en un cylindre (pas de rapport) : facteur non arrondi du voisin repris pour la part en rapport (k x X), part
#    en ns X (D = Sp = 0) : leur moyenne
$sp0 = '0=0:1=12:2=13'; $x0 = '0=40:1=42:2=44'; $d0 = ConvertTo-ScaledSpec $sp0 0.83 $cap
$tZ = Get-TargetTransferSpec $d0 $sp0 $x0 3 $cap 0 $sp0 0.83 $cap
if ([int]$tZ.Values[0] -ne [int][math]::Round((0.83 * 40 + 40) / 2) -or [int]$tZ.Borrow[0] -ne 1 -or @($tZ.Exact).Count -ne 0) { $u10 += "i : $($tZ.Values[0]), repris $($tZ.Borrow[0])" }
# U11 (12.13 rc4, revue) : a. mediane de la hausse sur les cylindres 0 a 79 : profils arretes a c60 (gw ecrit c61-79 a
#     la valeur de c60), memes profils poursuivis jusqu a c79 par une entree de meme valeur, plage de 84 cylindres
#     demandee : meme courbe sur c0-79 et meme mediane, celle des hausses de la regle unique calculees ici,
#     0,4 x (X + Sp) = 24 + 1,6 min(c, 60), soit 87,2 ns ;
#  b. courbe croisee nulle de c0 a c9 puis 2 + 2(c - 10), Sp = 10 + 2c, k 1,8 (X < Sp : rapport seul, 1,8 X) : ajout au
#     plus 0,5 X, pas de baisse sous 1,8 X ; c9 0 ns, c10 au plus 5 ns (sans plafond : 40 ns ; rc4 : 31 ns) ;
#  c. X = Sp + 5 (lecteurs proches), Sp = 20 + 2c, k 1,8 : jamais sous D (la regle unique y est au-dessus de D), cylindres
#     tenus cites au journal ;
#  d. D de forme libre qui croise Sp (test rapide, mesure complete : D = 3c, Sp = 20 + 2c, X = 40 + 2c), sans base ou
#     avec la base mesuree x 1,2 ; courbe propre x 0,9 : aucune redistribution, regle unique (pas de marche ou D croise Sp)
$u11 = @()
$spA11 = (0..60 | ForEach-Object { "$_=$(20 + 2 * $_)" }) -join ':'; $xA11 = (0..60 | ForEach-Object { "$_=$(40 + 2 * $_)" }) -join ':'
$spB11 = $spA11 + ':79=140'; $xB11 = $xA11 + ':79=160'
$tA11 = Get-TargetTransferSpec (ConvertTo-ScaledSpec $spA11 1.8 $cap) $spA11 $xA11 0 $cap 0 $spA11 1.8 $cap
$tB11 = Get-TargetTransferSpec (ConvertTo-ScaledSpec $spB11 1.8 $cap) $spB11 $xB11 0 $cap 0 $spB11 1.8 $cap
$tC11 = Get-TargetTransferSpec (ConvertTo-ScaledSpec $spA11 1.8 $cap) $spA11 $xA11 84 $cap 0 $spA11 1.8 $cap
$hA11 = @(@(for ($c = 0; $c -lt 80; $c++) { 0.4 * ((40 + 2 * [math]::Min($c, 60)) + (20 + 2 * [math]::Min($c, 60))) }) | Sort-Object); $mA11 = ($hA11[39] + $hA11[40]) / 2
$dfA11 = @(Get-FkDiff (Get-FkVals $tA11.Spec 80) (Get-FkVals $tB11.Spec 80)) + @(Get-FkDiff (Get-FkVals $tA11.Spec 80) (Get-FkVals $tC11.Spec 80))
if ($dfA11.Count -or [math]::Abs($tA11.HalfNs - $mA11) -gt 1e-9 -or [math]::Abs($tB11.HalfNs - $mA11) -gt 1e-9 -or [math]::Abs($tC11.HalfNs - $mA11) -gt 1e-9 -or [math]::Abs($mA11 - 87.2) -gt 1e-9) { $u11 += "a : $(Get-List $dfA11 3) ; medianes $($tA11.HalfNs) / $($tB11.HalfNs) / $($tC11.HalfNs) (attendu $mA11)" }
$xB = Build-CurveProfile ([int[]]@(for ($c = 0; $c -lt 80; $c++) { if ($c -lt 10) { 0 } else { 2 + 2 * ($c - 10) } })); $spBb = Build-CurveProfile ([int[]]@(for ($c = 0; $c -lt 80; $c++) { 10 + 2 * $c }))
$tB = Get-TargetTransferSpec (ConvertTo-ScaledSpec $spBb 1.8 $cap) $spBb $xB 0 $cap 0 $spBb 1.8 $cap; $gB = Get-FkVals $tB.Spec 80
$eB = Get-FkExpect (ConvertTo-ScaledSpec $spBb 1.8 $cap) $spBb $xB 80 $cap $min $spBb 1.8 $cap
$bB = @(for ($c = 10; $c -lt 80; $c++) { $xv = 2 + 2 * ($c - 10); if ($gB[$c] -gt [math]::Round(2.3 * $xv) -or $gB[$c] -lt [math]::Round(1.8 * $xv)) { "c$c $($gB[$c])" } })
$hfB = (@($tB.Half) -join ',') -ne ((10..79) -join ',') -or (@($tB.HalfHeld) -join ',') -ne (@($script:FkHalfHeld) -join ',')
if ($gB[9] -ne 0 -or $gB[10] -gt 5 -or @($tB.HalfHeld) -notcontains 10 -or $bB.Count -or @(Get-FkDiff $gB $eB).Count -or $hfB) { $u11 += "b : c9 $($gB[9]), c10 $($gB[10]) ; a la mediane $(Format-CylList ([int[]]@($tB.Half))) (attendu c10-79, courbe croisee nulle avant), tenus $(Format-CylList ([int[]]@($tB.HalfHeld))) / $(Format-CylList ([int[]]@($script:FkHalfHeld))) ; hors de [1,8 X ; 2,3 X] : $(Get-List $bB 3) ; ecarts a la regle ecrite ici : $(Get-List @(Get-FkDiff $gB $eB) 3)" }
$spC11 = Build-CurveProfile ([int[]]@(for ($c = 0; $c -lt 80; $c++) { 20 + 2 * $c })); $xC11 = Build-CurveProfile ([int[]]@(for ($c = 0; $c -lt 80; $c++) { 25 + 2 * $c }))
$dC11 = ConvertTo-ScaledSpec $spC11 1.8 $cap
$tCc = Get-TargetTransferSpec $dC11 $spC11 $xC11 0 $cap 0 $spC11 1.8 $cap; $gC = Get-FkVals $tCc.Spec 80
$eC = Get-FkExpect $dC11 $spC11 $xC11 80 $cap $min $spC11 1.8 $cap; $hlC = @($script:FkHalfHeld)
$unC = @(for ($c = 0; $c -lt 80; $c++) { if ($gC[$c] -lt (Get-FkVal $dC11 $c)) { "c$c $($gC[$c])<$(Get-FkVal $dC11 $c)" } })
$sC = (Get-TargetTransferSummary $tCc).Text
$cthl = T 'c{0} : report au même niveau limité sur ces cylindres (courbe croisée faible, proche de celle du lecteur qui écrit ou en dessous)'
if ($unC.Count -or @($tCc.HalfHeld).Count -eq 0 -or (@($tCc.HalfHeld) -join ',') -ne ($hlC -join ',') -or @(Get-FkDiff $gC $eC).Count -or -not ([string]$sC).Contains(($cthl -f (Format-CylList ([int[]]@($tCc.HalfHeld)))))) { $u11 += "c : sous D $(Get-List $unC 3) ; tenus $(Format-CylList ([int[]]@($tCc.HalfHeld))) ; journal : $sC" }
$spD11 = Build-CurveProfile ([int[]]@(for ($c = 0; $c -lt 80; $c++) { 20 + 2 * $c })); $xD11 = Build-CurveProfile ([int[]]@(for ($c = 0; $c -lt 80; $c++) { 40 + 2 * $c })); $mD11 = Build-CurveProfile ([int[]]@(for ($c = 0; $c -lt 80; $c++) { 3 * $c }))
$dD12 = ConvertTo-ScaledSpec $mD11 1.2 $cap
$tD1 = Get-TargetTransferSpec $mD11 $spD11 $xD11 0 $cap; $tD2 = Get-TargetTransferSpec $dD12 $spD11 $xD11 0 $cap 0 $mD11 1.2 $cap; $tD3 = Get-TargetTransferSpec (ConvertTo-ScaledSpec $spD11 0.9 $cap) $spD11 $xD11 0 $cap 0 $spD11 0.9 $cap
$gD1 = Get-FkVals $tD1.Spec 80; $gD2 = Get-FkVals $tD2.Spec 80
$dfD = @(Get-FkDiff $gD1 (Get-FkExpect $mD11 $spD11 $xD11 80 $cap $min)) + @(Get-FkDiff $gD2 (Get-FkExpect $dD12 $spD11 $xD11 80 $cap $min $mD11 1.2 $cap))
$stD = @(for ($c = 1; $c -lt 80; $c++) { if ([math]::Abs($gD1[$c] - $gD1[$c - 1]) -gt 6) { "c$($c - 1)->c$c $($gD1[$c - 1])->$($gD1[$c])" } })
if (@($tD1.Half).Count -or @($tD2.Half).Count -or @($tD3.Half).Count -or $dfD.Count -or $stD.Count) { $u11 += "d : a la mediane $(@($tD1.Half).Count) / $(@($tD2.Half).Count) / $(@($tD3.Half).Count) ; ecarts $(Get-List $dfD 3) ; marches $(Get-List $stD 3)" }
Chk 'U11' ($u11.Count -eq 0) "revue de la rc4 : mediane sur c0-79 ($(Format-UiNum $tA11.HalfNs '0.0') ns, profils arretes a c60, poursuivis, 84 cylindres) ; courbe croisee nulle puis faible : c9 $($gB[9]) ns, c10 $($gB[10]) ns ; X = Sp + 5 : aucun cylindre sous D, cylindres tenus $(Format-CylList ([int[]]@($tCc.HalfHeld))) ; D de forme libre qui croise Sp, facteur sous 1 : regle unique ; ecarts : $(Get-List $u11)"
# U12 (12.13 rc4, rc5) : hausse reportee pour un tiers selon le cylindre, pour deux tiers a sa mediane (X + mediane +
# (h - mediane) / 3), courbe propre x k (base = Sp), valeurs calculees ici (a 0,5 ns pres : arrondi) :
#  a) Sp = 4 + 2c, X = 20 + 2c, k 1,5 : regle unique 26 + 3c, hausse 6 + c, mediane 45,5 ns : (157 + 7c) / 3 ; ajout
#     au plus 0,5 X : 36 + 4c de c0 a c9 (tenus) ; plancher D = 6 + 3c (X > Sp) de c70 a c79 (tenus) ; journal :
#     cylindres a la mediane et cylindres tenus ;
#  b) meme Sp et X, k 2 : regle unique 32 + 4c, hausse 12 + 2c, mediane 91 ns : (254 + 8c) / 3 ; 42 + 5c de c0 a c18
#     (plafond), D = 8 + 4c de c58 a c79 (plancher) : 41 tenus ;
#  c) Sp = 40 + 2c, X = 20 + c (X < Sp), k 1,5 : rapport seul 1,5 X, hausse 10 + 0,5c, mediane 29,75 ns :
#     (259 + 7c) / 6 de c4 a c39, 40 + 2c de c0 a c3 (plafond), pas de baisse sous 1,5 X ensuite (c40 a c79 tenus) ;
#  d) k 0,5 : baisse, rien a la mediane ; sans base (U2, U8) : regle unique seule
$u12 = @()
$sp12 = Build-CurveProfile ([int[]]@(for ($c = 0; $c -lt 80; $c++) { 4 + 2 * $c })); $x12 = Build-CurveProfile ([int[]]@(for ($c = 0; $c -lt 80; $c++) { 20 + 2 * $c }))
$spL = Build-CurveProfile ([int[]]@(for ($c = 0; $c -lt 80; $c++) { 40 + 2 * $c })); $xL = Build-CurveProfile ([int[]]@(for ($c = 0; $c -lt 80; $c++) { 20 + $c }))
foreach ($q in @(@('a', $sp12, $x12, 1.5, { param($c) if ($c -le 9) { 36 + 4 * $c } elseif ($c -le 69) { (157 + 7 * $c) / 3 } else { 6 + 3 * $c } }, ((@(0..9) + @(70..79)) -join ','), 45.5),
                 @('b', $sp12, $x12, 2.0, { param($c) if ($c -le 18) { 42 + 5 * $c } elseif ($c -le 57) { (254 + 8 * $c) / 3 } else { 8 + 4 * $c } }, ((@(0..18) + @(58..79)) -join ','), 91.0),
                 @('c', $spL, $xL, 1.5, { param($c) if ($c -le 3) { 40 + 2 * $c } elseif ($c -le 39) { (259 + 7 * $c) / 6 } else { 30 + 1.5 * $c } }, ((@(0..3) + @(40..79)) -join ','), 29.75))) {
    $tq = Get-TargetTransferSpec (ConvertTo-ScaledSpec $q[1] $q[3] 1000) $q[1] $q[2] 0 1000 0 $q[1] $q[3] 1000; $gq = Get-FkVals $tq.Spec 80
    $bad = @(for ($c = 0; $c -lt 80; $c++) { if ([math]::Abs($gq[$c] - (& $q[4] $c)) -gt 0.5 + 1e-9) { "c$c $($gq[$c])" } })
    if ($bad.Count -or @($tq.Half).Count -ne 80 -or (@($tq.HalfHeld) -join ',') -ne $q[5] -or [math]::Abs([double]$tq.HalfNs - $q[6]) -gt 1e-9) { $u12 += "$($q[0]) : $(Get-List $bad 3) ; a la mediane $(@($tq.Half).Count) ($($tq.HalfNs) ns) ; tenus $(Format-CylList ([int[]]@($tq.HalfHeld)))" }
    if ($q[0] -eq 'a') { $s12 = (Get-TargetTransferSummary $tq).Text }
}
$t12d = Get-TargetTransferSpec (ConvertTo-ScaledSpec $sp12 0.5 1000) $sp12 $x12 0 1000 0 $sp12 0.5 1000
$cth12 = T 'c{0} : hausse demandée par la disquette reportée pour un tiers selon le cylindre, pour deux tiers au même niveau sur ces cylindres'
$w12 = ($cth12 -f '0-79') + ', ' + ($cthl -f (Format-CylList ([int[]]@(@(0..9) + @(70..79))))) + ')'
if (@($t12d.Half).Count -or -not ([string]$s12).EndsWith($w12, [System.StringComparison]::Ordinal) -or ([string]$s12).Contains((T 'c{0} : écart de la disquette à la courbe du lecteur reporté pour moitié en proportion, pour moitié en ns') -f '0-79')) { $u12 += "d / journal : baisse $(@($t12d.Half).Count) a la mediane ; « $s12 »" }
Chk 'U12' ($u12.Count -eq 0) "hausse reportee pour un tiers selon le cylindre, pour deux tiers a sa mediane (courbe propre x k) : k 1,5, k 2, X < Sp, valeurs calculees ici, plafond 0,5 X et plancher min(regle unique, D) ; baisse : rien ; journal (k 1,5) : « $s12 » ; ecarts : $(Get-List $u12)"
Chk 'U10' ($u10.Count -eq 0) "facteur de la disquette avant l arrondi au ns : sans base, D arrondi ; courbe propre x 0,83 : regle unique sur le facteur exact aux 80 cylindres, dont les 8 sous le seuil sans facteur repris (sans base : $nDiff cylindre(s) differents, $($far.Count) a plus de 0,5 ns de la valeur exacte) ; x 1,60 : regle unique puis hausse reportee pour un tiers selon le cylindre, deux tiers a sa mediane (45,45 ns, c0-5 tenus) ; base mesuree : valeur non arrondie, voisin repris sous le seuil ; base incoherente : D arrondi ; borne ; Sp nul ; ecarts : $(Get-List $u10)"
# U2b (R13, constat sur materiel ; 12.12 rc5, regle unique) : k = 0,65, Sp au bord sous 10 ns : le facteur de la
# disquette reste applique sous le seuil (part en rapport, facteur du cylindre 8), a mi-chemin de la part en ns
$sp2b = Build-CurveProfile ([int[]]@(for ($c = 0; $c -lt 80; $c++) { 2 + $c }))
$d2b = ConvertTo-ScaledSpec $sp2b 0.65 1000
$x2b = Build-CurveProfile ([int[]]@(for ($c = 0; $c -lt 80; $c++) { 44 + $c }))
$t2b = Get-TargetTransferSpec $d2b $sp2b $x2b 0 1000
$e2b = Get-FkExpect $d2b $sp2b $x2b 80 1000 $min
$g2b = Get-FkVals $t2b.Spec 80
$df2b = @(Get-FkDiff $g2b $e2b)
# Saut au seuil (c7 -> c8, Sp 9 -> 10) au plus celui de X x f a l arrondi pres ; valeurs sous le seuil : moyenne de X x f
# et de X + (D - Sp), a l arrondi pres
$f8 = (Get-FkVal $d2b 8) / 10.0
$lo = @(for ($c = 0; $c -lt 8; $c++) { $xv = 44 + $c; if ([math]::Abs($g2b[$c] - ($xv * $f8 + $xv + (Get-FkVal $d2b $c) - (2 + $c)) / 2) -gt 0.51) { "c$c $($g2b[$c])" } })
Chk 'U2b' ($df2b.Count -eq 0 -and $lo.Count -eq 0 -and [math]::Abs(($g2b[8] - $g2b[7]) - $f8) -le 1 -and $g2b[0] -eq 35) "k 0,65, Sp de 2 a 81 ns, X de 44 a 123 ns : cylindres 0 a 7 : moyenne de X x D(8)/Sp(8) ($f8) et de X + D - Sp, c0 $($g2b[0]) ns (26 ns en rapport seul, 43 ns en ns seul), c7 -> c8 $($g2b[7]) -> $($g2b[8]) ns ; ecarts : $(Get-List (@($df2b) + $lo))"
# U2c : D de forme libre (test rapide, mesure complete) : continuite au seuil, facteur du premier cylindre au-dessus ;
# creux interieur de Sp (c40-41 sous 10 ns : c40 -> c39, c41 -> c42) ;
# cylindre a egale distance (c60 seul sous le seuil : c61 repris) ; Sp partout sous le seuil (facteur moyen) ; Sp nul (ecart reporte)
$sp2c = Build-CurveProfile ([int[]]@(for ($c = 0; $c -lt 80; $c++) { if ($c -in 40, 41, 60) { 5 } elseif ($c -lt 6) { 3 + $c } else { 10 + $c } }))
$d2c = Build-CurveProfile ([int[]]@(for ($c = 0; $c -lt 80; $c++) { 20 + [int](15 * [math]::Sin($c / 7.0)) + $c }))
$x2c = Build-CurveProfile ([int[]]@(for ($c = 0; $c -lt 80; $c++) { 50 + 2 * $c }))
$t2c = Get-TargetTransferSpec $d2c $sp2c $x2c 0 1000
$e2c = Get-FkExpect $d2c $sp2c $x2c 80 1000 $min; $cap2c = @($script:FkMixed)
$df2c = @(Get-FkDiff (Get-FkVals $t2c.Spec 80) $e2c)
$bw2c = @(foreach ($c in 0, 5, 40, 41, 60) { "$c>$(if ($t2c.Borrow) { $t2c.Borrow[$c] })" }) -join ','
$t2d = Get-TargetTransferSpec '0=4:10=8' '0=3:10=6' '0=40:10=60' 0 1000
$e2d = Get-FkExpect '0=4:10=8' '0=3:10=6' '0=40:10=60' 11 1000 $min
$t2e = Get-TargetTransferSpec '0=5' '0=0' '0=30' 0 1000
$df2d = @(Get-FkDiff (Get-FkVals $t2d.Spec 11) $e2d)
Chk 'U2c' ($df2c.Count -eq 0 -and $bw2c -eq '0>6,5>6,40>39,41>42,60>61' -and $df2d.Count -eq 0 -and @($t2d.Pooled).Count -eq 11 -and @($t2e.Added).Count -eq 1 -and (Get-FkVal $t2e.Spec 0) -eq 35) "D de forme libre : $($df2c.Count) ecart(s) a la regle ecrite ici, cylindres repris $bw2c ; Sp partout sous 10 ns : facteur moyen $(Format-UiNum $t2d.PoolF '0.00') sur $(@($t2d.Pooled).Count) cylindres ; Sp nul : ecart reporte ($($t2e.Spec)) ; ecarts : $(Get-List (@($df2c) + $df2d))"
# U3 : borne et zero
# X porte a 200 ns a c0 : la moyenne de X x D/Sp (1 200 ns) et de X + (D - Sp) (450 ns) depasse la borne. Zero (12.12
# rc5) : D nul sous le seuil avec X < Sp (c0 : rapport seul, 0) ; D nul avec X > Sp (c5, X 80, Sp 40) : moyenne de 0 et
# de X - Sp, 20 ns (12.11 : 0)
$t3a = Get-TargetTransferSpec '0=300' '0=50' '0=200:10=450' 0 $cap
$t3b = Get-TargetTransferSpec '0=0:5=0' '0=5:5=40' '0=3:5=80' 0 $cap
# Relecture B1 : D au-dessus de la borne (mesure) : la courbe ecrite n est jamais ramenee sous D (X/Sp = 2 : 1000 -> D)
$t3c = Get-TargetTransferSpec '0=500:10=420' '0=50' '0=100:10=60' 0 $cap
Chk 'U3' ((Get-FkVal $t3a.Spec 0) -eq $cap -and (Get-FkVal $t3a.Spec 10) -eq 450 -and (Get-FkVal $t3b.Spec 0) -eq 0 -and (Get-FkVal $t3b.Spec 5) -eq 20 -and (Get-FkVal $t3c.Spec 0) -eq 500 -and (Get-FkVal $t3c.Spec 10) -eq 420) "borne max($cap ns, X, D) : moyenne des deux parts (825 ns) ramenee a $cap ns, X deja au-dessus gardee (450 ns), D deja au-dessus gardee (500 ns avec X/Sp = 2 ; 420 ns avec X/Sp = 1,2) ; zero : D nul sous le seuil avec X < Sp (c0) : 0 ; D nul avec X 80 > Sp 40 (c5) : 20 ns, moyenne de 0 et de X - Sp ($($t3a.Spec) ; $($t3b.Spec) ; $($t3c.Spec))"
# U4 : cylindres au-dela de la longueur d une courbe (prolongement par la derniere valeur)
$t4 = Get-TargetTransferSpec '0=22:5=33' '0=20:10=30' '0=40:50=60' 0 $cap
$t4b = Get-TargetTransferSpec '0=22:5=33' '0=20:10=30' '0=40:50=60' 84 $cap
$e4 = Get-FkExpect '0=22:5=33' '0=20:10=30' '0=40:50=60' 84 $cap $min
$df4 = @(Get-FkDiff (Get-FkVals $t4.Spec 84) $e4)
Chk 'U4' ($df4.Count -eq 0 -and @($t4.Values).Count -eq 51 -and @($t4b.Values).Count -eq 84 -and (Get-FkVal $t4.Spec 83) -eq [int][math]::Round((60 * 33 / 30.0 + 60 + 33 - 30) / 2)) "D de 6 entrees, Sp de 11, X de 51 cylindres : valeurs calculees jusqu a la derniere entree des trois (51 cylindres, 84 demandes), au-dela la derniere valeur (c83 : $(Get-FkVal $t4.Spec 83) ns) ; ecarts : $(Get-List $df4)"
# U5 : tete par tete (Get-TargetTransferPlan) : courbes propres et croisees par tete, facteur par tete ; courbe propre commune
$o0 = @{ Spec = '0=4:2=20:40=60' }; $o1 = @{ Spec = '0=8:2=30:40=90' }; $x0 = @{ Spec = '0=40:40=100' }; $x1 = @{ Spec = '0=50:40=140' }
$twU = @{ Src = 'A'; Tgt = '0'; Fam = 'std'; Own = @($o0, $o1); Curves = @($x0, $x1) }
$wfU = @{ Apply = $true; F0 = 1.2; F1 = 0.8; FMean = 1.0; Hard = $cap; SrcText = @{ 0 = 'k 1,20 mesuré sur cette disquette'; 1 = 'k 0,80 mesuré sur cette disquette' } }
$tdU = @{ P0 = $o0.Spec; P1 = $o1.Spec; Kind = @{ 0 = 'own'; 1 = 'own' } }
$pU = Get-TargetTransferPlan $twU $wfU $tdU $true
$e5a = Get-FkExpect (ConvertTo-ScaledSpec $o0.Spec 1.2 $cap) $o0.Spec $x0.Spec 84 $cap $min $o0.Spec 1.2 $cap
$e5b = Get-FkExpect (ConvertTo-ScaledSpec $o1.Spec 0.8 $cap) $o1.Spec $x1.Spec 84 $cap $min $o1.Spec 0.8 $cap
$twC = @{ Src = 'A'; Tgt = '0'; Fam = 'std'; Own = @($o0); Curves = @($x0, $x1) }
$pC = Get-TargetTransferPlan $twC @{ Apply = $false; Hard = $cap } @{ P0 = $o0.Spec; P1 = $o0.Spec; Kind = @{ 0 = 'own'; 1 = 'own' } } $true
$d5 = @(Get-FkDiff (Get-FkVals $pU.P0 84) $e5a) + @(Get-FkDiff (Get-FkVals $pU.P1 84) $e5b)
Chk 'U5' ($d5.Count -eq 0 -and $pC.P0 -ceq $x0.Spec -and $pC.P1 -ceq $x1.Spec) "ecriture lente : tete 0 = f(1,2 Sp0, Sp0, X0), tete 1 = f(0,8 Sp1, Sp1, X1) ; courbe propre commune, sans facteur : chaque tete recoit sa courbe croisee telle quelle ($($pC.P0) / $($pC.P1)) ; ecarts : $(Get-List $d5)"
# U6 : resume (facteur X/Sp sur les cylindres ou Sp >= 10 ns ; rc5, R13 : cylindres sous le seuil et cylindre repris,
# facteur moyen, ecart reporte)
$s6 = Get-TargetTransferSummary $t2
$r6 = @(for ($c = 3; $c -lt 80; $c++) { (20.0 + 2 * $c) / (4 + 2 * $c) })
$m6 = @($r6 | Sort-Object); $med6 = ($m6[38])
# 12.12 rc5 : cylindres ou la regle unique fait la moyenne des deux parts, en fin de parenthese (t2 : tous ; t2c : ceux
# de la regle ecrite ici ; t2d : tous ; t2e : aucun, l ecart y est deja reporte en ns)
$ctx = T 'c{0} : écart de la disquette à la courbe du lecteur reporté pour moitié en proportion, pour moitié en ns'
$w6 = ((T 'facteur de {0} à {1}, médiane {2}') -f (Format-UiNum $m6[0] '0.00'), (Format-UiNum $m6[-1] '0.00'), (Format-UiNum $med6 '0.00')) + ' (' + ((T 'c{0} sous {1} ns : facteur du cylindre c{2} repris') -f '0-2', '10', '3') + ', ' + ($ctx -f '0-79') + ')'
$s6c = (Get-TargetTransferSummary $t2c).Text; $s6d = (Get-TargetTransferSummary $t2d).Text; $s6e = (Get-TargetTransferSummary $t2e).Text
$u6Bad = @()
foreach ($p in @(@($s6c, ('c0-5 sous 10 ns : facteur du cylindre c6 repris, c40 sous 10 ns : facteur du cylindre c39 repris, c41 sous 10 ns : facteur du cylindre c42 repris, c60 sous 10 ns : facteur du cylindre c61 repris, ' + ($ctx -f (Format-CylList ([int[]]$cap2c))) + ')')),
                 @($s6d, ('aucun cylindre où le besoin propre atteint 10 ns (c0-10 sous 10 ns : facteur moyen de la disquette repris (' + (Format-UiNum $t2d.PoolF '0.00') + '), ' + ($ctx -f '0-10') + ')')),
                 @($s6e, 'aucun cylindre où le besoin propre atteint 10 ns (c0 sous 10 ns : écart reporté en ns)'))) { if (-not ([string]$p[0]).EndsWith($p[1], [System.StringComparison]::Ordinal)) { $u6Bad += $p[0] } }
Chk 'U6' ([math]::Abs($s6.Min - ($m6[0])) -lt 1e-9 -and [math]::Abs($s6.Max - ($m6[-1])) -lt 1e-9 -and [math]::Abs($s6.Med - $med6) -lt 1e-9 -and @($s6.Added).Count -eq 0 -and $s6.Text -ceq $w6 -and $u6Bad.Count -eq 0) "resume : $($s6.Text) ; creux, facteur moyen, Sp nul : $(Get-List $u6Bad)"
# U7 (relecture m2) : courbe propre du lecteur qui ecrit posterieure a la courbe croisee : note au journal, courbe ecrite inchangee
$noteD = (T 'courbe du lecteur {0} postérieure à la calibration croisée {0} → {1}') -f 'A', '0'
$tdD = @{ P0 = '0=20:40=60'; P1 = '0=20:40=60'; Kind = @{ 0 = 'own'; 1 = 'own' } }
$pD = @(foreach ($od in '03/11/2026 10:00', '01/11/2026 10:00') { Get-TargetTransferPlan @{ Src = 'A'; Tgt = '0'; Fam = 'std'; Own = @(@{ Spec = '0=20:40=60'; Date = $od }); Curves = @(@{ Spec = '0=40:40=100'; Date = '02/11/2026 10:00' }) } @{ Apply = $false; Hard = $cap } $tdD $false })
Chk 'U7' ($pD[0].Line.Contains($noteD) -and -not $pD[1].Line.Contains($noteD) -and $pD[0].P0 -ceq $pD[1].P0) "courbe propre de A du 03/11 apres la courbe croisee du 02/11 : « $noteD » au journal ; du 01/11 : aucune note ; courbe ecrite identique ($($pD[0].P0))"
# X1 (12.11 rc4, R10) : Excess, par cylindre, courbe ecrite - D : facteur uniforme, borne, zero, D au-dessus de la borne,
# courbes de longueurs differentes, D = Sp (exces = X - Sp) ; meme longueur que Values
$x1Bad = @()
foreach ($p in @(@('facteur 1,5', $t2, $d2), @('borne', $t3a, '0=300'), @('zero', $t3b, '0=0:5=0'), @('D au-dessus de la borne', $t3c, '0=500:10=420'), @('longueurs', $t4b, '0=22:5=33'),
                 @('D = Sp', (Get-TargetTransferSpec '0=4:2=12:40=50:79=90' '0=4:2=12:40=50:79=90' '0=40:30=80:79=150' 0 $cap), '0=4:2=12:40=50:79=90'))) {
    $t = $p[1]; $ex = @($t.Excess); $vv = @($t.Values)
    if ($ex.Count -ne $vv.Count -or $ex.Count -eq 0) { $x1Bad += "$($p[0]) : $($ex.Count) exces pour $($vv.Count) valeurs"; continue }
    $df = @(for ($c = 0; $c -lt $vv.Count; $c++) { if ([int]$ex[$c] -ne [int]$vv[$c] - (Get-FkVal $p[2] $c)) { "c$c $($ex[$c])" } })
    if ($df.Count) { $x1Bad += "$($p[0]) : $(Get-List $df 3)" }
}
# Valeurs relevees sans erreur quand la source testee ne rend pas l exces (source d avant le lot : cas non conforme)
$x1n = @(@($t3b.Excess) | Where-Object { $_ -lt 0 }).Count
$x1v = @(foreach ($p in @(@($t2, 40), @($t3a, 0), @($t3c, 0))) { $ex = @($p[0].Excess); if ($ex.Count -gt $p[1]) { [int]$ex[$p[1]] } else { -9999 } })
Chk 'X1' ($x1Bad.Count -eq 0 -and $x1v[1] -eq ($cap - 300) -and $x1v[2] -eq 0 -and $x1n -eq 0 -and $x1v[0] -eq ([int]$t2.Values[40] - (6 + 3 * 40))) "exces par cylindre = courbe ecrite - D, six jeux (facteur 1,5 a c40 : $($t2.Values[40]) - $(6 + 3 * 40) = $($x1v[0]) ns ; borne : $cap - 300 = $($x1v[1]) ns ; D au-dessus de la borne : $($x1v[2]) ns) ; ecarts : $(Get-List $x1Bad)"

# =====================================================================================================================
'--- A : ecriture « meme lecteur » inchangee (62b8ce2)'
$aBad = @(); $aPrint = @()
foreach ($sc in $scA) {
    $r = $cur[$sc.Id]; $p = Get-FkPrint $r; $aPrint += "$($sc.Id) = '$p'"
    if ($Before) {
        $o = $res['avant'][$sc.Id]
        if ((@($o.Trace) -join "`n") -cne (@($r.Trace) -join "`n")) { $aBad += "$($sc.Id) commandes" }
        if ((@($o.Log) -join "`n") -cne (@($r.Log) -join "`n")) { $aBad += "$($sc.Id) journal" }
    } elseif ($p -ne $fkRef[$sc.Id]) { $aBad += "$($sc.Id) : $p, attendu $($fkRef[$sc.Id])" }
    if (@($r.Trace | Where-Object { $_ -like 'ERREUR*' }).Count) { $aBad += "$($sc.Id) : $(@($r.Trace | Where-Object { $_ -like 'ERREUR*' })[0])" }
}
$aMeas = @(foreach ($id in 'A1', 'A2', 'A3', 'A5', 'A6') { @($cur[$id].Trace | Where-Object { $_ -match '^(calibration rapide|mesure complete|mesure sur l image)' }).Count })
"  empreintes A (source testee) : $($aPrint -join '; ')"
Chk 'A1' ($aBad.Count -eq 0 -and @($aMeas | Where-Object { $_ -ne 1 }).Count -eq 0 -and $cur['A1'].W.Count -eq 2 -and $cur['A5'].W.Count -eq 1) "$($scA.Count) scenarios du meme lecteur (mesure sur l image, test rapide, mesure complete, facteur de marque, ecriture rapide, Bibliotheque), mesures simulees jusqu a l ecriture : commandes gw, demandes et journal identiques a ceux de 62b8ce2 ($(if ($Before) { 'ligne a ligne' } else { 'empreintes' })) ; ecarts : $(Get-List $aBad)"

'--- B : lecteur cible sans mesure'
$bBad = @(); $bPrint = @()
foreach ($sc in $scB) {
    $r = $cur[$sc.Id]; $p = Get-FkPrint $r -TOnly; $bPrint += "$($sc.Id) = '$p'"
    if ($Before) { if ((@($res['avant'][$sc.Id].Trace) -join "`n") -cne (@($r.Trace) -join "`n")) { $bBad += "$($sc.Id) commandes" } }
    elseif ($p -ne $fkRef[$sc.Id]) { $bBad += "$($sc.Id) : $p, attendu $($fkRef[$sc.Id])" }
}
"  empreintes B (source testee) : $($bPrint -join '; ')"
$xs = @{ 0 = [string]$script:DriveCurves['A>0|std_h0'].Spec; 1 = [string]$script:DriveCurves['A>0|std_h1'].Spec; 'r' = [string]$script:DriveCurves['A>0|std'].Spec }
$b1 = $cur['B1']; $b2 = $cur['B2']; $b3 = $cur['B3']
$bX = ($b1.W[0] -ceq $xs[0] -and $b1.W[1] -ceq $xs[1] -and $b2.W['r'] -ceq $xs['r'] -and $b3.W[0] -ceq $xs[0] -and $b3.W[1] -ceq $xs[1] -and $cur['B4'].W[0] -ceq $xs[0])
Chk 'B1' ($bBad.Count -eq 0 -and $bX) "lecteur cible sans mesure, facteur 1 (ecriture lente, rapide, Bibliotheque) et sans courbe propre de A : memes commandes gw qu en 62b8ce2, courbe croisee transmise a la chaine pres ; ecarts : $(Get-List $bBad)"
$l3 = @($b3.Log | Where-Object { $_ -like 'Écriture pour le lecteur cible 0*' })
Chk 'B2' (@($b3.Trace | Where-Object { $_ -match '^(calibration rapide|mesure complete|mesure sur l image)' }).Count -eq 0 -and $l3.Count -eq 1 -and $l3[0] -like '*, facteur 1,00 ; pas de courbe propre du lecteur A pour cette famille : courbe croisée telle quelle.' -and @($b3.Log | Where-Object { $_ -like "Mesure de la disquette avant l'écriture non faite : écriture pour le lecteur cible 0, sans courbe propre du lecteur A*" }).Count -eq 1) "sans courbe propre de A, mesure demandee : aucune mesure, courbe croisee telle quelle, deux lignes qui en donnent la raison"

'--- G : garde (12.11 rc2.1) : courbes chargees qui ne sont pas les courbes propres du lecteur qui ecrit'
# Courbe croisee telle quelle (commandes du scenario B3, rc1), aucune mesure, ligne de journal, case, ligne et infobulle
# qui le disent ; G3 : courbes chargees accordees, decision de la rc2 inchangee (mesure, facteur par cylindre)
$gWhy = 'les courbes chargées ne sont pas celles du lecteur A pour cette famille'
$gBad = @()
foreach ($g in @('G1', 'G2')) {
    $r = $cur[$g]
    if (-not ($r.Tw.Applies -and -not $r.Tw.Xfer -and [string]$r.Tw.ViewWhy -ceq $gWhy)) { $gBad += "$g decision Applies $($r.Tw.Applies) Xfer $($r.Tw.Xfer) « $($r.Tw.ViewWhy) »" }
    $pg = Get-FkPrint $r -TOnly
    if ($pg -ne $fkRef['B3'] -or $r.W[0] -cne $xs[0] -or $r.W[1] -cne $xs[1]) { $gBad += "$g commandes $pg (attendu $($fkRef['B3']), courbes croisees transmises telles quelles)" }
    if (@($r.Trace | Where-Object { $_ -match '^(calibration rapide|mesure complete|mesure sur l image)' }).Count -ne 0) { $gBad += "$g mesure faite" }
    $gl = @($r.Log | Where-Object { $_ -like "Écriture pour le lecteur cible 0 : *, facteur 1,00 ; $gWhy : courbe croisée telle quelle, sans le facteur par cylindre." })
    $gm = @($r.Log | Where-Object { $_ -ceq "Mesure de la disquette avant l'écriture non faite : écriture pour le lecteur cible 0 ($gWhy). Écriture avec la courbe croisée telle quelle." })
    $gx = @($r.Log | Where-Object { $_ -like '*facteur par cylindre de la calibration croisée A → 0 (*' -or $_ -like '*pas de courbe propre*' })
    if ($gl.Count -ne 1 -or $gm.Count -ne 1 -or $gx.Count -ne 0) { $gBad += "$g journal : ligne de l ecriture $($gl.Count), mesure non faite $($gm.Count), formule ou autre raison $($gx.Count)" }
    $segs = @($r.Plan.Segs | ForEach-Object { [string]$_.T })
    # Relecture rc2.1 : ecriture lente avec courbes croisees par tete (B3) : « courbes croisees ... par tete (...) telles
    # quelles » (accord) ; sinon « courbe croisee ... telle quelle »
    $gAgr = if ($r.Slow) { "pour le lecteur cible 0 : courbes croisées A → 0 par tête (*) telles quelles, sans le facteur par cylindre ($gWhy)" } else { "pour le lecteur cible 0 : courbe croisée A → 0 (*) telle quelle, sans le facteur par cylindre ($gWhy)" }
    $sg = @($r.Plan.Segs | Where-Object { [string]$_.T -clike $gAgr -and $_.Crit })
    if ($sg.Count -ne 1 -or $segs -notcontains 'sans mesure de la disquette (lecteur cible 0)' -or @($segs | Where-Object { $_ -like '*× facteur par cylindre*' }).Count -ne 0) { $gBad += "$g ligne : $($segs -join ' ; ')" }
    if ($r.Chk.Enabled -or $r.Chk.Tip -cne "Mesure de la disquette non disponible pour le lecteur cible 0 : $gWhy. L'image est écrite avec la courbe croisée telle quelle, sans le facteur par cylindre.") { $gBad += "$g case active $($r.Chk.Enabled), infobulle « $($r.Chk.Tip) »" }
}
$g3 = $cur['G3']
if (-not ($g3.Tw.Xfer -and -not $g3.Tw.ViewWhy) -or @($g3.Trace | Where-Object { $_ -match '^mesure sur l image' }).Count -ne 1 -or @($g3.Log | Where-Object { $_ -like 'Écriture pour le lecteur cible 0 : courbe de cette disquette (lecteur A, *' }).Count -ne 1) { $gBad += "G3 Xfer $($g3.Tw.Xfer), « $($g3.Tw.ViewWhy) »" }
Chk 'G1' ($gBad.Count -eq 0) "courbes propres de A au magasin, courbes chargees vides (G1) ou d un autre lecteur aux memes valeurs (G2) : aucune formule, courbe croisee telle quelle (commandes de B3), journal, ligne, case et infobulle qui le disent ; accordees (G3) : mesure et facteur par cylindre ; ecarts : $(Get-List $gBad)"

'--- C : lecteur cible avec mesure : formule de la specification, tete par tete, cylindre par cylindre'
$own = @{ 0 = [string]$script:DriveCurves['A|std_h0'].Spec; 1 = [string]$script:DriveCurves['A|std_h1'].Spec; 'r' = [string]$script:DriveCurves['A|std'].Spec }
$cBad = @(); $cInfo = @()
# 12.12 : scenarios ou un facteur met a l echelle la courbe propre (mesure sur l image k 1,10 / 0,95 par tete, facteur de
# marque 1,25) : base et facteur donnes a la regle ; les autres (profil mesure sur cette disquette, sans facteur) : D seul
$fkF = @{ A1 = @{ 0 = 1.10; 1 = 0.95 }; A6 = @{ 0 = 1.10; 1 = 0.95 }; A4 = @{ 0 = 1.25; 1 = 1.25 } }
foreach ($sc in $scA) {
    $cid = 'C' + $sc.Id.Substring(1); $a = $cur[$sc.Id]; $c = $cur[$cid]
    $keys = @($a.W.Keys)
    if ($keys.Count -eq 0 -or @($c.W.Keys).Count -ne $keys.Count) { $cBad += "$cid : tetes ecrites $(@($c.W.Keys) -join ',') / meme lecteur $($keys -join ',')"; continue }
    foreach ($k in $keys) {
        $e = if ($fkF.ContainsKey($sc.Id) -and $null -ne $fkF[$sc.Id][$k]) { Get-FkExpect ([string]$a.W[$k]) $own[$k] $xs[$k] 84 $cap $min $own[$k] ([double]$fkF[$sc.Id][$k]) $cap } else { Get-FkExpect ([string]$a.W[$k]) $own[$k] $xs[$k] 84 $cap $min }
        $df = @(Get-FkDiff (Get-FkVals ([string]$c.W[$k]) 84) $e)
        if ($df.Count) { $cBad += "$cid tete $k : $(Get-List $df 3)" }
        $nAt = @(for ($cy = 0; $cy -lt 84; $cy++) { if ($e[$cy] -eq [math]::Max($cap, [math]::Max((Get-FkVal $xs[$k] $cy), (Get-FkVal $a.W[$k] $cy))) -and $e[$cy] -ne (Get-FkVal $xs[$k] $cy)) { $cy } }).Count
        $cInfo += "$cid/$k : D $(Get-FkVal $a.W[$k] 40) ns a c40 -> $(Get-FkVal $c.W[$k] 40) ns (X $(Get-FkVal $xs[$k] 40), Sp $(Get-FkVal $own[$k] 40))$(if ($nAt) { ", $nAt cyl. a la borne" })"
    }
    if ((@($a.W.Values) -join '|') -ceq (@($c.W.Values) -join '|')) { $cBad += "$cid : meme courbe que le meme lecteur" }
}
"  $($cInfo -join ' ; ')"
$cMeas = @(foreach ($sc in $scA) { $cid = 'C' + $sc.Id.Substring(1); "$cid=" + (@($cur[$cid].Trace | Where-Object { $_ -match '^(calibration rapide|mesure complete|mesure sur l image)' }) -join '+') })
Chk 'C1' ($cBad.Count -eq 0) "$($scA.Count) ecritures pour le lecteur cible 0 (mesure sur l image k 1,10/0,95, test rapide niveau et forme, mesure complete jusqu a +400 ns, facteur de marque 1,25, ecriture rapide, Bibliotheque) : par tete et par cylindre (0 a 83), X x D / Sp (Sp >= 10 ns) ou X + D - Sp, arrondi, borne 0..max($cap ns, X, D), D = courbe ecrite par le meme lecteur dans le scenario A ; ecarts : $(Get-List $cBad)"
Chk 'C2' (@($cMeas | Where-Object { $_ -notmatch '=(calibration rapide|mesure complete|mesure sur l image)' -and $_ -notlike 'C4=*' }).Count -eq 0 -and $cMeas[3] -eq 'C4=') "mesures faites comme pour le meme lecteur : $($cMeas -join ' ; ')"
$c3 = $cur['C3']; $a3 = $cur['A3']
# Relecture B1 (contre-essai CT1) : D au-dessus de la borne aux cylindres 70 a 79 ; borne max($cap, X, D) ; la ou X > Sp
# (le lecteur cible demande plus que le lecteur qui ecrit), jamais ecrit sous la courbe du meme lecteur (scenario A3)
$b3 = @(for ($cy = 0; $cy -lt 84; $cy++) { [math]::Max($cap, [math]::Max((Get-FkVal $xs[0] $cy), (Get-FkVal $a3.W[0] $cy))) })
$nb = @(for ($cy = 0; $cy -lt 84; $cy++) { if ((Get-FkVal $c3.W[0] $cy) -eq $b3[$cy]) { $cy } }).Count
$no = @(for ($cy = 0; $cy -lt 84; $cy++) { if ((Get-FkVal $c3.W[0] $cy) -gt $b3[$cy]) { $cy } }).Count
$un = @(for ($cy = 0; $cy -lt 84; $cy++) { if ((Get-FkVal $xs[0] $cy) -gt (Get-FkVal $own[0] $cy) -and (Get-FkVal $c3.W[0] $cy) -lt (Get-FkVal $a3.W[0] $cy)) { "c$cy" } })
$hi = @(for ($cy = 70; $cy -lt 80; $cy++) { if ((Get-FkVal $a3.W[0] $cy) -gt $cap) { $cy } }).Count
Chk 'C3' ($hi -eq 10 -and $nb -gt 0 -and $no -eq 0 -and $un.Count -eq 0) "mesure complete au-dela de la borne (+400 ns aux cylindres 70 a 79, tete 0 : $hi cylindre(s) de D au-dessus de $cap ns) : $nb cylindre(s) a la borne max($cap ns, X, D), aucun au-dessus ; X > Sp : aucun cylindre ecrit sous la courbe du meme lecteur (c70 : D $(Get-FkVal $a3.W[0] 70) ns -> $(Get-FkVal $c3.W[0] 70) ns) ; ecarts : $(Get-List $un)"

'--- R : ecriture de la restauration pour un lecteur cible'
# Relecture B2 (contre-essai CT2) : Start-PresetWrite 'slow' -NoCalib (appel de Start-RestoreWrite), facteur de marque 1,25 :
# D = ConvertTo-ScaledSpec(Sp, 1,25), courbe ecrite = formule (D, Sp, X) tete par tete ; aucune mesure ; journal qui le dit
$r1 = $cur['R1']; $rBad = @()
foreach ($h in 0, 1) {
    $e = Get-FkExpect (ConvertTo-ScaledSpec $own[$h] 1.25 $cap) $own[$h] $xs[$h] 84 $cap $min $own[$h] 1.25 $cap
    if (-not $r1.W.ContainsKey($h)) { $rBad += "tete $h non ecrite"; continue }
    $df = @(Get-FkDiff (Get-FkVals ([string]$r1.W[$h]) 84) $e)
    if ($df.Count) { $rBad += "tete $h : $(Get-List $df 3)" }
}
$rMeas = @($r1.Trace | Where-Object { $_ -match '^(calibration rapide|mesure complete|mesure sur l image|calibration complete)' -or $_ -like 'ERREUR*' })
$rLog = @($r1.Log | Where-Object { $_.StartsWith('Écriture pour le lecteur cible 0 : courbe de cette disquette (lecteur A, tête 0 : courbe du lecteur × 1,25', [System.StringComparison]::Ordinal) -and $_.Contains('tête 1 : courbe du lecteur × 1,25') })
Chk 'R1' ($rBad.Count -eq 0 -and $rMeas.Count -eq 0 -and $rLog.Count -eq 1) "restauration pour le lecteur cible 0 (Start-PresetWrite 'slow' -NoCalib), facteur de marque 1,25 : par tete et par cylindre, formule appliquee a 1,25 x Sp (c40 tete 0 : X $(Get-FkVal $xs[0] 40) ns -> $(Get-FkVal $r1.W[0] 40) ns) ; aucune mesure ($(Get-List $rMeas)) ; ligne de journal du facteur de marque et du facteur par cylindre : $($rLog.Count) ; ecarts : $(Get-List $rBad)"

'--- X : exces de precompensation memorise avec le controle apres ecriture (12.11 rc4, R10)'
# X2 : vraie Start-ImageWrite : Rep.AsymExcess, par tete, = courbe ecrite pour le lecteur cible - courbe que le meme
# lecteur ecrit dans le scenario A correspondant (D), cylindres 0 a 83 (au-dela du tableau : sa derniere valeur) ;
# ecriture rapide : la meme courbe pour les deux tetes
function Get-FkExcessDiff($rep, $h, [string]$wSpec, [string]$dSpec) {
    # Ecarts un par un dans le pipeline (l appelant les recueille par @()), comme Get-FkDiff
    if (-not $rep -or -not $rep.AsymExcess -or $null -eq $rep.AsymExcess[[int]$h]) { "tete $h : aucun exces memorise"; return }
    $ex = @($rep.AsymExcess[[int]$h])
    for ($cy = 0; $cy -lt 84; $cy++) { $got = [int]$ex[[math]::Min($cy, $ex.Count - 1)]; $want = (Get-FkVal $wSpec $cy) - (Get-FkVal $dSpec $cy); if ($got -ne $want) { "tete $h c$cy $got/$want" } }
}
$x2Bad = @()
foreach ($sc in $scA) {
    $cid = 'C' + $sc.Id.Substring(1); $a = $cur[$sc.Id]; $c = $cur[$cid]
    foreach ($k in @($a.W.Keys)) {
        foreach ($h in $(if ("$k" -eq 'r') { @(0, 1) } else { @([int]$k) })) {
            $df = @(Get-FkExcessDiff $c.Rep $h ([string]$c.W[$k]) ([string]$a.W[$k]))
            if ($df.Count) { $x2Bad += "$cid : $(Get-List $df 3)" }
        }
    }
    if ([string]$c.Rep.Target -cne '0' -or [string]$c.Rep.TargetSrc -cne 'A') { $x2Bad += "$cid : lecteurs du controle « $($c.Rep.TargetSrc) » -> « $($c.Rep.Target) »" }
    if ($a.Rep -and $a.Rep.ContainsKey('AsymExcess')) { $x2Bad += "$($sc.Id) : exces memorise pour le meme lecteur" }
}
foreach ($h in 0, 1) {
    $df = @(Get-FkExcessDiff $cur['R1'].Rep $h ([string]$cur['R1'].W[$h]) (ConvertTo-ScaledSpec $own[$h] 1.25 $cap)); if ($df.Count) { $x2Bad += "R1 : $(Get-List $df 3)" }
    $df = @(Get-FkExcessDiff $cur['B1'].Rep $h ([string]$cur['B1'].W[$h]) $own[$h]); if ($df.Count) { $x2Bad += "B1 : $(Get-List $df 3)" }
}
foreach ($id in 'B3', 'G1', 'G2') { $rp = $cur[$id].Rep; if (-not $rp -or [string]$rp.Target -cne '0' -or $rp.ContainsKey('AsymExcess')) { $x2Bad += "$id : controle absent ou exces memorise sans courbe D connue" } }
# Tableaux releves sans erreur quand la source testee ne memorise rien (source d avant le lot : cas non conforme)
function Get-FkExcess($r, [int]$h) { if ($r -and $r.Rep -and $r.Rep.AsymExcess -and $null -ne $r.Rep.AsymExcess[$h]) { return ,@($r.Rep.AsymExcess[$h]) }; return ,@() }
$exC1 = Get-FkExcess $cur['C1'] 0; $exC5a = Get-FkExcess $cur['C5'] 0; $exC5b = Get-FkExcess $cur['C5'] 1
Chk 'X2' ($x2Bad.Count -eq 0 -and $exC1.Count -ge 80 -and @($exC1 | Where-Object { $_ -gt 0 }).Count -gt 60 -and $exC5a.Count -ge 80 -and ($exC5a -join ',') -ceq ($exC5b -join ',')) "$($scA.Count) ecritures pour le lecteur cible 0, la restauration et l ecriture sans mesure (D = courbe propre) : exces memorise avec le controle = courbe ecrite - courbe du meme lecteur, par tete, cylindres 0 a 83 (C1 tete 0, c40 : $(if ($exC1.Count -gt 40) { $exC1[40] } else { 'absent' }) ns) ; ecriture rapide : une courbe pour les deux tetes ; meme lecteur (A1 a A6), sans courbe propre (B3), courbes chargees vides ou d un autre lecteur (G1, G2) : rien de memorise ; ecarts : $(Get-List $x2Bad)"
# X3 : hswap : la face 0 est ecrite par la tete 1 (profil et exces de la tete 1), la face 1 par la tete 0
$h0 = $cur['H0']; $h1 = $cur['H1']; $x3Bad = @()
foreach ($h in 0, 1) {
    $ph = 1 - $h
    if (-not $h1.W.ContainsKey($h) -or -not $h0.W.ContainsKey($h)) { $x3Bad += "face $h non ecrite"; continue }
    $e = Get-FkExpect (ConvertTo-ScaledSpec $own[$ph] 1.25 $cap) $own[$ph] $xs[$ph] 84 $cap $min $own[$ph] 1.25 $cap
    $df = @(Get-FkDiff (Get-FkVals ([string]$h1.W[$h]) 84) $e); if ($df.Count) { $x3Bad += "face $h, profil de la tete $ph : $(Get-List $df 3)" }
    $df = @(Get-FkExcessDiff $h1.Rep $h ([string]$h1.W[$h]) ([string]$h0.W[$h])); if ($df.Count) { $x3Bad += "face $h, exces : $(Get-List $df 3)" }
}
$exH0 = Get-FkExcess $h1 0; $exH1 = Get-FkExcess $h1 1; $exR1 = Get-FkExcess $cur['R1'] 1
$x3Swap = ($exH0.Count -ge 80 -and ($exH0 -join ',') -cne ($exH1 -join ',') -and ($exH0 -join ',') -ceq ($exR1 -join ','))
Chk 'X3' ($x3Bad.Count -eq 0 -and $x3Swap -and @($h1.Trace | Where-Object { $_ -like 'ERREUR*' }).Count -eq 0) "hswap dans le champ Pistes, facteur de marque 1,25 : chaque face recoit le profil et l exces de la tete qui l ecrit (face 0 : ceux de la tete 1 sans hswap ; c40 : $(if ($exH0.Count -gt 40) { $exH0[40] } else { 'absent' }) ns face 0, $(if ($exH1.Count -gt 40) { $exH1[40] } else { 'absent' }) ns face 1) ; ecarts : $(Get-List $x3Bad)"
# X4 (12.11 rc7, R16) : gain de l asymetrie attendue memorise avec le controle (Rep.AsymGain) : 2 x pente de la mesure sur
# l image qui precede (C1 : pentes fictives 0,815 et 0,765 transmises par WriteFactorNext), repli 1,7 sans pente (facteur de
# marque sans mesure par l asymetrie, calibration rapide, mesure complete) ; ligne de journal ; correction par zones decidee
# par Get-WriteZonePlan (Rep.ZoneFix ; case, controle, 2 passes au moins), segment de la ligne « Ce qui va se passer ».
# Relecture rc7 : borne de la courbe decalee sur une zone (Rep.ZoneHard) = borne de la courbe ecrite, famille standard,
# borne automatique (CalHardNsUser)
function Get-FkGain($r) { if ($r -and $r.Rep -and $r.Rep.AsymGain) { return ('{0}/{1}' -f ([double]$r.Rep.AsymGain[0]).ToString('0.00', [Globalization.CultureInfo]::InvariantCulture), ([double]$r.Rep.AsymGain[1]).ToString('0.00', [Globalization.CultureInfo]::InvariantCulture)) }; return '-' }
$gWant = @{ C1 = '1.63/1.53'; C2 = '1.70/1.70'; C3 = '1.70/1.70'; C4 = '1.70/1.70'; C5 = '1.70/1.70'; C6 = '1.63/1.53' }
$x4Bad = @(foreach ($id in @($gWant.Keys | Sort-Object)) { $gv = Get-FkGain $cur[$id]; if ($gv -cne $gWant[$id] -or $cur[$id].Rep.ZoneFix -ne $true -or $cur[$id].Rep.HeadFix -ne $true -or [int]$cur[$id].Rep.ZoneHard -ne [int]$script:CalHardNsUser -or [int]$script:CalHardNsUser -le 0) { "$id : gain $gv, correction par zones $([bool]$cur[$id].Rep.ZoneFix), d une tete entiere $($cur[$id].Rep.HeadFix), borne $($cur[$id].Rep.ZoneHard)" } })
foreach ($id in @($scA | ForEach-Object { $_.Id })) { if ($cur[$id].Rep -and ($cur[$id].Rep.ContainsKey('AsymGain') -or $cur[$id].Rep.ContainsKey('ZoneFix') -or $cur[$id].Rep.ContainsKey('ZoneHard') -or $cur[$id].Rep.ContainsKey('HeadFix') -or $cur[$id].Rep.ContainsKey('HeadSrc') -or $cur[$id].Rep.ContainsKey('HeadBy'))) { $x4Bad += "$id : gain ou correction (zones, tete entiere) pour le meme lecteur" } }
$gLine = "Contrôle après écriture : asymétrie attendue (piste de données) = g × excès de précompensation / cellule, réduite selon son contenu pour une piste presque vide ; tête 0 : g = 1,63, deux fois la pente mesurée sur l'image ; tête 1 : g = 1,53, deux fois la pente mesurée sur l'image."
$gLine4 = "Contrôle après écriture : asymétrie attendue (piste de données) = g × excès de précompensation / cellule, réduite selon son contenu pour une piste presque vide ; tête 0 : g = 1,70 par défaut, pente non mesurée ; tête 1 : g = 1,70 par défaut, pente non mesurée."
$x4l = (@($cur['C1'].Log) -ccontains $gLine -and @($cur['C4'].Log) -ccontains $gLine4)
$zSeg = "correction des zones écartées de l'attendu, d'après la relecture par le lecteur qui écrit"
# 12.13 : segment de cle 'zones' selon les deux corrections ; 12.13 rc3 (case cochee par defaut) : les deux (defaut, C1),
# tete entiere seule (case decochee, Z1), zones seules (reglage desactive, N1), aucun (reglage desactive et case
# decochee, Y1 ; sans facteur par cylindre, B3). 12.13 rc6 : « ou seulement par la marge »
$hSeg = "correction d'une tête écartée de l'attendu si son facteur n'a pas été mesuré ou seulement par la marge, d'après la relecture par le lecteur qui écrit"
$zhSeg = "correction des zones écartées de l'attendu, et d'une tête entière si son facteur n'a pas été mesuré ou seulement par la marge, d'après la relecture par le lecteur qui écrit"
function Get-FkZoneSegs($r) { return (@($r.Plan.Segs | Where-Object { [string]$_.K -ceq 'zones' } | ForEach-Object { [string]$_.T }) -join ' | ') }
$x4p = ((Get-FkZoneSegs $cur['C1']) -ceq $zhSeg -and (Get-FkZoneSegs $cur['Z1']) -ceq $hSeg -and (Get-FkZoneSegs $cur['Y1']) -ceq '' -and (Get-FkZoneSegs $cur['N1']) -ceq $zSeg -and @(1..6 | Where-Object { $cur["Z$_"].Rep.ZoneFix -isnot [bool] -or $cur["Z$_"].Rep.ZoneFix -or $cur["Z$_"].Rep.HeadFix -ne $true -or [int]$cur["Z$_"].Rep.ZoneHard -ne [int]$script:CalHardNsUser }).Count -eq 0 -and $cur['Y1'].Rep.ZoneFix -is [bool] -and -not $cur['Y1'].Rep.ZoneFix -and $cur['Y1'].Rep.HeadFix -is [bool] -and -not $cur['Y1'].Rep.HeadFix -and @(1..4 | Where-Object { $cur["N$_"].Rep.ZoneFix -ne $true -or $cur["N$_"].Rep.HeadFix -isnot [bool] -or $cur["N$_"].Rep.HeadFix }).Count -eq 0 -and $cur['B3'].Plan -and (Get-FkZoneSegs $cur['B3']) -ceq '')
$cpOk = @{ Post = $true; Blocker = $null }
$zKeep = $chkWZones.Checked
$chkWZones.Checked = $true; $zp = @((Get-WriteZonePlan $true $cpOk 2).On, (Get-WriteZonePlan $true $cpOk 1).On, (Get-WriteZonePlan $false $cpOk 3).On, (Get-WriteZonePlan $true @{ Post = $false; Blocker = $null } 3).On, (Get-WriteZonePlan $true @{ Post = $true; Blocker = 'secteurs durs' } 3).On)
$chkWZones.Checked = $false; $zp += @((Get-WriteZonePlan $true $cpOk 3).On, (Get-WriteZonePlan $true $cpOk 3).Asked)
$chkWZones.Checked = $zKeep
$x4z = (($zp | ForEach-Object { [int][bool]$_ }) -join '') -ceq '1000000'
# 12.13 : meme decision pour la correction d une tete entiere (Get-WriteHeadFixPlan), le reglage targetHeadFix a la place
# de la case ; reglage laisse desactive : la vraie Set-Defaults (Invoke-FkDefaults, plus bas) doit le remettre actif
Set-Setting 'targetHeadFix' $true; $hp = @((Get-WriteHeadFixPlan $true $cpOk 2).On, (Get-WriteHeadFixPlan $true $cpOk 1).On, (Get-WriteHeadFixPlan $false $cpOk 3).On, (Get-WriteHeadFixPlan $true @{ Post = $false; Blocker = $null } 3).On, (Get-WriteHeadFixPlan $true @{ Post = $true; Blocker = 'secteurs durs' } 3).On)
Set-Setting 'targetHeadFix' $false; $hp += @((Get-WriteHeadFixPlan $true $cpOk 3).On, (Get-WriteHeadFixPlan $true $cpOk 3).Asked)
$x4h = (($hp | ForEach-Object { [int][bool]$_ }) -join '') -ceq '1000000'
# 12.12 : case decochee par defaut ; 12.13 rc3 : cochee (vraie Set-Defaults, Invoke-FkDefaults)
$chkWZones.Checked = $false; Invoke-FkDefaults; $x4d = ([bool]$chkWZones.Checked); $x4hd = ((Get-Setting 'targetHeadFix') -is [bool] -and (Get-Setting 'targetHeadFix'))
Chk 'X4' ($x4Bad.Count -eq 0 -and $x4l -and $x4p -and $x4z -and $x4d -and $x4h -and $x4hd) "correction d une tete entiere active par defaut ($x4hd ; Get-WriteHeadFixPlan : $(($hp | ForEach-Object { [int][bool]$_ }) -join '')), aucune pour N1 a N4 (reglage desactive) ; case de la correction par zones cochee par defaut ($x4d) : correction demandee pour C1 a C6 et annoncee dans la ligne de C1, aucune pour Z1 a Z6 (case decochee) ; gain memorise par tete (vraie Start-ImageWrite) : C1 $(Get-FkGain $cur['C1']) (2 x pentes 0,815 et 0,765), C4 $(Get-FkGain $cur['C4']) (repli) ; aucun pour le meme lecteur ; ecarts : $(Get-List $x4Bad) ; ligne de journal du gain ($x4l) ; segment « correction des zones » de la ligne pour le lecteur cible seulement ($x4p) ; Get-WriteZonePlan : case cochee, 2 passes : oui ; 1 passe, sans facteur par cylindre, sans controle, controle non applicable, case decochee : non ($(($zp | ForEach-Object { [int][bool]$_ }) -join ''))"
# X5 (12.11, version finale) : conseil des zones qui couvrent presque toute une tete, decide au lancement par la vraie
# Start-ImageWrite (Rep.ZoneAdvice) : C1 facteur mesure sur l image (consigne 'mesure' : la mesure a precede) ; C2 Test rapide ;
# C3 mesure complete (case cochee, autre mesure que sur l image) ; C4 facteur de la marque, case decochee ; rien pour le
# meme lecteur
function Get-FkZoneAdv($r) { if ($r -and $r.Rep -and $r.Rep.ZoneAdvice) { $a = $r.Rep.ZoneAdvice; return "$($a.KSrc[0])/$($a.KSrc[1]) $($a.How)" }; return '-' }
# 12.12 : conseil decide seulement quand une correction est demandee. 12.13 : celle d une tete entiere l est par defaut
# (C1 a C4 : meme origine que Z1 a Z4, memorisee aussi par tete dans Rep.HeadSrc) ; aucun quand son reglage est desactive
# et la case des zones decochee (Y1). 12.13 rc3 : case des zones cochee par defaut, N1 a N4 (reglage de la tete desactive)
# demandent la correction des zones : meme conseil que C1 a C4
$x5Want = [ordered]@{ Z1 = 'mesure/mesure mesure'; Z2 = 'defaut/defaut quickslow'; Z3 = 'defaut/defaut mode'; Z4 = 'lecteur/lecteur slow'; C1 = 'mesure/mesure mesure'; C2 = 'defaut/defaut quickslow'; C3 = 'defaut/defaut mode'; C4 = 'lecteur/lecteur slow'; N1 = 'mesure/mesure mesure'; N2 = 'defaut/defaut quickslow'; N3 = 'defaut/defaut mode'; N4 = 'lecteur/lecteur slow'; Y1 = '-' }
$x5Bad = @(foreach ($id in @($x5Want.Keys)) { $v = Get-FkZoneAdv $cur[$id]; if ($v -cne $x5Want[$id]) { "$id : $v" } })
foreach ($id in @($x5Want.Keys)) { $hs = $cur[$id].Rep.HeadSrc; $hv = $(if ($null -ne $hs) { "$($hs[0])/$($hs[1])" } else { '-' }); if ($hv -cne ([string]$x5Want[$id]).Split(' ')[0]) { $x5Bad += "$id : origine par tete $hv" } }
# 12.13 rc6 : methode du facteur mesure par tete (Rep.HeadBy, KBy de Get-TargetZoneAdvice) : 'asym' pour C1, Z1, N1 (mesure
# sur l image par l asymetrie), vide pour une autre origine, aucune sans conseil (Y1), toujours egale a ZoneAdvice.KBy
$x5By = [ordered]@{ Z1 = 'asym/asym'; Z2 = '/'; Z3 = '/'; Z4 = '/'; C1 = 'asym/asym'; C2 = '/'; C3 = '/'; C4 = '/'; N1 = 'asym/asym'; N2 = '/'; N3 = '/'; N4 = '/'; Y1 = '-' }
foreach ($id in @($x5By.Keys)) {
    $hb = $cur[$id].Rep.HeadBy; $bv = $(if ($null -ne $hb) { "$($hb[0])/$($hb[1])" } else { '-' })
    $ab = $(if ($cur[$id].Rep.ZoneAdvice -and $null -ne $cur[$id].Rep.ZoneAdvice.KBy) { "$($cur[$id].Rep.ZoneAdvice.KBy[0])/$($cur[$id].Rep.ZoneAdvice.KBy[1])" } else { '-' })
    if ($bv -cne $x5By[$id] -or $ab -cne $bv) { $x5Bad += "$id : methode par tete $bv (conseil $ab)" }
}
# 12.15 rc3 (P5) : valeur du facteur par tete relue memorisee avec le controle (Rep.HeadK) : celle que cite la ligne de
# l ecriture pour le lecteur cible (k mesure sur l image, repris de l autre tete ou de la marque) ; aucune pour le meme lecteur
$x5K = @{}; $frK = [System.Globalization.CultureInfo]::GetCultureInfo('fr-FR')
foreach ($id in 'C1', 'C4', 'T1', 'M1') {
    $lk = @($cur[$id].Log | Where-Object { $_.StartsWith('Écriture pour le lecteur cible 0 : courbe de cette disquette', [System.StringComparison]::Ordinal) })
    $kw = @([regex]::Matches([string]$lk[0], '\(k (\d+(?:,\d+)?) ') | ForEach-Object { $_.Groups[1].Value }) -join '/'
    $hk = $cur[$id].Rep.HeadK; $x5K[$id] = $(if ($hk) { @(foreach ($h in 0, 1) { ([double]$hk[$h]).ToString('0.00', $frK) }) -join '/' } else { '-' })
    if ($kw -notmatch '/' -or $x5K[$id] -cne $kw) { $x5Bad += "$id : facteur par tete $($x5K[$id]), ligne $kw" }
}
foreach ($id in @($scA | ForEach-Object { $_.Id })) { if ($cur[$id].Rep -and $cur[$id].Rep.ContainsKey('HeadK')) { $x5Bad += "$id : facteur par tete pour le meme lecteur" } }
foreach ($id in @($scA | ForEach-Object { $_.Id })) { if ($cur[$id].Rep -and $cur[$id].Rep.ContainsKey('ZoneAdvice')) { $x5Bad += "$id : conseil des zones pour le meme lecteur" } }
# X7 (12.13) : facteur d une tete repris de l autre tete de la meme disquette (origine 'tete', Get-ContentOtherHead) : ligne
# de l ecriture pour le lecteur cible, origine par tete memorisee (ni 'mesure', ni memoire de la marque : la correction
# d une tete entiere reste possible), gain de l asymetrie attendue de la tete 0 d apres la pente de la tete 1
$t1 = $cur['T1']; $t1Line = @($t1.Log | Where-Object { $_.StartsWith('Écriture pour le lecteur cible 0 : courbe de cette disquette', [System.StringComparison]::Ordinal) })
$t1Want = 'tête 0 : courbe du lecteur × 1,86 (k 1,86 repris de la tête 1, mesurée sur cette disquette), tête 1 : courbe du lecteur × 1,72 (k 1,72 mesuré sur cette disquette)'
$t1Src = $(if ($t1.Rep -and $t1.Rep.HeadSrc) { "$($t1.Rep.HeadSrc[0])/$($t1.Rep.HeadSrc[1])" } else { '-' })
Chk 'X7' ($t1Line.Count -eq 1 -and $t1Line[0].Contains($t1Want) -and $t1Src -ceq 'tete/mesure' -and (Get-FkGain $t1) -ceq '1.53/1.53' -and $t1.Rep.HeadFix -eq $true -and @($t1.Trace | Where-Object { $_ -like 'ERREUR*' }).Count -eq 0) "mesure qui ne determine que la tete 1 : ligne de l ecriture ($($t1Line.Count) : $(if ($t1Line.Count) { $t1Line[0].Contains($t1Want) })), origine par tete $t1Src, gain $(Get-FkGain $t1) (2 x pente 0,765 de la tete 1 pour les deux tetes)"
# X8 (12.13) : disquette a faible reponse : la mesure sur l image n a pas determine le facteur (k 1 par defaut) mais a garde
# la pente de cette disquette (0,23 et 0,26 x 2/cellule) : gain de l asymetrie attendue 2 x cette pente, pas le repli 1,7
$w1 = $cur['W1']
$w1Src = $(if ($w1.Rep -and $w1.Rep.HeadSrc) { "$($w1.Rep.HeadSrc[0])/$($w1.Rep.HeadSrc[1])" } else { '-' })
$w1Line = "Contrôle après écriture : asymétrie attendue (piste de données) = g × excès de précompensation / cellule, réduite selon son contenu pour une piste presque vide ; tête 0 : g = 0,46, deux fois la pente mesurée sur l'image ; tête 1 : g = 0,52, deux fois la pente mesurée sur l'image."
Chk 'X8' ((Get-FkGain $w1) -ceq '0.46/0.52' -and $w1Src -ceq 'defaut/defaut' -and @($w1.Log) -ccontains $w1Line -and (Get-FkGain $cur['C4']) -ceq '1.70/1.70' -and @($w1.Trace | Where-Object { $_ -like 'ERREUR*' }).Count -eq 0) "facteur non determine, pentes de la disquette 0,23 et 0,26 : gain $(Get-FkGain $w1) (origine $w1Src), ligne du journal $(@($w1.Log) -ccontains $w1Line) ; sans mesure (C4) : repli $(Get-FkGain $cur['C4'])"
# X9 (12.13 rc6) : tete 0 dont le facteur n a ete mesure que par la marge (methode 'marge' transmise par WriteFactorNext,
# vraie Get-WriteFactorPlan puis vraie Get-TargetZoneAdvice) : origine 'mesure' et methode 'marge' memorisees pour elle
# (Rep.HeadSrc, Rep.HeadBy : la correction d une tete entiere lui reste possible, Get-WriteHeadZones), 'asym' pour la tete 1 ;
# correction d une tete entiere demandee ; gain de la tete 0 : repli de 1,70 (aucune pente transmise pour elle, comme
# Complete-ContentMeasure quand la pente de cette tete n est pas gardee), celui de la tete 1 d apres sa pente
$m1 = $cur['M1']
$m1Src = $(if ($m1.Rep -and $m1.Rep.HeadSrc) { "$($m1.Rep.HeadSrc[0])/$($m1.Rep.HeadSrc[1])" } else { '-' })
$m1By = $(if ($m1.Rep -and $m1.Rep.HeadBy) { "$($m1.Rep.HeadBy[0])/$($m1.Rep.HeadBy[1])" } else { '-' })
$m1Ab = $(if ($m1.Rep -and $m1.Rep.ZoneAdvice -and $m1.Rep.ZoneAdvice.KBy) { "$($m1.Rep.ZoneAdvice.KBy[0])/$($m1.Rep.ZoneAdvice.KBy[1])" } else { '-' })
Chk 'X9' ($m1Src -ceq 'mesure/mesure' -and $m1By -ceq 'marge/asym' -and $m1Ab -ceq 'marge/asym' -and $m1.Rep.HeadFix -eq $true -and (Get-FkGain $m1) -ceq '1.70/1.53' -and @($m1.Trace | Where-Object { $_ -like 'ERREUR*' }).Count -eq 0) "tete 0 mesuree par la marge seulement, tete 1 par l asymetrie : origine par tete $m1Src, methode $m1By (conseil $m1Ab), correction d une tete entiere $($m1.Rep.HeadFix), gain $(Get-FkGain $m1)"
Chk 'X5' ($x5Bad.Count -eq 0) "origine du facteur par tete relue (Rep.ZoneAdvice, Rep.HeadSrc, rc6 : Rep.HeadBy) et consigne (vraie Start-ImageWrite) : $(@($x5Want.Keys | ForEach-Object { "$_ $(Get-FkZoneAdv $cur[$_])" }) -join ' ; ') ; facteur par tete (Rep.HeadK) : $(@($x5K.Keys | Sort-Object | ForEach-Object { "$_ $($x5K[$_])" }) -join ' ; ') ; ecarts : $(Get-List $x5Bad)"
# X10 (12.14) : precompensation adaptee a la longueur de chaque piste d un IPF, par la vraie Start-ImageWrite (ecriture
# lente, facteur de marque 1,25). Pistes 0.0 et 0.1 a la longueur du motif long track (part 1), piste 10.1 a mi-chemin
# (part 0,5). Rapports long track / standard, constants le long de chaque courbe (Add-FkLongCurves) : courbes croisees
# A -> 0 : tete 0 x 2, tete 1 x 3 ; courbes propres de A : tete 0 x 3, tete 1 x 2. Attentes calculees ici d apres la
# regle, a partir de l ecriture temoin (meme ecriture, reglage decoche : profil W et exces de chaque face) :
#   W' = W x (1 + t x (rapport des courbes de l ecriture - 1)), arrondi au ns ; aux autres cylindres : W ;
#   exces' = W' - D x (1 + t x (rapport des courbes propres - 1)), avec D = W - exces ;
# rapports de la tete qui ecrit la face (hswap : l autre tete). Lecteur cible : courbes croisees pour W', courbes propres
# pour le besoin ; meme lecteur : courbes propres pour W', aucun exces memorise
$lenT = @{ '0.0' = 1.0; '0.1' = 1.0; '10.1' = 0.5 }
$lenRx = @{ 0 = 2.0; 1 = 3.0 }; $lenRo = @{ 0 = 3.0; 1 = 2.0 }
function Get-FkLenBad($off, $on, [bool]$swap, [bool]$tgt) {
    # Ecarts, un par un, entre les profils ecrits (reglage coche) et l attendu tire de l ecriture temoin
    foreach ($h in 0, 1) {
        if (-not $off.W.ContainsKey($h) -or -not $on.W.ContainsKey($h)) { "face $h non ecrite"; continue }
        $p = if ($swap) { 1 - $h } else { $h }
        $rt = if ($tgt) { [double]$lenRx[$p] } else { [double]$lenRo[$p] }
        $wo = Get-FkVals ([string]$off.W[$h]) 84; $wn = Get-FkVals ([string]$on.W[$h]) 84
        for ($c = 0; $c -lt 84; $c++) {
            $want = [int]$wo[$c]
            if ($lenT.ContainsKey("$c.$h")) {
                $want = [int][math]::Round($wo[$c] * (1 + [double]$lenT["$c.$h"] * ($rt - 1)))
                if ($want -ge $cap -or $want -eq [int]$wo[$c]) { "face $h c$c : attendu $want hors du cas teste (borne $cap, temoin $($wo[$c]))" }
            }
            if ([int]$wn[$c] -ne $want) { "face $h c$c $($wn[$c])/$want" }
        }
    }
}
function Get-FkLenAsymBad($off, $on, [bool]$swap) {
    # Ecarts, un par un, entre les exces memorises pour les pistes adaptees (Rep.AsymMix) et l attendu
    if (-not $on.Rep -or -not $on.Rep.AsymMix) { 'aucun exces memorise pour les pistes adaptees'; return }
    if (-not $off.Rep -or -not $off.Rep.AsymExcess -or -not $on.Rep.AsymExcess) { 'exces par cylindre absent'; return }
    $ks = @($on.Rep.AsymMix.Keys | Sort-Object) -join ','
    if ($ks -cne (@($lenT.Keys | Sort-Object) -join ',')) { "pistes « $ks »" }
    foreach ($k in @($lenT.Keys)) {
        $c = [int]($k -split '\.')[0]; $h = [int]($k -split '\.')[1]; $p = if ($swap) { 1 - $h } else { $h }
        $d = (Get-FkVal ([string]$off.W[$h]) $c) - [int]@($off.Rep.AsymExcess[$h])[$c]
        $want = (Get-FkVal ([string]$on.W[$h]) $c) - [math]::Max(0.0, $d * (1 + [double]$lenT[$k] * ([double]$lenRo[$p] - 1)))
        $got = $on.Rep.AsymMix[$k]
        if ($null -eq $got -or [math]::Abs([double]$got - $want) -gt 1e-6) { "$k exces $got/$want" }
    }
    foreach ($h in 0, 1) { if ((@($on.Rep.AsymExcess[$h]) -join ',') -cne (@($off.Rep.AsymExcess[$h]) -join ',')) { "exces par cylindre de la face $h change" } }
}
function Get-FkLenMemBad($off, $on) {
    # Ecarts de la memoire de l ecriture en attente : pistes adaptees (Mix), courbe ecrite de chaque face
    if (-not $on.Mem -or -not $off.Mem) { 'memoire de l ecriture absente'; return }
    if ((@($on.Mem.Mix) -join ',') -cne '0.0,0.1,10.1') { "Mix « $(@($on.Mem.Mix) -join ',') »" }
    if (@($off.Mem.Mix).Count -ne 0) { "Mix du temoin « $(@($off.Mem.Mix) -join ',') »" }
    foreach ($h in 0, 1) { if (-not $on.Mem.H["$h"] -or [string]$on.Mem.H["$h"].W -cne [string]$on.W[$h]) { "courbe ecrite gardee pour la face $h" } }
}
$l0 = $cur['L0']; $l1 = $cur['L1']; $l2 = $cur['L2']; $l3 = $cur['L3']; $l4 = $cur['L4']; $l5 = $cur['L5']
$x10 = [ordered]@{}
$x10['lecteur cible, profils'] = @(Get-FkLenBad $l0 $l1 $false $true)
$x10['lecteur cible, exces'] = @(Get-FkLenAsymBad $l0 $l1 $false)
$x10['lecteur cible, memoire'] = @(Get-FkLenMemBad $l0 $l1)
$x10['hswap, profils'] = @(Get-FkLenBad $l2 $l3 $true $true)
$x10['hswap, exces'] = @(Get-FkLenAsymBad $l2 $l3 $true)
$x10['hswap, memoire'] = @(Get-FkLenMemBad $l2 $l3)
$x10['meme lecteur, profils'] = @(Get-FkLenBad $l4 $l5 $false $false)
$x10o = @()
foreach ($id in 'L0', 'L1', 'L2', 'L3', 'L4', 'L5') {
    $r = $cur[$id]
    foreach ($e in @($r.Trace | Where-Object { $_ -like 'ERREUR*' })) { $x10o += "$id : $e" }
    foreach ($e in @($r.Log | Where-Object { $_ -like '*non appliquée*' -or $_ -like '*non gardée en mémoire*' })) { $x10o += "$id : $e" }
    if ([string]$r.Fmt -cne '(auto)') { $x10o += "$id : format « $($r.Fmt) »" }
}
foreach ($id in 'L1', 'L3', 'L5') {
    $r = $cur[$id]
    if (@($r.Log | Where-Object { $_ -like 'Précompensation adaptée à la longueur de 3 piste(s) : 0.0, 0.1, 10.1. *' }).Count -ne 1) { $x10o += "$id : ligne de journal" }
    if (@($r.Log | Where-Object { $_ -like 'Écriture lente :*' -and $_.Contains("precomp tête 0 : $($r.W[0]) ; tête 1 : $($r.W[1])") }).Count -ne 1) { $x10o += "$id : profils de la ligne « Ecriture lente »" }
}
foreach ($id in 'L1', 'L3') { $r = $cur[$id]; if (@($r.Trace | Where-Object { $_ -like 'controle base*' -and $_.EndsWith("precomp $($r.W[0])/$($r.W[1])") }).Count -ne 1) { $x10o += "$id : profils transmis au controle" } }
foreach ($id in 'L0', 'L2', 'L4') {
    $r = $cur[$id]
    if (@($r.Log | Where-Object { $_ -like 'Précompensation*longueur*' }).Count -ne 0) { $x10o += "$id : ligne de journal avec le reglage decoche" }
    if ($r.Rep -and $r.Rep.ContainsKey('AsymMix')) { $x10o += "$id : exces des pistes adaptees avec le reglage decoche" }
}
if ($l5.Rep -and ($l5.Rep.ContainsKey('AsymMix') -or $l5.Rep.ContainsKey('AsymExcess'))) { $x10o += 'L5 : exces memorise pour le meme lecteur' }
if ($l4.Mem -or $l5.Mem) { $x10o += 'memoire d une ecriture pour le meme lecteur' }
$x10['journal, controle, temoins'] = $x10o
$x10Bad = @($x10.Keys | Where-Object { @($x10[$_]).Count -gt 0 } | ForEach-Object { "$_ : $(Get-List $x10[$_] 3)" })
function Get-FkLenShow($r) { return "0.0 $(if ($r.W.ContainsKey(0)) { Get-FkVal ([string]$r.W[0]) 0 } else { '-' }) ns, 0.1 $(if ($r.W.ContainsKey(1)) { Get-FkVal ([string]$r.W[1]) 0 } else { '-' }) ns, 10.1 $(if ($r.W.ContainsKey(1)) { Get-FkVal ([string]$r.W[1]) 10 } else { '-' }) ns" }
Chk 'X10' ($x10Bad.Count -eq 0) "IPF aux pistes de deux longueurs (0.0 et 0.1 part 1, 10.1 part 0,5), ecriture lente, facteur de marque 1,25 : lecteur cible 0 : temoin $(Get-FkLenShow $l0), reglage coche $(Get-FkLenShow $l1), exces des pistes adaptees $(if ($l1.Rep -and $l1.Rep.AsymMix) { (@($l1.Rep.AsymMix.Keys | Sort-Object) | ForEach-Object { "$_ $($l1.Rep.AsymMix[$_])" }) -join ', ' } else { '-' }), pistes gardees en memoire $(if ($l1.Mem) { @($l1.Mem.Mix) -join ', ' } else { '-' }) ; hswap : temoin $(Get-FkLenShow $l2), reglage coche $(Get-FkLenShow $l3) ; meme lecteur : temoin $(Get-FkLenShow $l4), reglage coche $(Get-FkLenShow $l5) ; ecarts : $(Get-List $x10Bad)"
# X10b (12.15 rc3, P3) : parts au-dela de 1, vraie Start-ImageWrite : la loi part de la valeur non arrondie. Meme lecteur :
# valeur brute = 1,25 x courbe propre (tete 0 : 4 + 3c ; tete 1 : 7 + 2c), gain 1,74. 2.0 : 12,5 (ecrite 12), rapport 3,
# part 2,2 : 12,5 x (1 + 3,088 x 2) = 89,7 -> 90 (86 depuis 12) ; 0.0 : 5 x (1 + 1,522 x 2) = 20,2 -> 20 ; 10.1 : valeur a la
# part 1 au-dela de 50 ns : part 1, 34 x 2 = 68 ; 0.1, part 1 : 9 x 2 = 18. Lecteur cible, gain 3,5 : 0.0, rapport 2, part
# 1,3 : W x 3,05 pour une valeur W qui s arrondit a celle du temoin ; 2.0 : borne de 195 ns ; 10.1 : V1 = 3 x W ; 0.1 : 3 x W
$x10x = @(); $x10t = 'absente'
foreach ($id in 'E0', 'E1', 'E2', 'E3') { $r = $cur[$id]; foreach ($e in @(@($r.Trace) + @($r.Log) | Where-Object { $_ -like 'ERREUR*' -or $_ -like '*non appliquée*' })) { $x10x += "$id : $e" }; if (-not $r.W.ContainsKey(0) -or -not $r.W.ContainsKey(1)) { $x10x += "$id : face non ecrite" } }
if ($x10x.Count -eq 0) {
    $e0 = $cur['E0'].W; $e1 = $cur['E1'].W; $e2 = $cur['E2'].W; $e3 = $cur['E3'].W
    $x10s = "$(Get-FkVal $e2[0] 0),$(Get-FkVal $e2[0] 2),$(Get-FkVal $e2[1] 0),$(Get-FkVal $e2[1] 10) -> $(Get-FkVal $e3[0] 0),$(Get-FkVal $e3[0] 2),$(Get-FkVal $e3[1] 0),$(Get-FkVal $e3[1] 10)"
    if ($x10s -cne '5,12,9,34 -> 20,90,18,68') { $x10x += "meme lecteur : $x10s" }
    $w00 = Get-FkVal $e0[0] 0; $v00 = Get-FkVal $e1[0] 0; $w101 = Get-FkVal $e0[1] 10; $v101 = Get-FkVal $e1[1] 10
    $x10t = "0.0 $w00 -> $v00, 2.0 $(Get-FkVal $e0[0] 2) -> $(Get-FkVal $e1[0] 2), 0.1 $(Get-FkVal $e0[1] 0) -> $(Get-FkVal $e1[1] 0), 10.1 $w101 -> $v101"
    if ($v00 -lt [math]::Floor(($w00 - 0.5) * 3.05) -or $v00 -gt [math]::Ceiling(($w00 + 0.5) * 3.05) -or (Get-FkVal $e1[0] 2) -ne 195 -or (Get-FkVal $e1[1] 0) -ne 3 * (Get-FkVal $e0[1] 0) -or [math]::Abs($v101 - 3 * $w101) -gt 2) { $x10x += "lecteur cible : $x10t" }
    foreach ($pr in @(@($e0, $e1), @($e2, $e3))) { foreach ($h in 0, 1) { $a = Get-FkVals ([string]$pr[0][$h]) 84; $b = Get-FkVals ([string]$pr[1][$h]) 84; $lg = @(if ($h) { 0, 10 } else { 0, 2 })
        for ($c = 0; $c -lt 84; $c++) { if ($lg -notcontains $c -and [int]$a[$c] -ne [int]$b[$c]) { $x10x += "autre piste changee : c$c tete $h" } } } }
}
Chk 'X10b' ($x10x.Count -eq 0) "pistes tres longues (0.0 part 1,3 ; 2.0 et 10.1 part 2,2), un seul arrondi : meme lecteur (0.0, 2.0, 0.1, 10.1) $x10s ; lecteur cible $x10t ; autres pistes inchangees ; ecarts : $(Get-List $x10x)"
# X6 (12.12 rc12, demande de l utilisateur du 30/11/2026) : mesure de l onglet Qualite par le lecteur A, jugee pour son
# lecteur cible 0 (vraie Get-TargetMeasurePlan) : exces et gain de chaque tete = ceux qu une vraie ecriture lente pour le
# lecteur cible, sans mesure de la disquette, memorise avec son controle (Rep.AsymExcess, Rep.AsymGain) : facteur de marque
# 1,25 (C4), sans mesure de la marque (B1, facteur 1), facteur de marque avec un recalage du lecteur cible valable (+4 et
# -6 ns, qui change l exces). Puis sans jugement : sans lecteur cible (aucune raison), haute densite, aucune piste lisible,
# sans courbe croisee, sans courbe propre (une raison chacun)
$script:Lang = 'fr'
$tkStd = @{}; foreach ($c in 0..79) { foreach ($h in 0, 1) { $tkStd["$c.$h"] = @{ Cell = 2000.0; Bad = $false } } }
$recX6 = {
    $script:TargetRecal = @{}
    foreach ($h in 0, 1) {
        $ns = if ($h -eq 0) { 4.0 } else { -6.0 }
        $script:TargetRecal["A>0|std_h$h"] = @{ Ns = $ns; N = 1; Items = @(@{ WriteId = 'W1'; Date = '03/11/2026 10:00'; Est = $ns; Tracks = 160; NR = 1; Read = '2026-11-03 10:30:00'; K = 1.25 }); XDate = '02/11/2026 11:00'; XKey = "std_h$h"; Calc = [string]$script:CalibCalc; At = '2026-11-03 10:30:00' }
    }
}
$trSaveX6 = $script:TargetRecal
$x6Bad = @(); $x6Rc = ''; $x6Ex = @{}
foreach ($cs in @(@{ Id = 'C4'; Sc = $scA[3]; D = $null }, @{ Id = 'B1'; Sc = $scB[0]; D = $null }, @{ Id = 'C4R'; Sc = $scA[3]; D = $recX6 })) {
    $script:TargetRecal = @{}
    $rw = if ($cs.D) { Invoke-FkScenario $cs.Sc $true $true $false $cs.D } else { Invoke-FkScenario $cs.Sc $true $true $false }
    $pl = Get-TargetMeasurePlan 'A' $tkStd
    if (-not $pl.On -or [string]$pl.Tgt -cne '0' -or [string]$pl.Fam -cne 'std') { $x6Bad += "$($cs.Id) : plan $($pl.On) $($pl.Tgt) $($pl.Fam) $($pl.Why)"; continue }
    foreach ($h in 0, 1) {
        $a = @($pl.Excess[$h]) -join ','; $b = $(if ($rw.Rep -and $rw.Rep.AsymExcess) { @($rw.Rep.AsymExcess[$h]) -join ',' } else { '' })
        if (-not $b -or $a -cne $b) { $x6Bad += "$($cs.Id) tete $h : exces $($a.Substring(0, [math]::Min(40, $a.Length))) / ecriture $($b.Substring(0, [math]::Min(40, $b.Length)))" }
        $gw = if ($rw.Rep -and $rw.Rep.AsymGain) { [double]$rw.Rep.AsymGain[$h] } else { [double]::NaN }
        if ([math]::Abs([double]$pl.Gain[$h] - $gw) -gt 1e-9) { $x6Bad += "$($cs.Id) tete $h : gain $($pl.Gain[$h]) / $gw" }
        $x6Ex["$($cs.Id)|$h"] = $a
    }
    if ($cs.D) { $x6Rc = [string]$pl.Text }
}
$x6Diff = ($x6Ex['C4|0'] -and $x6Ex['C4R|0'] -and $x6Ex['C4|0'] -cne $x6Ex['C4R|0'] -and $x6Ex['C4|1'] -cne $x6Ex['C4R|1'] -and $x6Ex['C4|0'] -cne $x6Ex['B1|0'])
$script:TargetRecal = $trSaveX6
Reset-FkState; Set-FkCurves $true $true
$pN = Get-TargetMeasurePlan 'A' $tkStd
$script:TargetDrives['A'] = '0'
$pH = Get-TargetMeasurePlan 'A' @{ '0.0' = @{ Cell = 1000.0 }; '0.1' = @{ Cell = 1000.0 } }
$pE = Get-TargetMeasurePlan 'A' @{ '0.0' = @{ Bad = $true; Cell = 0.0 } }
Set-FkCurves $true $false; $pX = Get-TargetMeasurePlan 'A' $tkStd
Set-FkCurves $false $true; $pO = Get-TargetMeasurePlan 'A' $tkStd
$x6b = (-not $pN.On -and [string]$pN.Why -ceq '' -and -not $pH.On -and ([string]$pH.Why).Contains('haute densité') -and -not $pE.On -and [string]$pE.Why -ceq 'aucune piste lisible' -and
        -not $pX.On -and ([string]$pX.Why).StartsWith('aucune courbe croisée A → 0') -and -not $pO.On -and ([string]$pO.Why).StartsWith('aucune courbe du lecteur A'))
Chk 'X6' ($x6Bad.Count -eq 0 -and $x6Diff -and $x6Rc.Contains('Recalage du lecteur cible') -and $x6b) "mesure par A jugee pour le lecteur cible 0 (vraie Get-TargetMeasurePlan) : exces et gain par tete identiques a ceux d une vraie ecriture lente pour lui sans mesure (C4 facteur de marque 1,25, B1 facteur 1, C4 avec recalage +4/-6 ns, qui change l exces : $x6Diff) ; ecarts : $(Get-List $x6Bad) ; sans lecteur cible, haute densite, sans piste lisible, sans courbe croisee, sans courbe propre : pas de jugement, raison ($x6b) : « $($pX.Why) »"

# =====================================================================================================================
'--- D : phrase, case de la mesure et journal tires de la meme decision'
$segX = (T 'pour le lecteur cible {0} : courbe de cette disquette × facteur par cylindre de la calibration croisée {1} → {0}') -f '0', 'A'
$kt = @{ content = (Get-SettingText 'levelBeforeWriteMode' 'content'); quick = (Get-SettingText 'levelBeforeWriteMode' 'quick'); complete = (Get-SettingText 'levelBeforeWriteMode' 'complete') }
$dBad = @()
foreach ($id in @('C1', 'C2', 'C3', 'C4', 'C5', 'C6', 'B1', 'B2', 'B3', 'B4')) {
    $r = $cur[$id]; $segs = @($r.Plan.Segs | ForEach-Object { [string]$_.T })
    $xfer = ($id -ne 'B3')
    $jl = @($r.Log | Where-Object { $_.StartsWith("Écriture pour le lecteur cible 0 : courbe de cette disquette (lecteur A, ", [System.StringComparison]::Ordinal) })
    if ($r.Side -ne 0) { $dBad += "$id : la phrase a ecrit au journal ou lance une commande" }
    if ($xfer -and ($segs -notcontains $segX -or $jl.Count -ne 1)) { $dBad += "$id : segment « lecteur cible » $($segs -contains $segX), lignes du journal $($jl.Count)" }
    if (-not $xfer -and ($segs -contains $segX -or $jl.Count -ne 0)) { $dBad += "$id : facteur par cylindre annonce sans courbe propre" }
    if (@($segs | Where-Object { $_ -like 'sans mesure de la disquette (lecteur cible*' }).Count -and $xfer) { $dBad += "$id : « sans mesure de la disquette (lecteur cible) » avec la courbe propre" }
    if (@($r.Log | Where-Object { $_ -like '*facteur 1,00.' -or $_ -like 'Facteur de marque non appliqué*' }).Count) { $dBad += "$id : ligne de la rc1" }
    $mPre = (T 'mesure de la disquette : {0}') -f ''
    $ms = @($segs | Where-Object { $_.StartsWith($mPre) }); $want = ''
    if ($ms.Count -eq 1) { foreach ($k in 'content', 'quick', 'complete') { if ($ms[0].StartsWith($mPre + $kt[$k])) { $want = $k } } }
    $meas = @($r.Trace | Where-Object { $_ -match '^(calibration rapide|mesure complete|mesure sur l image)' })
    $got = if ($meas.Count) { switch -Wildcard ($meas[0]) { 'calibration rapide*' { 'quick' } 'mesure complete*' { 'complete' } default { 'content' } } } else { '' }
    if ($want -ne $got) { $dBad += "$id : mesure annoncee « $want », faite « $got »" }
    # Case de la mesure (ecriture lente, liste au test standard ou fin) : active avec la courbe propre, infobulle de la rc2
    if ($r.Slow -and $r.Chk -and $id -notin 'C2', 'C5') {
        $tx = $r.Chk.Tip.StartsWith(((T "Écriture pour le lecteur cible {1} : la disquette est mesurée par le lecteur {0}, celui qui écrit, comme pour une écriture ordinaire ; le facteur de la calibration croisée {0} → {1} est ensuite appliqué à la courbe de cette disquette, cylindre par cylindre.") -f 'A', '0'), [System.StringComparison]::Ordinal)
        if ($xfer -and -not ($r.Chk.Enabled -and $tx)) { $dBad += "$id : case active $($r.Chk.Enabled), infobulle « $($r.Chk.Tip.Split("`n")[0]) »" }
        if (-not $xfer -and ($r.Chk.Enabled -or $tx)) { $dBad += "$id : case active sans courbe propre" }
    }
}
Chk 'D1' ($dBad.Count -eq 0) "10 ecritures pour le lecteur cible : segment « $segX » et ligne de journal « Ecriture pour le lecteur cible 0 : courbe de cette disquette (lecteur A, ...) » ensemble, et seulement avec la courbe propre de A ; mesure annoncee = mesure faite ; case de la mesure et infobulle ; plus de ligne « facteur 1,00 » ni « Facteur de marque non applique » ; ecarts : $(Get-List $dBad)"
# Journal : resume par tete recalcule ici (X/Sp sur les cylindres ou Sp >= 10 ns), cylindres en ecart reporte, origine de D
$jC1 = @($cur['C1'].Log | Where-Object { $_.StartsWith('Écriture pour le lecteur cible 0 : courbe de cette disquette', [System.StringComparison]::Ordinal) })[0]
$jW = @(foreach ($h in 0, 1) {
    $q = @(for ($cy = 0; $cy -lt 80; $cy++) { $s = Get-FkVal $own[$h] $cy; if ($s -ge $min) { (Get-FkVal $xs[$h] $cy) / [double]$s } })
    $qs = @($q | Sort-Object); $md = if ($qs.Count % 2) { $qs[[int][math]::Floor($qs.Count / 2)] } else { ($qs[$qs.Count / 2 - 1] + $qs[$qs.Count / 2]) / 2 }
    # rc5 (R13) : cylindres sous le seuil (c0-1 pour ces courbes), facteur du premier cylindre au-dessus repris
    # 12.12 : plus pour la courbe propre mise a l echelle (C1 : k mesure sur l image), le facteur k y est applique tel quel
    $tp = @()
    # rc6 (R15) : cylindres ou la hausse de la disquette (D = courbe du meme lecteur, scenario A1) est reportee en ns,
    # d apres la regle ecrite ici (Get-FkExpect), sur les cylindres que la fonction calcule (derniere entree des trois + 1)
    $dA1 = [string]$cur['A1'].W[$h]; $nL = 0
    foreach ($s in @($dA1, $own[$h], $xs[$h])) { foreach ($m in [regex]::Matches($s, '(\d+)\s*=\s*(\d+)')) { if ([int]$m.Groups[1].Value -gt $nL) { $nL = [int]$m.Groups[1].Value } } }
    [void](Get-FkExpect $dA1 $own[$h] $xs[$h] ($nL + 1) $cap $min $own[$h] ([double]$fkF['A1'][$h]) $cap)
    # 12.13 rc4 : cylindres en hausse reportee a la mediane (FkHalf) cites a part, apres les autres cylindres de la moyenne
    $fmx = @(@($script:FkMixed) | Where-Object { @($script:FkHalf) -notcontains $_ })
    if ($fmx.Count) { $tp += (T 'c{0} : écart de la disquette à la courbe du lecteur reporté pour moitié en proportion, pour moitié en ns') -f (Format-CylList ([int[]]$fmx)) }
    if (@($script:FkHalf).Count) { $tp += (T 'c{0} : hausse demandée par la disquette reportée pour un tiers selon le cylindre, pour deux tiers au même niveau sur ces cylindres') -f (Format-CylList ([int[]]@($script:FkHalf))) }
    if (@($script:FkHalfHeld).Count) { $tp += (T 'c{0} : report au même niveau limité sur ces cylindres (courbe croisée faible, proche de celle du lecteur qui écrit ou en dessous)') -f (Format-CylList ([int[]]@($script:FkHalfHeld))) }
    $tl = if ($tp.Count) { ' (' + ($tp -join ', ') + ')' } else { '' }
    (T 'tête {0} : {1}') -f "$h", (((T 'facteur de {0} à {1}, médiane {2}') -f (Format-UiNum $qs[0] '0.00'), (Format-UiNum $qs[-1] '0.00'), (Format-UiNum $md '0.00')) + $tl)
})
$jWant = 'tête 0 : calibration rapide de cette disquette'
Chk 'D2' ($jC1 -and $jC1.Contains(($jW -join ' ; ')) -and -not $jC1.Contains('repris') -and @($cur['C2'].Log | Where-Object { $_.Contains('c0-1 sous 10 ns : facteur du cylindre c2 repris') }).Count -eq 1 -and -not $jC1.Contains('écart reporté') -and $jC1.Contains('tête 0 : courbe du lecteur × 1,10 (k 1,10 mesuré sur cette disquette), tête 1 : courbe du lecteur × 0,95 (k 0,95 mesuré sur cette disquette)') -and @($cur['C2'].Log | Where-Object { $_.Contains($jWant) }).Count -eq 1 -and @($cur['C3'].Log | Where-Object { $_.Contains('tête 0 : mesure complète de cette disquette') }).Count -eq 1) "journal de l ecriture (C1) : « $jC1 » ; origine de D nommee (mesure sur l image, test rapide, mesure complete)"
# Anglais et texte affiche entier (ligne « Ce qui va se passer », instructions reelles de l onglet)
$dShow = @()
foreach ($lang in 'fr', 'en') {
    $script:Lang = $lang
    foreach ($id in 'A1', 'A2') {
        $sc = @($scA | Where-Object { $_.Id -eq $id })[0]
        Reset-FkState; $txtWFile.Text = $imAdf; $cmbWFmt.SelectedItem = 'amiga.amigados'; Set-FkCurves $true $true; $script:TargetDrives['A'] = '0'; & $sc.Do
        $script:WPlanMemo = $null; Update-WLevelUi
        $seg = (T 'pour le lecteur cible {0} : courbe de cette disquette × facteur par cylindre de la calibration croisée {1} → {0}') -f '0', 'A'
        $sh = (T 'pour le lecteur cible {0} : facteur par cylindre de la calibration croisée') -f '0'
        $txt = [string]$lblWPlan.Text; $tp = [string]$tip.GetToolTip($lblWPlan); $full = [string]$script:WPlanFull
        # Segment critique : affiche entier, ou dans sa forme courte quand la phrase est coupee (texte complet en infobulle)
        $okSeg = $full.Contains($seg) -and ($txt.Contains($seg) -or ($txt.Contains($sh) -and $tp -ceq $full -and $txt.EndsWith('…')))
        $okLang = ($lang -eq 'fr') -or (-not $full.Contains('lecteur cible') -and $full.Contains('target drive 0'))
        $hgt = Get-WPlanHeight $txt
        $dShow += @{ Id = "$lang/$id"; Ok = ($okSeg -and $okLang -and $hgt -le $lblWPlan.Height); T = "$lang/$id $(if ($txt.Contains($seg)) { 'segment entier' } elseif ($txt.Contains($sh)) { 'forme courte' } else { 'segment absent' }) « $txt » ($hgt px)" }
    }
}
$script:Lang = 'fr'
Chk 'D3' (@($dShow | Where-Object { -not $_.Ok }).Count -eq 0) "francais et anglais : segment du lecteur cible (critique) dans le texte affiche, entier ou dans sa forme courte quand la phrase est coupee par segments entiers (texte complet en infobulle) ; texte dans ses trois lignes : $((@($dShow | ForEach-Object { $_.T })) -join ' ; ')"
# Case de la mesure au « Test rapide » sans courbe propre : texte qui remplace celui de la rc1, pas plus large que lui
$wide = 'WWWWWWWWW'
$dW = @()
foreach ($lang in 'fr', 'en') {
    $script:Lang = $lang
    $n = [System.Windows.Forms.TextRenderer]::MeasureText(((T "Mesurer la disquette avant l'écriture : toujours en « Test rapide », sauf pour le lecteur cible {0} (sans courbe du lecteur {1})") -f $wide, $wide), $chkWLevel.Font).Width
    $o = [System.Windows.Forms.TextRenderer]::MeasureText(((T "Mesurer la disquette avant l'écriture : toujours en « Test rapide », sauf pour le lecteur cible {0} (elle relirait avec le lecteur {1})") -f $wide, $wide), $chkWLevel.Font).Width
    $dW += "$lang $n/$o px"
    if ($n -gt $o) { $dW += 'PLUS LARGE' }
}
$script:Lang = 'fr'
Chk 'D4' (@($dW | Where-Object { $_ -eq 'PLUS LARGE' }).Count -eq 0) "case de la mesure, « Test rapide » sans courbe propre : texte au plus aussi large que celui de la rc1 (nom de lecteur le plus large admis) : $($dW -join ' ; ')"
# D5 (relecture B5) : vraie fenetre « Mesure de la disquette sur l image » (vraie Start-ContentMeasure ; Show-AppConfirm
# bouchon qui garde le texte et ferme la fenetre : ecriture annulee) : lecteur cible 0 avec la courbe propre de A,
# paragraphe du facteur par cylindre ; meme lecteur : absent ; anglais
function script:Show-AppConfirm([string]$Title, [string]$Heading, [string]$Text, [string]$Check = '', [string]$GoText = '', [string]$GoGlyph = '', [string]$Level = 'warn', [string]$Picto = 'warn', [string]$AltText = '', $Combo = $null, [string]$Remember = '') { [void]$script:FkLog.Add("FENETRE $Text"); $script:ConfirmChoice = $null; return $false }
$d5 = @(); $d5Txt = ''
foreach ($x in @(@{ L = 'fr'; Tg = $true }, @{ L = 'fr'; Tg = $false }, @{ L = 'en'; Tg = $true })) {
    $script:Lang = $x.L
    Reset-FkState; $txtWFile.Text = $imAdf; $cmbWFmt.SelectedItem = 'amiga.amigados'; Set-FkCurves $true $true
    if ($x.Tg) { $script:TargetDrives['A'] = '0' }
    $chkWSlow.Checked = $true; $chkWLevel.Checked = $true; $cmbWLevelMode.SelectedIndex = 0
    $cm = Test-ContentMeasurable $imAdf 'amiga.amigados'
    $script:FkTrace.Clear(); $script:FkLog.Clear()
    try { & $fkRealCm $cm } catch { [void]$script:FkLog.Add("ERREUR $($_.Exception.Message)") }
    $win = @($script:FkLog | Where-Object { $_.StartsWith('FENETRE ') })
    $par = (T "Écriture pour le lecteur cible {1} : la courbe ainsi obtenue (niveau mesuré, ou facteur de la marque avec « Écrire sans mesure ») est ensuite multipliée, cylindre par cylindre, par le facteur de la calibration croisée {0} → {1} ; sans mesure ni facteur de la marque, la courbe croisée est écrite telle quelle.") -f 'A', '0'
    $w = if ($win.Count -eq 1) { $win[0] } else { '' }
    $ok = ($cm.Ok -and $win.Count -eq 1 -and $w.Contains("`n`n" + $par) -eq $x.Tg -and $w.Contains($par) -eq $x.Tg -and ($x.L -eq 'fr' -or -not $w.Contains('lecteur cible')))
    if ($x.L -eq 'fr' -and $x.Tg -and $w.Contains($par)) { $d5Txt = $par.Substring(0, 60) + '…' }
    if (-not $ok) { $d5 += "$($x.L)/$(if ($x.Tg) { 'cible' } else { 'meme lecteur' }) : mesurable $($cm.Ok), fenetres $($win.Count), paragraphe $($w.Contains($par)) $(@($script:FkLog | Where-Object { $_ -like 'ERREUR*' }) -join ' ')" }
}
$script:Lang = 'fr'
Set-FkStubs
Chk 'D5' ($d5.Count -eq 0) "vraie fenetre de la mesure sur l image : paragraphe du facteur par cylindre avec le lecteur cible 0 (francais, anglais), absent pour le meme lecteur : « $d5Txt » ; ecarts : $(Get-List $d5)"
# D6 (rc12, demande de l utilisateur du 30/11/2026) : choix retenu de la fenetre « Mesure de la disquette » (reglage
# measureAsk, vraie Start-ContentMeasure). 'nomeasure' : aucune fenetre, ligne de journal, ecriture sans mesure ;
# 'measure' : aucune fenetre, ligne de journal, puis la suite de la mesure (arretee ici par une commande gw simulee qui
# demarre pendant la ligne : refus « mesure de la disquette non lancee », que seule la mesure atteint) ; 'ask' : fenetre
# avec la case « Retenir ce choix » ; cochee avec « Ecrire sans mesure » : reglage 'nomeasure' et ligne de journal ;
# decochee : reglage inchange
function script:Show-AppConfirm([string]$Title, [string]$Heading, [string]$Text, [string]$Check = '', [string]$GoText = '', [string]$GoGlyph = '', [string]$Level = 'warn', [string]$Picto = 'warn', [string]$AltText = '', $Combo = $null, [string]$Remember = '') { [void]$script:FkLog.Add("FENETRE $Remember"); $script:ConfirmChoice = 'alt'; $script:ConfirmComboText = [string]$Combo.Text; $script:ConfirmRemember = [bool]$script:FkRemember; return $false }
$d6 = [ordered]@{}
$d6Skip = (T "Mesure de la disquette : fenêtre non affichée, choix retenu dans Paramètres : « {0} », marque « {1} ».")
$d6Skip = $d6Skip.Substring(0, $d6Skip.IndexOf('{0}'))
$d6Rem = (T "Mesure de la disquette : choix retenu, « {0} » ; cette fenêtre ne s'affichera plus. Pour la retrouver : page « Paramètres », « Mesure de la disquette avant une écriture soignée ».") -f 'nomeasure'
$d6Alt = (T "Mesure sur l'image non faite à votre demande : écriture avec le facteur du lecteur.")
$d6Refus = (T 'Écriture annulée : une commande gw est déjà en cours, mesure de la disquette non lancée.')
foreach ($x in @('nomeasure', 'measure', 'ask-rem', 'ask')) {
    Reset-FkState; $txtWFile.Text = $imAdf; $cmbWFmt.SelectedItem = 'amiga.amigados'; Set-FkCurves $true $true
    $chkWSlow.Checked = $true; $chkWLevel.Checked = $true; $cmbWLevelMode.SelectedIndex = 0
    Set-Setting 'measureAsk' $(if ($x -like 'ask*') { 'ask' } else { $x })
    $script:FkRemember = ($x -ceq 'ask-rem')
    $cm = Test-ContentMeasurable $imAdf 'amiga.amigados'
    $script:FkTrace.Clear(); $script:FkLog.Clear(); $script:GwProc = $null
    if ($x -ceq 'measure') { function script:Append-Log($t) { [void]$script:FkLog.Add([string]$t); if ([string]$t -like ($d6Skip + '*')) { $script:GwProc = [pscustomobject]@{ HasExited = $false } } } }
    try { & $fkRealCm $cm } catch { [void]$script:FkLog.Add("ERREUR $($_.Exception.Message)") }
    $script:GwProc = $null
    if ($x -ceq 'measure') { function script:Append-Log($t) { [void]$script:FkLog.Add([string]$t) } }
    $win = @($script:FkLog | Where-Object { $_.StartsWith('FENETRE ') })
    $skip = @($script:FkLog | Where-Object { $_.StartsWith($d6Skip) }).Count
    $err = @($script:FkLog | Where-Object { $_ -like 'ERREUR*' })
    $set = [string](Get-Setting 'measureAsk')
    switch ($x) {
        'nomeasure' { $d6['nomeasure : sans fenetre, ligne, ecriture sans mesure'] = ($cm.Ok -and $win.Count -eq 0 -and $skip -eq 1 -and $script:FkLog.Contains($d6Alt) -and $err.Count -eq 0) }
        'measure'   { $d6['measure : sans fenetre, ligne, suite de la mesure'] = ($cm.Ok -and $win.Count -eq 0 -and $skip -eq 1 -and $script:FkLog.Contains($d6Refus) -and -not $script:FkLog.Contains($d6Alt) -and $err.Count -eq 0) }
        'ask-rem'   { $d6['case cochee : fenetre avec la case, reglage nomeasure, ligne'] = ($win.Count -eq 1 -and $win[0].Length -gt 9 -and $skip -eq 0 -and $set -ceq 'nomeasure' -and $script:FkLog.Contains($d6Rem) -and $script:FkLog.Contains($d6Alt) -and $err.Count -eq 0) }
        'ask'       { $d6['case decochee : reglage inchange'] = ($win.Count -eq 1 -and $set -ceq 'ask' -and -not $script:FkLog.Contains($d6Rem) -and $err.Count -eq 0) }
    }
    if ($err.Count) { $d6["$x : $($err -join ' ')"] = $false }
}
Set-Setting 'measureAsk' 'ask'; $script:FkRemember = $false
Set-FkStubs
$d6Bad = @($d6.Keys | Where-Object { -not $d6[$_] })
Chk 'D6' ($d6Bad.Count -eq 0) "choix retenu de la fenetre de la mesure sur l image (reglage measureAsk) : $(@($d6.Keys) -join ' ; ') ; ecarts : $(if ($d6Bad.Count) { $d6Bad -join ', ' } else { 'aucun' })"

# =====================================================================================================================
'--- E : le lecteur cible n intervient dans aucune mesure ni commande'
$eBad = @()
foreach ($k in @($cur.Keys)) {
    foreach ($t in @($cur[$k].Trace)) {
        if ($t -match '--drive=(\S+)' -and $Matches[1] -ne 'A') { $eBad += "$k : $t" }
        if ($t -match '^(calibration rapide|mesure complete|mesure sur l image)' -and ($t -notmatch 'lecteur A( |$)' -or $t -match 'references .*0')) { $eBad += "$k : $t" }
    }
}
$fnAst = @{}
foreach ($f in @(Get-ChildItem -LiteralPath $mods -Filter '*.ps1' -File)) { foreach ($d in (Get-Ast $f.FullName).FindAll({ param($x) $x -is $tFnA }, $false)) { $fnAst[$d.Name] = $d } }
function Get-FkCalls([string]$fn) { if (-not $fnAst.ContainsKey($fn)) { return ,@('ABSENTE') }; return ,@($fnAst[$fn].Body.FindAll({ param($x) $x -is $tCmdA }, $true) | ForEach-Object { [string]$_.GetCommandName() } | Where-Object { $_ } | Sort-Object -Unique) }
# Relecture B5 : Start-ContentMeasure lit Get-TargetWriteInfo pour le seul texte de sa fenetre (deux lignes : $twc pose,
# puis ajoute au texte de la confirmation $cq) ; aucune autre lecture du lecteur cible dans les fonctions de mesure
$cmL = @()
if ($fnAst.ContainsKey('Start-ContentMeasure')) { $cmL = @(($fnAst['Start-ContentMeasure'].Extent.Text -split "`r?`n") | ForEach-Object { $_.Trim() } | Where-Object { -not $_.StartsWith('#') -and $_ -match '\$twc\b|Get-Target' }) }
$cmOk = ($cmL.Count -eq 2 -and $cmL[0].StartsWith('$twc = Get-TargetWriteInfo ') -and $cmL[1] -match '^if \(\$twc\.Xfer\) \{ \$cq\.Text \+= ' -and [regex]::Matches($cmL[1], 'Get-Target').Count -eq 0)
if (-not $cmOk) { $eBad += "Start-ContentMeasure : lecture du lecteur cible hors du texte de la fenetre ($(Get-List $cmL 3))" }
# 12.15 rc2 (C5.6) : Test-ContentMeasurable lit le lecteur cible et ses courbes croisees pour les seules pistes ecartees de
# la mesure (union des deux echelles de longueur) : trois lignes, rien d autre (ni commande, ni reference, ni lecteur)
$tcL = @()
if ($fnAst.ContainsKey('Test-ContentMeasurable')) { $tcL = @(($fnAst['Test-ContentMeasurable'].Extent.Text -split "`r?`n") | ForEach-Object { $_.Trim() } | Where-Object { -not $_.StartsWith('#') -and $_ -match 'Get-Target' }) }
$tcOk = ($tcL.Count -eq 3 -and $tcL[0] -ceq '$tgtM = [string](Get-TargetDrive)' -and $tcL[1].StartsWith('$xcv = if ($tgtM) { @(Get-TargetCurves $fam $true) }') -and $tcL[2].StartsWith('$tlx = Get-TrackLenMeasureSkip $img $fam $xcv @(Get-TargetCurves '))
if (-not $tcOk) { $eBad += "Test-ContentMeasurable : lecture du lecteur cible hors des pistes ecartees ($(Get-List $tcL 3))" }
foreach ($fn in 'Start-LevelBeforeWrite', 'Get-LevelBeforeWritePlan', 'Get-LevelRef', 'Test-ContentMeasurable', 'Start-ContentMeasure', 'Start-LevelCalib', 'Start-DiskMeasure') {
    foreach ($c in (Get-FkCalls $fn)) {
        if ($fn -eq 'Start-ContentMeasure' -and $c -eq 'Get-TargetWriteInfo' -and $cmOk) { continue }
        if ($fn -eq 'Test-ContentMeasurable' -and $c -match '^(Get-TargetDrive|Get-TargetCurves)$' -and $tcOk) { continue }
        if ($c -match '^(Get-TargetDrive|Get-TargetWriteInfo|Get-TargetCurves|Get-TargetDFields|Get-TargetTransfer\w*|ABSENTE)$') { $eBad += "$fn : $c" }
    }
}
foreach ($fn in 'Get-TargetTransferSpec', 'Get-TargetTransferSummary', 'Get-TargetDFields', 'Get-TargetTransferPlan') {
    foreach ($c in (Get-FkCalls $fn)) { if ($c -match '^(Append-Log|Show-\w+|Start-\w+|Invoke-\w+|Set-\w+|Save-Config|ABSENTE)$') { $eBad += "$fn : $c" } }
}
Chk 'E1' ($eBad.Count -eq 0) "commandes gw de tous les scenarios sur le lecteur A seul (--drive=A), mesures simulees lancees pour A sur des references de A ; fonctions de mesure sans lecteur cible ni courbe croisee (Start-ContentMeasure : texte de sa fenetre seulement) ; fonctions du facteur par cylindre sans journal, fenetre ni commande (arbre syntaxique) ; ecarts : $(Get-List $eBad)"

# =====================================================================================================================
'--- I : textes, CHANGELOG'
$s019 = [System.IO.File]::ReadAllText((Join-Path $mods '019-i18n-1211.ps1'), [System.Text.Encoding]::UTF8)
$iRc2 = $s019.IndexOf('# --- rc2 :')
$cl = [System.IO.File]::ReadAllText((Join-Path $Wt 'CHANGELOG.md'), [System.Text.Encoding]::UTF8)
$c12 = $cl.Substring(0, [math]::Max(0, $cl.IndexOf('## [12.10]')))
$iBad = @()
foreach ($k in @("Écriture pour le lecteur cible {0} : courbe de cette disquette (lecteur {1}, {2}) × facteur par cylindre de la calibration croisée {1} → {0} ({3}) ; {4}", 'pour le lecteur cible {0} : courbe de cette disquette × facteur par cylindre de la calibration croisée {1} → {0}')) {
    if (-not $script:I18n.ContainsKey($k) -or $iRc2 -lt 0 -or $s019.IndexOf($k, [System.StringComparison]::Ordinal) -lt $iRc2) { $iBad += $k }
}
foreach ($p in @('Écriture pour un lecteur cible avec la mesure de la disquette', 'cylindre par cylindre', "Le lecteur cible n'a pas à être branché", 'validés sur trois disquettes et une paire de lecteurs', 'cette hausse est ajoutée en ns à la courbe croisée')) { if (-not $c12.Contains($p)) { $iBad += "CHANGELOG : $p" } }
Chk 'I1' ($iBad.Count -eq 0) "entrees anglaises dans la section rc2 de 019 ; CHANGELOG 12.11 (Ameliorations, A savoir) ; ecarts : $(Get-List $iBad)"

"=== bilan logic-cible-facteur : $($script:NChk - $script:Fail) conformes sur $($script:NChk)$(if ($script:Fail) { " ; NON CONFORMES : $($script:FailIds -join ', ')" }) ; $([int]$sw.Elapsed.TotalSeconds) s"
if ($script:Fail) { exit 1 }
