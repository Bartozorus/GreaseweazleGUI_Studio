# ============================== FONCTIONS : CONTROLE APRES ECRITURE ============

function Get-WriteCheckBlocker([string]$path, [string]$fmt) {
    # Raison pour laquelle l analyse de flux (calibree MFM double densite, cellule 2 us) ne s applique pas ; $null sinon
    if ($chkWHard.Checked) { return (T 'secteurs durs') }
    if ($chkWTG43.Checked) { return (T 'lecteur 8 pouces (TG43)') }
    $hd = Get-HighDensityReason $path $fmt
    if ($hd) { return $hd }
    # 12.10 (lot 1, B1) : codage de l image par Get-ImageEncoding (format explicite de la table, sinon format implicite de
    # l extension, sinon en-tete HFE, IMD ou D88) ; textes inchanges, l image FM (SSD, DSD, HFE, IMD, D88) s y ajoute.
    # GCR et FM : les criteres sont ceux du MFM. Piste 0 en FM, les autres en MFM (codage fm0 de la table : tsc.flex.*,
    # olivetti.m20...) : la piste 0 serait jugee avec les criteres du MFM et pourrait etre reecrite a tort ; controle bloque
    # pour tout le format
    $ext = [System.IO.Path]::GetExtension($path).ToLower()
    $ie = Get-ImageEncoding $path $fmt
    $fx = ($fmt -and $fmt -ne '(auto)')
    if ($ie.Enc -eq 'gcr') { if ($fx) { return ((T "format GCR {0}") -f "$fmt") }; return ((T "image GCR {0}") -f "$ext") }
    if ($ie.Enc -eq 'fm') { if ($fx) { return ((T "format FM {0}") -f "$fmt") }; return ((T "image FM {0}") -f "$ext") }
    if ($ie.Enc -eq 'fm0' -and $fx) { return ((T "piste 0 en FM, format {0}") -f "$fmt") }
    # Images GCR sans format implicite de gw (G64, NIB, WOZ), et extension GCR avec un format MFM explicite, comme en 12.8
    if (@('.d64', '.d71', '.g64', '.nib', '.woz', '.do', '.po') -contains $ext) { return ((T "image GCR {0}") -f "$ext") }
    try {
        if ($ext -eq '.scp' -and $script:ScpStatsOk -and (Test-ScpHighDensity $path)) { return (T 'flux SCP haute densité') }
    } catch { }
    return $null
}

function New-WriteCheck([string[]]$base, [string]$image, [string]$userTSpec, [int]$max, [string[]]$readOpts, $headPrecomp, [string]$eraseMode = '') {
    # $headPrecomp : ecriture lente, --precomp par tete logique (0, 1 -> profil ou $null) ; $base est alors sans --precomp
    # 12.8.2 : $eraseMode, effacement des reecritures (Invoke-WriteCheckAnalysis) : 'hfreq' (double densite) ou 'pre'
    # (haute densite, flux SCP de densite inconnue, secteurs durs, TG43, --densel : Get-EraseMode) ; vide : d apres l image
    # et le format de l onglet (150). Revue 12.8.2 : jamais le repli « pistes de l image inconnues » de l ecriture
    # (Start-ImageWrite, $emCheck) : les pistes faibles sont toujours connues
    $script:WriteTracks = @{}; $script:WriteRetries = @{}   # rien d une ecriture precedente dans le perimetre
    if (-not $eraseMode) { $eraseMode = Get-EraseMode (Test-ImageHighDensity $image $cmbWFmt.Text) }
    $script:Rep = @{
        Base = @($base); Image = $image; UserTSpec = $userTSpec; Max = [math]::Max(0, $max); EraseMode = $eraseMode
        Common = @(Get-CommonArgs); ReadOpts = @($readOpts)   # lecteur et port memorises au clic : les relectures visent le meme disque
        HeadPrecomp = $headPrecomp; Written = @{}              # Written : pistes ecrites, cumulees sur les commandes (ecriture lente)
        Round = 0; Scope = $null; Weak = @(); State = @{}; Retries = @{}; Rewrites = @{}
        Pending = (New-Object System.Collections.Queue); Scps = @(); Safety = $false; Measured = 0
        StrictLeft = @(); StrictOff = 0                        # 12.12 rc8 : critere renforce d une ecriture pour un lecteur cible (Get-TargetStrictKeys)
        # 12.12 rc9 (verification du contenu, etape 2) : ByContent, ecriture sans la verification de gw (Start-ImageWrite)
        ByContent = $false
        # Zone instable relue sur la copie = defaut de la copie, sauf source capable d en porter (voir Set-CopyUnstable)
        UnstDefect = (-not (Test-SourceMayHaveWeak $image)); NoJudge = $null; SrcWeak = $null
        SrcOver = $null                                        # 12.8.2 : pistes deja hors norme dans la source (Test-SrcOverErr)
        IpfProt = $null                                        # 12.13 rc7 : pistes protegees d un IPF, aussi dans Ignore (Set-WriteIpfIgnore)
        SrcJit = $null; SrcLim = $null                         # 12.15 rc3 : copie de flux : jitter des pistes deja au-dela du seuil dans la source ; celles qui ne sont plus reecrites (Get-SrcLimitNoRewrite)
        # 12.15 rc2 (A3, A4) : restauration en copie de flux (Set-RestoreRepRules, 300) : SpliceRef, original auquel le contenu
        # de la copie est compare (Start-ContentRef) ; JoinRef, plages du raccord de l original (tolerance, Read-ScpFile)
        SpliceRef = $null; JoinRef = $null
        Unf = $null                                            # 12.15 rc3 : pistes non formatees de l original (Set-RestoreRepRules, 300)
    }
    # Une mesure continue de l onglet Qualite ecraserait le resultat du controle : elle est arretee
    $script:AlignLoop = $false; $script:AlignNextAt = $null; $script:AlLastMove = 0
    # 12.11 (L11) : ecriture suivie par la barre de l onglet (Start-WriteProgress, 160, appelee juste avant) : libelle et
    # barre sont les siens ; restauration (barre de l onglet non posee) : libelle de la 12.10, barre masquee
    if (-not $script:WriteProg) {
        $lblWCal.Text = (T 'Écriture en cours, contrôle de toutes les pistes ensuite.')
        $pbWCal.Visible = $false; $lblWCal.Visible = $true
    }
    # 12.8 (lot 3a) : resultat de l onglet Qualite grise et marque « controle en cours » pendant l ecriture et le controle
    Set-QualityPending 'check'
}

function Test-SourceMayHaveWeak([string]$path) {
    # Sources dont gw ecrit les zones faibles comme une zone sans flux (une transition toutes les 32 cellules, track.py
    # MasterTrack.force_random_weak), relue volontairement instable : IPF (CAPS), HFE v3 (opcode Rand), EDSK (secteur
    # stocke en plusieurs copies). Flux .raw, .kf, .a2r, .ctr : non analyses. Fichier illisible : prudence.
    $ext = [System.IO.Path]::GetExtension($path).ToLower()
    if (@('.ipf', '.raw', '.kf', '.a2r', '.ctr') -contains $ext) { return $true }
    if (@('.hfe', '.dsk', '.edsk') -notcontains $ext) { return $false }
    try {
        $fs = [System.IO.File]::OpenRead($path)
        try { $b = New-Object byte[] 16; $n = $fs.Read($b, 0, 16) } finally { $fs.Dispose() }
        $s = [System.Text.Encoding]::ASCII.GetString($b, 0, $n)
        return ($s.StartsWith('HXCHFEV3') -or $s.StartsWith('EXTENDED CPC DSK'))
    } catch { return $true }
}

function Test-RepFakeIndex($rep) {
    # 12.8.2 (S11) : relectures du controle avec un index simule (--fake-index des options de relecture, Rep.ReadOpts, ou
    # de l ecriture, Rep.Base) : la jonction d ecriture n est pas a l index relu, la zone de l index est comptee
    return (@(@($rep.ReadOpts) + @($rep.Base) | Where-Object { "$_" -match '^--fake-index=' }).Count -gt 0)
}

function Test-SrcOverErr($m) {
    # 12.8.2 (decision du 27/10/2026) : piste de la source (original en restauration, image SCP de l onglet Ecriture) deja
    # hors norme par ses erreurs, au-dela du seuil SAIN (HealthErrOk, Get-HealthLevel) : protection (Copylock) ou defaut
    # d origine, qu une reecriture ne peut pas corriger. Le controle de la copie l ignore comme une piste critique : ni
    # reecrite, ni comptee faible, sauf copie differente, absente ou illisible (Test-RepIgnored). Piste de la source
    # illisible : non (deja critique).
    return ($null -ne $m -and -not $m.Bad -and [double]$m.Ooc -gt $script:HealthErrOk)
}

function Test-RepIgnored($rep, [string]$k) {
    # 12.15 rc3 (A3) : piste que le controle ne compte pas (Rep.Ignore). Exception : piste hors norme de la source
    # (Rep.SrcOver) dont le contenu differe de l original (State[k].Content 'diff', copie d une restauration) : comptee et
    # reecrite comme une autre piste differente ; ses propres hors classe ne la font jamais reecrire. Relecture de la rc3 :
    # de meme quand elle est absente, illisible ou sans signal sur la copie alors que la source la lisait (Test-SrcOverErr) :
    # ignoree, la copie incomplete etait dite reussie
    if (-not $rep.Ignore -or -not $rep.Ignore.ContainsKey($k)) { return $false }
    if (-not $rep.SrcOver -or -not $rep.SrcOver.ContainsKey($k)) { return $true }
    $m = $rep.State[$k]
    return (-not ($m -and ([string]$m.Content -ceq 'diff' -or $m.Bad -or $m.Missing -or $m.NoSignal)))
}

function Get-RepUncompared($rep, $keys) {
    # 12.15 rc3 (A3) : copie d une restauration en copie de flux (Rep.SpliceRef) : pistes de $keys que le controle n a pas pu
    # comparer a l original (ni (a) ni (b)) alors que leur mesure les ferait compter saines : un decalage n y serait pas
    # vu, elles ne sont pas comptees comme saines et sont citees a part. Piste hors norme de l original (Rep.SrcOver) :
    # citee quel que soit son niveau. Hors compte ici : piste non formatee (Rep.Unf), illisible ou sans signal, faible, non
    # jugee. 12.15 (etape 12p) : une piste a zones de vitesse decalee en est, meme aux zones reproduites : elles ne disent rien
    # d un decalage a l index. Comparaison non faite pour toute la copie (options, original illisible) : seulement les pistes
    # hors norme. Rend les pistes triees
    $out = @()
    if (-not $rep -or -not $rep.SpliceRef) { return $out }
    $c = $rep.Content; $done = [bool]($c -and $c.Orig -and -not $c.Why)
    foreach ($k0 in @($keys)) {
        $k = [string]$k0; $m = $rep.State[$k]
        if (-not $m -or $m.Bad -or $m.Missing -or $m.NoSignal -or ($rep.Unf -and $rep.Unf.ContainsKey($k))) { continue }
        $ov = [bool]($rep.SrcOver -and $rep.SrcOver.ContainsKey($k))
        if ($done) {
            if ($c.Done.ContainsKey($k) -or $c.Slip.ContainsKey($k)) { continue }
        } elseif (-not $ov) { continue }
        if (-not $ov -and ([int]$m.Level -ge 1 -or $m.Unjudged -or ($m.Weak -and (Test-RepIgnored $rep $k)))) { continue }
        $out += $k
    }
    $s = Sort-TrackKeys $out
    return @($s)
}

function Set-WriteIpfIgnore($rep, [string]$image) {
    # 12.13 rc7 : ecriture d une image IPF, au lancement du controle (Start-ImageWrite, 140) : pistes de densite autre que
    # la densite standard dans l image (Get-IpfProtectedKeys, 274 : protection contre la copie, bruit). Leurs intervalles
    # hors classe, voulus, etaient comptes comme des erreurs : piste faible sur toute disquette, trois reecritures pour
    # rien. Elles rejoignent les pistes que le controle ne compte pas (Rep.Ignore : ni reecrites, ni comptees, ni dans
    # les zones, la verification du contenu ou le critere renforce d un lecteur cible), avec leur ligne propre (Rep.IpfProt).
    # Rep.Ignore est remplace par une copie completee (l ensemble d une image flux n est jamais modifie). Rend le nombre
    # de pistes ajoutees ; 0 : autre image, IPF illisible ou sans piste protegee (rien ne change)
    if (-not $rep) { return 0 }
    $pk = Get-IpfProtectedKeys $image
    if ($pk.Count -eq 0) { return 0 }
    $ig = @{}
    if ($rep.Ignore) { foreach ($k in @($rep.Ignore.Keys)) { $ig[[string]$k] = $true } }
    foreach ($k in @($pk.Keys)) { $ig[[string]$k] = $true }
    $rep.Ignore = $ig; $rep.IpfProt = $pk
    return $pk.Count
}

function Get-IpfZoneDiffs($rep, $expected) {
    # 12.15 rc3 (P8) : pistes protegees d un IPF (Rep.IpfProt) relues au controle : zones de densite de la relecture (flux des
    # SCP du controle) comparees a celles du flux que gw tire de l image (Get-ContentRef ; Get-ScpCellZones et
    # Test-ScpZoneMatch, 190). Tolerance ScpCzDiffCross : la reference n est pas une lecture du lecteur qui relit. Zone
    # absente, zone en plus ou vitesse ecartee seulement : irregularite et erreurs des zones ne sont pas comparees (Disp,
    # OutDisp et Ooc de la reference neutralises), une conversion n en a pas. Rend @{ Diff : un texte « piste (ecarts) » par piste qui
    # differe ; Nm : pistes dont la relecture n est pas mesurable (effacee, illisible), donc non comparees }, vides pour une
    # image sans piste protegee, sans conversion lisible, une piste sans zone dans l image ou absente de la relecture.
    # Constat seul : ne change ni l etat des pistes ni les reecritures
    $out = @{ Diff = @(); Nm = @() }
    if (-not $rep.IpfProt -or -not $rep.Content -or $rep.Content.Orig) { return $out }
    $keys = @($expected | Where-Object { $rep.IpfProt.ContainsKey([string]$_) })
    if ($keys.Count -eq 0) { return $out }
    $ref = Get-ContentRef $rep
    if ($null -eq $ref) { return $out }
    $rz = @{}; $fx = @{}
    foreach ($k in $keys) {
        $rt = $ref.Tracks[[int](Get-TrackKeyOrder $k)]
        if ($null -eq $rt -or $rt.Count -eq 0) { continue }
        $fl = New-Object 'System.Collections.Generic.List[int[]]'; foreach ($x in $rt) { $fl.Add([int[]]$x.Flux) }
        $z = Get-ScpCellZones $fl
        if (-not $z.Ok -or @($z.Zones).Count -eq 0) { continue }
        $rz[[string]$k] = @{ OutDisp = [double]::NaN; Zones = @(foreach ($y in @($z.Zones)) { @{ T0 = $y.T0; T1 = $y.T1; Off = $y.Off; Disp = [double]::NaN; Ooc = [double]::PositiveInfinity } }) }
    }
    if ($rz.Count -eq 0) { return $out }
    foreach ($scp in @($rep.Scps)) {
        $d = [System.IO.File]::ReadAllBytes($scp)
        foreach ($k in @($rz.Keys)) { $q = Read-ScpTrackFlux $scp ([int](Get-TrackKeyOrder $k)) $d; if ($q.Count -gt 0) { $fx[$k] = $q } }
    }
    foreach ($k in $keys) {
        if (-not $fx.ContainsKey([string]$k)) { continue }
        $c = Get-ScpCellZones $fx[[string]$k]
        if (-not $c.Ok) { $out.Nm += [string]$k; continue }
        $v = Test-ScpZoneMatch $rz[[string]$k] $c $false
        if (-not $v.Ok) { $out.Diff += "$k ($(@($v.Why) -join (T ' ; ')))" }
    }
    return $out
}

function Set-CopyUnstable($rep, [string]$k, $m) {
    # gw ecrit un tour fige de la source : une zone instable d un tour a l autre relue sur la copie ne vient pas de la
    # source quand celle-ci n en contient pas a cette piste (image secteur, HFE v1/v2, piste stable d un SCP analyse).
    # Elle signale alors un defaut de la copie (usure ou defaut localise) : la piste est faible et reecrite.
    # Pistes instables, critiques ou (12.8.2) deja hors norme de la source (Rep.Ignore) : traitees a part. Non jugees
    # (Unjudged : ni reecrites ni comptees saines) : source qui peut porter des zones faibles (Test-SourceMayHaveWeak), SCP
    # non analysable, piste que la source porte avec une courte zone instable ou que l analyse n a pas pu mesurer
    # (Rep.NoJudge).
    if (-not $m -or $m.Bad -or -not $m.Weak) { return }
    if ($rep.Ignore -and $rep.Ignore.ContainsKey($k)) { return }
    if (-not $rep.UnstDefect -or ($rep.NoJudge -and $rep.NoJudge.ContainsKey($k))) { $m.Unjudged = $true; return }
    $m.CopyDefect = $true
    if ($m.Level -lt 1) { $m.Level = 1 }
}

function Set-RepZoneVerdicts($rep, $expected, $tracks) {
    # 12.15 rc2 (B1) : restauration en copie de flux, pistes a zones de cellule decalee de l original (Rep.ZoneRef, pose
    # par Set-RestoreRepRules, 300 ; rien pour une autre ecriture) : zones de la piste relue (Get-ScpCellZones, 190, flux du
    # SCP du controle) comparees a celles de l original (Test-ScpZoneMatch, tolerance selon Rep.ZoneSame). Zones
    # reproduites : niveau de la piste refait sur ses hors classe hors des zones et dans les zones a leur cellule locale
    # (Get-ScpZoneTrackOoc), et son jitter de meme (Get-ScpZoneTrackJ) ; le reste (trous, stabilite, zone instable) juge
    # comme avant : la regle de zone seule ne rend jamais une piste saine. Zones non reproduites : piste faible (a
    # surveiller au moins), reecrite. Resultat par
    # piste dans Rep.ZoneRes (verdict de la restauration, Finish-Restore, 300), une ligne de journal par piste
    if (-not $rep.ZoneRef -or $rep.ZoneRef.Count -eq 0) { return }
    if (-not $rep.ZoneRes) { $rep.ZoneRes = @{} }
    foreach ($k in @($expected)) {
        if (-not $rep.ZoneRef.ContainsKey($k)) { continue }
        $m = $rep.State[$k]
        if ($m) { $m.AllSkip = $true }                    # 12.15 rc3 : ecart de tous les intervalles sans objet (Get-AllDevCells, 190)
        if (-not $m -or $m.Bad -or $m.Missing) { $rep.ZoneRes[$k] = @{ Ok = $false; Why = @(); MaxDiff = 0.0; Same = [bool]$rep.ZoneSame }; continue }
        $tn = Get-TrackKeyOrder $k
        $cz = $null
        try {
            $fx = $null
            foreach ($scp in @($rep.Scps)) { $q = Read-ScpTrackFlux $scp $tn; if ($q.Count -gt 0) { $fx = $q } }
            if ($fx) { $cz = Get-ScpCellZones $fx @(foreach ($x in @($tracks[$tn])) { [double]$x.Cell }) }
        } catch { $cz = $null }
        $v = Test-ScpZoneMatch $rep.ZoneRef[$k] $cz ([bool]$rep.ZoneSame)
        $rep.ZoneRes[$k] = $v
        if ($v.Ok) {
            $sj = $m.Stab; if ($m.ContainsKey('StabJ')) { $sj = $m.StabJ }
            # Cloture de l etape 2 : jitter juge hors des zones et dans chaque zone a sa cellule locale (Get-ScpZoneTrackJ,
            # 190), comme l original (Complete-RestoreRead, 300)
            $m.CzOoc = Get-ScpZoneTrackOoc $m $cz; $m.CzJ = Get-ScpZoneTrackJ $m $cz
            # Cloture de l etape 4 : copie relue par le lecteur qui a lu l original (Rep.ZoneSame) : hors classe locaux au plus
            # ceux de l original (Rep.ZoneOocRef, Complete-RestoreRead) + ScpCzOocTol par tour : ils viennent de la protection
            # reproduite, ils ne comptent pas au-dela de HealthErrOk (copie fidele, jamais reecrite pour eux seuls)
            $eo = [double]$m.CzOoc
            if ($rep.ZoneSame -and $rep.ZoneOocRef -and $rep.ZoneOocRef.ContainsKey($k) -and $eo -le [double]$rep.ZoneOocRef[$k] + [double]$script:ScpCzOocTol) { $eo = [math]::Min($eo, [double]$script:HealthErrOk) }
            $m.Level = Get-HealthLevel $eo $m.Dr $sj $m.CzJ
            if ($m.CopyDefect -and $m.Level -lt 1) { $m.Level = 1 }
            $dx = Format-UiNum ([double]$v.MaxDiff) '0.00'
            if ($rep.ZoneSame) { Append-Log ((T "Contrôle après écriture : piste {0} : zones de vitesse décalée de l'original reproduites (écart de {1} point(s) au plus).") -f $k, $dx) }
            else { Append-Log ((T "Contrôle après écriture : piste {0} : zones de vitesse décalée de l'original reproduites (écart de {1} point(s) au plus, mesurées par deux lecteurs différents).") -f $k, $dx) }
        } else {
            if ($m.Level -lt 1) { $m.Level = 1 }
            Append-Log ((T "Contrôle après écriture : piste {0} : zones de vitesse décalée de l'original non reproduites : {1}.") -f $k, (@($v.Why) -join (T ' ; ')))
        }
    }
}

function Merge-RepRetries {
    # Retries et pistes ecrites de la derniere ecriture gw (remis a zero a chaque nouvelle ecriture) -> cumul du controle
    $rep = $script:Rep
    if (-not $rep) { return }
    foreach ($k in @($script:WriteTracks.Keys)) { $rep.Written[$k] = $true }
    foreach ($k in @($script:WriteRetries.Keys)) {
        $n = [int]$script:WriteRetries[$k]
        if (-not $rep.Retries.ContainsKey($k) -or $n -gt $rep.Retries[$k]) { $rep.Retries[$k] = $n }
    }
    if ($rep.Pat -and $rep.Pat.Run) { Move-PatternDirect $rep }   # 12.15 rc3 : reecriture depuis l image finie (143)
}

function Add-RepReads($groups, [string]$extras) {
    # Relectures en flux d un groupe de TSPEC, un fichier SCP par commande
    $rep = $script:Rep
    if (-not (Test-Path -LiteralPath $script:TempDir)) { [void](New-Item -ItemType Directory -Path $script:TempDir -Force) }
    $rep.Scps = @(); $i = 0
    foreach ($g in @($groups)) {
        $scp = Join-Path $script:TempDir ("check-r{0}-{1}.scp" -f $rep.Round, $i)
        if (Test-Path -LiteralPath $scp) { Remove-Item -LiteralPath $scp -Force }
        $rep.Pending.Enqueue([string[]](@('read') + $rep.Common + $rep.ReadOpts + @('--revs=3', "--tracks=$g$extras", "`"$scp`"")))
        $rep.Scps += $scp; $i++
    }
}

function Start-RepPending {
    # Une etape de chaine par commande en file, puis l analyse
    $rep = $script:Rep
    # 12.11 (L11) : passe du controle dans la barre de l onglet (Step-WriteProgress, 160) : plan de ses commandes, file de
    # la passe inchangee ; affichage seulement
    Step-WriteProgress @($rep.Pending.ToArray())
    $script:Chain.Clear()
    for ($i = 0; $i -lt $rep.Pending.Count; $i++) { $script:Chain.Enqueue({ Invoke-RepNextCmd }) }
    $script:Chain.Enqueue({ Invoke-WriteCheckAnalysis })
    Invoke-NextChainStep
}

function Invoke-RepNextCmd {
    $rep = $script:Rep
    if (-not $rep -or $rep.Pending.Count -eq 0) { return }
    Merge-RepRetries
    $cmd = [string[]]$rep.Pending.Dequeue()
    # 12.15 rc3 : table par motif : reecriture depuis l image, et non depuis le flux prepare : a noter a sa fin (Merge-RepRetries)
    if ($rep.Pat) { $rep.Pat.Run = [bool]($cmd[0] -eq 'write' -and $cmd[$cmd.Length - 1] -cne "`"$($rep.Pat.File)`"") }
    if ($rep.Round -eq 0) { $lblWCal.Text = (T 'Contrôle après écriture : relecture de toutes les pistes...') }
    # 12.11 rc7 (R16) : passe 1 avec des zones ecartees de l attendu (Start-WriteZonePass) : pistes faibles et pistes des zones
    elseif ((Get-RepPassWhat $rep) -and $cmd[0] -eq 'write') { $lblWCal.Text = ((T "Contrôle après écriture : réécriture {0}/{1} de {2} piste(s) ({3})...") -f "$($rep.Round)", "$($rep.Max)", "$($rep.Weak.Count)", (Get-RepPassWhat $rep)) }
    elseif ($rep.HardPass -and $cmd[0] -eq 'erase') { $lblWCal.Text = ((T "Contrôle après écriture : effacement renforcé avant la réécriture {0}/{1} de {2} piste(s) ({3})...") -f "$($rep.Round)", "$($rep.Max)", "$($rep.Weak.Count)", $(if (Get-RepPassWhat $rep) { Get-RepPassWhat $rep } else { (T 'pistes faibles') })) }   # 12.15 rc3
    elseif ((Get-RepPassWhat $rep) -and $cmd[0] -eq 'erase') { $lblWCal.Text = ((T "Contrôle après écriture : effacement haute fréquence avant la réécriture {0}/{1} de {2} piste(s) ({3})...") -f "$($rep.Round)", "$($rep.Max)", "$($rep.Weak.Count)", (Get-RepPassWhat $rep)) }
    elseif ($cmd[0] -eq 'write') { $lblWCal.Text = ((T "Contrôle après écriture : réécriture {0}/{1} de {2} piste(s) faible(s)...") -f "$($rep.Round)", "$($rep.Max)", "$($rep.Weak.Count)") }
    elseif ($cmd[0] -eq 'erase') { $lblWCal.Text = ((T "Contrôle après écriture : effacement haute fréquence avant la réécriture {0}/{1} de {2} piste(s) faible(s)...") -f "$($rep.Round)", "$($rep.Max)", "$($rep.Weak.Count)") }
    else { $lblWCal.Text = ((T "Contrôle après écriture : remesure {0}/{1} de {2} piste(s)...") -f "$($rep.Round)", "$($rep.Max)", "$($rep.Weak.Count)") }
    Set-QualityRunText $lblWCal.Text                      # 12.8 (lot 3a) : etape du controle sur la carte de l onglet Qualite
    Start-Gw $cmd
}

function Enter-CheckTab {
    # 12.10 (lot 1, E11) : onglet Qualite & alignement affiche pendant la relecture du controle apres ecriture, pour tout
    # controle hors restauration (ECRIRE, Bibliotheque, controle impose : E11-2) ; onglet d avant memorise pour le retour
    # (Exit-CheckTab). Restauration exclue (E11-3) : pages verrouillees par Set-RsLock, etape « Controler toutes les
    # pistes » de l onglet Restauration
    if ($script:Restore -or $script:CheckTabReturn) { return }
    # 12.12 rc9 : ecriture suivie sur la page « Ecrire » (147) : elle montre l avancement, puis son ecran de fin
    if ($tabWr -and $tabs.SelectedTab -eq $tabWr) { return }
    $script:CheckTabReturn = $tabs.SelectedTab
    if ($tabs.SelectedTab -ne $tabAl) { Show-Tab $tabAl }
}

function Exit-CheckTab([switch]$Stay) {
    # 12.10 (lot 1, E11) : fin, arret ou erreur du controle : retour a l onglet d avant (E11-1), sauf si l utilisateur en a
    # choisi un autre entre-temps (onglets actifs entre deux commandes gw ; Set-Busy inchange)
    # 12.12 rc9 (demande de l utilisateur, 29/11/2026) : Stay, fin du controle (Complete-WriteCheck) : l onglet Qualite
    # reste affiche, avec le resultat de la disquette ecrite ; seul un arret (Stop-WriteCheck) ramene a l onglet d avant
    $t = $script:CheckTabReturn; $script:CheckTabReturn = $null
    if ($Stay) { return }
    if ($t -and $t -ne $tabAl -and $tabs.SelectedTab -eq $tabAl -and $tabs.TabPages.Contains($t)) { $tabs.SelectedTab = $t }
}

function Start-WriteCheck {
    if ($null -ne $script:UiMarks) { Add-UiMark (T 'lancement du contrôle') }
    # Etape de chaine apres l ecriture initiale (code retour 0) : relecture de toutes les pistes ecrites
    $rep = $script:Rep
    if (-not $rep) { return }
    Merge-RepRetries
    if (-not $script:ScpStatsOk) {
        Append-Log (T 'Contrôle après écriture : module d''analyse SCP indisponible, contrôle ignoré.'); $script:Rep = $null; Set-QualityStale 'checkabort'
        if ($script:Restore) { Stop-Restore (T 'contrôle des pistes indisponible') }
        return
    }
    # Perimetre = pistes que gw a reellement ecrites (lignes « Writing Track » ; une piste vide effacee n en a pas),
    # limitees a l image quand ses pistes sont connues. A defaut : pistes de l image, puis 80 x 2.
    # 12.8 (FIX-PISTES, essai du 21/10/2026) : toujours limite aux pistes retenues par c= et h= du champ Pistes (ecriture de
    # c=0:h=0 dont la piste est vide dans l image : 158 pistes de l image relues auparavant) ; c= illisible : non limite
    $img = Get-ImageTrackSet $rep.Image
    $sel = Get-TSpecSelection $rep.UserTSpec
    if (@($sel.Heads).Count -eq 0) { $sel.Heads = @(0, 1) }
    $set = @{}; $cut = 0
    foreach ($k in @($rep.Written.Keys)) {
        if ($null -ne $img -and -not $img.ContainsKey($k)) { continue }
        if (Test-TSpecKey $sel $k) { $set[$k] = $true } else { $cut++ }
    }
    if ($set.Count -eq 0) {
        $all = $img
        if ($null -eq $all) {
            $all = @{}
            $n = Get-ImageCylinders $rep.Image; if ($null -eq $n) { $n = 80 }
            for ($c = 0; $c -lt [int]$n; $c++) { $all["$c.0"] = $true; $all["$c.1"] = $true }
        }
        $cut = 0
        foreach ($k in @($all.Keys)) { if (Test-TSpecKey $sel $k) { $set[$k] = $true } else { $cut++ } }
        if ($set.Count -eq 0 -and $cut -gt 0 -and -not $script:Restore) {
            # Aucune piste de l image dans le champ Pistes (piste vide de l image, effacee ou sautee par gw) : rien a relire,
            # aucun verdict ; resultat de l onglet Qualite marque perime avec la raison
            Append-Log ((T "Contrôle après écriture : aucune piste de l'image dans le champ Pistes (« {0} ») : rien à relire (piste vide de l'image, effacée ou sautée par gw).") -f "$($rep.UserTSpec.Trim())")
            $script:Rep = $null
            $pbWCal.Visible = $false; $lblWCal.Text = (T 'Contrôle après écriture : aucune piste à relire.'); $lblWCal.Visible = $true
            Set-QualityStale 'checknone'
            return
        }
    }
    $rep.Scope = $set
    $rep.Round = 0
    $groups = Get-TrackGroups @($set.Keys)                # pistes exactes ecrites, memes elements step/offsets que l ecriture
    if ($cut -gt 0) { Append-Log ((T "Contrôle après écriture : relecture en flux de {0} piste(s) de l'image, celles du champ Pistes (« {1} ») (3 tours).") -f "$($set.Count)", "$($rep.UserTSpec.Trim())") }
    else { Append-Log ((T "Contrôle après écriture : relecture en flux de {0} piste(s) de l'image (3 tours).") -f "$($set.Count)") }
    $rep.Pending.Clear()
    Enter-CheckTab                                        # 12.10 (lot 1, E11) : seulement si une relecture commence
    if ($script:FluxWrite) { $null = Test-FluxWriteGwSplice $rep }   # 12.15 rc2 (A1) : point de fin d ecriture suivi par gw, avant la reference
    # 12.12 : flux de reference de l image, a part (rc9 : lance des le clic, Start-ImageWrite). 12.15 rc3 : ecriture avec la
    # table par motif : une erreur ici n arrete pas le controle (nouvelle comparaison : Redo-PatternContent, 143)
    if ($rep.Pat) { try { if (-not $rep.Content) { Start-ContentRef $rep } } catch { $rep.Content = $null } } else { if (-not $rep.Content) { Start-ContentRef $rep } }
    Add-RepReads $groups (Get-TSpecExtras $rep.UserTSpec)
    Start-RepPending
}

function Get-TargetStrictKeys($rep, $expected, $weak) {
    # 12.12 rc8 : critere renforce du controle d une ecriture pour un lecteur cible. Le lecteur cible ne relira pas la
    # disquette sous l application : une piste saine pour le lecteur qui ecrit, mais ou il compte au moins un intervalle
    # hors classe (Ooc > 0, alors que SAIN va jusqu a HealthErrOk par tour), est reecrite elle aussi, a chaque passe, tant
    # qu il en compte. Constat a l origine : la seule piste restee marginale au lecteur cible, sur les ecritures qu il a
    # relues, etait aussi la seule ou le controle par le lecteur qui ecrit comptait des erreurs. Les intervalles de
    # la zone de l index et les intervalles reproductibles (raccord d une longue piste, protection : jusqu a 78 pistes
    # d une image) ne comptent pas, comme pour l etat de la piste. Pas pour : une autre ecriture, une piste deja faible,
    # ignoree ou non jugee, un controle sous garde-fou. Plus de $script:TargetStrictMax pistes au premier controle :
    # disquette ou lecteur bruite, le critere ne s applique pas (Rep.StrictOff : leur nombre), la fin du controle le dit
    if (-not $rep -or -not $rep.Target -or $rep.Safety -or [int]$rep.StrictOff -gt 0) { return @() }
    $wk = @{}; foreach ($k in @($weak)) { $wk[[string]$k] = $true }
    $out = @()
    foreach ($k in @($expected)) {
        if ($wk.ContainsKey([string]$k) -or ($rep.Ignore -and $rep.Ignore.ContainsKey($k))) { continue }
        $m = $rep.State[$k]
        if (-not $m -or $m.Bad -or $m.Unjudged -or [int]$m.Level -ge 1) { continue }
        if ([double]$m.Ooc -gt 0) { $out += $k }
    }
    if ([int]$rep.Round -eq 0 -and $out.Count -gt [int]$script:TargetStrictMax) { $rep.StrictOff = $out.Count; return @() }
    # Sort-TrackKeys rend son tableau enveloppe : affecte d abord, puis rendu a plat
    $sorted = Sort-TrackKeys $out
    return @($sorted)
}

function Get-TargetStrictText($rep, [bool]$gwError = $false) {
    # 12.12 rc8 : fin du controle d une ecriture pour un lecteur cible : ce que dit le critere renforce. @{ Text : suite du
    # verdict quand des pistes comptent des erreurs ('' sinon) ; Warn : la disquette est deconseillee pour un lecteur que
    # l application ne relira pas ; Note : ligne de journal quand rien n est a signaler (hors du verdict, dont la carte de
    # l onglet Qualite lit la fin) }. Rien pour une autre ecriture, apres une erreur de gw, sous garde-fou ou sans piste
    # mesuree
    $r = @{ Text = ''; Warn = $false; Note = '' }
    if (-not $rep -or -not $rep.Target -or $gwError -or $rep.Safety -or $rep.State.Count -eq 0) { return $r }
    $left = @(@($rep.StrictLeft) | Where-Object { $_ })
    if ([int]$rep.StrictOff -gt 0) {
        $r.Text = ((T " ; pour le lecteur cible {0} : {1} pistes saines comptent des erreurs, trop pour les réécrire (plus de {2}) : disquette ou lecteur bruité  ->  préférez une autre disquette pour un lecteur que l'application ne relira pas") -f "$($rep.Target)", "$($rep.StrictOff)", "$($script:TargetStrictMax)")
        $r.Warn = $true
    } elseif ($left.Count -gt 0 -and [int]$rep.Round -gt 0) {
        $r.Text = ((T " ; pour le lecteur cible {0} : {1} piste(s) comptent encore des erreurs après {2} passe(s) de réécriture : {3}  ->  préférez une autre disquette pour un lecteur que l'application ne relira pas") -f "$($rep.Target)", "$($left.Count)", "$($rep.Round)", "$(Format-TrackList $left)")
        $r.Warn = $true
    } elseif ($left.Count -gt 0) {
        $r.Text = ((T " ; pour le lecteur cible {0} : {1} piste(s) comptent des erreurs et ne sont pas réécrites : {2}  ->  préférez une autre disquette pour un lecteur que l'application ne relira pas") -f "$($rep.Target)", "$($left.Count)", "$(Format-TrackList $left)")
        $r.Warn = $true
    } elseif (@(@($rep.Weak) | Where-Object { $_ }).Count -eq 0) {
        # Rien a signaler : dit seulement quand aucune piste n est restee faible, et des seules pistes que le controle
        # juge (une piste ignoree ou non jugee, protection de l original, n est pas comptee)
        $skip = @(@($rep.State.Keys) | Where-Object { $rep.State[$_].Unjudged -or ($rep.Ignore -and $rep.Ignore.ContainsKey($_)) }).Count
        $r.Note = if ($skip -gt 0) { (T "Écriture pour le lecteur cible {0} : aucune erreur comptée sur les pistes jugées ({1} non jugée(s)).") -f "$($rep.Target)", "$skip" }
                  else { (T "Écriture pour le lecteur cible {0} : aucune erreur comptée sur les pistes relues.") -f "$($rep.Target)" }
    }
    return $r
}

function Get-TargetAsymWarn($rep, [bool]$gwError = $false) {
    # 12.12 rc10 (decision de l utilisateur du 29/11/2026) : ecriture pour un lecteur cible (Rep.Target, facteur par
    # cylindre : Rep.AsymExcess) dont l asymetrie relue par le lecteur qui ecrit est « eloignee de l attendu »
    # (Get-AsymSummary, 190 : Judge 'off'), alors que le facteur d une tete ecrite n a pas ete mesure sur la disquette
    # elle-meme (memoire en attente, $script:TargetWritePending, 172 : origine KSrc autre que 'mesure') : l application
    # ne peut pas dire que le lecteur cible la lira bien. @{ Text (suite du verdict, '' sinon) ; Warn (le verdict passe
    # au niveau « a surveiller » : disquette deconseillee pour le lecteur cible) }. Rien apres une erreur de gw
    $r = @{ Text = ''; Warn = $false }
    if ($gwError -or -not $rep -or -not $rep.Target -or -not $rep.AsymExcess) { return $r }
    $p = $script:TargetWritePending
    if (-not $p -or -not $p.H) { return $r }
    $nm = @(@($p.H.Keys) | Where-Object { $p.H[$_] -and [string]$p.H[$_].KSrc -cne 'mesure' })
    if ($nm.Count -eq 0) { return $r }
    # 12.15 rc3 : table par motif : memes pistes que le resume du controle (Show-WriteCheckTable, appelee avant, a marque
    # AsymSkip celles du flux prepare) : Get-AsymSummary decide seule s il en reste assez a juger
    $s = Get-AsymSummary @($rep.State.Keys | ForEach-Object { $rep.State[$_] })
    if (-not $s -or [int]$s.NExp -le 0 -or [string]$s.Judge -cne 'off') { return $r }
    $r.Warn = $true
    $r.Text = (T " ; pour le lecteur cible {0} : asymétrie éloignée de l'attendu sur une disquette dont le facteur n'a pas été mesuré, sa lecture par le lecteur {0} n'est pas assurée  ->  préférez une autre disquette pour un lecteur que l'application ne relira pas") -f "$($rep.Target)"
    return $r
}

function Invoke-WriteCheckAnalysis {
    if ($null -ne $script:UiMarks) { Add-UiMark (T 'analyse du contrôle') }
    $rep = $script:Rep
    if (-not $rep) { return }
    Merge-RepRetries
    if ($rep.Round -gt 0) {
        # Passe terminee : toutes ses ecritures et relectures ont rendu le code 0
        foreach ($k in @($rep.Weak)) { $rep.Rewrites[$k] = 1 + $(if ($rep.Rewrites.ContainsKey($k)) { [int]$rep.Rewrites[$k] } else { 0 }) }
    }
    $swChk = [System.Diagnostics.Stopwatch]::StartNew()   # 12.12 (vitesse) : duree au journal, case « Chrono » (Add-UiTiming, 110)
    $tracks = @{}
    $fake = Test-RepFakeIndex $rep
    $fpReads = @()   # 12.15 rc2 (C5.4, D8-l) : fichiers lus, pour l empreinte de la disquette (Update-TargetWriteFp, 172)
    # 12.15 rc2 (A3, A4) : copie d une restauration en copie de flux comparee a l original (Rep.Content.Orig) : relectures de
    # la passe lues une fois en flux brut, comparaisons a travers l index gardees pour la passe (Rep.Content.Pass, SpCache) ;
    # raccord du duplicateur recopie tolere (Rep.JoinRef, jamais avec un index simule) sur les pistes dont le decalage du
    # contenu est mesure ($jrMap, Read-ScpFile -JoinRef) ; sans decalage : aucune tolerance ($jNoD)
    $cOrig = [bool]($rep.Content -and $rep.Content.Orig -and -not $rep.Content.Why)
    $jrMap = @{}; $jNoD = @{}; $src = @{}
    if ($cOrig) {
        $rep.Content.SpCache = @{}; $rep.Content.Pass = @{}
        if ($rep.JoinRef -and $rep.JoinRef.Count -gt 0 -and -not $fake) {
            try {
                $oref = Get-ContentRef $rep
                if ($null -ne $oref) {
                    foreach ($scp in @($rep.Scps)) {
                        if (-not (Test-Path -LiteralPath $scp)) { continue }
                        $rd = Read-ScpTrackRevs $scp; $rep.Content.Pass[[string]$scp] = $rd
                        if ($null -eq $rd) { continue }
                        foreach ($tn in @($rd.Tracks.Keys)) {
                            if (-not $rep.JoinRef.ContainsKey([int]$tn)) { continue }
                            $ro = $oref.Tracks[[int]$tn]; $s = $null
                            if ($null -ne $ro -and $ro.Count -ge 2) { $s = Compare-TrackSplice $ro $rd.Tracks[$tn] }
                            $rep.Content.SpCache["$scp|$tn"] = $s
                            $dj = $null; if ($null -ne $ro) { $dj = Get-SpliceJoinShiftNs $ro $rd.Tracks[$tn] }
                            if ($null -ne $dj) { $jrMap[[int]$tn] = @{ Ranges = $rep.JoinRef[[int]$tn]; ShiftNs = [double]$dj }; $jNoD.Remove([int]$tn) }
                            elseif (-not $jrMap.ContainsKey([int]$tn)) { $jNoD[[int]$tn] = $true }
                        }
                    }
                }
            } catch { $jrMap = @{}; $jNoD = @{} }
        }
    }
    foreach ($scp in $rep.Scps) {
        if (-not (Test-Path -LiteralPath $scp)) { Append-Log (T 'Contrôle après écriture : fichier SCP absent, analyse impossible.'); Stop-WriteCheck; return }
        try {
            if ($jrMap.Count -gt 0) { $t = Read-ScpFile $scp -NoIndexZone:$fake -JoinRef $jrMap } else { $t = Read-ScpFile $scp -NoIndexZone:$fake }
        } catch { Append-Log ((T "Contrôle après écriture : {0}") -f "$($_.Exception.Message)"); Stop-WriteCheck; return }
        foreach ($tn in $t.Keys) { $tracks[[int]$tn] = $t[$tn]; $src[[int]$tn] = [string]$scp }
        $fpReads += , @{ Path = [string]$scp; Tracks = $t }
    }
    # Pistes attendues : premier controle = image (ou TSPEC utilisateur relu, limite a l image) ; ensuite = pistes reecrites
    if ($rep.Round -eq 0) { $expected = @($rep.Scope.Keys) } else { $expected = @($rep.Weak) }
    $expected = Sort-TrackKeys $expected
    $watch = @(); $crit = @(); $healthy = 0
    foreach ($k in $expected) {
        $tn = Get-TrackKeyOrder $k
        if ($tracks.ContainsKey($tn)) { $m = Get-TrackMetrics $tracks[$tn] }
        else { $m = Get-TrackMetrics @(); $m.Missing = $true }
        Set-CopyUnstable $rep $k $m
        $rep.State[$k] = $m
    }
    # 12.15 rc2 (A3, A4) : copie d une restauration : contenu compare a l original avant les zones (la garde de la tolerance
    # en depend), puis tolerance (lecture) -> zones (B1) -> niveau (StabJ, Get-TrackMetrics). Piste dont le raccord recopie
    # a ete tolere : gardee seulement si son contenu est celui de l original par (a) (sauf piste a zones) et par (b) ;
    # sinon relue sans la tolerance
    if ($cOrig) {
        Add-ContentCheck $rep $expected
        if ($jrMap.Count -gt 0 -or $jNoD.Count -gt 0) { Set-ContentJoinTolGuard $rep $expected $tracks $src $fake $jNoD }
    }
    Set-RepZoneVerdicts $rep $expected $tracks   # 12.15 rc2 (B1) : restauration, pistes a zones de l original
    # 12.15 rc2 (C5.4, D8-l) : empreinte de la disquette ecrite pour un lecteur cible, prise sur cette relecture ; une erreur
    # laisse la memoire sans empreinte (regle d avant), jamais le controle arrete
    try { Update-TargetWriteFp $rep $fpReads } catch { }
    try { Set-TargetWriteSame $rep $fpReads } catch { }   # etape 12u : ecritures precedentes de la meme image (172)
    if ($chkTime -and $chkTime.Checked) { Add-UiTiming (T 'analyse des pistes relues au contrôle') $swChk.Elapsed.TotalMilliseconds }
    # 12.12 : contenu compare au flux de reference. rc9 (etape 2) : une piste sure dont le contenu differe de l image
    # devient illisible (critique, Set-ContentVerdicts), avant le classement : elle est reecrite avec les pistes faibles,
    # puis relue et comparee de nouveau. rc10 : la comparaison decide seule (la verification de gw, qui reessaie jusqu a
    # une lecture reussie, acceptait des pistes que la relecture du controle trouvait encore differentes a chaque tour).
    # Une erreur ici arrete la comparaison (Rep.Content.Why), jamais le controle
    if (-not $cOrig) { Add-ContentCheck $rep $expected }
    if ($rep.Pat) { Redo-PatternContent $rep $expected }   # 12.15 rc3 : reference du controle en defaut (143)
    $cdiff = @()
    try { $cdiff = @(Set-ContentVerdicts $rep $expected) } catch { if ($rep.Content) { $rep.Content.Why = "$($_.Exception.Message)" } }
    # 12.15 rc3 : table par motif : pistes du flux prepare verifiees ou non (143), hors de la garde ci-dessus ; constat a la relecture
    if ($rep.Pat) { $null = Set-PatternVerdicts $rep $expected }
    if ($rep.Round -eq 0 -and $script:TargetWritePending -and $script:TargetWritePending.Pat) { Invoke-PatternReadback $rep }
    # 12.15 rc2 (A3) : copie d une restauration : lignes de la comparaison a l original ; « seront reecrites » seulement
    # quand une passe suit : lignes dites ici a la derniere passe, sinon plus bas ($cPend)
    $cPend = $false
    if ($cOrig) {
        if ($rep.Round -ge $rep.Max) { foreach ($l in @(Get-ContentSpliceLines $rep $expected $cdiff $false)) { Append-Log $l } } else { $cPend = $true }
    } elseif ($cdiff.Count -gt 0) { Append-Log ((T "Vérification du contenu : le contenu de {0} piste(s) diffère de l'image, piste(s) traitée(s) comme illisible(s) : {1} (blocs différents : {2})") -f "$($cdiff.Count)", "$(Format-TrackList $cdiff)", (Get-ContentDiffCounts $rep $cdiff)) }
    # 12.15 rc3 (A3) : pistes non comparees a l original et pistes non formatees : jamais comptees saines, citees a part
    $unc = @(Get-RepUncompared $rep $expected)
    $unf = @($expected | Where-Object { $rep.Unf -and $rep.Unf.ContainsKey([string]$_) })
    foreach ($k in $expected) {
        $m = $rep.State[$k]
        if ($m.Bad -or $m.Level -ge 2) { $crit += $k } elseif ($m.Level -eq 1) { $watch += $k }
        elseif ($unc -notcontains $k -and $unf -notcontains $k -and -not $m.Unjudged -and -not ($m.Weak -and $rep.Ignore -and $rep.Ignore.ContainsKey($k)) -and -not ($rep.IpfProt -and $rep.IpfProt.ContainsKey($k))) { $healthy++ }   # 12.13 rc7 : piste protegee d un IPF, jamais saine (non jugee)
    }
    $unjK = @($expected | Where-Object { $rep.State[$_].Unjudged -and -not $rep.State[$_].Bad -and $rep.State[$_].Level -lt 1 })
    if ($unjK.Count -gt 0 -and $rep.Round -eq 0) { Append-Log ((T "Contrôle : zone instable sur {0} piste(s) non jugée(s) ({1}) : la source peut en contenir (protection) sans que l'application puisse le vérifier. Ni réécrites ni comptées comme saines.") -f "$($unjK.Count)", "$(Format-TrackList $unjK)") }
    $defK = @($expected | Where-Object { $rep.State[$_].CopyDefect })
    if ($defK.Count -gt 0) { Append-Log ((T "Contrôle : zone instable d'un tour à l'autre sur la copie, piste(s) {0} : la source n'en contient pas, défaut probable du support. Ces pistes sont traitées comme faibles.") -f "$(Format-TrackList $defK)") }
    # 12.8.2 (S11, S12) : hors classe de la zone de l index (jonction d ecriture de gw) ecartes du comptage, avec la
    # distance a l index la plus grande, et pistes dont la stabilite n a pas pu etre mesuree sur tours alignes : une
    # ligne par analyse ; index simule : une ligne au premier controle
    # 12.10 (S13) : so / sot, hors classe reproductibles retires ; sov, pistes au-dela du plafond ScpStructMax par tour (tout
    # compte), sauf celles que le controle ne compte pas (Rep.Ignore : deja critiques, non reproductibles ou hors norme dans
    # la source, ligne a part)
    $zo = 0; $zt = 0; $zf = 0; $fb = @(); $so = 0; $sot = 0; $sov = @(); $soL = @()   # 12.15 rc2 (D8-f) : soL, pistes nommees au journal
    $fbN = @(); $fbM = 0.0   # 12.15 rc2 (C4b) : pistes en repli dont la stabilite n est pas comptee (StabJ < Stab), plus grand ecart
    foreach ($k in $expected) {
        $ms = $rep.State[$k]; $z = [int]$ms.ZoneOoc
        if ([int]$ms.StructOoc -gt 0) { $so += [int]$ms.StructOoc; $sot++; $soL += $k }
        if ([int]$ms.StructOver -gt 0 -and -not ($rep.Ignore -and $rep.Ignore.ContainsKey($k)) -and -not ($rep.ZoneRes -and $rep.ZoneRes.ContainsKey($k) -and $rep.ZoneRes[$k].Ok)) { $sov += $k }   # 12.15 rc2 (B1) : zones reproduites, comptees a part
        if ($z -gt 0) { $zo += $z; $zt++; if ([int]$ms.ZoneFarNs -gt $zf) { $zf = [int]$ms.ZoneFarNs } }
        if ($ms.StabFallback) {
            if ($null -ne $ms.StabJ -and [double]$ms.StabJ -lt [double]$ms.Stab) { $fbN += $k; if ([double]$ms.Stab -gt $fbM) { $fbM = [double]$ms.Stab } } else { $fb += $k }
        }
    }
    if ($zo -gt 0) { Append-Log ((T "Contrôle après écriture : {0} intervalle(s) hors classe du raccord d'écriture de gw, dans la zone de ± 1 ms autour de l'index (jusqu'à {2} ms), non compté(s), sur {1} piste(s) relue(s) en 3 tours.") -f "$zo", "$zt", (Format-UiNum ($zf / 1e6) '0.00')) }
    if ($so -gt 0) { Append-Log ((T "Contrôle après écriture : {0} intervalle(s) hors classe reproductibles d'un tour à l'autre à la même position, sur {1} piste(s) ({2}), non compté(s) : raccord d'écriture d'une longue piste ou protection.") -f "$so", "$sot", "$(Format-TrackList (Sort-TrackKeys @($soL)) 12)") }   # 12.10 (S13) ; 12.15 rc2 (D8-f) : pistes nommees
    if ($sov.Count -gt 0) { Append-Log ((T "Contrôle après écriture : {0} piste(s) avec plus de {1} intervalles hors classe reproductibles par tour, tous comptés comme erreurs (au-delà d'un raccord d'écriture ou d'une protection : défaut du support ou écriture à revoir) : {2}.") -f "$($sov.Count)", "$($script:ScpStructMax)", "$(Format-TrackList $sov)") }
    if ($fb.Count -gt 0) { Append-Log ((T "Contrôle après écriture : stabilité de {0} piste(s) jugée sur l'écart du nombre de flux entre les tours, faute de repère commun pour les aligner : {1}.") -f "$($fb.Count)", "$(Format-TrackList $fb)") }
    if ($fbN.Count -gt 0) { Append-Log ((T "Contrôle après écriture : stabilité non comptée dans l'état de {0} piste(s) dont les tours ne peuvent pas être alignés (écart de {1} flux au plus entre les tours) : {2}.") -f "$($fbN.Count)", "$([int]$fbM)", "$(Format-TrackList $fbN)") }   # 12.15 rc2 (C4b)
    if ($fake -and $rep.Round -eq 0) { Append-Log (T "Contrôle après écriture : index simulé (--fake-index), la zone de l'index est comptée comme le reste de la piste.") }
    if ($unf.Count -gt 0 -and $rep.Round -eq 0) { Append-Log ((T "Contrôle : {0} piste(s) non formatée(s) sur l'original, non comptée(s) : {1}") -f "$($unf.Count)", "$(Format-TrackList $unf)") }
    if ($unc.Count -gt 0 -and $rep.Round -eq 0 -and (-not $rep.Content -or -not $rep.Content.Orig -or $rep.Content.Why)) { Append-Log ((T "Contrôle : copie non comparée à l'original (un décalage n'y serait pas vu) ; {0} piste(s) déjà hors norme dans l'original, non comptée(s) comme saine(s) : {1}.") -f "$($unc.Count)", "$(Format-TrackList $unc)") }
    elseif ($unc.Count -gt 0 -and $rep.Round -eq 0) { Append-Log ((T "Contrôle : {0} piste(s) non comparée(s) à l'original, non comptée(s) comme saine(s) : {1}. Un décalage n'y serait pas vu.") -f "$($unc.Count)", "$(Format-TrackList $unc)") }
    if ($rep.Ignore) {
        # Restauration d un flux ou image SCP : pistes deja critiques ou non reproductibles (zone instable), non comptees.
        # 12.8.2 (decision du 27/10/2026) : pistes deja hors norme par leurs erreurs dans la source (Rep.SrcOver, aussi dans
        # Rep.Ignore : Copylock, defaut d origine), non reecrites, signalees par une ligne a part
        # 12.13 rc7 : pistes protegees d un IPF (Rep.IpfProt) : toutes celles du controle citees a part, quel que soit leur
        # etat (non jugees), au premier controle
        $ipf = @($expected | Where-Object { $rep.IpfProt -and $rep.IpfProt.ContainsKey($_) })
        if ($ipf.Count -gt 0 -and $rep.Round -eq 0) { Append-Log ((T "Contrôle : {0} piste(s) protégée(s) contre la copie dans l'image IPF (densité non standard), non jugée(s) : ni réécrite(s) ni comptée(s) : {1}. Seul le logiciel lancé sur sa machine dit si la protection fonctionne.") -f "$($ipf.Count)", "$(Format-TrackList $ipf)") }
        # 12.15 rc3 (P8) : zones de densite de ces pistes differentes de celles de l image, ou non mesurables a la relecture :
        # une ligne chacune, simple constat ; une erreur ici ne laisse que la ligne absente
        if ($ipf.Count -gt 0 -and $rep.Round -eq 0) {
            $iz = $null; try { $iz = Get-IpfZoneDiffs $rep $ipf } catch { $iz = $null }
            $izd = @(); $izn = @(); if ($iz) { $izd = @($iz.Diff); $izn = @($iz.Nm) }
            if ($izn.Count -gt 0) { Append-Log ((T "Contrôle : zones de densité de {0} piste(s) protégée(s) de l'image IPF non mesurables à la relecture : {1}. Simple constat, sans effet sur le bilan ni sur les réécritures.") -f "$($izn.Count)", "$(Format-TrackList $izn)") }
            if ($izd.Count -gt 0) { Append-Log ((T "Contrôle : zones de densité de {0} piste(s) protégée(s) différentes à la relecture de celles de l'image IPF : {1}. Simple constat, sans effet sur le bilan ni sur les réécritures.") -f "$($izd.Count)", ($izd -join (T ' ; '))) }
        }
        # 12.15 rc3 (A3) : piste hors norme au contenu different de l original, absente ou illisible : gardee parmi les critiques (Test-RepIgnored)
        $ign = @(@($watch) + @($crit) | Where-Object { (Test-RepIgnored $rep $_) -and -not ($rep.IpfProt -and $rep.IpfProt.ContainsKey($_)) -and $unf -notcontains $_ -and $unc -notcontains $_ })
        $ovr = @($ign | Where-Object { $rep.SrcOver -and $rep.SrcOver.ContainsKey($_) })
        $ign = @($ign | Where-Object { -not ($rep.SrcOver -and $rep.SrcOver.ContainsKey($_)) })
        if ($ign.Count -gt 0 -and $rep.Round -eq 0) { Append-Log ((T "Contrôle : {0} piste(s) non reproductible(s) ou déjà critique(s) dans la source, non comptée(s) : {1}") -f "$($ign.Count)", "$(Format-TrackList $ign)") }
        if ($ovr.Count -gt 0 -and $rep.Round -eq 0) { Append-Log ((T "Contrôle : {0} piste(s) déjà hors norme dans l'original, non réécrite(s) : {1}") -f "$($ovr.Count)", "$(Format-TrackList (Sort-TrackKeys $ovr))") }
        $watch = @($watch | Where-Object { -not (Test-RepIgnored $rep $_) }); $crit = @($crit | Where-Object { -not (Test-RepIgnored $rep $_) })
    }
    $weak = Sort-TrackKeys (@($watch) + @($crit))
    # 12.15 rc2 (etape 5) : copie d une restauration : pistes seulement decalees pres de l index, deja reecrites une fois
    # pour cela sans point de fin d ecriture, retirees des reecritures (Get-SlipNoRewrite) ; elles restent critiques
    $noRew = @()
    if ($cOrig -and $rep.Content -and $rep.Content.SlipOnly -and $rep.Content.SlipOnly.Count -gt 0) { $noRew = @(Get-SlipNoRewrite $rep $weak); if ($noRew.Count -gt 0) { $weak = Sort-TrackKeys @(@($weak) | Where-Object { $noRew -notcontains [string]$_ }) } }
    # 12.15 rc3 : copie de flux : pistes a la limite de la source, retirees des reecritures ; elles restent « a surveiller »
    $limN = @(); $limL = @()
    if ($rep.SrcJit -and $rep.SrcJit.Count -gt 0) {
        $limK = @(Get-SrcLimitNoRewrite $rep $weak $expected)
        if ($limK.Count -gt 0) {
            $weak = Sort-TrackKeys @(@($weak) | Where-Object { $limK -notcontains [string]$_ })
            $limN = @($limK | Where-Object { [string]$rep.SrcLim[$_] -ceq 'near' }); $limL = @($limK | Where-Object { [string]$rep.SrcLim[$_] -cne 'near' })
        }
    }
    $lw = if ($watch.Count -gt 0) { (T ' : ') + (Format-TrackList $watch) } else { '' }
    $lc = if ($crit.Count -gt 0) { (T ' : ') + (Format-TrackList $crit) } else { '' }
    if ($rep.Round -eq 0) {
        $rep.Measured = $expected.Count
        Append-Log ((T "Contrôle complet : {0} piste(s) mesurée(s), {1} saine(s), {2} à surveiller{3}, {4} critique(s) ou illisible(s){5}.") -f "$($expected.Count)", "$healthy", "$($watch.Count)", "$lw", "$($crit.Count)", "$lc")
    } else {
        Append-Log ((T "Remesure après réécriture {0}/{1} : {2} piste(s), {3} saine(s), {4} à surveiller{5}, {6} critique(s) ou illisible(s){7}.") -f "$($rep.Round)", "$($rep.Max)", "$($expected.Count)", "$healthy", "$($watch.Count)", "$lw", "$($crit.Count)", "$lc")
    }
    if ($limN.Count -gt 0) { Append-Log ((T "Contrôle : {0} piste(s) avec un jitter déjà au-delà de {1} ns dans la source, relue(s) avec moins de {2} ns de jitter en plus et sans autre défaut : {3}. C'est la limite de la source, pas un défaut de la disquette : non réécrite(s).") -f "$($limN.Count)", "$($script:JitterStdOk)", "$($script:SrcJitterNearNs)", "$(Format-TrackList $limN)") }
    if ($limL.Count -gt 0) { Append-Log ((T "Contrôle : {0} piste(s) avec un jitter déjà au-delà de {1} ns dans la source, encore faible(s) après réécriture : {2}. C'est probablement la limite de la source : elles ne sont plus réécrites.") -f "$($limL.Count)", "$($script:JitterStdOk)", "$(Format-TrackList $limL)") }
    $rep.Weak = $weak
    # 12.12 rc8 : critere renforce d une ecriture pour un lecteur cible : pistes saines ou le controle compte des erreurs
    $strict = @(Get-TargetStrictKeys $rep $expected $weak)
    $rep.StrictLeft = $strict
    if ($expected.Count -eq 0) { Append-Log (T 'Contrôle après écriture : aucune piste mesurée.'); Complete-WriteCheck; return }
    if ($cPend -and $weak.Count -eq 0) { foreach ($l in @(Get-ContentSpliceLines $rep $expected $cdiff $false $noRew)) { Append-Log $l }; $cPend = $false }
    # 12.11 rc7 (R16) : relecture de la passe 1 d une correction par zones : jugement de chaque zone (Complete-WriteZonePass),
    # les pistes d une zone reprise rejoignent les pistes faibles de la passe suivante
    # 12.13 : a toute passe ou une zone attend son jugement (tete entiere en seconde etape, jugee a la passe 2) ; pistes
    # faibles de la relecture gardees a part ($weakOwn) : leur ligne de journal ne cite qu elles
    $weakOwn = @($weak); $rep.PassFix = @(); $rep.PassBack = @()
    if ($rep.Round -ge 1 -and $rep.ZonePass) { $weak = Complete-WriteZonePass $rep $weak; $rep.Weak = $weak }
    if ($weak.Count -gt 0) {
        # Garde-fou sur un controle large seulement : une selection de quelques pistes doit pouvoir etre reecrite
        # Garde-fou calcule aux seuils Standard : un reglage strict du jitter fait reecrire davantage, sans faux diagnostic
        # rc9 : une piste dont le contenu differe de l image compte aussi (plus de la moitie : format ou reference en cause)
        # 12.15 rc2 (C4b) : stabilite jugee StabJ (Get-TrackMetrics, 190)
        # 12.15 rc3 : piste du flux prepare non comparable ('nocmp', 143) : comme une piste differente
        # 12.15 rc3 : piste sans autre defaut que le jitter de sa source, gardee pour son contenu different (Rep.SrcDiff,
        # Get-SrcLimitNoRewrite) : ne compte pas : ni le format, ni la disquette, ni le lecteur ne sont en cause
        $weakStd = @($weak | Where-Object { $s = $rep.State[$_]; -not ($rep.SrcDiff -and [string]$rep.SrcDiff[[string]$_] -ceq 'near') -and ([string]$s.Content -ceq 'nocmp' -or $s.Bad -or [string]$s.Content -ceq 'diff' -or (Get-HealthLevel $s.Ooc $s.Dr $(if ($null -ne $s.StabJ) { $s.StabJ } else { $s.Stab }) $s.J $script:JitterStdOk $script:JitterStdWatch) -ge 1) })
        if ($rep.Round -eq 0 -and $expected.Count -ge 20 -and $weakStd.Count * 2 -gt $expected.Count) {
            $rep.Safety = $true
            if ($cPend) { foreach ($l in @(Get-ContentSpliceLines $rep $expected $cdiff $false $noRew)) { Append-Log $l }; $cPend = $false }
            if (@($weakStd | Where-Object { [string]$rep.State[$_].Content -ceq 'nocmp' }).Count -gt 0) { Append-Log ((T "Plus de la moitié des pistes sont faibles, différentes de l'image ou non comparables à elle ({0}/{1}). Aucune réécriture automatique.") -f "$($weakStd.Count)", "$($expected.Count)") }
            else { Append-Log ((T "Plus de la moitié des pistes sont faibles ({0}/{1}) : format non MFM, disquette inadaptée ou lecteur en défaut. Aucune réécriture automatique.") -f "$($weakStd.Count)", "$($expected.Count)") }
            Complete-WriteCheck; return
        }
    }
    # 12.11 rc7 (R16) : zones a corriger, au controle complet d une ecriture pour un lecteur cible seulement (Find-WriteZones) :
    # leurs pistes sont reecrites a la passe 1 avec les pistes faibles, meme sans piste faible
    $zs = @(); if ($rep.Round -eq 0) { $zs = @(Find-WriteZones $rep); if ($rep.ZoneKept) { Add-WriteZoneKeptNote $rep } }   # 12.15 rc3 (P5) : zones laissees telles quelles
    # 12.12 : correction par zones non demandee (defaut) : zones citees au journal, sans effet (Add-WriteZoneNote)
    # 12.13 : aussi quand seule une tete entiere est corrigee (zones locales de l autre tete citees)
    if ($rep.Round -eq 0 -and @($zs | Where-Object { -not $_.Head }).Count -eq 0) { $null = Add-WriteZoneNote $rep @($zs | ForEach-Object { [int]$_.H }) }
    if ($weak.Count -eq 0 -and $zs.Count -eq 0 -and $strict.Count -eq 0) { Complete-WriteCheck; return }
    if ($rep.Round -ge $rep.Max) { Complete-WriteCheck; return }
    # Passe de reecriture : pistes faibles seules, puis remesure de ces seules pistes. 12.8.2 : double densite
    # (Rep.EraseMode 'hfreq') : effacement haute frequence des pistes faibles (gw erase --hfreq, memes elements du champ
    # Pistes), toujours, quelle que soit la case « Effacer avant d ecrire » (comme le pre-effacement force d avant), puis
    # reecriture sans --pre-erase ; haute densite (et autres cas 'pre') : pre-effacement force. Revue 12.8.2 : chaque
    # reecriture est precedee de l effacement de ses seules pistes (meme --tracks), et non toutes les pistes de la passe
    # d abord : un arret de gw n expose que les pistes de la commande en cours ; pistes effacees de la passe (EraseLog,
    # Read-GwOutput) restees sans ecriture : marquees illisibles par Update-RepPartial
    if ($cPend) { foreach ($l in @(Get-ContentSpliceLines $rep $expected $cdiff $true $noRew)) { Append-Log $l }; $cPend = $false }
    $rep.Round++
    # 12.13 : pistes faibles de la relecture seules ; pistes d une correction reprise ou ajustee (Complete-WriteZonePass)
    # citees a part, pour ce qu elles sont (essai de l utilisateur du 03/12/2026 : passe 2 annoncee « pistes faibles »)
    if ($weakOwn.Count -gt 0) { Append-Log ((T "Réécriture des pistes faibles, passe {0}/{1} : {2}") -f "$($rep.Round)", "$($rep.Max)", "$(Format-TrackList $weakOwn)") }
    if (@($rep.PassBack).Count -gt 0) { Append-Log ((T "Réécriture des pistes dont la correction est reprise, passe {0}/{1} : {2}") -f "$($rep.Round)", "$($rep.Max)", "$(Format-TrackList (Sort-TrackKeys @($rep.PassBack)))") }
    if (@($rep.PassFix).Count -gt 0) { Append-Log ((T "Réécriture avec la correction ajustée, passe {0}/{1} : {2}") -f "$($rep.Round)", "$($rep.Max)", "$(Format-TrackList (Sort-TrackKeys @($rep.PassFix)))") }
    $rep.PassWeak = $weakOwn.Count + $strict.Count
    # 12.12 rc8 : critere renforce : ces pistes rejoignent celles de la passe (reecrites et remesurees comme elles)
    if ($strict.Count -gt 0) {
        Append-Log ((T "Écriture pour le lecteur cible {0} : {1} piste(s) saine(s) où le contrôle compte des erreurs, réécrite(s) aussi, passe {2}/{3} : {4}") -f "$($rep.Target)", "$($strict.Count)", "$($rep.Round)", "$($rep.Max)", "$(Format-TrackList $strict)")
        $weak = Sort-TrackKeys @(@($weak) + @($strict) | Select-Object -Unique); $rep.Weak = $weak
    }
    # 12.11 rc7 (R16) : pistes des zones (Start-WriteZonePass : profils decales, journal) ajoutees a celles de la passe
    if ($zs.Count -gt 0) { $zk = @(Start-WriteZonePass $rep $zs); $weak = Sort-TrackKeys @(@($weak) + $zk | Select-Object -Unique); $rep.Weak = $weak }
    $groups = Get-TrackGroups $weak
    $extras = Get-TSpecExtras $rep.UserTSpec
    $hf = ([string]$rep.EraseMode -eq 'hfreq')
    $wbase = @($rep.Base)
    if ($hf) { $wbase = @($wbase | Where-Object { $_ -ne '--pre-erase' }) } elseif ($wbase -notcontains '--pre-erase') { $wbase += '--pre-erase' }
    # 12.12 rc10 : une piste dont le contenu differe de l image est reecrite avec les options de l ecriture (Rep.Base :
    # sans la verification de gw quand la comparaison la remplace), puis la relecture la compare de nouveau. rc9 : sa
    # passe etait ecrite avec la verification de gw, qui tranchait ; retire (decision de l utilisateur du 29/11/2026)
    $rep.Pending.Clear()
    # Lecteur et port memorises au clic (Rep.Common, comme les relectures) et --fake-index de l ecriture (Rep.Base)
    $eda = @(@($rep.Common) + @(@($rep.Base) | Where-Object { $_ -match '^--fake-index=' }))
    $wts = @()
    # 12.15 rc3 : table par motif : pistes de la passe reecrites depuis le flux prepare (Start-PatternPass, 143) ; aucune sans table
    $pfx = @{}; if ($rep.Pat) { $pfx = Start-PatternPass $rep $weak }
    if ($null -ne $rep.HeadPrecomp) {
        # Ecriture lente : une reecriture par tete, chacune avec sa precompensation
        foreach ($h in 0, 1) {
            $cs = @($weak | Where-Object { ($_ -split '\.')[1] -eq "$h" } | ForEach-Object { [int](($_ -split '\.')[0]) })
            if ($cs.Count -eq 0) { continue }
            $cmd = @($wbase); if ($rep.HeadPrecomp[$h]) { $cmd += @('--precomp', $rep.HeadPrecomp[$h]) }
            # 12.15 rc3 : un seul effacement par tete, puis la commande depuis l image et celle du flux prepare (sans --precomp)
            $cf = @(if ($pfx.Count -gt 0) { $cs | Where-Object { $pfx.ContainsKey("$_.$h") } }); $sub = $null
            if ($cf.Count -gt 0) {
                $sub = @(); $cd = @($cs | Where-Object { $cf -notcontains $_ })
                if ($cd.Count -gt 0) { $sub += @{ Ts = "c=$(Format-CylList $cd):h=$h$extras"; Cmd = $cmd; Img = '' } }
                $sub += @{ Ts = "c=$(Format-CylList $cf):h=$h$extras"; Cmd = $wbase; Img = [string]$rep.Pat.File }
            }
            $wts += @{ Ts = "c=$(Format-CylList $cs):h=$h$extras"; Cmd = $cmd; Sub = $sub }
        }
    } else {
        foreach ($g in $groups) { $wts += @{ Ts = "$g$extras"; Cmd = $wbase } }
    }
    $ers = @()
    # 12.15 rc3, regle B (Rep.HardErase, Start-ImageWrite, 140 ; reglage hardErase) : passe de HardRewriteMaxTracks pistes au plus
    # (040) : l effacement de chaque reecriture devient HardErasePasses effacements simples puis autant de haute frequence,
    # des memes pistes ; au-dela, et hors du champ (restauration, ecriture rapide, --pre-erase) : comme avant. HardPass :
    # textes de la passe ; suivi des pistes effacees (EraseLog) : le meme
    $hard = [bool]($hf -and $rep.HardErase -and @($weak).Count -le [int]$script:HardRewriteMaxTracks)
    $rep.HardPass = $hard
    foreach ($wt in $wts) {
        # 12.15 rc2 (D8-13) : RewriteErasePasses effacements (040 ; 1, comme en rc1 ; constante absente : 1)
        if ($hf) { $ec = [string[]](@('erase') + $eda + @('--hfreq', "--tracks=$($wt.Ts)")); $nEr = [int][math]::Max(1, [int]$script:RewriteErasePasses); if ($hard) { $nEr = [int]$script:HardErasePasses; $ep0 = [string[]](ConvertTo-PlainEraseCmds @(, $ec))[0]; for ($iEr = 0; $iEr -lt $nEr; $iEr++) { $rep.Pending.Enqueue($ep0) } }; for ($iEr = 0; $iEr -lt $nEr; $iEr++) { $rep.Pending.Enqueue($ec) }; $ers += ,$ec }
        # 12.15 rc2 (A1) : fichier ecrit par l ecriture initiale (Rep.WriteImage, Start-ImageWrite : copie de flux avec ses
        # points de fin d ecriture), sinon l image
        $wimg = if ($rep.WriteImage) { [string]$rep.WriteImage } else { [string]$rep.Image }
        if ($wt.Sub) { foreach ($u in $wt.Sub) { $rep.Pending.Enqueue([string[]](@($u.Cmd) + @("--tracks=$($u.Ts)", "`"$(if ($u.Img) { $u.Img } else { $wimg })`""))) }; continue }
        $rep.Pending.Enqueue([string[]](@($wt.Cmd) + @("--tracks=$($wt.Ts)", "`"$wimg`"")))
    }
    $script:EraseLog = $null
    if ($hf -and $ers.Count -gt 0) {
        $script:EraseLog = @{ Owner = 'check'; Round = [int]$rep.Round; Erased = @{}; Written = @{} }
        if ($hard) { Append-Log ((T "Effacement renforcé des pistes à réécrire ({1}) avant leur réécriture (disquette double densité), {2} effacements simples puis {3} haute fréquence : {0}.") -f (Format-EraseTracks $ers), $(if (Get-RepPassWhat $rep) { Get-RepPassWhat $rep } else { (T 'pistes faibles') }), "$([int]$script:HardErasePasses)", "$([int]$script:HardErasePasses)") }
        elseif (Get-RepPassWhat $rep) { Append-Log ((T "Effacement haute fréquence des pistes à réécrire ({1}) avant leur réécriture (disquette double densité) : {0}.") -f (Format-EraseTracks $ers), (Get-RepPassWhat $rep)) }
        else { Append-Log ((T "Effacement haute fréquence des pistes faibles avant leur réécriture (disquette double densité) : {0}.") -f (Format-EraseTracks $ers)) }
    }
    Add-RepReads $groups $extras
    Start-RepPending
}

# --- 12.12 : verification du contenu par l application -----------------------------------------------------------------
# gw write ne verifie que les pistes qu il sait decoder (formats a secteurs, IPF : plages de donnees) et rien d une image en
# flux. Ici, le flux que gw tire de l image (gw convert, sans materiel) sert de reference : chaque piste relue par le
# controle lui est comparee, bloc par bloc. Etape 1 (rc2) : le resultat va au journal, une ligne.
# Etape 2 (rc9) : pour une piste « sure » (Get-ContentSureKeys : la zone de l index, que la comparaison ecarte, n y porte
# que le blanc de piste), la comparaison decide : contenu different = piste illisible (critique), reecrite avec les
# pistes faibles puis comparee de nouveau. rc10 : elle decide seule ; la passe n est plus confiee a la verification de
# gw (essais repetes jusqu a une lecture reussie : elle acceptait des pistes que la relecture du controle trouvait encore
# differentes a chaque tour). Une piste encore differente a la fin (derniere passe, reecriture desactivee, garde-fou) est
# citee comme illisible par le verdict (Set-ContentVerdicts, Get-ContentVerdict). Plus de la moitie des pistes differentes : la
# comparaison ne convient pas a l image, elle ne decide plus pour elle (Set-ContentOff). Quand toutes les pistes ecrites sont
# sures, l ecriture lente se fait sans la verification de gw (Get-WriteContentPlan, 140 ; Rep.ByContent) : une
# comparaison qui fait alors defaut (reference non obtenue, piste non comparable) est une erreur du verdict, et la
# verification de gw est gardee ensuite (Set-ContentOff). Autres pistes : constat seul, comme a l etape 1.
function Set-ContentJoinTolGuard($rep, $expected, $tracks, $src, [bool]$fake, $noShift) {
    # 12.15 rc2 (A4) : garde du raccord recopie tolere sur la copie d une restauration (Invoke-WriteCheckAnalysis). Piste
    # dont un intervalle a ete tolere (Post.JoinTol, Set-ScpTrackPost, 190) : gardee si son contenu est celui de
    # l original par (a) (sauf piste a zones de l original) et par (b) (Rep.Content : Done, Slip) ; sinon (difference,
    # comparaison impossible) son fichier est relu sans la tolerance et sa mesure refaite. Journal : intervalles toleres et
    # leurs pistes ; pistes au raccord compte (relues, et pistes du raccord de l original sans decalage mesure, $noShift,
    # restees faibles)
    # 12.15 rc3 (A4) : piste de $noShift restee faible dont le contenu est celui de l original par (a) et par (b) : fichier
    # relu avec une tolerance calee sur la grappe elle-meme (Read-ScpFile -JoinRef, Free : Get-ScpJoinFreeShift, 190), mesure
    # refaite si un intervalle a ete tolere ; ligne a part. Pistes au raccord encore compte : une ligne par raison (contenu
    # different, contenu non compare, position non calee)
    $c = $rep.Content
    $nTol = 0; $kTol = @(); $back = @{}; $kBack = @()
    foreach ($k in @($expected)) {
        $tn = Get-TrackKeyOrder $k
        if (-not $tracks.ContainsKey($tn)) { continue }
        $pp = @($tracks[$tn])[0].PSObject.Properties['Post']
        if (-not ($pp -and $pp.Value -and $pp.Value.ContainsKey('JoinTol') -and [int]$pp.Value.JoinTol -gt 0)) { continue }
        # Cloture de l etape 4 : piste ecrite avec un point de fin d ecriture (Rep.Content.Win) : (b) decide, comme pour
        # son verdict (Set-ContentVerdicts)
        # Cloture de l etape 5 : (a) d une telle piste deja comptee avec des bords tolerants au decalage (Add-ContentSpliceCheck)
        $okA = [bool](($rep.ZoneRef -and $rep.ZoneRef.ContainsKey([string]$k)) -or ($c.Done.ContainsKey([string]$k) -and [int]$c.Done[[string]$k] -eq 0))
        $okB = [bool]($c.Slip.ContainsKey([string]$k) -and [int]$c.Slip[[string]$k] -eq 0)
        if ($okA -and $okB -and -not $c.Why) { $nTol += [int]$pp.Value.JoinTol; $kTol += [string]$k }
        else { $f = [string]$src[$tn]; if (-not $back.ContainsKey($f)) { $back[$f] = @() }; $back[$f] += [string]$k }
    }
    foreach ($f in @($back.Keys)) {
        # Cloture de l etape 4 : relecture impossible : mesure toleree gardee pour ces pistes, dit au journal (leur contenu
        # different de l original les rend deja critiques, Set-ContentVerdicts)
        $t2 = $null
        try { $t2 = Read-ScpFile $f -NoIndexZone:$fake }
        catch { Append-Log ((T "Contrôle de la copie : relecture sans la tolérance du raccord impossible ({0}) ; mesure gardée pour {1}.") -f "$($_.Exception.Message)", "$(Format-TrackList (Sort-TrackKeys @($back[$f])))"); continue }
        foreach ($k in @($back[$f])) {
            $tn = Get-TrackKeyOrder $k
            if (-not $t2.ContainsKey($tn)) { continue }
            $tracks[$tn] = $t2[$tn]
            $m = Get-TrackMetrics $tracks[$tn]; Set-CopyUnstable $rep $k $m; $rep.State[$k] = $m
            $kBack += $k
        }
    }
    $why = @{}   # 12.15 rc3 (A4) : piste -> 'diff', 'nc' (non comparee) ou 'same'
    $stOf = { param($k)
        $a = ($rep.ZoneRef -and $rep.ZoneRef.ContainsKey($k)); $b = $c.Slip.ContainsKey($k)
        if (($c.Done.ContainsKey($k) -and [int]$c.Done[$k] -gt 0) -or ($b -and [int]$c.Slip[$k] -gt 0)) { return 'diff' }
        if (-not $c.Why -and $b -and ($a -or $c.Done.ContainsKey($k))) { return 'same' }
        return 'nc'
    }
    $free = @{}; $nFree = 0; $kFree = @()
    foreach ($tn in @($noShift.Keys)) {
        $k = "$([math]::Floor([int]$tn / 2)).$([int]$tn % 2)"
        if (@($expected) -notcontains $k -or -not $rep.State[$k] -or [int]$rep.State[$k].Level -lt 1 -or $kBack -contains $k) { continue }
        $kBack += $k
        if ((& $stOf $k) -ceq 'same' -and $rep.JoinRef -and $rep.JoinRef.ContainsKey([int]$tn)) {
            $f = [string]$src[[int]$tn]; if (-not $free.ContainsKey($f)) { $free[$f] = @{} }
            $free[$f][[int]$tn] = @{ Ranges = $rep.JoinRef[[int]$tn]; ShiftNs = $null; Free = $true }
        }
    }
    foreach ($f in @($free.Keys)) {
        $t3 = $null; try { $t3 = Read-ScpFile $f -NoIndexZone:$fake -JoinRef $free[$f] } catch { continue }   # mesure d avant gardee
        foreach ($tn in @($free[$f].Keys)) {
            if (-not $t3.ContainsKey([int]$tn)) { continue }
            $k = "$([math]::Floor([int]$tn / 2)).$([int]$tn % 2)"
            $pp = @($t3[[int]$tn])[0].PSObject.Properties['Post']
            if (-not ($pp -and $pp.Value -and [int]$pp.Value.JoinTol -gt 0)) { continue }
            $tracks[[int]$tn] = $t3[[int]$tn]
            $m = Get-TrackMetrics $t3[[int]$tn]; Set-CopyUnstable $rep $k $m; $rep.State[$k] = $m
            $nFree += [int]$pp.Value.JoinTol; $kFree += $k
            $kBack = @($kBack | Where-Object { $_ -cne $k })
        }
    }
    foreach ($k in $kBack) { $why[$k] = (& $stOf $k) }
    if ($nTol -gt 0) { Append-Log ((T "Contrôle de la copie : {0} intervalle(s) au raccord du duplicateur, recopié depuis l'original à la même place dans les données, non compté(s), sur {1} piste(s) : {2}.") -f "$nTol", "$($kTol.Count)", "$(Format-TrackList (Sort-TrackKeys $kTol))") }
    if ($nFree -gt 0) { Append-Log ((T "Contrôle de la copie : {0} intervalle(s) au raccord du duplicateur, recopié depuis l'original, non compté(s), sur {1} piste(s) : {2}. Leur contenu est celui de l'original, sans repère pour mesurer la position exacte du raccord.") -f "$nFree", "$($kFree.Count)", "$(Format-TrackList (Sort-TrackKeys $kFree))") }
    $kD = @($kBack | Where-Object { $why[$_] -ceq 'diff' }); $kN = @($kBack | Where-Object { $why[$_] -ceq 'nc' }); $kS = @($kBack | Where-Object { $why[$_] -ceq 'same' })
    if ($kD.Count -gt 0) { Append-Log ((T "Contrôle de la copie : raccord du duplicateur compté sur {0} piste(s) ({1}) : leur contenu diffère de l'original.") -f "$($kD.Count)", "$(Format-TrackList (Sort-TrackKeys $kD))") }
    if ($kN.Count -gt 0) { Append-Log ((T "Contrôle de la copie : raccord du duplicateur compté sur {0} piste(s) ({1}) : leur contenu n'a pas pu être comparé à l'original.") -f "$($kN.Count)", "$(Format-TrackList (Sort-TrackKeys $kN))") }
    if ($kS.Count -gt 0) { Append-Log ((T "Contrôle de la copie : raccord du duplicateur compté sur {0} piste(s) ({1}) : leur position n'a pas pu être calée sur l'original.") -f "$($kS.Count)", "$(Format-TrackList (Sort-TrackKeys $kS))") }
}

function Test-ContentRefApplies([string]$image, [string]$eraseMode, $base, [string]$userTSpec) {
    # Decision seule : la comparaison du contenu s applique-t-elle a cette ecriture ? Non : constante ContentCheckOn
    # fausse, restauration (flux relu, pistes non reproductibles), disquette qui n est pas en double densite (effacement
    # du controle autre que 'hfreq' : les classes de ScpStats ne valent que de 1,7 a 2,3 us), piste retournee, secteurs
    # durs, TG43, index simule ou densite forcee (options de l ecriture), elements du champ Pistes autres que c= et h=
    # (hswap, pas, decalages : les pistes de l image ne sont plus celles de la disquette)
    if (-not $script:ContentCheckOn -or -not $image -or $script:Restore) { return $false }
    if ([string]$eraseMode -cne 'hfreq') { return $false }
    $b = @(@($base) | ForEach-Object { [string]$_ })
    if (@($b | Where-Object { $_ -ceq '--reverse' -or $_ -ceq '--hard-sectors' -or $_ -ceq '--gen-tg43' -or $_ -like '--fake-index=*' -or $_ -like '--densel=*' }).Count -gt 0) { return $false }
    if (Get-TSpecExtras ([string]$userTSpec)) { return $false }
    return $true
}

function Test-ContentSpliceApplies($rep) {
    # 12.15 rc2 (A3) : decision seule : le contenu de la copie d une restauration en copie de flux est-il compare a
    # l original (Rep.SpliceRef, pose par Set-RestoreRepRules, 300) ? Memes exclusions que Test-ContentRefApplies, options
    # de relecture (Rep.ReadOpts) comprises : constante ContentCheckOn fausse, disquette qui n est pas en double densite
    # (effacement du controle autre que 'hfreq'), piste retournee, secteurs durs, TG43, index simule, densite forcee,
    # elements du champ Pistes autres que c= et h=
    if (-not $script:ContentCheckOn -or -not $rep -or -not $script:Restore -or -not $rep.SpliceRef) { return $false }
    if ([string]$rep.EraseMode -cne 'hfreq') { return $false }
    $b = @(@($rep.Base) + @($rep.ReadOpts) | ForEach-Object { [string]$_ })
    if (@($b | Where-Object { $_ -ceq '--reverse' -or $_ -ceq '--hard-sectors' -or $_ -ceq '--gen-tg43' -or $_ -like '--fake-index=*' -or $_ -like '--densel=*' }).Count -gt 0) { return $false }
    if (Get-TSpecExtras ([string]$rep.UserTSpec)) { return $false }
    return $true
}

function Get-ContentSureKeys([string]$image, $base) {
    # rc9 (etape 2) : pistes « sures » de l image, 'c.h' -> $true : celles pour lesquelles la comparaison du contenu
    # decide. La comparaison ecarte ContentCheckZoneNs de chaque cote de l index (raccord d ecriture de gw) : elle ne
    # couvre toutes les donnees d une piste que si cette zone ne porte que le blanc de piste. Image ADF ecrite au format
    # AmigaDOS de gw (sans autre --format ni --diskdefs) : toutes ses pistes (gw y place le blanc de piste de part et
    # d autre de l index, bien au-dela de ContentSureGapNs). IPF sans --format : pistes ordinaires (11 blocs,
    # densite 2, ContentSureMaxBits au plus) dont les donnees commencent ContentSureGapNs au moins apres l index et dont
    # le blanc de piste commence ContentSureGapNs au moins avant lui (Get-IpfTrackInfo, 274 : Start, Gap ; sur les
    # relectures d essai de telles pistes, le raccord d ecriture est a l index). Toute autre image, piste de protection
    # (densite autre que 2), piste longue, piste dont les donnees passent sur l index : aucune (constat seul). Le flux de
    # reference confirme ensuite chaque piste (Test-RefIndexGap, Add-ContentCheck)
    $keys = @{}
    if (-not $image) { return $keys }
    $b = @(@($base) | ForEach-Object { [string]$_ })
    if (@($b | Where-Object { $_ -like '--diskdefs=*' }).Count -gt 0) { return $keys }
    $fm = @($b | Where-Object { $_ -like '--format=*' })
    $ext = ''
    try { $ext = [System.IO.Path]::GetExtension($image).ToLower() } catch { return $keys }
    if ($ext -eq '.adf') {
        if (@($fm | Where-Object { $_ -cne '--format=amiga.amigados' }).Count -gt 0) { return $keys }
        $set = Get-ImageTrackSet $image
        if ($null -ne $set) { foreach ($k in @($set.Keys)) { $keys[[string]$k] = $true } }
    } elseif ($ext -eq '.ipf') {
        if ($fm.Count -gt 0) { return $keys }
        $info = Get-IpfTrackInfo $image
        if ($null -eq $info) { return $keys }
        foreach ($k in @($info.Keys)) {
            $t = $info[$k]
            if ([int64]$t.Blocks -ne 11 -or [int64]$t.Den -ne 2 -or [int64]$t.Bits -le 0 -or [int64]$t.Bits -gt [int64]$script:ContentSureMaxBits) { continue }
            if ($null -eq $t.Start -or $null -eq $t.Gap -or [int64]$t.Gap -lt 0) { continue }
            $need = [double]$t.Bits * [double]$script:ContentSureGapNs / 200000000.0   # bits de ContentSureGapNs a 300 tr/min
            if ([double]$t.Start -ge $need -and ([double]$t.Gap - [double]$t.Start) -ge $need) { $keys[[string]$k] = $true }
        }
    }
    return $keys
}

function Get-ContentGapWindows([string]$image, $base) {
    # 12.13 : pistes d un IPF (ecrit sans --format ni --diskdefs) dont le blanc de piste est connu (Get-IpfTrackInfo,
    # 274 : Start, Gap), 'c.h' -> @{ F0 ; F1 } : moitie centrale de ce blanc, en fractions du tour apres l index
    # (F0 > F1 : elle passe sur l index). Quand le blanc n est pas a l index, gw ecrit la piste en plus d un tour et
    # finit au milieu du blanc : le bloc qui porte ce raccord d ecriture differe du flux de reference sans qu aucune
    # donnee soit en cause (relectures d essai d un jeu de 160 pistes : 128 a 136 pistes donnees differentes, chacune par
    # ce seul bloc, au milieu du blanc ; aucune une fois la fenetre ecartee). Le blanc ne porte que du remplissage :
    # un quart en reste compare de chaque cote. Blanc de moins de ContentCheckGapMinNs ou de plus d un demi-tour,
    # blanc inconnu, piste vide, autre image : aucune fenetre (comparaison de toujours)
    $w = @{}
    if (-not $image) { return $w }
    $b = @(@($base) | ForEach-Object { [string]$_ })
    if (@($b | Where-Object { $_ -like '--diskdefs=*' -or $_ -like '--format=*' }).Count -gt 0) { return $w }
    $ext = ''
    try { $ext = [System.IO.Path]::GetExtension($image).ToLower() } catch { return $w }
    if ($ext -ne '.ipf') { return $w }
    $info = Get-IpfTrackInfo $image
    if ($null -eq $info) { return $w }
    foreach ($k in @($info.Keys)) {
        $t = $info[$k]; $bits = [double]$t.Bits; $gap = [double]$t.Gap
        if ([int64]$t.Blocks -le 0 -or $bits -le 0 -or $null -eq $t.Start -or $gap -le 0 -or 2 * $gap -gt $bits) { continue }
        if ($gap * 200000000.0 / $bits -lt [double]$script:ContentCheckGapMinNs) { continue }
        $mid = [double]$t.Start - $gap / 2
        $f0 = ($mid - $gap / 4) / $bits; $f1 = ($mid + $gap / 4) / $bits
        $w[[string]$k] = @{ F0 = $f0 - [math]::Floor($f0); F1 = $f1 - [math]::Floor($f1) }
    }
    return $w
}

function Test-RefIndexGap($rev, [double]$gapNs) {
    # rc9 : le tour de reference d une piste ne porte-t-il que du blanc (intervalles de deux cellules : 3 a 5 us en double
    # densite) pendant $gapNs au moins apres l index, et autant avant lui ? Premier et dernier intervalles non juges
    # (coupes a l index par gw convert). Confirme sur le flux ce que Get-ContentSureKeys tire de l image
    if ($null -eq $rev -or $null -eq $rev.Flux) { return $false }
    $f = [int[]]$rev.Flux; $n = $f.Length
    if ($n -lt 64) { return $false }
    $t = 0.0
    for ($i = 1; $i -lt $n - 1 -and $t -lt $gapNs; $i++) { $v = $f[$i]; if ($v -lt 3000 -or $v -ge 5000) { return $false }; $t += $v }
    if ($t -lt $gapNs) { return $false }
    $t = 0.0
    for ($i = $n - 2; $i -ge 1 -and $t -lt $gapNs; $i--) { $v = $f[$i]; if ($v -lt 3000 -or $v -ge 5000) { return $false }; $t += $v }
    return ($t -ge $gapNs)
}

function Test-ContentOff([string]$image) {
    # rc9 : la comparaison a-t-elle fait defaut pendant la seance, pour toute image ('*') ou pour celle-ci, alors que la
    # verification de gw n etait pas demandee ? Oui : la verification de gw est gardee (Get-WriteContentPlan, 140)
    if (-not $script:ContentOff) { return $false }
    return [bool]($script:ContentOff.ContainsKey('*') -or $script:ContentOff.ContainsKey(([string]$image).ToLower()))
}

function Set-ContentOff($rep) {
    # rc9 : fin d un controle : memorise pour la seance les images pour lesquelles la comparaison ne decide plus.
    # Plus de la moitie des pistes differentes sous garde-fou : la comparaison ne convient pas a cette image. Ecriture
    # sans la verification de gw (Rep.Content.By) : reference non obtenue ('*' : la cause ne tient pas a l image) ou
    # pistes non comparables (cette image)
    # 12.15 rc3 : piste du flux prepare non comparable ('nocmp', 143) : comptee comme une piste differente, meme sans
    # comparaison lancee : l image est ecrite sans la table par motif jusqu a la fin de la seance (Get-PatternPlan)
    $c = $rep.Content
    if ($null -eq $script:ContentOff) { $script:ContentOff = @{} }
    $st = @(@($rep.State.Values) | Where-Object { $_ })
    $nd = @($st | Where-Object { [string]$_.Content -ceq 'diff' -or [string]$_.Content -ceq 'nocmp' }).Count
    if (-not $c) {
        if ($rep.ByContent) { $script:ContentOff['*'] = $true }   # comparaison non lancee
        if ($rep.Pat -and $rep.Safety -and $nd * 2 -gt $st.Count) { $script:ContentOff[([string]$rep.Image).ToLower()] = $true }
        return
    }
    if ($c.Orig) { return }   # 12.15 rc2 (A3) : copie d une restauration comparee a l original, sans image
    if ($rep.Safety -and $nd * 2 -gt $st.Count) { $script:ContentOff[([string]$rep.Image).ToLower()] = $true }
    if (-not $c.By) { return }
    if ($c.Why) { $script:ContentOff['*'] = $true; return }
    if (@($st | Where-Object { [string]$_.Content -ceq 'none' }).Count -gt 0) { $script:ContentOff[([string]$rep.Image).ToLower()] = $true }
}

function Get-ContentDiffCounts($rep, $keys) {
    # rc9 : blocs differents des pistes $keys, pour le journal : « 0.1 = 3, 78.1 = 1 » (huit pistes au plus)
    $c = $rep.Content
    if (-not $c) { return '' }
    $k = @($keys)
    $t = (@($k | Select-Object -First 8 | ForEach-Object { "$_ = $([int]$c.Done[[string]$_])" }) -join ', ')
    if ($k.Count -gt 8) { $t += ', …' }
    return $t
}

function Get-ContentRefArgs($rep, [string]$ref = '') {
    # Decision seule : arguments de gw convert pour le flux de reference de l image du controle, $null quand la comparaison
    # ne s applique pas (Test-ContentRefApplies : constante, restauration, densite, options de l ecriture, champ Pistes).
    # --format et --diskdefs de l ecriture sont repris : gw convert decode l image comme gw write. $ref : fichier de
    # sortie (rc9 : choisi par Start-ContentRef) ; sans lui, « contenu-ref.scp » du dossier temporaire
    if (-not $rep -or -not (Test-ContentRefApplies ([string]$rep.Image) ([string]$rep.EraseMode) $rep.Base ([string]$rep.UserTSpec))) { return $null }
    $b = @(@($rep.Base) | ForEach-Object { [string]$_ })
    if (-not $ref) { $ref = Join-Path $script:TempDir 'contenu-ref.scp' }
    return [string[]](@('convert') + @($b | Where-Object { $_ -like '--format=*' -or $_ -like '--diskdefs=*' }) + @("`"$($rep.Image)`"", "`"$ref`""))
}

function Test-FluxWriteGwSplice($rep) {
    # 12.15 rc2 (A1) : apres l ecriture initiale (Start-WriteCheck) : pistes ecrites avec un point de fin d ecriture
    # (FluxWrite.Points, Invoke-FluxWritePrep, 140) et ecrites par gw (WriteTracks) dont la ligne de gw ne dit pas « Write
    # all » (WriteSplice, Read-GwOutput, 110 : « Terminate at index », ou rien) : FluxWrite.NoFollow, une ligne de journal,
    # fenetre du point retiree (Rep.SpliceWin : le controle les juge comme des pistes finies a l index), pistes a verifier
    # de la restauration recalculees (Update-RestoreSpliceWarn, 300). Rend ces pistes
    # Cloture de l etape 5 : pistes ecrites par TOUTES les commandes de l ecriture (Rep.Written, cumule par
    # Merge-RepRetries a la fin de chaque commande ; WriteTracks ne garde que la derniere : une ecriture lente a une
    # commande par tete) ; WriteSplice est garde d une commande a l autre (remis a vide par Invoke-FluxWritePrep)
    $fw = $script:FluxWrite
    $wr = $null; if ($rep -and $rep.Written) { $wr = $rep.Written } else { $wr = $script:WriteTracks }
    if (-not $fw -or -not $fw.Splice -or $null -eq $script:WriteSplice -or $null -eq $wr) { return @() }
    $nf = Sort-TrackKeys @(@($fw.Points) | Where-Object { $wr.ContainsKey([string]$_) -and [string]$script:WriteSplice[[string]$_] -cne 'Write all' })
    $fw.NoFollow = @($nf)
    if ($nf.Count -eq 0) { return @() }
    # 12.15 (etape 12p) : hors restauration, rien ne compare le contenu a travers l index (Compare-TrackSplice)
    $tx = if ($script:Restore) { (T "gw n'a pas suivi le point de fin d'écriture sur {0} piste(s) ({1}) : la fin de l'écriture est restée à l'index. Ces pistes peuvent être décalées : le contrôle les compare à l'original.") }
          else { (T "gw n'a pas suivi le point de fin d'écriture sur {0} piste(s) ({1}) : la fin de l'écriture est restée à l'index. Ces pistes peuvent être décalées près de l'index : le contrôle ne cherche pas ce décalage.") }
    Append-Log ($tx -f "$($nf.Count)", "$(Format-TrackList $nf)")
    if ($rep -and $rep.SpliceWin) { foreach ($k in $nf) { $rep.SpliceWin.Remove([string]$k) } }
    if ($script:Restore) { Update-RestoreSpliceWarn $script:Restore }
    return @($nf)
}

function Start-ContentRef($rep) {
    if ($null -ne $script:UiMarks) { Add-UiMark (T 'référence du contenu') }
    # gw convert lance a part (aucun materiel), sans Start-Gw ni la chaine des commandes : son echec ne doit jamais
    # arreter l ecriture ni le controle. rc9 : lance des le clic (Start-ImageWrite, 140), il est fini bien avant le
    # controle ; a defaut, au debut du controle complet (Start-WriteCheck). Rep.Content = @{ Path ; Proc ; Why (raison
    # d une comparaison non faite) ; Ref (reference lue, Get-ContentRef) ; Done (cle de piste -> blocs differents) ;
    # Skip (pistes non comparees) ; Sure (pistes ou la comparaison decide, Get-ContentSureKeys) ; Guard (pistes sures
    # deja confirmees sur le flux) ; Unsure (pistes sures que le flux n a pas confirmees) ; By (ecriture sans la
    # verification de gw, Rep.ByContent) ; Gap (12.13 : fenetre du blanc de piste ecartee de la comparaison,
    # Get-ContentGapWindows) }. Rien quand la comparaison ne s applique pas (Get-ContentRefArgs).
    # Fichier de reference : le premier de trois noms qui se laisse remplacer (le gw convert d une ecriture arretee
    # peut encore tenir le sien)
    if (-not $rep) { return }
    $rep.Content = $null
    # 12.15 rc2 (A3) : restauration en copie de flux : reference = l original lu (Rep.SpliceRef), sans gw convert
    # (Test-ContentSpliceApplies). En plus des champs de l image : Orig (chemin) ; Slip (cle -> blocs differents a travers
    # l index, Compare-TrackSplice) ; Shift (cle -> decalage du contenu, ns) ; Excl (cle -> raison : 'ign', 'nojudge',
    # 'weak', 'over', 'unst') ; Win (fenetre ecartee de (a) par piste, etape 5) ; OrigUnst (numero de piste -> original
    # instable) ; SpCache, Pass (comparaisons et relectures de la passe en cours, Invoke-WriteCheckAnalysis). Rien sinon,
    # comme avant (Get-ContentRefArgs rend $null en restauration)
    if ($script:Restore) {
        if (Test-ContentSpliceApplies $rep) {
            # Cloture de l etape 4 : Win = fenetres des pistes ecrites avec un point de fin d ecriture (Rep.SpliceWin,
            # Set-RestoreRepRules, 300) ; WinOnly : pistes de Win dont (a) ne differe qu aux bords des parties comparees
            # (constat, Set-ContentVerdicts) ; WinRaw : compte brut de (a) de ces pistes (cloture de l etape 5)
            $wn = @{}; if ($rep.SpliceWin) { $wn = $rep.SpliceWin.Clone() }
            $rep.Content = @{ Path = ''; Proc = $null; Why = ''; Ref = $null; Done = @{}; Skip = @{}; Sure = @{}; Guard = @{}; Unsure = @{}; By = $false; Gap = @{}
                              Orig = [string]$rep.SpliceRef; Slip = @{}; Shift = @{}; Excl = @{}; Win = $wn; WinOnly = @{}; WinRaw = @{}; OvRaw = @{}; OrigUnst = @{}; SpCache = @{}; Pass = @{} }
        }
        return
    }
    if ($null -eq (Get-ContentRefArgs $rep)) { return }
    $c = @{ Path = ''; Proc = $null; Why = ''; Ref = $null; Done = @{}; Skip = @{}; Sure = @{}; Guard = @{}; Unsure = @{}; By = [bool]$rep.ByContent; Gap = @{} }
    try { $c.Gap = Get-ContentGapWindows ([string]$rep.Image) $rep.Base } catch { $c.Gap = @{} }
    # comparaison en defaut pendant la seance pour cette image (Test-ContentOff) : elle ne decide plus, constat seul
    if (-not (Test-ContentOff ([string]$rep.Image))) { try { $c.Sure = Get-ContentSureKeys ([string]$rep.Image) $rep.Base } catch { $c.Sure = @{} } }
    try {
        if (-not (Test-Path -LiteralPath $script:TempDir)) { [void](New-Item -ItemType Directory -Path $script:TempDir -Force) }
        foreach ($nm in @('contenu-ref.scp', 'contenu-ref-2.scp', 'contenu-ref-3.scp')) {
            $p = Join-Path $script:TempDir $nm
            try { if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Force -ErrorAction Stop }; $c.Path = $p; break } catch { }
        }
        if (-not $c.Path) { throw (T 'fichier de référence occupé') }
        $a = Get-ContentRefArgs $rep $c.Path
        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName = $script:GwExe; $psi.Arguments = ($a -join ' '); $psi.WorkingDirectory = $script:AppDir
        $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
        $c.Proc = [System.Diagnostics.Process]::Start($psi)
        # priorite basse : il tourne pendant le prechauffage ou la relecture de la disquette, qui doivent garder la
        # main ; sans effet si refuse
        try { $c.Proc.PriorityClass = [System.Diagnostics.ProcessPriorityClass]::BelowNormal } catch { }
    } catch { $c.Why = ((T 'gw convert non lancé ({0})') -f "$($_.Exception.Message)") }
    if ($rep.Pat) { Add-PatternSure $rep $c }             # 12.15 rc3 : la comparaison decide pour les pistes du flux prepare (143)
    $rep.Content = $c
}

function Get-ContentRef($rep) {
    # Reference lue une fois : fin de gw convert attendue ContentCheckWaitMs au plus (il est lance au debut de la relecture,
    # bien plus longue que lui), puis lecture du SCP (Read-ScpTrackRevs, 192). $null et Rep.Content.Why pose : la
    # comparaison n est pas faite, ni a cette passe ni aux suivantes
    $c = $rep.Content
    if (-not $c -or $c.Why) { return $null }
    if ($c.Ref) { return $c.Ref }
    if ($c.Orig) {
        # 12.15 rc2 (A3) : original de la restauration, lu une fois (tous ses tours)
        try {
            $r = Read-ScpTrackRevs $c.Orig
            if ($null -eq $r -or $r.Tracks.Count -eq 0) { $c.Why = (T 'original illisible'); return $null }
            $c.Ref = $r
            return $r
        } catch { $c.Why = "$($_.Exception.Message)"; return $null }
    }
    try {
        if (-not $c.Proc) { $c.Why = (T 'gw convert non lancé'); return $null }
        if (-not $c.Proc.WaitForExit([int]$script:ContentCheckWaitMs)) { $c.Why = ((T 'gw convert non terminé après {0} s') -f "$([int]($script:ContentCheckWaitMs / 1000))"); return $null }
        if ([int]$c.Proc.ExitCode -ne 0) { $c.Why = ((T 'gw convert a rendu le code {0}') -f "$($c.Proc.ExitCode)"); return $null }
        if (-not (Test-Path -LiteralPath $c.Path)) { $c.Why = (T 'fichier de référence absent'); return $null }
        $r = Read-ScpTrackRevs $c.Path
        if ($null -eq $r -or $r.Tracks.Count -eq 0) { $c.Why = (T 'fichier de référence illisible'); return $null }
        $c.Ref = $r
        return $r
    } catch { $c.Why = "$($_.Exception.Message)"; return $null }
}

function Get-FluxTrimmed([int[]]$f, [double]$durNs, [double]$zoneNs) {
    # Tour sans la zone de l index : $zoneNs de chaque bout, comptes au prorata du nombre d intervalles (le raccord d ecriture
    # de gw et la piste coupee a l index n ont pas a concorder avec l image). Tableau vide si rien ne reste
    $n = if ($null -eq $f) { 0 } else { $f.Length }
    $cut = if ($durNs -gt 0 -and $n -gt 0) { [int][math]::Ceiling($n * $zoneNs / $durNs) } else { 0 }
    $o = New-Object 'int[]' ([math]::Max(0, $n - 2 * $cut))
    if ($o.Length -gt 0) { [array]::Copy($f, $cut, $o, 0, $o.Length) }
    return , $o
}

function Get-FluxIndexAt([int[]]$f, [double]$ns) {
    # 12.13 : rang du premier intervalle qui finit apres $ns (temps cumule depuis le debut du tour), de 0 au nombre
    # d intervalles ; sommes en code natif (Linq sur ArraySegment, comme 190), par dichotomie
    $n = if ($null -eq $f) { 0 } else { $f.Length }
    $lo = 0; $hi = $n; $sum = 0.0
    while ($hi - $lo -gt 32) {
        $mid = $lo + [int][math]::Floor(($hi - $lo) / 2)
        $s = [double][System.Linq.Enumerable]::Sum([System.ArraySegment[int]]::new($f, $lo, $mid - $lo))
        if ($sum + $s -le $ns) { $sum += $s; $lo = $mid } else { $hi = $mid }
    }
    while ($lo -lt $hi -and $sum + $f[$lo] -le $ns) { $sum += $f[$lo]; $lo++ }
    return $lo
}

function Get-FluxSegments([int[]]$f, [double]$durNs, [double]$zoneNs, $win = $null) {
    # 12.13 : segments d un tour a comparer, dans l ordre du tour. Sans fenetre : le tour sans la zone de l index
    # (Get-FluxTrimmed). Avec $win (@{ F0 ; F1 }, fractions du tour, Get-ContentGapWindows) : la meme coupe, et la
    # fenetre retiree : deux segments, un seul quand elle passe sur l index (F0 > F1)
    # 12.15 rc3 (A3) : $win tableau de fenetres triees (Get-ContentOverWins) : un segment avant chacune et un apres la
    # derniere, vides compris (meme nombre de segments pour tous les tours)
    $out = New-Object 'System.Collections.Generic.List[int[]]'
    if ($null -eq $win) { $out.Add((Get-FluxTrimmed $f $durNs $zoneNs)); return , $out }
    $n = if ($null -eq $f) { 0 } else { $f.Length }
    $cut = if ($durNs -gt 0 -and $n -gt 0) { [int][math]::Ceiling($n * $zoneNs / $durNs) } else { 0 }
    $lo = [math]::Min($cut, $n); $hi = [math]::Max($lo, $n - $cut)
    if ($win -is [array]) {
        $a = $lo
        foreach ($w in @(@($win) + @{ F0 = 2.0; F1 = 2.0 })) {
            $b = [math]::Max($lo, [math]::Min($hi, [int](Get-FluxIndexAt $f ([double]$w.F0 * $durNs))))
            $s = New-Object 'int[]' ([math]::Max(0, $b - $a))
            if ($s.Length -gt 0) { [array]::Copy($f, $a, $s, 0, $s.Length) }
            $out.Add($s)
            $a = [math]::Max($lo, [math]::Min($hi, [int](Get-FluxIndexAt $f ([double]$w.F1 * $durNs))))
        }
        return , $out
    }
    $i0 = [math]::Max($lo, [math]::Min($hi, [int](Get-FluxIndexAt $f ([double]$win.F0 * $durNs))))
    $i1 = [math]::Max($lo, [math]::Min($hi, [int](Get-FluxIndexAt $f ([double]$win.F1 * $durNs))))
    $from = @($lo, $i1); $to = @($i0, $hi)
    if ([double]$win.F0 -gt [double]$win.F1) { $from = @($i1); $to = @($i0) }
    for ($j = 0; $j -lt $from.Count; $j++) {
        $s = New-Object 'int[]' ([math]::Max(0, [int]$to[$j] - [int]$from[$j]))
        if ($s.Length -gt 0) { [array]::Copy($f, [int]$from[$j], $s, 0, $s.Length) }
        $out.Add($s)
    }
    return , $out
}

function Get-ContentEdgeWin($win, [double]$edgeNs, [double]$durNs) {
    # Cloture de l etape 5 : fenetre $win (@{ F0 ; F1 }, fractions du tour) elargie de $edgeNs de chaque cote, bornee au
    # tour ; $null sans fenetre ; telle quelle sans duree
    if ($null -eq $win) { return $null }
    if (-not ($durNs -gt 0) -or -not ($edgeNs -gt 0)) { return $win }
    $e = $edgeNs / $durNs
    if ($win -is [array]) { return , @(foreach ($w in $win) { @{ F0 = [math]::Max(0.0, [double]$w.F0 - $e); F1 = [math]::Min(1.0, [double]$w.F1 + $e) } }) }   # 12.15 rc3 (A3)
    return @{ F0 = [math]::Max(0.0, [double]$win.F0 - $e); F1 = [math]::Min(1.0, [double]$win.F1 + $e) }
}

function Compare-TrackContent($ref, $revs, [double]$cell, [double]$zoneNs, $win = $null, [double]$edgeNs = 0) {
    # Un tour de reference ($ref : @{ Flux ; DurNs }) contre les tours relus d une piste ($revs : liste de @{ Flux ;
    # DurNs }), classes d intervalles a la cellule relue $cell. Par tour relu : blocs de 32 intervalles de la reference
    # absents du tour relu pres de leur place (ScpStats.Instability a deux tours : +/- 600 intervalles, decalage suivi), et
    # blocs du tour relu absents de la reference (un ajout dans une zone de remplissage ne se voit que dans ce sens).
    # Une erreur de lecture ne touche qu un tour : le compte de la piste est le plus petit des tours, dans chaque sens.
    # Rend @{ Blocks ; AB ; BA ; Miss = max(AB, BA) } ; $null : cellule hors de la double densite (1 700 a 2 300 ns), tour
    # de reference ou tours relus trop courts pour porter des blocs.
    # Limite connue : une transition perdue dans une longue zone de remplissage uniforme peut ne pas se voir (le bloc
    # modifie se retrouve ailleurs dans la zone)
    # 12.13 : $win (Get-ContentGapWindows) : fenetre du tour ecartee en plus de la zone de l index (blanc de piste d un
    # IPF, ou gw place son raccord d ecriture) ; les tours sont coupes en segments (Get-FluxSegments) compares un a un,
    # comptes additionnes ; un segment trop court pour porter des blocs n est pas compare. Sans $win : un seul segment,
    # resultat de toujours
    # Cloture de l etape 5 (copie ecrite avec un point de fin d ecriture, Add-ContentSpliceCheck) : $edgeNs > 0 : bords
    # des segments tolerants a un decalage du contenu de moins de $edgeNs. Chaque sens compare le segment REDUIT de $edgeNs
    # a chaque bord (zone de l index et fenetre elargies, Get-ContentEdgeWin) au segment entier de l autre cote : blocs de
    # la reference absents du tour relu (reference reduite contre tour entier), blocs du tour relu absents de la reference
    # (tour reduit contre reference entiere). Un contenu decale de moins de $edgeNs ne laisse aucun bloc au bord d un
    # segment ; une difference a l interieur reste comptee. $edgeNs a 0 : resultat de toujours
    if ($null -eq $ref -or $null -eq $revs -or [double]::IsNaN($cell) -or $cell -lt 1700 -or $cell -gt 2300) { return $null }
    $sa = Get-FluxSegments ([int[]]$ref.Flux) ([double]$ref.DurNs) $zoneNs $win
    $saN = $sa
    if ($edgeNs -gt 0) { $saN = Get-FluxSegments ([int[]]$ref.Flux) ([double]$ref.DurNs) ($zoneNs + $edgeNs) (Get-ContentEdgeWin $win $edgeNs ([double]$ref.DurNs)) }
    $ab = [int]::MaxValue; $ba = [int]::MaxValue; $nb = 0
    foreach ($rv in $revs) {
        $sb = Get-FluxSegments ([int[]]$rv.Flux) ([double]$rv.DurNs) $zoneNs $win
        $sbN = $sb
        if ($edgeNs -gt 0) { $sbN = Get-FluxSegments ([int[]]$rv.Flux) ([double]$rv.DurNs) ($zoneNs + $edgeNs) (Get-ContentEdgeWin $win $edgeNs ([double]$rv.DurNs)) }
        $n1 = 0; $x1 = 0; $y1 = 0
        for ($j = 0; $j -lt $sa.Count -and $j -lt $sb.Count -and $j -lt $saN.Count -and $j -lt $sbN.Count; $j++) {
            $l1 = New-Object 'System.Collections.Generic.List[int[]]'; $l1.Add($saN[$j]); $l1.Add($sb[$j])
            $l2 = New-Object 'System.Collections.Generic.List[int[]]'; $l2.Add($sbN[$j]); $l2.Add($sa[$j])
            $x = [ScpStats]::Instability($l1, $cell); $y = [ScpStats]::Instability($l2, $cell)
            if ([int]$x[0] -eq 0 -or [int]$y[0] -eq 0) { continue }
            $n1 += [int]$x[0]; $x1 += [int]$x[1]; $y1 += [int]$y[1]
        }
        if ($n1 -eq 0) { continue }
        $nb = $n1
        if ($x1 -lt $ab) { $ab = $x1 }
        if ($y1 -lt $ba) { $ba = $y1 }
    }
    if ($nb -eq 0) { return $null }
    return @{ Blocks = $nb; AB = $ab; BA = $ba; Miss = [math]::Max($ab, $ba) }
}

function Test-SnapPlace([string]$ca, [string]$cf, [int[]]$f, [double]$cell, [int]$p, [int]$c, [int]$s, [int]$e, [int]$k) {
    # 12.15 rc3 (A2) : l original (classes $ca, rangs $s a $e exclu) a-t-il la classe $k partout ou se trouve le contexte de
    # l intervalle $p de la copie (classes $cf, $c intervalles de chaque cote) ? 1 : oui, a chaque endroit trouve ; 0 : une
    # autre classe a l un d eux ; -1 : contexte introuvable. Contexte : morceaux sans hors classe, compares tels quels (le plus
    # long sert a chercher) ; un voisin hors classe de la copie : sa classe la plus proche, ou hors classe, sur l original
    $o0 = $p - $c; $n = 2 * $c + 1; $o1 = $o0 + $n; $xs = @(); $near = @(); $rs = @(); $rl = @(); $m = -1; $b = $o0
    while ($b -lt $o1) {
        $q = $cf.IndexOf([char]'x', $b, $o1 - $b); $z = $(if ($q -ge 0) { $q } else { $o1 })
        if ($z -gt $b) { $rs += $b; $rl += ($z - $b); if ($m -lt 0 -or ($z - $b) -gt $rl[$m]) { $m = $rs.Count - 1 } }
        if ($q -ge 0 -and $q -ne $p) { $g = [int][math]::Round($f[$q] / $cell); $xs += $q; $near += $(if ($f[$q] -lt 20000 -and $g -ge 2 -and $g -le 5) { "$g" } else { 'x' }) }
        $b = $z + 1
    }
    if ($m -lt 0) { return -1 }
    $key = $cf.Substring($rs[$m], $rl[$m]); $d = $rs[$m] - $o0; $last = $e - $n + $d; $r = -1; $j = $s + $d
    while ($j -le $last) {
        $j = $ca.IndexOf($key, $j, $last - $j + $key.Length, [System.StringComparison]::Ordinal)
        if ($j -lt 0) { break }
        $t = $j - $rs[$m]; $ok = $true   # rang de l original = rang de la copie + $t
        for ($i = 0; $i -lt $rs.Count -and $ok; $i++) { if ($i -ne $m -and [string]::CompareOrdinal($ca, $rs[$i] + $t, $cf, $rs[$i], $rl[$i]) -ne 0) { $ok = $false } }
        for ($i = 0; $i -lt $xs.Count -and $ok; $i++) { $g = [string]$ca[$xs[$i] + $t]; if ($g -cne 'x' -and $g -cne $near[$i]) { $ok = $false } }
        if ($ok) { if ([string]$ca[$p + $t] -cne "$k") { return 0 }; $r = 1 }
        $j++
    }
    return $r
}

function Get-SnappedFlux([int[]]$a, [int[]]$f, [double]$cell, [int]$off = 0) {
    # 12.15 rc3 (A2) : tour $f de la copie dont chaque intervalle hors classe (pas un trou) est ramene a sa classe la plus
    # proche k (2 a 5 cellules) quand c est la classe de l original $a au meme endroit : ContentSpliceSnapCtx intervalles de
    # chaque cote identiques dans l original (un voisin lui-meme hors classe : sa classe la plus proche, ou hors classe), a
    # ContentSpliceSnapWin intervalles au plus de la place attendue (rang dans $f + $off), et k a chaque endroit trouve. Une
    # autre classe, un autre motif, ou un hors classe de l original : intervalle laisse tel quel. Laisse aussi quand les
    # ecarts a leur classe, sommes sur lui et ses 2 voisins de chaque cote, atteignent ContentSpliceSnapSum cellule : du
    # temps manque ou s ajoute (glissement au raccord d ecriture, reparti sur 2 intervalles). Meme limite (cloture) pour les
    # ecarts des intervalles hors classe a ContentSpliceSnapCtx rangs au plus de lui : glissement reparti sur des intervalles
    # plus eloignes. $null si rien n est ramene, ou si le tour a plus de ContentSpliceSnapMax hors classe
    if ($null -eq $a -or $null -eq $f -or -not ($cell -gt 0)) { return $null }
    $cx = [int]$script:ContentSpliceSnapCtx; $w = [int]$script:ContentSpliceSnapWin
    $cf = [ScpStats]::Classes($f, $cell); $xs = New-Object 'System.Collections.Generic.List[int]'
    $p = $cf.IndexOf([char]'x')
    while ($p -ge 0) {
        $xs.Add($p); if ($xs.Count -gt [int]$script:ContentSpliceSnapMax) { return $null }
        $p = $cf.IndexOf([char]'x', $p + 1)
    }
    if ($xs.Count -eq 0) { return $null }
    $ca = [ScpStats]::Classes($a, $cell); $out = $null
    $dv = [double[]]::new($xs.Count)   # ecart de chaque hors classe a sa classe la plus proche, en cellules
    for ($i = 0; $i -lt $xs.Count; $i++) { $v = $f[$xs[$i]] / $cell; $dv[$i] = $v - [math]::Max(2, [math]::Min(5, [math]::Round($v))) }
    for ($h = 0; $h -lt $xs.Count; $h++) {
        $p = $xs[$h]
        $k = [int][math]::Round($f[$p] / $cell)
        if ($f[$p] -ge 20000 -or $k -lt 2 -or $k -gt 5 -or $p -lt $cx -or $p + $cx -ge $f.Length) { continue }
        $sm = 0.0; for ($i = $p - 2; $i -le $p + 2; $i++) { $v = $f[$i] / $cell; $sm += $v - [math]::Max(2, [math]::Min(5, [math]::Round($v))) }
        if ([math]::Abs($sm) -ge [double]$script:ContentSpliceSnapSum) { continue }
        $sm = $dv[$h]
        for ($i = $h - 1; $i -ge 0 -and $p - $xs[$i] -le $cx; $i--) { $sm += $dv[$i] }
        for ($i = $h + 1; $i -lt $xs.Count -and $xs[$i] - $p -le $cx; $i++) { $sm += $dv[$i] }
        if ([math]::Abs($sm) -ge [double]$script:ContentSpliceSnapSum) { continue }
        # motif periodique (remplissage) : trouve a plusieurs endroits, de classes differentes : contexte double, 2 fois au plus
        $r = -1
        foreach ($c in $cx, (2 * $cx), (4 * $cx)) {
            if ($p -lt $c -or $p + $c -ge $f.Length) { break }
            $s = [math]::Max(0, $p + $off - $c - $w); $e = [math]::Min($ca.Length, $p + $off + $c + 1 + $w)
            if ($e - $s -le 2 * $c) { break }
            $r = Test-SnapPlace $ca $cf $f $cell $p $c $s $e $k
            if ($r -ne 0) { break }
        }
        if ($r -ne 1) { continue }
        if ($null -eq $out) { $out = [int[]]$f.Clone() }
        $out[$p] = [int]($k * $cell)
    }
    return , $out
}

function Get-ContentOverWins($ro, [double]$cell, $win = $null) {
    # 12.15 rc3 (A3) : piste hors norme de l original : fenetres ecartees de (a), triees et disjointes (@{ F0 ; F1 },
    # fractions du tour) : ContentSpliceWrspMarginNs autour de chaque intervalle hors classe ou trou de chaque tour de
    # l original (ce qui y est irregulier ne se compare pas), et la fenetre du point de fin d ecriture $win. $null : plus de
    # ContentSpliceSnapMax hors classe dans un tour (aucune partie comparable)
    $mg = [double]$script:ContentSpliceWrspMarginNs; $l = @()
    if ($null -ne $win) { $l += , @([double]$win.F0, [double]$win.F1) }
    foreach ($rv in $ro) {
        $f = [int[]]$rv.Flux; $d = [double]$rv.DurNs; if (-not ($d -gt 0)) { continue }
        $cs = [ScpStats]::Classes($f, $cell); $p = $cs.IndexOf([char]'x'); $last = 0; $t = 0.0; $n = 0
        while ($p -ge 0) {
            $n++; if ($n -gt [int]$script:ContentSpliceSnapMax) { return $null }
            if ($p -gt $last) { $t += [double][System.Linq.Enumerable]::Sum([System.ArraySegment[int]]::new($f, $last, $p - $last)) }
            $last = $p
            $l += , @([math]::Max(0.0, ($t - $mg) / $d), [math]::Min(1.0, ($t + $f[$p] + $mg) / $d))
            $p = $cs.IndexOf([char]'x', $p + 1)
        }
    }
    $out = @(); $c0 = -1.0; $c1 = -1.0
    foreach ($x in @($l | Sort-Object { [double]$_[0] })) {
        if ($c0 -ge 0 -and [double]$x[0] -le $c1) { if ([double]$x[1] -gt $c1) { $c1 = [double]$x[1] } }
        else { if ($c0 -ge 0) { $out += @{ F0 = $c0; F1 = $c1 } }; $c0 = [double]$x[0]; $c1 = [double]$x[1] }
    }
    if ($c0 -ge 0) { $out += @{ F0 = $c0; F1 = $c1 } }
    return , $out
}

function Compare-ContentRefs($ro, $revs, [double]$cell, $win = $null, [double]$edgeNs = 0) {
    # (a) de la copie d une restauration : Compare-TrackContent contre le tour 0 de l original, puis contre son tour 1 (s il
    # existe) quand le tour 0 donne une difference ; le plus petit compte. 12.15 rc3 (A2) : difference restante : memes
    # comparaisons, intervalles de la copie juste hors de leur classe ramenes a celle de l original (Get-SnappedFlux) ; le
    # compte ne peut que baisser. Aussi pour le constat d une image en flux (Add-ContentCheck)
    $zn = [double]$script:ContentCheckZoneNs
    $r = Compare-TrackContent $ro[0] $revs $cell $zn $win $edgeNs
    if ($null -eq $r -or [int]$r.Miss -eq 0) { return $r }
    if ($ro.Count -gt 1) {
        $r2 = Compare-TrackContent $ro[1] $revs $cell $zn $win $edgeNs
        if ($r2 -and [int]$r2.Miss -lt [int]$r.Miss) { $r = $r2 }
    }
    foreach ($i in 0, 1) {
        if ([int]$r.Miss -eq 0 -or $i -ge $ro.Count) { break }
        $any = $false
        $sn = @(foreach ($rv in $revs) { $g = Get-SnappedFlux ([int[]]$ro[$i].Flux) ([int[]]$rv.Flux) $cell; if ($null -ne $g) { $any = $true; @{ Flux = $g; DurNs = [double]$rv.DurNs } } else { $rv } })
        if (-not $any) { continue }
        $x = Compare-TrackContent $ro[$i] $sn $cell $zn $win $edgeNs
        if ($x -and [int]$x.Miss -lt [int]$r.Miss) { $r = $x }
    }
    return $r
}

function Add-ContentCheck($rep, $expected) {
    # Apres l analyse d une passe du controle : pistes attendues de cette passe ($expected) relues dans ses fichiers
    # (Rep.Scps), comparees a la reference (Compare-TrackContent ; second tour de la reference essaye quand le premier
    # donne une difference : image en flux dont un tour porte une erreur de lecture). La relecture d une piste reecrite
    # remplace son resultat. Piste absente de la reference, illisible ou hors de la double densite : non comparee.
    # Toute erreur ici arrete la comparaison (Rep.Content.Why), jamais le controle. rc9 : une piste sure est confirmee
    # une fois sur son tour de reference (Test-RefIndexGap) ; non confirmee, elle n est plus sure (Rep.Content.Unsure)
    $c = $rep.Content
    if (-not $c) { return }
    if ($c.Orig) { Add-ContentSpliceCheck $rep $expected; return }   # 12.15 rc2 (A3) : copie d une restauration
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    try {
        $ref = Get-ContentRef $rep
        if ($null -eq $ref) { return }
        $want = @{}; foreach ($k in @($expected)) { $want[[int](Get-TrackKeyOrder $k)] = [string]$k }
        # 12.15 rc3 : pistes ou la comparaison ne decide qu a cause du flux prepare (Rep.Pat.Forced, 143) : sans effet sur la
        # comparaison choisie pour les autres pistes, celle d une ecriture sans table
        $nf = 0; if ($rep.Pat) { $nf = @(@($c.Sure.Keys) | Where-Object { $rep.Pat.Forced.ContainsKey([string]$_) }).Count }
        foreach ($scp in @($rep.Scps)) {
            $rd = Read-ScpTrackRevs $scp
            if ($null -eq $rd) { continue }
            foreach ($tn in @($rd.Tracks.Keys)) {
                if (-not $want.ContainsKey([int]$tn)) { continue }
                $k = $want[[int]$tn]; $m = $rep.State[$k]
                $c.Done.Remove($k); $c.Skip.Remove($k)
                $rt = $ref.Tracks[[int]$tn]
                if ($null -eq $rt -or $rt.Count -eq 0 -or -not $m -or $m.Missing) { $c.Skip[$k] = $true; continue }
                if ($c.Sure -and $c.Sure.ContainsKey($k) -and -not $c.Guard.ContainsKey($k)) {
                    $c.Guard[$k] = $true
                    if (-not (Test-RefIndexGap $rt[0] ([double]$script:ContentSureGapNs))) { $c.Sure.Remove($k); $c.Unsure[$k] = $true }
                }
                $gw = $null; if ($c.Gap -and $c.Gap.ContainsKey($k)) { $gw = $c.Gap[$k] }   # 12.13 : blanc de piste d un IPF
                # 12.15 rc3 : image sans aucune piste sure (flux) : simple constat, sans les intervalles juste hors de leur
                # classe (Compare-ContentRefs) ; image dont la comparaison decide pour des pistes : comparaison inchangee
                if ($rep.Pat -and $rep.Pat.Flux.ContainsKey($k)) {   # 12.15 rc3 : piste du flux prepare
                    $n = Compare-PatternTrack $rep $k $rt $rd.Tracks[$tn] ([double]$m.Cell) $gw
                    if ($null -eq $n) { $c.Skip[$k] = $true } else { $c.Done[$k] = [int]$n }
                    continue
                }
                if (-not $c.Sure -or ($c.Sure.Count - $nf -eq 0 -and $c.Unsure.Count -eq 0)) {
                    # 12.15 (etape 12p) : piste ecrite avec un point de fin d ecriture (Rep.SpliceWin, 140) : fenetre du point
                    # ecartee et bords tolerants pour une difference restante, comme pour une copie (Add-ContentSpliceCheck)
                    $pw = $gw
                    if (-not $gw -and $rep.SpliceWin -and $rep.SpliceWin.ContainsKey($k)) {
                        $wd = [double]$rt[$(if ($rt.Count -gt 1) { 1 } else { 0 })].DurNs
                        if ($wd -gt 0) { $pw = @{ F0 = [math]::Max(0.0, [double]$rep.SpliceWin[$k].Ns0 / $wd); F1 = [math]::Min(1.0, [double]$rep.SpliceWin[$k].Ns1 / $wd) } }
                    }
                    $r = Compare-ContentRefs $rt $rd.Tracks[$tn] ([double]$m.Cell) $pw
                    if (-not $gw -and $pw -and $null -ne $r -and [int]$r.Miss -gt 0) { $e1 = Compare-ContentRefs $rt $rd.Tracks[$tn] ([double]$m.Cell) $pw ([double]$script:ContentSpliceEdgeNs); if ($null -ne $e1) { $r = $e1 } }
                }
                else {
                    $r = Compare-TrackContent $rt[0] $rd.Tracks[$tn] ([double]$m.Cell) ([double]$script:ContentCheckZoneNs) $gw
                    if ($r -and [int]$r.Miss -gt 0 -and $rt.Count -gt 1) {
                        $r2 = Compare-TrackContent $rt[1] $rd.Tracks[$tn] ([double]$m.Cell) ([double]$script:ContentCheckZoneNs) $gw
                        if ($r2 -and [int]$r2.Miss -lt [int]$r.Miss) { $r = $r2 }
                    }
                }
                if ($null -eq $r) { $c.Skip[$k] = $true } else { $c.Done[$k] = [int]$r.Miss }
            }
        }
    } catch { $c.Why = "$($_.Exception.Message)" }
    Add-UiTiming (T 'vérification du contenu') $sw.Elapsed.TotalMilliseconds
}

function Get-SpliceTailCount([int[]]$a, [double]$x) {
    # 12.15 rc2 (A3) : nombre d intervalles pris a la fin du tour $a pour couvrir $x ns au moins, comme ScpStats.Straddle
    # (030) ; sommes par paquets de 256 en code natif
    $n = $a.Length; $i = $n; $t = 0.0
    while ($i -ge 256) {
        $s = [double][System.Linq.Enumerable]::Sum([System.ArraySegment[int]]::new($a, $i - 256, 256))
        if ($t + $s -ge $x) { break }
        $t += $s; $i -= 256
    }
    while ($i -gt 0 -and $t -lt $x) { $i--; $t += $a[$i] }
    return ($n - $i)
}

function Get-SpliceShiftNs([int[]]$orig, [int[]]$c0, [int[]]$c1, [int]$shift, [double]$winNs) {
    # 12.15 rc2 (A4) : decalage du contenu de la copie sur l original a l index, en ns, d apres le calage $shift de
    # ScpStats.SpliceDiff (intervalles, copie moins original) : fenetre de l original = fin de son tour $orig ($winNs) puis
    # tour suivant ; fenetre de la copie = fin du tour $c0 ($winNs + 3 ms) puis $c1. L index de l original (rang iO de sa
    # fenetre) tombe au rang iO + $shift de la fenetre de la copie : duree signee de l index de la copie (rang iC) a ce rang.
    # > 0 : le contenu est plus tard apres l index sur la copie. $null : rang hors de la fenetre
    $iO = Get-SpliceTailCount $orig $winNs
    $iC = Get-SpliceTailCount $c0 ($winNs + 3e6)
    $j = $iO + $shift
    if ($j -ge $iC) {
        $k = $j - $iC
        if ($k -gt $c1.Length) { return $null }
        if ($k -eq 0) { return 0.0 }
        return [double][System.Linq.Enumerable]::Sum([System.ArraySegment[int]]::new($c1, 0, $k))
    }
    $k = $iC - $j
    if ($k -gt $c0.Length) { return $null }
    return (- [double][System.Linq.Enumerable]::Sum([System.ArraySegment[int]]::new($c0, $c0.Length - $k, $k)))
}

function Get-SpliceJoinShiftNs($orig, $revs, [double]$cell = 0) {
    # 12.15 rc2 (A4) : decalage du contenu de la copie sur l original JUSTE AVANT l index, en ns (position sur la copie =
    # position sur l original + decalage), pour caler le raccord recopie (Get-ScpJoinTol, 190), qui est avant l index.
    # Le decalage de (b) (Compare-TrackSplice) ne convient pas : pris a travers l index, il vaut celui du debut du tour
    # suivant, ou l ecriture repart de l index, et non celui de la fin du tour, que l ecart de vitesse a deplace (rejeu du
    # 20/12/2026). Fin du tour 0 de l original seule (paire dont le second tour est vide : blocs de calage pris avant son
    # index) contre chaque paire de tours voisins de la copie (index de la copie plus tot ou plus tard que celui de
    # l original : lecteur dont l index est decale) ; ScpStats.SpliceDiff, fenetre ContentSpliceWinNs, calage sur
    # ContentSpliceMinAnchors bloc(s) unique(s) au moins, comme (b)). $orig, $revs : tours @{ Flux ; DurNs }
    # (Read-ScpTrackRevs, 192).
    # Rend la mediane des tours cales (la plus petite des deux du milieu), $null si aucun tour n est cale
    $o0 = $null; foreach ($x in $orig) { $o0 = [int[]]$x.Flux; break }
    $win = [double]$script:ContentSpliceWinNs; $ma = [int]$script:ContentSpliceMinAnchors
    if ($null -eq $o0 -or $win -le 0) { return $null }
    $emp = [int[]]::new(0); $v = New-Object 'System.Collections.Generic.List[double]'
    $cv = New-Object 'System.Collections.Generic.List[int[]]'; foreach ($x in $revs) { $cv.Add([int[]]$x.Flux) }
    for ($r = 0; $r -lt $cv.Count - 1; $r++) {
        $po = New-Object 'System.Collections.Generic.List[int[]]'; $po.Add($o0); $po.Add($emp)
        $pc = New-Object 'System.Collections.Generic.List[int[]]'; $pc.Add($cv[$r]); $pc.Add($cv[$r + 1])
        $y = [ScpStats]::SpliceDiff($po, $pc, $cell, 0.0, $win, $ma)
        if ($null -eq $y) { continue }
        $d = Get-SpliceShiftNs $o0 $cv[$r] $cv[$r + 1] ([int]$y.Shift) $win
        if ($null -ne $d) { $v.Add([double]$d) }
    }
    if ($v.Count -eq 0) { return $null }
    $v.Sort()
    return $v[[int][math]::Floor(($v.Count - 1) / 2)]
}

function Get-SpliceCell([int[]]$f) {
    # 12.15 rc3 (A2) : cellule du tour comme ScpSplice.MedianCell (030) : mediane des intervalles de 3 000 a 5 000 ns divisee
    # par 2 ; 0 sous 100 intervalles
    $t = [int[]]@($f -ge 3000 -le 5000)
    if ($t.Length -lt 100) { return 0.0 }
    [array]::Sort($t); $n = $t.Length; $h = [int][math]::Floor($n / 2)
    if ($n % 2 -eq 1) { return $t[$h] / 2.0 }
    return ($t[$h - 1] + [double]$t[$h]) / 4.0
}

function Get-SpliceSnapPair([int[]]$o0, [int[]]$o1, [int[]]$c0, [int[]]$c1, [double]$cell) {
    # 12.15 rc3 (A2) : paire de tours de la copie ($c0, $c1) dont les intervalles juste hors de leur classe, pres de l index,
    # sont ramenes a celle de l original ($o0, $o1) au meme endroit (Get-SnappedFlux), rangs comptes depuis l index. 4 000
    # intervalles de chaque cote (la fenetre de (b) : 9 ms cote copie). $null si rien n est ramene
    $nO = [math]::Min(4000, $o0.Length); $nC = [math]::Min(4000, $c0.Length); $mO = [math]::Min(4000, $o1.Length); $mC = [math]::Min(4000, $c1.Length)
    $a = [int[]]::new($nO + $mO); [array]::Copy($o0, $o0.Length - $nO, $a, 0, $nO); [array]::Copy($o1, 0, $a, $nO, $mO)
    $f = [int[]]::new($nC + $mC); [array]::Copy($c0, $c0.Length - $nC, $f, 0, $nC); [array]::Copy($c1, 0, $f, $nC, $mC)
    $g = Get-SnappedFlux $a $f $cell ($nO - $nC)
    if ($null -eq $g) { return $null }
    $d0 = [int[]]$c0.Clone(); [array]::Copy($g, 0, $d0, $c0.Length - $nC, $nC)
    $d1 = [int[]]$c1.Clone(); [array]::Copy($g, $nC, $d1, 0, $mC)
    $l = New-Object 'System.Collections.Generic.List[int[]]'; $l.Add($d0); $l.Add($d1)
    return , $l
}

function Compare-TrackSplice($orig, $revs, [double]$cell = 0) {
    # 12.15 rc2 (A3) : copie comparee a l original a travers l index ((b) : ScpStats.SpliceDiff, 030, fenetre
    # ContentSpliceWinNs, calage sur ContentSpliceMinAnchors bloc(s) unique(s)). $orig, $revs : tours @{ Flux ; DurNs } de
    # l original et de la copie (Read-ScpTrackRevs, 192). Appel par paire de tours voisins de la copie, pour connaitre le
    # calage de la paire retenue : DataMiss = le plus petit des paires calees (meme valeur qu un appel sur tous les tours).
    # $cell <= 0 : mediane des intervalles de 3 000 a 5 000 ns, comme SpliceDiff. Rend $null si aucune paire n est
    # comparable, sinon @{ DataMiss ; Shift (intervalles) ; ShiftNs (Get-SpliceShiftNs, $null si hors fenetre) ; RefRev ;
    # Pairs (paires comparees) }
    $o = New-Object 'System.Collections.Generic.List[int[]]'
    # foreach sur les listes, jamais @( ) : sous PowerShell 7.6, @( ) sur une List[object] leve « Argument types do not match »
    foreach ($x in $orig) { $o.Add([int[]]$x.Flux) }
    $cv = New-Object 'System.Collections.Generic.List[object]'; foreach ($x in $revs) { $cv.Add($x) }
    $win = [double]$script:ContentSpliceWinNs; $ma = [int]$script:ContentSpliceMinAnchors
    if ($o.Count -lt 2 -or $cv.Count -lt 2 -or $win -le 0) { return $null }
    $best = $null; $bp = $null; $np = 0
    for ($r = 0; $r -lt $cv.Count - 1; $r++) {
        $p = New-Object 'System.Collections.Generic.List[int[]]'
        $p.Add([int[]]$cv[$r].Flux); $p.Add([int[]]$cv[$r + 1].Flux)
        $x = [ScpStats]::SpliceDiff($o, $p, $cell, 0.0, $win, $ma)
        if ($null -eq $x) { continue }
        $np++
        if ($null -eq $best -or [int]$x.DataMiss -lt [int]$best.DataMiss) { $best = $x; $bp = $p }
    }
    if ($null -eq $best) { return $null }
    $rr = [int]$best.RefRev
    # 12.15 rc3 (A2) : difference : memes paires, intervalles de la copie juste hors de leur classe ramenes a celle de
    # l original (Get-SpliceSnapPair) ; cellules de la premiere comparaison. Le compte ne peut que baisser
    if ([int]$best.DataMiss -gt 0) {
        $clO = Get-SpliceCell $o[0]
        for ($r = 0; $r -lt $cv.Count - 1 -and [int]$best.DataMiss -gt 0; $r++) {
            $c0 = [int[]]$cv[$r].Flux; $c1 = [int[]]$cv[$r + 1].Flux
            $cl = $cell; if (-not ($cl -gt 0)) { $cl = Get-SpliceCell $c0 }
            if (-not ($cl -gt 0)) { continue }
            for ($i = 0; $i -lt [math]::Min(2, $o.Count - 1) -and [int]$best.DataMiss -gt 0; $i++) {
                $sp = Get-SpliceSnapPair $o[$i] $o[$i + 1] $c0 $c1 $cl
                if ($null -eq $sp) { continue }
                $oi = New-Object 'System.Collections.Generic.List[int[]]'; $oi.Add($o[$i]); $oi.Add($o[$i + 1])
                $x = [ScpStats]::SpliceDiff($oi, $sp, $cl, $clO, $win, $ma)
                if ($null -eq $x -or [int]$x.DataMiss -ge [int]$best.DataMiss) { continue }
                $best = $x; $rr = $i; $bp = New-Object 'System.Collections.Generic.List[int[]]'; $bp.Add($c0); $bp.Add($c1)
            }
        }
    }
    $d = Get-SpliceShiftNs $o[$rr] $bp[0] $bp[1] ([int]$best.Shift) $win
    return @{ DataMiss = [int]$best.DataMiss; Shift = [int]$best.Shift; ShiftNs = $d; RefRev = $rr; Pairs = $np }
}

function Test-ContentOrigIndexSame($ro) {
    # 12.15 rc3 (A3) : l original se relit-il pareil a travers l index ? Ses deux premiers tours contre les suivants
    # (Compare-TrackSplice), 3 tours au moins. Demande pour une piste hors norme qui change d un tour a l autre ou contient
    # une courte zone instable : (b) seule la compare, et seulement si l original y est le meme a chaque tour
    $l = New-Object 'System.Collections.Generic.List[object]'; foreach ($x in $ro) { $l.Add($x) }
    if ($l.Count -lt 3) { return $false }
    $a = New-Object 'System.Collections.Generic.List[object]'; $a.Add($l[0]); $a.Add($l[1])
    $b = New-Object 'System.Collections.Generic.List[object]'
    for ($i = $(if ($l.Count -ge 4) { 2 } else { 1 }); $i -lt $l.Count; $i++) { $b.Add($l[$i]) }
    $s = Compare-TrackSplice $a $b
    return [bool]($null -ne $s -and [int]$s.DataMiss -eq 0)
}

function Get-ContentSpliceExcl($rep, [string]$k) {
    # 12.15 rc2 (A3) : raison pour laquelle la piste $k de la copie n est pas comparee a l original : 'ign' (ignoree :
    # deja critique ou a zone instable sur l original, Rep.Ignore), 'nojudge' (non jugee, Rep.NoJudge), 'weak'
    # (Rep.SrcWeak) ; '' : comparee. 12.15 rc3 : piste hors norme de l original (Rep.SrcOver), comparee quand meme :
    # ecartee, elle etait comptee saine alors que ses donnees pouvaient etre decalees (essai du 22/12/2026)
    if ($rep.SrcOver -and $rep.SrcOver.ContainsKey($k)) { return '' }
    if ($rep.Ignore -and $rep.Ignore.ContainsKey($k)) { return 'ign' }
    if ($rep.NoJudge -and $rep.NoJudge.ContainsKey($k)) { return 'nojudge' }
    if ($rep.SrcWeak -and $rep.SrcWeak.ContainsKey($k)) { return 'weak' }
    return ''
}

function Get-ContentSpliceWin($plan) {
    # Cloture de l etape 4 (A3) : fenetre ecartee de (a) pour chaque piste ecrite avec un point de fin d ecriture (bloc
    # WRSP) : pistes de $plan (Get-FluxSplicePlan, 190) avec un point dont l index tombe dans des donnees. Le point est dans
    # un espace prouve vide (ScpSplice.Plan, 030) ; gw y raccorde la fin de l ecriture a son debut. Fenetre : de ce debut
    # de l espace vide (ZoneLen - BeforeSync cellules avant le point) a la synchro qui le suit (BeforeSync cellules apres),
    # ContentSpliceWrspMarginNs de plus de chaque cote, en ns depuis l index du tour (PointNs). Rejeu du 20/12/2026 (copie
    # ecrite avec ces points, relue par le meme lecteur) : +/- 1 ms autour du point laissait 4 pistes sur 12 « differentes »
    # par (a), dont une dont le bloc different est dans l espace vide, a 2 ms du point. Rend @{ cle -> @{ Ns0 ; Ns1 } }
    $out = @{}
    if (-not $plan -or -not $plan.Tracks) { return $out }
    $mg = [double]$script:ContentSpliceWrspMarginNs
    foreach ($k in @($plan.Points)) {
        if (@($plan.Data) -notcontains $k) { continue }
        $p = $plan.Tracks[[string]$k]
        if ($null -eq $p -or [int64]$p.Splice -le 0 -or [double]$p.Cell -le 0) { continue }
        $pt = [double]$p.PointNs; $cl = [double]$p.Cell
        $bef = [math]::Max(0.0, [double]$p.ZoneLen - [double]$p.BeforeSync) * $cl
        $aft = [math]::Max(0.0, [double]$p.BeforeSync) * $cl
        $out[[string]$k] = @{ Ns0 = $pt - $bef - $mg; Ns1 = $pt + $aft + $mg }
    }
    return $out
}

function Test-ContentOrigUnstable($c, [int]$tn, $ro, [double]$cell) {
    # 12.15 rc2 (A3) : la piste de l original change-t-elle d une lecture a l autre ? Tour 0 compare aux tours 1 et 2, puis
    # tour 1 aux tours 0 et 2 (Compare-TrackContent, cellule $cell) : instable si les deux different (une erreur de lecture
    # sur un seul tour ne suffit pas). Moins de 3 tours, ou non comparable : stable. Resultat garde par piste (Rep.Content.OrigUnst)
    if ($c.OrigUnst.ContainsKey($tn)) { return [bool]$c.OrigUnst[$tn] }
    $u = $false
    try {
        $rl = New-Object 'System.Collections.Generic.List[object]'; foreach ($x in $ro) { $rl.Add($x) }   # jamais @( ) sur une List[object] (Compare-TrackSplice)
        if ($rl.Count -ge 3) {
            $a = Compare-TrackContent $rl[0] @($rl[1], $rl[2]) $cell ([double]$script:ContentCheckZoneNs)
            if ($a -and [int]$a.Miss -gt 0) {
                $b = Compare-TrackContent $rl[1] @($rl[0], $rl[2]) $cell ([double]$script:ContentCheckZoneNs)
                if ($b -and [int]$b.Miss -gt 0) { $u = $true }
            }
        }
    } catch { $u = $false }
    $c.OrigUnst[$tn] = $u
    return $u
}

function Add-ContentSpliceCheck($rep, $expected) {
    # 12.15 rc2 (A3) : Add-ContentCheck pour la copie d une restauration en copie de flux (Rep.Content.Orig). Pistes
    # attendues de la passe relues dans ses fichiers (Rep.Content.Pass, sinon Read-ScpTrackRevs), comparees aux tours de
    # l original : (a) Compare-TrackContent (tour 0, puis tour 1 quand le tour 0 donne une difference), sauf pour une piste
    # a zones de l original (Rep.ZoneRef : son verdict de zone decide) ; (b) Compare-TrackSplice, a travers l index
    # (Rep.Content.SpCache : deja calculee pour la tolerance du raccord). Pistes exclues (Get-ContentSpliceExcl, original
    # instable : Test-ContentOrigUnstable) : Rep.Content.Excl. Piste absente de l original ou non comparable : Skip. Toute
    # erreur arrete la comparaison (Rep.Content.Why), jamais le controle
    # 12.15 rc3 (A3) : piste hors norme de l original (Rep.SrcOver) : (a) refaite, si elle differe, sans les abords de ses
    # hors classe (Get-ContentOverWins) ; original instable ou non juge : (b) seule, si l original y est stable
    # (Test-ContentOrigIndexSame), sinon exclue. Difference vue seulement pres de ses hors classe (compte brut non nul, compte
    # retenu nul) : Rep.Content.OvRaw = compte brut, piste citee avec cette reserve partout (journal, bilan, ecran de fin)
    $c = $rep.Content
    if (-not $c.OvRaw) { $c.OvRaw = @{} }
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    try {
        $ref = Get-ContentRef $rep
        if ($null -eq $ref) { return }
        $want = @{}; foreach ($k in @($expected)) { $want[[int](Get-TrackKeyOrder $k)] = [string]$k }
        foreach ($scp in @($rep.Scps)) {
            $rd = $null
            if ($c.Pass -and $c.Pass.ContainsKey([string]$scp)) { $rd = $c.Pass[[string]$scp] } else { $rd = Read-ScpTrackRevs $scp }
            if ($null -eq $rd) { continue }
            foreach ($tn in @($rd.Tracks.Keys)) {
                if (-not $want.ContainsKey([int]$tn)) { continue }
                $k = $want[[int]$tn]; $m = $rep.State[$k]
                $c.Done.Remove($k); $c.Skip.Remove($k); $c.Slip.Remove($k); $c.Shift.Remove($k); $c.Excl.Remove($k)
                if ($c.WinOnly) { $c.WinOnly.Remove($k) }
                if ($c.WinRaw) { $c.WinRaw.Remove($k) }
                $c.OvRaw.Remove($k)
                $why = Get-ContentSpliceExcl $rep $k
                if ($why) { $c.Excl[$k] = $why; continue }
                $ro = $ref.Tracks[[int]$tn]
                if ($null -eq $ro -or $ro.Count -lt 2 -or -not $m -or $m.Missing) { $c.Skip[$k] = $true; continue }
                $ovk = [bool]($rep.SrcOver -and $rep.SrcOver.ContainsKey($k))
                $ovU = $ovk -and (($rep.NoJudge -and $rep.NoJudge.ContainsKey($k)) -or (Test-ContentOrigUnstable $c ([int]$tn) $ro ([double]$m.Cell)))
                if ($ovU -and -not (Test-ContentOrigIndexSame $ro)) { $c.Excl[$k] = 'unst'; continue }
                if (-not $ovk -and (Test-ContentOrigUnstable $c ([int]$tn) $ro ([double]$m.Cell))) { $c.Excl[$k] = 'unst'; continue }
                $zk = [bool]($rep.ZoneRef -and $rep.ZoneRef.ContainsKey($k))
                if (-not $zk -and -not $ovU) {
                    # Cloture de l etape 4 : piste ecrite avec un point de fin d ecriture : fenetre en ns depuis l index
                    # (Get-ContentSpliceWin) rapportee a la duree du tour 1 de l original, ou le point a ete pris
                    $win = $null
                    if ($c.Win -and $c.Win.ContainsKey($k)) {
                        $wd = [double]$ro[1].DurNs
                        if ($wd -gt 0) { $win = @{ F0 = [math]::Max(0.0, [double]$c.Win[$k].Ns0 / $wd); F1 = [math]::Min(1.0, [double]$c.Win[$k].Ns1 / $wd) } }
                    }
                    $r = Compare-ContentRefs $ro $rd.Tracks[$tn] ([double]$m.Cell) $win
                    if ($ovk -and $null -ne $r -and [int]$r.Miss -gt 0) {
                        $ow = Get-ContentOverWins $ro ([double]$m.Cell) $win; $nRaw = [int]$r.Miss
                        if ($null -eq $ow) { $r = $null } else { $r = Compare-ContentRefs $ro $rd.Tracks[$tn] ([double]$m.Cell) $ow ([double]$script:ContentSpliceEdgeNs) }
                        if ($null -ne $r -and [int]$r.Miss -eq 0) { $c.OvRaw[$k] = $nRaw }
                    }
                    # Cloture de l etape 5 : piste ecrite avec un point : blocs de (a) refaits avec des bords tolerants au
                    # decalage du contenu de la copie (ContentSpliceEdgeNs, Compare-TrackContent) ; Done = ce compte (une
                    # difference a l interieur des parties comparees rend la piste differente, Set-ContentVerdicts) ;
                    # WinRaw = compte brut, pour la ligne de constat (Rep.Content.WinOnly). Comparaison tolerante
                    # impossible : compte brut garde
                    if (-not $ovk -and $null -ne $win -and $null -ne $r -and [int]$r.Miss -gt 0) {
                        $e1 = Compare-ContentRefs $ro $rd.Tracks[$tn] ([double]$m.Cell) $win ([double]$script:ContentSpliceEdgeNs)
                        if ($c.WinRaw) { $c.WinRaw[$k] = [int]$r.Miss }
                        if ($null -ne $e1) { $r = $e1 }
                    }
                    if ($null -ne $r) { $c.Done[$k] = [int]$r.Miss }
                }
                $ck = "$scp|$tn"
                if ($c.SpCache -and $c.SpCache.ContainsKey($ck)) { $s = $c.SpCache[$ck] }
                else { $s = Compare-TrackSplice $ro $rd.Tracks[$tn]; if ($c.SpCache) { $c.SpCache[$ck] = $s } }
                if ($null -ne $s) { $c.Slip[$k] = [int]$s.DataMiss; if ($null -ne $s.ShiftNs) { $c.Shift[$k] = [double]$s.ShiftNs } }
                if (-not $c.Done.ContainsKey($k) -and -not $c.Slip.ContainsKey($k)) { $c.Skip[$k] = $true }   # 12.15 (etape 12p) : piste a zones comprise : (b) seule la compare
            }
        }
    } catch { $c.Why = "$($_.Exception.Message)" }
    Add-UiTiming (T 'vérification du contenu') $sw.Elapsed.TotalMilliseconds
}

function Get-SlipNoRewrite($rep, $weak) {
    # 12.15 rc2 (etape 5, constat du rejeu du 20/12/2026) : copie d une restauration : piste faible pour la seule raison que
    # son contenu est decale pres de l index ((b) seule, Rep.Content.SlipOnly), ecrite sans point de fin d ecriture (elle
    # finit a l index : une reecriture risque de la decaler encore, d une valeur qui varie d une ecriture a l autre) et
    # saine par ailleurs (niveau d avant 0, sans erreur) :
    # reecrite une fois au plus pour cette raison (Rep.Content.SlipRew : cle -> reecritures pour elle). Rend les pistes de
    # $weak a ne plus reecrire ; compte la reecriture des autres pistes de cette sorte. Une piste faible pour une autre raison,
    # ou ecrite avec un point, garde ses reecritures
    $out = @()
    $c = $rep.Content
    if (-not $c -or -not $c.Orig -or $c.Why -or -not $c.SlipOnly) { return $out }
    if (-not $c.SlipRew) { $c.SlipRew = @{} }
    foreach ($k in @($weak)) {
        $k2 = [string]$k
        if (-not $c.SlipOnly.ContainsKey($k2) -or [int]$c.SlipOnly[$k2] -ge 1) { continue }
        $m = $rep.State[$k2]
        if (-not $m -or $m.Bad) { continue }
        if ($c.SlipRew.ContainsKey($k2) -and [int]$c.SlipRew[$k2] -ge 1) { $out += $k2 } else { $c.SlipRew[$k2] = 1 + [int]$c.SlipRew[$k2] }
    }
    $sortedN = Sort-TrackKeys $out
    return @($sortedN)
}

function Get-SrcLimitNoRewrite($rep, $weak, $expected) {
    # 12.15 rc3 : copie de flux (restauration ou capture ecrite telle quelle) : pistes de $weak dont la source est deja
    # au-dela du jitter « bon » (Rep.SrcJit : cle -> jitter de la source en ns ; $null pour une image IPF ou ADF : aucune
    # piste) : le flux ecrit porte ce jitter, une reecriture ne le retire pas. Rend, triees, celles a ne plus reecrire, et les
    # note dans Rep.SrcLim : 'near', relue sans autre defaut que le jitter (Get-HealthLevel, erreurs, trous et stabilite
    # d une piste saine) et avec moins de SrcJitterNearNs de jitter en plus que sa source (ou moins qu elle), jamais reecrite pour cela ; 'left', encore faible apres
    # une reecriture. Les autres sont reecrites une fois. Gardent leurs passes habituelles : contenu different, piste
    # illisible ou absente, zone instable de la copie. Hors restauration, la difference n est que constatee (aucune piste d une
    # image en flux ne porte Content 'diff') : lue dans Rep.Content.Done, pour que la piste garde ses passes elle aussi ; notee
    # dans Rep.SrcDiff : 'near', sans autre defaut que le jitter (hors du compte du garde-fou), sinon 'other'
    $out = @(); $cc = $rep.Content; $dn = $null; if ($cc -and -not $cc.Orig -and -not $cc.Why) { $dn = $cc.Done }
    if (-not $rep.SrcJit) { return $out }
    if (-not $rep.SrcLim) { $rep.SrcLim = @{} }
    if (-not $rep.SrcDiff) { $rep.SrcDiff = @{} }
    foreach ($k in @($expected)) { if ($k) { $rep.SrcLim.Remove([string]$k); $rep.SrcDiff.Remove([string]$k) } }   # piste remesuree : jugee de nouveau
    foreach ($k0 in @($weak)) {
        $k = [string]$k0
        if (-not $k -or -not $rep.SrcJit.ContainsKey($k)) { continue }
        $m = $rep.State[$k]
        if (-not $m -or $m.Bad -or $m.Missing -or $m.CopyDefect -or [string]$m.Content -ceq 'diff') { continue }
        $sj = $(if ($null -ne $m.StabJ) { $m.StabJ } else { $m.Stab })
        $near = ((Get-HealthLevel $m.Ooc $m.Dr $sj 0 $script:JitterStdOk $script:JitterStdWatch) -eq 0 -and ([double]$m.J - [double]$rep.SrcJit[$k]) -lt [double]$script:SrcJitterNearNs)
        if ($dn -and $dn.ContainsKey($k) -and [int]$dn[$k] -gt 0) { $rep.SrcDiff[$k] = $(if ($near) { 'near' } else { 'other' }); continue }
        if ($near) { $rep.SrcLim[$k] = 'near'; $out += $k }
        elseif ($rep.Rewrites.ContainsKey($k) -and [int]$rep.Rewrites[$k] -ge 1) { $rep.SrcLim[$k] = 'left'; $out += $k }
    }
    $s = Sort-TrackKeys $out
    return @($s)
}

function Get-ContentSpliceLines($rep, $expected, $diff, [bool]$rewrite, $noRew = @()) {
    # 12.15 rc2 (A3) : lignes de journal de la comparaison d une passe a l original (copie d une restauration de flux) :
    # pistes comparees ((a) ou (b)) et differentes ($diff, Set-ContentVerdicts) ; « seront reecrites » seulement si
    # $rewrite (la passe suivante est lancee) ; au premier controle, pistes non comparees (exclues ou non comparables).
    # Rien sans comparaison, ni quand elle a fait defaut (ligne de fin, Get-ContentCheckText)
    # 12.15 rc2 (etape 5) : $noRew, pistes decalees qui ne sont plus reecrites (Get-SlipNoRewrite) : ligne sans « seront
    # reecrites », puis une ligne qui les cite
    $out = @()
    $c = $rep.Content
    if (-not $c -or -not $c.Orig -or $c.Why) { return $out }
    $nr = Sort-TrackKeys @(@($noRew) | ForEach-Object { [string]$_ })
    # Cloture de l etape 5 : avec $noRew, la ligne principale ne dit plus « seront reecrites » ; les autres pistes
    # differentes, reecrites a la passe suivante, sont citees dans une ligne a part ($rwL)
    $rwL = @()
    if ($nr.Count -gt 0) { if ($rewrite) { $rwL = Sort-TrackKeys @(@($diff) | ForEach-Object { [string]$_ } | Where-Object { $nr -notcontains $_ }) }; $rewrite = $false }
    $exp = @(@($expected) | ForEach-Object { [string]$_ })
    $n = @($exp | Where-Object { $c.Done.ContainsKey($_) -or $c.Slip.ContainsKey($_) }).Count
    $d = Sort-TrackKeys @($diff)
    if ($n -gt 0) {
        # Cloture de l etape 4 : pistes ecrites avec un point de fin d ecriture dont (a) seule trouve une difference
        # (Rep.Content.WinOnly, Set-ContentVerdicts) : constat seul
        $wo = @(); if ($c.WinOnly) { $wo = Sort-TrackKeys @($exp | Where-Object { $c.WinOnly.ContainsKey($_) }) }
        if ($wo.Count -gt 0) { $out += ((T "Contrôle de la copie : sur {0} piste(s) écrite(s) avec la fin d'écriture placée dans un espace vide ({1}), quelques blocs diffèrent de l'original aux bords des parties comparées sur le tour entier, là où le contenu de la copie est décalé ; comparées en tenant compte de ce décalage, elles ont le contenu de l'original. Constat seul : ces pistes ne sont pas réécrites pour cela.") -f "$($wo.Count)", "$(Format-TrackList $wo)") }
        # 12.15 rc3 : pistes hors norme de l original dont les blocs differents sont tous pres de leurs endroits irreguliers
        $ov = @(); if ($c.OvRaw) { $ov = Sort-TrackKeys @($exp | Where-Object { $c.OvRaw.ContainsKey($_) }) }
        if ($ov.Count -gt 0) { $out += ((T "Contrôle de la copie : sur {0} piste(s) déjà irrégulière(s) sur l'original ({1}), la copie diffère de l'original près des endroits irréguliers de celui-ci : une vraie différence n'y serait pas distinguée. Le reste de ces pistes est comparé. Constat seul : elles ne sont pas réécrites pour cela.") -f "$($ov.Count)", "$(Format-TrackList $ov)") }
        $slipOnly = ($d.Count -gt 0 -and @($d | Where-Object { $c.Done.ContainsKey([string]$_) -and [int]$c.Done[[string]$_] -gt 0 }).Count -eq 0)
        if ($d.Count -eq 0 -and $ov.Count -gt 0) { $out += ((T "Contrôle de la copie : contenu comparé à l'original sur {0} piste(s), à travers l'index compris : aucune autre différence.") -f "$n") }
        elseif ($d.Count -eq 0) { $out += ((T "Contrôle de la copie : contenu comparé à l'original sur {0} piste(s), à travers l'index compris : aucune différence.") -f "$n") }
        elseif ($slipOnly -and $rewrite) { $out += ((T "Contrôle de la copie : {0} piste(s) décalée(s) près de l'index par rapport à l'original : {1}. La fin de l'écriture a laissé un décalage dans leurs données. Ces pistes seront réécrites.") -f "$($d.Count)", "$(Format-TrackList $d)") }
        elseif ($slipOnly) { $out += ((T "Contrôle de la copie : {0} piste(s) décalée(s) près de l'index par rapport à l'original : {1}. La fin de l'écriture a laissé un décalage dans leurs données.") -f "$($d.Count)", "$(Format-TrackList $d)") }
        elseif ($rewrite) { $out += ((T "Contrôle de la copie : contenu comparé à l'original sur {0} piste(s), à travers l'index compris. Différent sur {1} piste(s) : {2}. Ces pistes seront réécrites.") -f "$n", "$($d.Count)", "$(Format-TrackList $d)") }
        else { $out += ((T "Contrôle de la copie : contenu comparé à l'original sur {0} piste(s), à travers l'index compris. Différent sur {1} piste(s) : {2}.") -f "$n", "$($d.Count)", "$(Format-TrackList $d)") }
    }
    if ($nr.Count -gt 0) { $out += ((T "Contrôle de la copie : {0} piste(s) seulement décalée(s) près de l'index, écrite(s) sans point de fin d'écriture et déjà réécrite(s) une fois pour cela : {1}. L'écriture y finit à l'index, au milieu des données : une nouvelle réécriture risque de les décaler encore. Elles ne sont plus réécrites pour ce décalage.") -f "$($nr.Count)", "$(Format-TrackList $nr)") }
    if (@($rwL).Count -gt 0) { $out += ((T "Contrôle de la copie : {0} autre(s) piste(s) au contenu différent de l'original seront réécrites : {1}.") -f "$(@($rwL).Count)", "$(Format-TrackList @($rwL))") }
    if ($rep.Round -eq 0) {
        # 12.15 rc3 : pistes non formatees de l original (Rep.Unf) dites a part (Invoke-WriteCheckAnalysis)
        $nc = Sort-TrackKeys @($exp | Where-Object { ($c.Excl.ContainsKey($_) -or $c.Skip.ContainsKey($_)) -and -not ($rep.Unf -and $rep.Unf.ContainsKey($_)) })
        if ($nc.Count -gt 0) { $out += ((T "Contrôle de la copie : {0} piste(s) non comparée(s) à l'original (contenu qui change d'une lecture à l'autre sur l'original, piste ignorée, ou sans repère commun avec l'original) : {1}.") -f "$($nc.Count)", "$(Format-TrackList $nc)") }
    }
    return $out
}

function Get-ContentCmpSummary($rep) {
    # 12.15 rc2 (A3, B2) : bilan de la comparaison a l original pour la restauration (LastCheck.Cmp, Finish-Restore, 300) :
    # $null sans comparaison a l original, sinon @{ Why ; Done ; Slip ; Excl ; Skip (copies, derniere mesure de chaque
    # piste) ; Diff (pistes au contenu encore different) ; Near (12.15 rc3 : pistes hors norme de l original, differentes
    # seulement pres de ses endroits irreguliers, Rep.Content.OvRaw) ; Lost (etape 12g : pistes perdues : absentes de la
    # derniere relecture, ou illisibles ou sans signal et non comparees ; une piste absente garde dans Done et Slip le
    # resultat d une passe d avant, qui ne vaut plus ; ni les pistes non formatees, ni celles que le controle ne compte pas) }
    $c = $rep.Content
    if (-not $c -or -not $c.Orig) { return $null }
    $diff = Sort-TrackKeys @(@($rep.State.Keys) | Where-Object { $rep.State[$_] -and [string]$rep.State[$_].Content -ceq 'diff' })
    $near = @(); if ($c.OvRaw) { $near = Sort-TrackKeys @(@($c.OvRaw.Keys) | Where-Object { $diff -notcontains $_ }) }
    $lost = Sort-TrackKeys @(foreach ($k0 in @($rep.State.Keys)) {
        $k = [string]$k0; $m = $rep.State[$k0]
        if (-not $m -or $diff -contains $k -or ($rep.Unf -and $rep.Unf.ContainsKey($k)) -or (Test-RepIgnored $rep $k)) { continue }
        if ($m.Missing -or (($m.Bad -or $m.NoSignal) -and -not $c.Done.ContainsKey($k))) { $k }
    })
    return @{ Why = [string]$c.Why; Done = $c.Done.Clone(); Slip = $c.Slip.Clone(); Excl = $c.Excl.Clone(); Skip = $c.Skip.Clone(); Diff = @($diff); Near = @($near); Lost = @($lost) }
}

function Get-ContentCheckText($rep) {
    # Ligne de journal de la fin du controle : '' sans comparaison lancee ; raison quand elle n a pas pu se faire ; sinon
    # pistes comparees, pistes differentes (triees), pistes non comparees. rc9 : « a l essai » seulement quand aucune
    # piste comparee n est sure (constat seul, comme a l etape 1) ; image dont une partie des pistes est sure : dit
    $c = $rep.Content
    if (-not $c) { return '' }
    # 12.15 rc2 (A3) : copie d une restauration : lignes a chaque passe (Get-ContentSpliceLines) ; ici, seulement une
    # comparaison qui a fait defaut
    if ($c.Orig) {
        if ($c.Why) { return ((T "Contrôle de la copie : comparaison du contenu à l'original non faite, {0}.") -f "$($c.Why)") }
        return ''
    }
    if ($c.Why) {
        if ($c.By) { return ((T "Vérification du contenu : non faite, {0}. La vérification de gw n'était pas demandée pour cette écriture : le contenu de la disquette n'est pas vérifié.") -f "$($c.Why)") }
        if ($rep.Pat) {
            # 12.15 rc3 : table par motif : defaut au premier controle ou pendant une passe (WhyPass, Set-PatternVerdicts, 143) ;
            # les pistes verifiees avant, ou reecrites depuis l image, le restent : seules celles encore en attente sont nommees
            $op = @(Get-PatternOpen $rep -NoDiff); $ot = $(if ($op.Count) { Format-TrackList $op } else { (T 'aucune') }); $y = "$($c.Why)".TrimEnd('.', ' ')
            $wp = [int]$(if ($null -ne $c.WhyPass) { $c.WhyPass } else { $rep.Round })
            if ($wp -gt 0) { return ((T "Vérification du contenu : comparaison à l'image interrompue à la passe de réécriture {0}, {1}. Pistes du flux préparé encore non vérifiées : {2}.") -f "$wp", $y, $ot) }
            return ((T "Vérification du contenu : comparaison à l'image non aboutie au premier contrôle, {0}. Pistes du flux préparé encore non vérifiées : {1}.") -f $y, $ot)
        }
        return ((T "Vérification du contenu (à l'essai) : non faite, {0}. La vérification de gw et le contrôle n'en dépendent pas.") -f "$($c.Why)")
    }
    # 12.13 (version finale) : pistes protegees contre la copie de l image IPF (Rep.IpfProt, non jugees) : ni comparees,
    # ni differentes, ni non comparees dans la ligne ; leur nombre a part
    $ipfC = { param($k) $rep.IpfProt -and $rep.IpfProt.ContainsKey([string]$k) }
    # Etape 12g : pistes du flux prepare restees non verifiees (Get-PatternOpen, 143), par exemple sans la ligne « Write all »
    # de gw : leur comparaison ne vaut rien, elles ne comptent ni comme comparees ni comme non comparees, leur nombre a part ;
    # celles au contenu different restent dites differentes
    $opn = @{}; if ($rep.Pat) { foreach ($k in @(Get-PatternOpen $rep -NoDiff)) { if (-not ($c.Done.ContainsKey($k) -and [int]$c.Done[$k] -gt 0)) { $opn[$k] = $true } } }
    # Etape 12h : piste differente a sa derniere mesure, dont une passe interrompue a retire le resultat (Start-PatternPass, 143)
    # sans la relire : comparee et differente, comme dans le reste du bilan
    $dfX = @{}; if ($rep.Pat) { foreach ($k in @(Get-PatternOpen $rep)) { if (-not $opn.ContainsKey($k) -and -not $c.Done.ContainsKey($k)) { $dfX[$k] = $true } } }
    $dk = @(@(@($c.Done.Keys) + @($dfX.Keys)) | Where-Object { -not (& $ipfC $_) -and -not $opn.ContainsKey([string]$_) })
    $skN = @(@($c.Skip.Keys) | Where-Object { -not (& $ipfC $_) -and -not $opn.ContainsKey([string]$_) }).Count
    $pN = @(@(@($c.Done.Keys) + @($c.Skip.Keys)) | Where-Object { & $ipfC $_ }).Count
    $n = $dk.Count
    if ($n -eq 0) { return '' }
    $bad = Sort-TrackKeys @($dk | Where-Object { $dfX.ContainsKey([string]$_) -or [int]$c.Done[$_] -gt 0 })   # tableau, vide compris (pas de @() autour)
    $sk = $(if ($skN -gt 0) { (T ' ; {0} piste(s) non comparée(s)') -f "$skN" } else { '' }) + $(if ($pN -gt 0) { (T " ; {0} piste(s) protégée(s) contre la copie de l'image IPF, non jugée(s)") -f "$pN" } else { '' })
    if ($opn.Count -gt 0) { $sk += ((T ' ; {0} piste(s) du flux préparé non vérifiée(s)') -f "$($opn.Count)") }
    $ns = if ($c.Sure) { @($dk | Where-Object { $c.Sure.ContainsKey([string]$_) }).Count } else { 0 }
    if ($ns -eq 0) {
        if ($bad.Count -eq 0) { return ((T "Vérification du contenu (à l'essai) : {0} piste(s) comparée(s) au flux que gw tire de l'image, aucune différence{1}.") -f "$n", $sk) }
        # 12.15 rc3 : piste au jitter deja eleve dans la source : la difference lui laisse ses reecritures (Get-SrcLimitNoRewrite)
        if ($rep.SrcJit -and @($bad | Where-Object { $rep.SrcJit.ContainsKey([string]$_) }).Count -gt 0) { return ((T "Vérification du contenu (à l'essai) : {0} piste(s) comparée(s) au flux que gw tire de l'image, {1} différente(s) : {2}{3}. Ce constat ne change pas l'état des pistes ; une piste faible dont le jitter dépasse déjà {4} ns dans la source reste réécrite quand son contenu est différent.") -f "$n", "$($bad.Count)", "$(Format-TrackList $bad)", $sk, "$($script:JitterStdOk)") }
        return ((T "Vérification du contenu (à l'essai) : {0} piste(s) comparée(s) au flux que gw tire de l'image, {1} différente(s) : {2}{3}. Ce constat ne change ni l'état des pistes ni les réécritures.") -f "$n", "$($bad.Count)", "$(Format-TrackList $bad)", $sk)
    }
    # 12.15 rc2 (D8-e) : texte dit simplement
    $part = if ($ns -lt $n) { (T " Sur {0} piste(s), une différence déclenche une réécriture ; sur les {1} autre(s) (pistes particulières de l'image), elle est seulement signalée.") -f "$ns", "$($n - $ns)" } else { '' }
    if ($bad.Count -eq 0) { return ((T "Vérification du contenu : {0} piste(s) comparée(s) au flux que gw tire de l'image, aucune différence{1}.") -f "$n", $sk) + $part }
    return ((T "Vérification du contenu : {0} piste(s) comparée(s) au flux que gw tire de l'image, {1} différente(s) : {2}{3}.") -f "$n", "$($bad.Count)", "$(Format-TrackList $bad)", $sk) + $part
}

function Set-ContentVerdicts($rep, $expected) {
    # rc9 (etape 2) : apres la comparaison d une passe (Add-ContentCheck) : etat du contenu des pistes attendues,
    # State[k].Content. 'diff' : piste sure dont le contenu differe de l image : illisible (critique, Level 2),
    # reecrite avec les pistes faibles puis comparee de nouveau (rc10 : plus d accord de gw qui la tiendrait pour bonne).
    # 'none' : ecriture sans la verification de gw (Rep.Content.By) dont la piste,
    # lisible, n a pas pu etre comparee (reference sans blanc a l index, piste absente de la reference, relecture non
    # comparable) : non reecrite (une reecriture n y change rien), dite par le verdict (Get-ContentVerdict). Rien sans
    # comparaison lancee, ni quand la reference a fait defaut (Rep.Content.Why : le verdict le dit pour toute
    # l ecriture), ni pour une piste que le controle ne compte pas (Rep.Ignore). Rend les pistes 'diff', triees
    $c = $rep.Content
    if ($c -and $c.Orig) {
        # 12.15 rc2 (A3) : copie d une restauration : piste dont le contenu differe de l original, par (a) ou par (b) :
        # illisible (critique), reecrite avec les pistes faibles (le verdict de zone decide en plus pour une piste a zones)
        # Cloture de l etape 5 (remplace la regle de l etape 4, qui tenait pour constat toute difference de (a) seule d une
        # piste ecrite avec un point, meme au milieu des donnees) : piste ecrite avec un point de fin d ecriture
        # (Rep.Content.Win) : (a) compte avec des bords tolerants au decalage du contenu (Add-ContentSpliceCheck,
        # ContentSpliceEdgeNs) ; difference restante : piste differente, comme toute autre ; blocs seulement aux bords
        # (compte brut Rep.Content.WinRaw, compte tolerant nul) : constat seul (Rep.Content.WinOnly, ligne de
        # Get-ContentSpliceLines). Rejeu du 20/12/2026 : copie ecrite avec ces points, identique a l original secteur par
        # secteur, 3 pistes sur 12 avec 1 ou 2 blocs differents par (a) dans les premieres ms apres la zone de l index, la
        # ou le contenu de la copie est decale de -202 a -224 us
        if ($c.Why) { return @() }
        if (-not $c.WinOnly) { $c.WinOnly = @{} }
        $outR = @()
        foreach ($k in @($expected)) {
            $k2 = [string]$k; $m = $rep.State[$k2]
            # 12.15 rc3 (A3) : piste hors norme de l original : sa comparaison compte comme celle d une autre piste
            $ov2 = [bool]($rep.SrcOver -and $rep.SrcOver.ContainsKey($k2))
            if (-not $m -or (-not $ov2 -and $rep.Ignore -and $rep.Ignore.ContainsKey($k2))) { continue }
            $da = ($c.Done.ContainsKey($k2) -and [int]$c.Done[$k2] -gt 0); $db = ($c.Slip.ContainsKey($k2) -and [int]$c.Slip[$k2] -gt 0)
            $c.WinOnly.Remove($k2)
            # 12.15 rc2 (etape 5) : piste differente par (b) seule et ecrite sans point de fin d ecriture (hors Win), avant que
            # ce contenu la rende critique : etat de sa mesure gardee (SlipOnly : cle -> niveau d avant), lue par
            # Get-SlipNoRewrite
            if (-not $c.SlipOnly) { $c.SlipOnly = @{} }
            $c.SlipOnly.Remove($k2)
            # 12.15 rc3 (A3) : piste hors norme : niveau 0 (ses propres hors classe ne sont pas une raison de la reecrire)
            if ($db -and -not $da -and -not ($c.Win -and $c.Win.ContainsKey($k2))) { $c.SlipOnly[$k2] = $(if ($ov2) { 0 } else { [int]$m.Level }) }
            if (-not $da -and -not $db -and $c.Win -and $c.Win.ContainsKey($k2) -and $c.WinRaw -and $c.WinRaw.ContainsKey($k2) -and [int]$c.WinRaw[$k2] -gt 0) { $c.WinOnly[$k2] = [int]$c.WinRaw[$k2] }
            if ($da -or $db) { $m.Content = 'diff'; if ([int]$m.Level -lt 2) { $m.Level = 2 }; $outR += $k2 }
        }
        $sortedR = Sort-TrackKeys $outR
        return @($sortedR)
    }
    if (-not $c -or $c.Why -or -not $c.Sure) { return @() }
    $out = @()
    foreach ($k in @($expected)) {
        $k2 = [string]$k; $m = $rep.State[$k2]
        if (-not $m -or ($rep.Ignore -and $rep.Ignore.ContainsKey($k2))) { continue }
        if ($c.Sure.ContainsKey($k2) -and $c.Done.ContainsKey($k2)) {
            if ([int]$c.Done[$k2] -gt 0) { $m.Content = 'diff'; if ([int]$m.Level -lt 2) { $m.Level = 2 }; $out += $k2 }
        } elseif ($c.By -and -not $m.Bad) { $m.Content = 'none' }
    }
    # Sort-TrackKeys rend son tableau enveloppe : affecte d abord, puis rendu a plat
    $sorted = Sort-TrackKeys $out
    return @($sorted)
}

function Get-ContentVerdict($rep, [bool]$gwError = $false) {
    # rc9 (etape 2) : ce que la verification du contenu ajoute au verdict du controle : @{ Text (suite du verdict, ''
    # sans rien a dire) ; Level (3 : erreur) ; Short (bilan court) ; Redo (etape 12g : le texte dit deja quoi faire, reecrire
    # l image, ou l ecrire sur une autre disquette quand un contenu differe : Get-PatternOpenText, 143, ne dit pas de la
    # reecrire) }. Pistes dont le contenu differe encore de l image
    # (State[k].Content 'diff', derniere mesure) ; ecriture sans la verification de gw dont la comparaison a fait
    # defaut : reference non obtenue (Rep.Content.Why) ou pistes non comparees ('none'). Rien apres une erreur de gw
    # (le verdict dit deja le controle interrompu)
    # 12.15 rc3 : piste du flux prepare non comparable a l image ('nocmp', 143) : comme une piste differente, meme sans
    # comparaison lancee ; plus de la moitie des pistes sous garde-fou : texte propre (l image sera ecrite sans la table par
    # motif) ; sinon leur nombre, le dernier filet de Complete-WriteCheck les nomme
    # Etape 12u : Disk : le texte conseille une autre disquette (Complete-WriteCheck ne le redit pas)
    $r = @{ Text = ''; Level = 0; Short = ''; Redo = $false; Disk = $false }
    $c = $rep.Content
    if ($gwError) { return $r }
    $nc = @(); if ($rep.Pat) { $nc = @(Get-PatternNoCmp $rep) }
    if ($nc.Count -gt 0 -and $rep.Safety) {
        $nAll = @(@($rep.State.Values) | Where-Object { $_ }).Count
        $nx = $nc.Count + @(@($rep.State.Values) | Where-Object { $_ -and [string]$_.Content -ceq 'diff' }).Count
        if ($nx * 2 -gt $nAll) {
            $r.Text = ((T " ; contenu différent de l'image, ou non comparable à elle, sur {0} piste(s) sur {1}  ->  réécrivez l'image : elle sera écrite sans la table par motif, avec la vérification de gw") -f "$nx", "$nAll")
            $r.Redo = $true; $r.Level = 3; $r.Short = ((T "contenu différent de l'image ou non comparable sur {0} piste(s) sur {1}") -f "$nx", "$nAll")
            return $r
        }
    }
    if ($nc.Count -gt 0) { $r.Text = ((T " ; contenu non comparable à l'image sur {0} piste(s)") -f "$($nc.Count)"); $r.Level = 3 }
    if (-not $c) {
        # ecriture sans la verification de gw (Rep.ByContent) sans comparaison lancee : rien n a verifie le contenu
        if ($rep.ByContent) {
            $r.Text = (T " ; contenu non vérifié (comparaison non lancée), alors que la vérification de gw n'était pas demandée  ->  réécrivez l'image : la vérification de gw sera gardée")
            $r.Redo = $true; $r.Level = 3; $r.Short = (T 'contenu de la disquette non vérifié')
        }
        return $r
    }
    if ($c.Orig) {
        # 12.15 rc2 (A3) : copie d une restauration : pistes dont le contenu differe encore de l original a la fin (texte 4.i
        # de l ecran de fin par le bilan court, Finish-Restore, 300)
        if ($c.Why) { return $r }
        $dR = Sort-TrackKeys @(@($rep.State.Keys) | Where-Object { $rep.State[$_] -and [string]$rep.State[$_].Content -ceq 'diff' })
        if ($dR.Count -gt 0) {
            $r.Text = ((T " ; {0} piste(s) au contenu différent de l'original : {1}") -f "$($dR.Count)", "$(Format-TrackList $dR)")
            $r.Level = 3
            # Cloture de l etape 5 : pistes seulement decalees pres de l index ((b) seule, ecrites sans point :
            # Rep.Content.SlipOnly ; reecrites une fois au plus, Get-SlipNoRewrite) citees a part : le compte des reecritures
            # ne vaut que pour les autres
            $dS = @(); if ($c.SlipOnly) { $dS = @($dR | Where-Object { $c.SlipOnly.ContainsKey([string]$_) }) }
            $dO = @($dR | Where-Object { $dS -notcontains [string]$_ })
            $sS = ''; if ($dS.Count -gt 0) { $sS = ((T "{0} piste(s) seulement décalée(s) près de l'index : {1}") -f "$($dS.Count)", "$(Format-TrackList $dS)") }
            if ($dO.Count -gt 0) { $r.Short = ((T "{0} piste(s) au contenu différent de l'original après {1} réécriture(s) : {2}") -f "$($dO.Count)", "$($rep.Round)", "$(Format-TrackList $dO)"); if ($sS) { $r.Short += (T ' ; ') + $sS } }
            else { $r.Short = $sS }
        }
        return $r
    }
    if ($c.Why) {
        if (-not $c.By) { return $r }
        $r.Text = ((T " ; contenu non vérifié ({0}), alors que la vérification de gw n'était pas demandée  ->  réécrivez l'image : la vérification de gw sera gardée") -f "$($c.Why)")
        $r.Redo = $true; $r.Level = 3; $r.Short = (T 'contenu de la disquette non vérifié')
        return $r
    }
    $diff = Sort-TrackKeys @(@($rep.State.Keys) | Where-Object { $rep.State[$_] -and [string]$rep.State[$_].Content -ceq 'diff' })
    $none = Sort-TrackKeys @(@($rep.State.Keys) | Where-Object { $rep.State[$_] -and [string]$rep.State[$_].Content -ceq 'none' })
    $nSt = @(@($rep.State.Values) | Where-Object { $_ }).Count
    if ($diff.Count -gt 0 -and $rep.Safety -and $diff.Count * 2 -gt $nSt) {
        # plus de la moitie des pistes sous garde-fou : la comparaison ne convient pas a l image (Set-ContentOff)
        $r.Text += ((T " ; contenu différent de l'image sur {0} piste(s) sur {1} : la comparaison de l'application ne convient sans doute pas à cette image  ->  réécrivez l'image : la vérification de gw sera gardée et la comparaison ne décidera plus pour elle") -f "$($diff.Count)", "$nSt")
        $r.Redo = $true; $r.Level = 3; $r.Short = ((T "contenu différent de l'image sur {0} piste(s) sur {1}") -f "$($diff.Count)", "$nSt")
    } elseif ($diff.Count -gt 0) {
        # rc10 : piste dont le contenu differe encore de l image a la fin : illisible
        $r.Text += ((T " ; {0} piste(s) illisible(s), contenu différent de l'image : {1}  ->  n'utilisez pas cette disquette telle quelle, écrivez l'image sur une autre disquette") -f "$($diff.Count)", "$(Format-TrackList $diff)")
        $r.Redo = $true; $r.Level = 3; $r.Short = ((T "{0} piste(s) illisible(s) : {1}") -f "$($diff.Count)", "$(Format-TrackList $diff)")
        $r.ShortN = ((T '{0} piste(s) illisible(s)') -f "$($diff.Count)")   # 12.15 rc3 : sans la liste (Complete-WriteCheck)
        $r.Disk = $true
    }
    if ($none.Count -gt 0) {
        $r.Text += ((T " ; contenu non vérifié sur {0} piste(s) : {1}, alors que la vérification de gw n'était pas demandée  ->  réécrivez l'image : la vérification de gw sera gardée") -f "$($none.Count)", "$(Format-TrackList $none)")
        $r.Redo = $true; $r.Level = 3; if (-not $r.Short) { $r.Short = ((T 'contenu non vérifié sur {0} piste(s)') -f "$($none.Count)") }
    }
    return $r
}

function Get-RepAsymExcess($rep, [string]$k) {
    # 12.11 rc4 (R10) : exces de precompensation (ns) de la piste $k ('cylindre.tete') d une ecriture pour un lecteur cible
    # avec le facteur par cylindre : Rep.AsymExcess, memorise a l ecriture (Start-ImageWrite, 140 : par tete, tableau par
    # cylindre de courbe ecrite - courbe que le lecteur qui ecrit aurait ecrite pour lui-meme sur cette disquette). Cylindre
    # au-dela du tableau : derniere valeur (les profils y sont constants) ; $null sans cette memoire pour la piste
    if (-not $rep -or -not $rep.AsymExcess) { return $null }
    # 12.14 : piste dont la precompensation a ete adaptee a sa longueur (Rep.AsymMix, pose par Start-ImageWrite, 140 :
    # Get-TrackLenAsymExcess, 142) : exces calcule avec la valeur ecrite et le besoin de sa longueur ; $null : aucune
    # asymetrie attendue pour elle (pas de courbe propre de l autre famille). Les autres pistes : calcul inchange
    if ($rep.AsymMix -and $rep.AsymMix.ContainsKey($k)) { $mv = $rep.AsymMix[$k]; if ($null -eq $mv) { return $null }; return [double]$mv }
    $p = @($k -split '\.')
    if ($p.Count -ne 2) { return $null }
    $ex = $rep.AsymExcess[[int]$p[1]]
    if ($null -eq $ex) { return $null }
    $ex = @($ex)
    if ($ex.Count -eq 0) { return $null }
    return [double]$ex[[math]::Min([int]$p[0], $ex.Count - 1)]
}

function Get-RepAsymGain($rep, [string]$k) {
    # 12.11 rc7 (R16) : gain de l asymetrie attendue de la piste $k ('cylindre.tete') : Rep.AsymGain de sa tete (2 x pente de
    # l asymetrie relue mesuree sur l image, par tete relue : Start-ImageWrite, 140) ; NaN sans elle (Get-AsymExpGain, 190,
    # prend alors le repli AsymExpGainFallback de 040)
    if (-not $rep -or -not $rep.AsymGain) { return [double]::NaN }
    $p = @($k -split '\.')
    if ($p.Count -ne 2) { return [double]::NaN }
    $g = $rep.AsymGain[[int]$p[1]]
    if ($null -eq $g) { return [double]::NaN }
    return [double]$g
}

function Get-AsymGainSrc($wf, [int]$h) {
    # 12.15 rc2 (C4a) : origine de la pente de la tete physique $h du plan du facteur $wf (Get-WriteFactorPlan, 140) :
    # 'image', 'tete', 'lecteur' (SRelBy) ; '' sans pente ; pente d un plan sans SRelBy : 'image' (texte d avant)
    if (-not $wf -or -not $wf.SRel -or $null -eq $wf.SRel[$h]) { return '' }
    if ($wf.SRelBy -and [string]$wf.SRelBy[$h]) { return [string]$wf.SRelBy[$h] }
    return 'image'
}

function Get-AsymGainText($gains, $measured) {
    # 12.11 rc7 (R16) : ligne de journal du gain de l asymetrie attendue d une ecriture pour un lecteur cible (Start-ImageWrite,
    # 140), par tete relue : $gains (Rep.AsymGain), $measured (tete -> origine de la pente)
    # 12.15 rc2 (C4a) : $measured[h] : 'image' (mesure de cette disquette sur l image), 'tete' (pente de l autre tete de
    # cette mesure), 'lecteur' (pente gardee pour ce lecteur et cette marque de disquette), '' ou faux (pas de pente) ;
    # $true (appel d avant la 12.15) : 'image'. Avant, toute pente etait dite « mesuree sur l image »
    $it = @(foreach ($h in 0, 1) {
        $g = Format-UiNum ([double]$gains[$h]) '0.00'
        $by = if ($measured) { $measured[$h] } else { $null }
        if ($by -is [bool]) { $by = if ($by) { 'image' } else { '' } }
        $by = [string]$by
        if ($by -ceq 'tete') { (T "tête {0} : g = {1}, deux fois la pente mesurée sur l'image pour l'autre tête") -f "$h", $g }
        elseif ($by -ceq 'lecteur') { (T 'tête {0} : g = {1}, deux fois la pente gardée pour ce lecteur et cette marque de disquette') -f "$h", $g }
        elseif ($by) { (T "tête {0} : g = {1}, deux fois la pente mesurée sur l'image") -f "$h", $g }
        else { (T 'tête {0} : g = {1} par défaut, pente non mesurée') -f "$h", $g }
    })
    # 12.13 rc2 : la formule vaut pour une piste de donnees ; l attendue d une piste presque vide est reduite selon son
    # contenu (Get-TrackAsymGain, 190), ce que la ligne dit
    return ((T 'Contrôle après écriture : asymétrie attendue (piste de données) = g × excès de précompensation / cellule, réduite selon son contenu pour une piste presque vide ; {0}.') -f ($it -join (T ' ; ')))
}

function Get-WriteZoneGap($rep, [string]$k) {
    # 12.11 rc7 (R16) : ecart de la piste $k a son asymetrie attendue, en ns : e = (mesuree signee - attendue) x cellule / g,
    # g le gain de sa tete (Get-RepAsymGain, Get-AsymExpGain), attendue du plan (Get-RepAsymExcess, Get-AsymExpected) ;
    # $null pour une piste non retenue : absente, illisible, pas SAINE (niveau 0), zone instable non jugee ou defaut de la
    # copie, piste ignoree par le controle (Rep.Ignore), sans exces memorise, cellule ou rapport non mesure
    # 12.13 rc2 : g est le gain de la piste, celui de sa tete reduit selon son contenu (Get-TrackAsymGain, 190) : avec le
    # gain de la tete pour toutes, une piste presque vide paraissait moins ecartee qu elle ne l est, et la correction d une
    # tete reglee sur elles depassait l attendu sur les pistes de donnees (essai du 04/12/2026)
    $m = $rep.State[$k]
    if ($null -eq $m -or $m.Bad -or $m.Missing -or [int]$m.Level -ne 0 -or $m.Unjudged -or $m.CopyDefect) { return $null }
    if ($rep.Ignore -and $rep.Ignore.ContainsKey($k)) { return $null }
    $e = Get-RepAsymExcess $rep $k
    if ($null -eq $e) { return $null }
    $g = [double](Get-TrackAsymGain $m (Get-RepAsymGain $rep $k))
    $x = Get-AsymExpected ([double]$e) ([double]$m.Cell) $g
    $d3 = [double]$m.R3 - 1.5; $d4 = [double]$m.R4 - 2.0
    if ($null -eq $x -or [double]::IsNaN($d3) -or [double]::IsNaN($d4)) { return $null }
    return (($d3 + $d4) - [double]$x) * [double]$m.Cell / $g
}

function Get-WriteZoneScan($rep) {
    # 12.11 rc7 (R16) : zones d une ecriture pour un lecteur cible, tete par tete, sur la relecture par le lecteur qui ecrit
    # (Rep.State). Pistes retenues : celles de Get-WriteZoneGap, triees par cylindre. y(c) : mediane de e sur les pistes
    # retenues des cylindres c - WriteZoneHalfWin a c + WriteZoneHalfWin (fenetre tronquee aux bords) ; piste marquee du
    # signe de y(c) si |y(c)| >= WriteZoneMinNs. Suites de pistes consecutives de meme signe, fusionnees quand au plus
    # WriteZoneGap cylindres les separent (jamais par-dessus une suite de signe oppose). Zone : suite de WriteZoneMinCyl
    # cylindres au moins (du premier au dernier), WriteZoneMinTracks pistes retenues au moins, mediane brute de e (E0) du
    # signe de la suite et de WriteZoneMinNs ns au moins ; une piste isolee, ou deux voisines, ne font ni ne defont une zone.
    # Correction Dz : arrondi (au pair) de -WriteZoneF x E0, bornee a +/- WriteZoneCapNs. Rend les zones une a une :
    # @{ H ; C0 ; C1 ; E0 ; Dz ; N (pistes retenues) ; State 'pending' ; E1 ; Tracks : pistes de la zone, Start-WriteZonePass }
    # Relecture rc7 : un cylindre sans piste retenue (piste faible, ignoree, non jugee, hors du controle) n est pas marque :
    # une suite s arrete apres plus de WriteZoneGap cylindres sans piste retenue, comme apres des cylindres non marques
    # 12.11 (version finale, relecture du banc) : E0Map, cle -> e de chacune des N pistes retenues de la zone (celles de
    # E0), pour juger la zone sur les memes pistes a sa relecture (Complete-WriteZonePass)
    # 12.13 rc2 : pistes dont le contenu restitue moins de WriteZoneGainRelMin du gain de leur tete (Get-TrackAsymGain
    # $m 1, 190) non retenues : leur ecart en ns porte, multiplie par trois ou plus, le decalage propre a leur asymetrie
    # (040) ; la correction d une tete entiere les garde (Get-WriteHeadZones)
    $sMin = [double]$script:WriteZoneMinNs; $hw = [int]$script:WriteZoneHalfWin; $cap = [double]$script:WriteZoneCapNs
    foreach ($h in 0, 1) {
        $pl = New-Object System.Collections.Generic.List[object]
        foreach ($k in @($rep.State.Keys)) {
            $p = @(([string]$k) -split '\.')
            if ($p.Count -ne 2 -or [int]$p[1] -ne $h) { continue }
            $e = Get-WriteZoneGap $rep ([string]$k)
            if ($null -ne $e -and [double](Get-TrackAsymGain $rep.State[[string]$k] 1.0) -ge [double]$script:WriteZoneGainRelMin) { $pl.Add(@{ C = [int]$p[0]; E = [double]$e; K = [string]$k }) }
        }
        $pts = @($pl | Sort-Object -Property @{ Expression = { [int]$_.C } })
        $n = $pts.Count
        if ($n -eq 0) { continue }
        $sg = New-Object int[] $n
        for ($i = 0; $i -lt $n; $i++) {
            $c = [int]$pts[$i].C
            $y = [double](Get-Median @($pts | Where-Object { [int]$_.C -ge $c - $hw -and [int]$_.C -le $c + $hw } | ForEach-Object { [double]$_.E }))
            $sg[$i] = $(if ($y -ge $sMin) { 1 } elseif ($y -le -$sMin) { -1 } else { 0 })
        }
        $runs = New-Object System.Collections.Generic.List[object]
        $i = 0
        while ($i -lt $n) {
            $j = $i
            while ($j + 1 -lt $n -and $sg[$j + 1] -eq $sg[$i] -and ([int]$pts[$j + 1].C - [int]$pts[$j].C - 1) -le [int]$script:WriteZoneGap) { $j++ }
            if ($sg[$i] -ne 0) {
                $lr = if ($runs.Count -gt 0) { $runs[$runs.Count - 1] } else { $null }
                if ($lr -and [int]$lr.S -eq $sg[$i] -and ([int]$pts[$i].C - [int]$pts[[int]$lr.I1].C - 1) -le [int]$script:WriteZoneGap) { $lr.I1 = $j }
                else { $runs.Add(@{ I0 = $i; I1 = $j; S = $sg[$i] }) }
            }
            $i = $j + 1
        }
        foreach ($r in $runs) {
            $c0 = [int]$pts[[int]$r.I0].C; $c1 = [int]$pts[[int]$r.I1].C
            $vals = @(for ($q = [int]$r.I0; $q -le [int]$r.I1; $q++) { [double]$pts[$q].E })
            if ($c1 - $c0 + 1 -lt [int]$script:WriteZoneMinCyl -or $vals.Count -lt [int]$script:WriteZoneMinTracks) { continue }
            $md = [double](Get-Median $vals)
            if ([math]::Sign($md) -ne [int]$r.S -or [math]::Abs($md) -lt $sMin) { continue }
            $dz = [int][math]::Round([math]::Max(-$cap, [math]::Min($cap, -[double]$script:WriteZoneF * $md)))
            $mp = @{}; for ($q = [int]$r.I0; $q -le [int]$r.I1; $q++) { $mp[[string]$pts[$q].K] = [double]$pts[$q].E }
            @{ H = $h; C0 = $c0; C1 = $c1; E0 = $md; Dz = $dz; N = $vals.Count; E0Map = $mp; State = 'pending'; E1 = $null; Tracks = @() }
        }
    }
}

function Get-WriteHeadLine($pts, [int]$blk) {
    # 12.13 : droite robuste de l ecart a l attendu d une tete, e(c) = A + B x c, sur les medianes par blocs de $blk
    # cylindres des pistes $pts (@{ C ; E }) : abscisse du bloc = moyenne des cylindres de ses pistes ; pente = mediane des
    # pentes de toutes les paires de blocs (Theil-Sen), ordonnee = mediane des e - pente x c ; un seul bloc : pente nulle.
    # Rend @{ A ; B }, $null sans piste
    $bl = @{}
    foreach ($p in @($pts)) {
        $i = [int][math]::Floor([int]$p.C / [math]::Max(1, $blk))
        if (-not $bl.ContainsKey($i)) { $bl[$i] = @{ X = (New-Object System.Collections.Generic.List[double]); Y = (New-Object System.Collections.Generic.List[double]) } }
        $bl[$i].X.Add([double]$p.C); $bl[$i].Y.Add([double]$p.E)
    }
    if ($bl.Count -eq 0) { return $null }
    $xs = New-Object System.Collections.Generic.List[double]; $ys = New-Object System.Collections.Generic.List[double]
    foreach ($i in @($bl.Keys | Sort-Object)) {
        $sx = 0.0; foreach ($x in $bl[$i].X) { $sx += $x }
        $xs.Add($sx / $bl[$i].X.Count); $ys.Add([double](Get-Median $bl[$i].Y.ToArray()))
    }
    $b = 0.0
    if ($xs.Count -ge 2) {
        $sl = New-Object System.Collections.Generic.List[double]
        for ($i = 0; $i -lt $xs.Count; $i++) { for ($j = $i + 1; $j -lt $xs.Count; $j++) { if ($xs[$j] -ne $xs[$i]) { $sl.Add(($ys[$j] - $ys[$i]) / ($xs[$j] - $xs[$i])) } } }
        if ($sl.Count -gt 0) { $b = [double](Get-Median $sl.ToArray()) }
    }
    $res = New-Object System.Collections.Generic.List[double]
    for ($i = 0; $i -lt $xs.Count; $i++) { $res.Add($ys[$i] - $b * $xs[$i]) }
    return @{ A = [double](Get-Median $res.ToArray()); B = $b }
}

function Get-WriteHeadZones($rep, $scan = $null) {
    # 12.13 : correction d une tete entiere d une ecriture pour un lecteur cible, au controle complet, sur la relecture par
    # le lecteur qui ecrit (Rep.State) ; constantes et essais : 040. Tete retenue : correction demandee (Rep.HeadFix,
    # Get-WriteHeadFixPlan, 140), facteur de la disquette de cette tete non mesure sur la disquette (Rep.HeadSrc connue et
    # autre que 'mesure' : marque, defaut, autre tete ; origine inconnue : rien), WriteZoneMinTracks pistes retenues au moins (Get-WriteZoneGap : pistes
    # SAINES) et la moitie au moins des pistes du perimetre de la tete, ecart median E0 de WriteHeadMinNs ns au moins,
    # WriteZoneHeadPct % au moins des pistes retenues du signe de E0, medianes des deux moities des cylindres retenus de ce
    # signe. Correction par cylindre (DzMap, du premier au dernier cylindre du perimetre de la tete) : arrondi de
    # -WriteHeadF x droite de l ecart (Get-WriteHeadLine), nulle la ou la droite change de signe, WriteHeadCapNs ns au plus.
    # Rend une zone par tete, de la forme de Get-WriteZoneScan, avec en plus Head = $true, DzMap, Step = 1, A, B ; Dz =
    # mediane des corrections des pistes retenues (ligne de journal et reponse, Complete-WriteZonePass)
    # 12.13 rc6 : tete d origine 'mesure' dont le facteur n a ete mesure que par la marge (Rep.HeadBy 'marge', Get-TargetZoneAdvice,
    # 172) : retenue aussi, avec deux conditions a la place de l ecart median de WriteHeadMinNs ns : ecart median de
    # WriteZoneMinNs ns au moins, et zones de Get-WriteZoneScan ($scan, calcule ici s il n est pas donne ; case des zones
    # sans effet) du signe de cet ecart couvrant WriteZoneHeadPct % au moins des cylindres ecrits de la tete
    # (Get-WriteZoneHeadCover, la regle du conseil de Get-WriteZoneHeadAdvice). Autres conditions et correction inchangees.
    # Zone rendue avec By = 'marge' et Cover (pourcentage tronque) ; By = '' sinon
    if (-not $rep -or -not $rep.HeadFix -or -not $rep.Scope -or -not $rep.State) { return }
    $min = [double]$script:WriteHeadMinNs; $cap = [double]$script:WriteHeadCapNs; $f = [double]$script:WriteHeadF
    foreach ($h in 0, 1) {
        $src = ''; if ($rep.HeadSrc) { $src = [string]$rep.HeadSrc[$h] }
        $by = ''; if ($rep.HeadBy) { $by = [string]$rep.HeadBy[$h] }
        $mg = ($src -ceq 'mesure' -and $by -ceq 'marge')
        if (-not $src -or ($src -ceq 'mesure' -and -not $mg)) { continue }
        $pl = New-Object System.Collections.Generic.List[object]
        foreach ($k in @($rep.State.Keys)) {
            $p = @(([string]$k) -split '\.')
            if ($p.Count -ne 2 -or [int]$p[1] -ne $h) { continue }
            $e = Get-WriteZoneGap $rep ([string]$k)
            if ($null -ne $e) { $pl.Add(@{ C = [int]$p[0]; E = [double]$e; K = [string]$k }) }
        }
        $pts = @($pl | Sort-Object -Property @{ Expression = { [int]$_.C } })
        $n = $pts.Count
        $sc = @(foreach ($k in @($rep.Scope.Keys)) { $p = @(([string]$k) -split '\.'); if ($p.Count -eq 2 -and [int]$p[1] -eq $h) { [int]$p[0] } })
        if ($n -lt [int]$script:WriteZoneMinTracks -or $sc.Count -eq 0 -or $n * 2 -lt $sc.Count) { continue }
        $md = [double](Get-Median @($pts | ForEach-Object { [double]$_.E }))
        if ([math]::Abs($md) -lt $(if ($mg) { [double]$script:WriteZoneMinNs } else { $min })) { continue }
        $sg = [math]::Sign($md)
        $same = @($pts | Where-Object { [math]::Sign([double]$_.E) -eq $sg }).Count
        if ($same * 100 -lt [double]$script:WriteZoneHeadPct * $n) { continue }
        $mid = ([int]$pts[0].C + [int]$pts[$n - 1].C) / 2.0
        $lo = @($pts | Where-Object { [int]$_.C -le $mid } | ForEach-Object { [double]$_.E }); $hi = @($pts | Where-Object { [int]$_.C -gt $mid } | ForEach-Object { [double]$_.E })
        if ($lo.Count -eq 0 -or $hi.Count -eq 0) { continue }
        if ([math]::Sign([double](Get-Median $lo)) -ne $sg -or [math]::Sign([double](Get-Median $hi)) -ne $sg) { continue }
        $cvp = $null
        if ($mg) {
            if ($null -eq $scan) { $scan = @(Get-WriteZoneScan $rep) }
            $cv = Get-WriteZoneHeadCover $rep $scan $h ([int]$sg)
            if ([int]$cv.Tot -eq 0 -or [int]$cv.Best * 100 -lt [double]$script:WriteZoneHeadPct * [int]$cv.Tot) { continue }
            $cvp = [int][math]::Floor(100.0 * [int]$cv.Best / [int]$cv.Tot)
        }
        $ln = Get-WriteHeadLine $pts ([int]$script:WriteHeadBlock)
        if (-not $ln) { continue }
        $c0 = [int](($sc | Measure-Object -Minimum).Minimum); $c1 = [int](($sc | Measure-Object -Maximum).Maximum)
        $dm = @{}
        for ($c = $c0; $c -le $c1; $c++) {
            $y = [double]$ln.A + [double]$ln.B * $c
            $d = 0
            if ([math]::Sign($y) -eq $sg) { $d = [int][math]::Round([math]::Max(-$cap, [math]::Min($cap, -$f * $y))) }
            $dm[$c] = $d
        }
        $dv = @($pts | ForEach-Object { [double]$dm[[int]$_.C] })
        $dz = [int][math]::Round([double](Get-Median $dv))
        if ($dz -eq 0) { continue }
        $mp = @{}; foreach ($p in $pts) { $mp[[string]$p.K] = [double]$p.E }
        @{ H = $h; C0 = $c0; C1 = $c1; E0 = $md; Dz = $dz; DzMap = $dm; Head = $true; Step = 1; A = [double]$ln.A; B = [double]$ln.B; N = $n; E0Map = $mp; State = 'pending'; E1 = $null; Tracks = @()
           By = $(if ($mg) { 'marge' } else { '' }); Cover = $cvp }
    }
}

function Get-WriteZoneSpec([string]$spec, $zones, [int]$hard = 0) {
    # 12.11 rc7 (R16) : profil --precomp $spec d une tete, decale de Dz ns sur les cylindres C0 a C1 de chaque zone de
    # $zones (celles de cette tete) : W'(c) = W(c) + Dz, au moins 0, au plus $hard ou W(c) s il est deja au-dessus (une
    # valeur n est jamais augmentee au-dela) ; une valeur nulle reste nulle ; ailleurs, valeurs inchangees. Elements autres
    # que c=ns gardes en tete. Sans zone : $spec rendu tel quel (meme chaine, commandes de la rc6). Relecture rc7 : $hard,
    # borne de la courbe ecrite (Rep.ZoneHard : celle de Get-WriteFactorPlan, borne de precompensation en place, comme la
    # courbe ecrite pour le lecteur cible) ; 0 ou absente : CalHardMaxNs (470 ns, 560)
    $zs = @($zones | Where-Object { $_ })
    if (-not $spec -or $zs.Count -eq 0) { return $spec }
    $pre = @(); $last = 0
    foreach ($x in ($spec -split ':')) {
        if ($x -match '^\s*(\d+)\s*=\s*(\d+)\s*$') { if ([int]$Matches[1] -gt $last) { $last = [int]$Matches[1] } }
        elseif ($x.Trim()) { $pre += $x }
    }
    $n = $last + 1
    foreach ($z in $zs) { if ([int]$z.C1 + 2 -gt $n) { $n = [int]$z.C1 + 2 } }
    $v = New-Object int[] $n
    for ($c = 0; $c -lt $n; $c++) { $v[$c] = [int](Get-SpecValue $spec $c) }
    if ($hard -le 0) { $hard = [int]$script:CalHardMaxNs }
    foreach ($z in $zs) {
        for ($c = [math]::Max(0, [int]$z.C0); $c -le [int]$z.C1; $c++) {
            $w = $v[$c]
            if ($w -le 0) { continue }
            # 12.13 : correction par cylindre d une tete entiere (DzMap, Get-WriteHeadZones ; cylindre absent : 0), sinon Dz
            $d = [int]$z.Dz
            if ($z.DzMap) { $d = 0; if ($z.DzMap.ContainsKey($c)) { $d = [int]$z.DzMap[$c] } }
            $v[$c] = [int][math]::Max(0, [math]::Min($w + $d, [math]::Max($hard, $w)))
        }
    }
    return ((@($pre) + @(Build-CurveProfile $v)) -join ':')
}

function Get-RepHeadSpec($rep, [int]$h) {
    # 12.11 rc7 (R16) : profil --precomp que les reecritures du controle donnent a la tete logique $h : Rep.HeadPrecomp
    # (ecriture lente), sinon celui de Rep.Base (ecriture rapide, meme profil pour les deux tetes) ; '' sans --precomp
    if ($null -ne $rep.HeadPrecomp) { return [string]$rep.HeadPrecomp[$h] }
    $b = [string[]]@($rep.Base); $i = [array]::IndexOf($b, '--precomp')
    if ($i -ge 0 -and $i + 1 -lt $b.Count) { return [string]$b[$i + 1] }
    return ''
}

function Test-WriteZoneNoLower($rep, $z) {
    # 12.15 rc3 (P5 ; constante WriteZoneNoLower, 040, inactive par defaut : toujours faux) : zone locale $z a laisser telle
    # quelle : ecart positif, donc correction qui baisserait la precompensation (Dz < 0), sur une tete dont le facteur de la
    # disquette est mesure (Rep.HeadSrc 'mesure') et au plus 1 (Rep.HeadK, Start-ImageWrite, 140). Facteur inconnu : faux
    if (-not $script:WriteZoneNoLower -or -not $z -or $z.Head -or [int]$z.Dz -ge 0) { return $false }
    $h = [int]$z.H
    if (-not $rep.HeadSrc -or [string]$rep.HeadSrc[$h] -cne 'mesure' -or -not $rep.HeadK -or $null -eq $rep.HeadK[$h]) { return $false }
    return ([double]$rep.HeadK[$h] -le 1)
}

function Find-WriteZones($rep) {
    # 12.11 rc7 (R16) : zones a corriger, au controle complet seulement (Invoke-WriteCheckAnalysis, Round 0) : ecriture pour
    # un lecteur cible avec asymetrie attendue (Rep.AsymExcess), correction demandee a l ecriture (Rep.ZoneFix, case des
    # options avancees, Get-WriteZonePlan, 140), au moins 2 passes de reecriture (un repli reste possible), garde-fou
    # « plus de la moitie des pistes faibles » non declenche (Rep.Safety). Zones de Get-WriteZoneScan dont la correction
    # change le profil de leur tete (Get-RepHeadSpec, Get-WriteZoneSpec). Rend les zones une a une, rien sinon
    # 12.13 : d abord les tetes entieres (Rep.HeadFix, Get-WriteHeadZones : facteur de la disquette non mesure ; rc6 : ou
    # mesure par la marge seulement, zones de meme sens sur presque toute la tete), memes
    # conditions ; les zones locales (Rep.ZoneFix) ne sont cherchees que sur une tete sans correction entiere
    # 12.15 rc3 (P5) : zones locales laissees telles quelles (Test-WriteZoneNoLower) gardees dans Rep.ZoneKept, non rendues
    if (-not $rep -or -not $rep.AsymExcess -or [int]$rep.Max -lt 2 -or $rep.Safety) { return }
    $hd = @{}
    if ($rep.HeadFix) {
        foreach ($z in @(Get-WriteHeadZones $rep)) {
            $sp = Get-RepHeadSpec $rep ([int]$z.H)
            if (-not $sp -or (Get-WriteZoneSpec $sp @($z) ([int]$rep.ZoneHard)) -ceq $sp) { continue }
            $hd[[int]$z.H] = $true
            $z
        }
    }
    if (-not $rep.ZoneFix) { return }
    $kept = @()
    foreach ($z in @(Get-WriteZoneScan $rep)) {
        if ($hd.ContainsKey([int]$z.H)) { continue }
        $sp = Get-RepHeadSpec $rep ([int]$z.H)
        if (-not $sp -or (Get-WriteZoneSpec $sp @($z) ([int]$rep.ZoneHard)) -ceq $sp) { continue }
        if (Test-WriteZoneNoLower $rep $z) { $kept += $z; continue }
        $z
    }
    if ($kept.Count -gt 0) { $rep.ZoneKept = $kept }
}

function Set-WriteHeadApplied($rep, $z) {
    # 12.13 : correction reellement ecrite d une tete entiere ($z, Get-WriteHeadZones), apres la borne de la courbe
    # (Get-WriteZoneSpec) : difference par cylindre entre le profil de la tete (Rep.HeadPrecomp) et son profil d origine
    # (Rep.HeadPrecompOrig). Dz : mediane sur les cylindres des pistes retenues (E0Map), diviseur de la reponse
    # (Complete-WriteHeadZone) ; DzLo et DzHi : extremes sur les cylindres C0 a C1 (journal, Format-WriteHeadDz)
    $h = [int]$z.H
    $a = [string]$rep.HeadPrecompOrig[$h]; $b = [string]$rep.HeadPrecomp[$h]
    $dv = New-Object System.Collections.Generic.List[double]
    if ($z.E0Map) { foreach ($k in @($z.E0Map.Keys)) { $c = [int](@(([string]$k) -split '\.')[0]); $dv.Add([double]((Get-SpecValue $b $c) - (Get-SpecValue $a $c))) } }
    $z.Dz = $(if ($dv.Count -gt 0) { [int][math]::Round([double](Get-Median $dv.ToArray())) } else { 0 })
    $lo = 0; $hi = 0; $first = $true
    for ($c = [int]$z.C0; $c -le [int]$z.C1; $c++) {
        $d = [int]((Get-SpecValue $b $c) - (Get-SpecValue $a $c))
        if ($first) { $lo = $d; $hi = $d; $first = $false } else { if ($d -lt $lo) { $lo = $d }; if ($d -gt $hi) { $hi = $d } }
    }
    $z.DzLo = $lo; $z.DzHi = $hi
}

function Format-WriteHeadDz($z) {
    # 12.13 : « +37 ns » ou « +20 à +60 ns » : correction ecrite d une tete entiere (Set-WriteHeadApplied), pour le journal
    $lo = '{0:+0;-0;0}' -f [int]$z.DzLo; $hi = '{0:+0;-0;0}' -f [int]$z.DzHi
    if ([int]$z.DzLo -eq [int]$z.DzHi) { return ((T '{0} ns') -f $lo) }
    return ((T '{0} à {1} ns') -f $lo, $hi)
}

function Get-RepPassWhat($rep) {
    # 12.13 : ce que reecrit la passe en cours du controle, quand elle ne reecrit pas que des pistes faibles : « pistes
    # faibles, correction de l'écart à l'attendu, correction reprise », d apres Rep.PassWeak (pistes faibles et pistes du
    # critere renforce de la passe), Rep.PassFix (pistes reecrites avec une correction : zones, tete entiere) et
    # Rep.PassBack (pistes dont la correction est reprise), poses par Invoke-WriteCheckAnalysis, Start-WriteZonePass et
    # Complete-WriteZonePass. '' pour une passe de pistes faibles seules : libelles de toujours
    if (-not $rep) { return '' }
    $nf = @(@($rep.PassFix) | Where-Object { $_ }).Count; $nb = @(@($rep.PassBack) | Where-Object { $_ }).Count
    if ($nf -eq 0 -and $nb -eq 0) { return '' }
    $p = @()
    if ([int]$rep.PassWeak -gt 0) { $p += (T 'pistes faibles') }
    if ($nf -gt 0) { $p += (T "correction de l'écart à l'attendu") }
    if ($nb -gt 0) { $p += (T 'correction reprise') }
    return ($p -join (T ', '))
}

function Add-WriteZoneNote($rep, [int[]]$skipHeads = @()) {
    # 12.12 : controle complet d une ecriture pour un lecteur cible avec asymetrie attendue (Rep.AsymExcess), correction
    # par zones non demandee (Rep.ZoneFix faux : case decochee, defaut de la 12.12 a la 12.13 rc2, ou conditions de Get-WriteZonePlan non
    # reunies), garde-fou non declenche : les zones de Get-WriteZoneScan sont citees au journal, une ligne, sans rien
    # changer (ni profil, ni piste a reecrire, ni Rep.Zones : la relecture par le lecteur cible compte tous les cylindres,
    # Get-TargetWriteZoneCyls, 172). Rend le nombre de zones citees
    # 12.13 : $skipHeads, tetes corrigees en entier a cette passe (Get-WriteHeadZones) : leurs zones ne sont pas citees
    if (-not $rep -or $rep.ZoneFix -or -not $rep.AsymExcess -or $rep.Safety) { return 0 }
    $zs = @(Get-WriteZoneScan $rep | Where-Object { $skipHeads -notcontains [int]$_.H })
    if ($zs.Count -eq 0) { return 0 }
    $it = @(foreach ($z in $zs) { (T '{0} : écart médian {1} ns') -f (Format-WriteZone $z), (Format-UiNum ([double]$z.E0) '+0.0;-0.0;0.0') })
    Append-Log ((T "Contrôle après écriture : {0} zone(s) écartée(s) de l'attendu à la relecture par le lecteur {1} ({2}), non corrigée(s) : seule une relecture par le lecteur {3} dit ce qu'il lira.") -f "$($zs.Count)", "$($rep.TargetSrc)", ($it -join (T ' ; ')), "$($rep.Target)")
    return $zs.Count
}

function Add-WriteZoneKeptNote($rep) {
    # 12.15 rc3 (P5) : zones laissees telles quelles (Rep.ZoneKept, Find-WriteZones) citees au journal, une ligne ; elles ne
    # sont ni dans Rep.Zones, ni reecrites : la relecture par le lecteur cible compte leurs cylindres
    if (-not $rep -or @($rep.ZoneKept | Where-Object { $_ }).Count -eq 0) { return }
    $it = @(foreach ($z in @($rep.ZoneKept)) { (T '{0} : écart médian {1} ns') -f (Format-WriteZone $z), (Format-UiNum ([double]$z.E0) '+0.0;-0.0;0.0') })
    Append-Log ((T "Contrôle après écriture : {0} zone(s) constatée(s), non corrigée(s) ({2}) : la relecture par le lecteur {1} y demanderait moins de précompensation, mais le facteur mesuré de la disquette ne dépasse pas 1 pour la tête concernée ; la précompensation écrite pour le lecteur {3} y est gardée.") -f "$(@($rep.ZoneKept).Count)", "$($rep.TargetSrc)", ($it -join (T ' ; ')), "$($rep.Target)")
}

function Format-WriteZone($z) {
    # 12.11 rc7 (R16) : « tete 0 c28-43 » d une zone (journal)
    return ((T 'tête {0} c{1}') -f "$($z.H)", "$([int]$z.C0)-$([int]$z.C1)")
}

function Start-WriteZonePass($rep, $zs) {
    if ($null -ne $script:UiMarks) { Add-UiMark (T 'zones à réécrire') }
    # 12.11 rc7 (R16) : passe 1 du controle avec des zones ($zs, Find-WriteZones), avant ses commandes : profil de chaque
    # tete decale sur ses zones (Rep.HeadPrecomp ; profils d origine gardes dans Rep.HeadPrecompOrig ; ecriture rapide : le
    # profil commun de Rep.Base en est retire et donne aux deux tetes, une reecriture par tete ensuite), pistes de chaque
    # zone (perimetre du controle, tete et cylindres de la zone, hors pistes ignorees et zones instables non jugees : ce que
    # le controle ne reecrit jamais), une ligne de journal. Rend les cles des pistes des zones (Invoke-WriteCheckAnalysis
    # les ajoute aux pistes faibles de la passe : meme effacement, meme reecriture, meme relecture). Version finale : les
    # pistes faibles de la zone a la detection sont reecrites aussi, mais seules celles de E0Map jugent la zone
    # (Complete-WriteZonePass)
    if ($null -eq $rep.HeadPrecomp) {
        $pc = Get-RepHeadSpec $rep 0
        $b = [string[]]@($rep.Base); $i = [array]::IndexOf($b, '--precomp')
        if ($i -ge 0) { $rep.Base = @(for ($q = 0; $q -lt $b.Count; $q++) { if ($q -ne $i -and $q -ne $i + 1) { $b[$q] } }) }
        $rep.HeadPrecomp = @{ 0 = $pc; 1 = $pc }
    }
    $rep.HeadPrecompOrig = @{ 0 = $rep.HeadPrecomp[0]; 1 = $rep.HeadPrecomp[1] }
    foreach ($h in 0, 1) {
        $hz = @($zs | Where-Object { [int]$_.H -eq $h })
        if ($hz.Count -gt 0) { $rep.HeadPrecomp[$h] = Get-WriteZoneSpec ([string]$rep.HeadPrecompOrig[$h]) $hz ([int]$rep.ZoneHard) }
    }
    $all = New-Object System.Collections.Generic.List[string]
    foreach ($z in $zs) {
        $zk = @(@($rep.Scope.Keys) | Where-Object {
            $p = @(([string]$_) -split '\.')
            $p.Count -eq 2 -and [int]$p[1] -eq [int]$z.H -and [int]$p[0] -ge [int]$z.C0 -and [int]$p[0] -le [int]$z.C1 -and
            -not ($rep.Ignore -and $rep.Ignore.ContainsKey([string]$_)) -and -not ($rep.State[[string]$_] -and $rep.State[[string]$_].Unjudged) })
        $z.Tracks = Sort-TrackKeys $zk
        foreach ($k in $z.Tracks) { if (-not $all.Contains([string]$k)) { $all.Add([string]$k) } }
    }
    $rep.Zones = @($zs); $rep.ZonePass = $true
    # 12.13 : pistes de la passe reecrites avec une correction (libelles de la passe, Get-RepPassWhat)
    $rep.PassFix = @($all); $rep.PassBack = @()
    # 12.13 : tetes entieres (Get-WriteHeadZones) : correction reellement ecrite (Set-WriteHeadApplied) et une ligne de
    # journal par tete ; la ligne des zones et son conseil ne portent que sur les zones locales
    $hzs = @($zs | Where-Object { $_.Head }); $lzs = @($zs | Where-Object { -not $_.Head })
    foreach ($z in $hzs) {
        Set-WriteHeadApplied $rep $z
        # 12.13 rc6 : tete mesuree par la marge seulement (Get-WriteHeadZones, By 'marge') : sa ligne dit cette origine et la
        # couverture de ses zones
        if ([string]$z.By -ceq 'marge') {
            Append-Log ((T "Contrôle après écriture : tête {0} écartée de l'attendu sur toute sa surface à la relecture par le lecteur {1} (écart médian {2} ns sur {3} piste(s) saine(s), zones écartées sur {8} % de ses cylindres écrits) ; le facteur de la disquette de cette tête n'a été mesuré que par la marge, moins précise que l'asymétrie. Ses {4} piste(s) sont réécrites à la passe {5}/{6} avec la précompensation corrigée de {7}, puis relues ; si la disquette ne répond pas à la correction, la tête reprend sa courbe d'origine.") -f "$($z.H)", "$($rep.TargetSrc)", (Format-UiNum ([double]$z.E0) '+0.0;-0.0;0.0'), "$([int]$z.N)", "$(@($z.Tracks).Count)", "$($rep.Round)", "$($rep.Max)", (Format-WriteHeadDz $z), "$($z.Cover)")
            continue
        }
        Append-Log ((T "Contrôle après écriture : tête {0} écartée de l'attendu sur toute sa surface à la relecture par le lecteur {1} (écart médian {2} ns sur {3} piste(s) saine(s)) ; le facteur de la disquette de cette tête n'a pas été mesuré sur la disquette. Ses {4} piste(s) sont réécrites à la passe {5}/{6} avec la précompensation corrigée de {7}, puis relues ; si la disquette ne répond pas à la correction, la tête reprend sa courbe d'origine.") -f "$($z.H)", "$($rep.TargetSrc)", (Format-UiNum ([double]$z.E0) '+0.0;-0.0;0.0'), "$([int]$z.N)", "$(@($z.Tracks).Count)", "$($rep.Round)", "$($rep.Max)", (Format-WriteHeadDz $z))
    }
    if ($lzs.Count -gt 0) {
        $nl = @($lzs | ForEach-Object { @($_.Tracks) } | Select-Object -Unique).Count
        $it = @(foreach ($z in $lzs) { (T '{0} : écart médian {1} ns, correction {2} ns') -f (Format-WriteZone $z), (Format-UiNum ([double]$z.E0) '+0.0;-0.0;0.0'), ('{0:+0;-0;0}' -f [int]$z.Dz) })
        Append-Log ((T "Contrôle après écriture : {0} zone(s) écartée(s) de l'attendu à la relecture par le lecteur {1} ({2}). Leurs {3} piste(s) sont réécrites à la passe {4}/{5} avec la précompensation décalée sur ces cylindres, puis relues ; une zone qui ne se rapproche pas de l'attendu reprend sa courbe d'origine.") -f "$($lzs.Count)", "$($rep.TargetSrc)", ($it -join (T ' ; ')), "$nl", "$($rep.Round)", "$($rep.Max)")
        # 12.11 (version finale) : conseil par tete dont les zones couvrent presque tous les cylindres ecrits, a la suite de la
        # ligne des zones (Get-WriteZoneHeadAdvice) ; texte seulement
        foreach ($l in @(Get-WriteZoneHeadAdvice $rep $lzs)) { Append-Log $l }
    }
    return @($all)
}

function Get-WriteZoneHeadCover($rep, $zs, [int]$h, [int]$sg = 0) {
    # 12.13 rc6 : couverture de la tete logique $h par des zones ($zs, de la forme de Get-WriteZoneScan) de meme sens :
    # cylindres du perimetre du controle (Rep.Scope) de la tete couverts par les cylindres C0 a C1 de ses zones du sens $sg
    # (signe de E0 : 1 ou -1), reunis ; $sg = 0 : le meilleur des deux sens (des zones de sens contraires ne s ajoutent
    # pas). Rend @{ Best ; Tot } : cylindres couverts, cylindres du perimetre de la tete (0 sans perimetre). Regle du
    # conseil (Get-WriteZoneHeadAdvice) et de la correction d une tete mesuree par la marge (Get-WriteHeadZones)
    $r = @{ Best = 0; Tot = 0 }
    if (-not $rep -or -not $rep.Scope) { return $r }
    $cyl = @{}
    foreach ($k in @($rep.Scope.Keys)) { $p = @(([string]$k) -split '\.'); if ($p.Count -eq 2 -and [int]$p[1] -eq $h) { $cyl[[int]$p[0]] = $true } }
    $r.Tot = $cyl.Count
    if ($r.Tot -eq 0) { return $r }
    $sgs = if ($sg -eq 0) { @(1, -1) } else { @([math]::Sign($sg)) }
    foreach ($s in $sgs) {
        $cov = @{}
        foreach ($z in @(@($zs) | Where-Object { $_ -and [int]$_.H -eq $h -and [math]::Sign([double]$_.E0) -eq $s })) {
            for ($c = [int]$z.C0; $c -le [int]$z.C1; $c++) { if ($cyl.ContainsKey($c)) { $cov[$c] = $true } }
        }
        if ($cov.Count -gt $r.Best) { $r.Best = $cov.Count }
    }
    return $r
}

function Get-WriteZoneHeadAdvice($rep, $zs) {
    # 12.11 (version finale) : conseil d une correction par zones ($zs, Find-WriteZones), une ligne de journal par tete dont
    # les zones de meme sens couvrent au moins WriteZoneHeadPct % (040) des cylindres ecrits de cette tete : cylindres du
    # perimetre du controle (Rep.Scope) de la tete, couverts par les cylindres C0 a C1 de ses zones, reunis. Deux morceaux
    # de meme sens (separes par plus de WriteZoneGap cylindres sans piste retenue) comptent ensemble ; des zones de sens
    # contraires, non : une erreur du facteur de la disquette multiplie toute la courbe de la tete et la decale dans un seul
    # sens. Pourcentage tronque a l unite, seuil compare sans arrondi. Consigne selon l origine du facteur de la disquette
    # (Rep.ZoneAdvice, Get-TargetZoneAdvice, 172, decidee au lancement) : mesure sur cette disquette, ou mesure sur l image
    # faite avant l ecriture sans determiner ce facteur : la refaire ; facteur de la marque ou k = 1 : le geste de mesure de
    # Get-TargetWriteHowPhrase ; aucune consigne possible (restauration, image non mesurable, origine inconnue) : le fait
    # seul. Texte seulement : zones, profils et reecritures inchanges. Rend les lignes, tete 0 puis tete 1
    # Relecture de la version finale : en pratique How seul decide du texte. Une origine 'mesure' (KSrc) ne nait que du
    # facteur mesure sur l image juste avant l ecriture (Get-WriteFactorPlan, $next.K), qui donne aussi How 'mesure'
    # (Get-TargetWriteLearnHow, 172) ; le test de KSrc reste par precaution (memoire d une autre origine), sans effet
    # observable aujourd hui
    $out = @()
    if (-not $rep -or -not $rep.Scope) { return $out }
    $min = [double]$script:WriteZoneHeadPct
    $ad = $rep.ZoneAdvice
    foreach ($h in 0, 1) {
        # 12.13 rc6 : couverture calculee par Get-WriteZoneHeadCover (meme regle, partagee avec Get-WriteHeadZones)
        $cv = Get-WriteZoneHeadCover $rep $zs $h 0
        $tot = [int]$cv.Tot; $best = [int]$cv.Best
        if ($tot -eq 0) { continue }
        if ($best * 100 -lt $min * $tot) { continue }
        $pct = "$([int][math]::Floor(100.0 * $best / $tot))"
        $ks = ''; $how = ''
        if ($ad) { if ($ad.KSrc) { $ks = [string]$ad.KSrc[$h] }; $how = [string]$ad.How }
        $ph = Get-TargetWriteHowPhrase $how
        if ($ks -ceq 'mesure' -or $how -ceq 'mesure') { $out += (T "Contrôle après écriture : zone(s) écartée(s) de l'attendu sur {0} % des cylindres écrits de la tête {1} ({2} sur {3}) : facteur de la disquette à revoir, refaites la mesure sur l'image.") -f $pct, "$h", "$best", "$tot" }
        elseif ($ph) { $out += (T "Contrôle après écriture : zone(s) écartée(s) de l'attendu sur {0} % des cylindres écrits de la tête {1} ({2} sur {3}) : facteur de la disquette à revoir ; pour le mesurer sur l'image avant l'écriture, {4}.") -f $pct, "$h", "$best", "$tot", $ph }
        else { $out += (T "Contrôle après écriture : zone(s) écartée(s) de l'attendu sur {0} % des cylindres écrits de la tête {1} ({2} sur {3}) : facteur de la disquette à revoir.") -f $pct, "$h", "$best", "$tot" }
    }
    return $out
}

function Complete-WriteZonePass($rep, $weak) {
    # 12.11 rc7 (R16) : analyse de la passe 1 d une correction par zones (Invoke-WriteCheckAnalysis, Round 1), sur la
    # relecture par le lecteur qui ecrit : par zone, E1, mediane de e (Get-WriteZoneGap : pistes SAINES, attendue du plan)
    # sur ses pistes appariees (ci-dessous). Acceptee (State 'ok') si (E0P - E1) x signe(E0) >= WriteZoneAccept x |Dz|
    # (rapprochee de l attendue
    # d au moins la moitie du decalage) et E1 x signe(E0) >= -WriteZoneMinNs (pas plus de 8 ns de l autre cote) ; sinon, ou
    # sans piste saine relue, reprise (State 'back') : profil d origine sur ses cylindres et ses pistes ajoutees aux pistes
    # faibles de la passe suivante. Une seule tentative par zone. Profils des passes suivantes : origine + zones acceptees.
    # Une ligne de journal par zone. Rend les pistes faibles de la passe suivante. Relecture rc7 : jugee sur
    # WriteZoneMinTracks pistes saines relues au moins, comme sa detection ; moins (pistes devenues faibles) : reprise
    # 12.11 (version finale, relecture du banc) : jugement sur des pistes appariees, celles retenues a la detection (E0Map,
    # Get-WriteZoneScan) et saines a la relecture (Get-WriteZoneGap non nul ; toutes relues : elles sont dans Tracks).
    # E0P, mediane de leur e a la detection, remplace E0 dans le critere ; E1, mediane de leur e a la relecture ; NP, leur
    # nombre (WriteZoneMinTracks au moins, sinon reprise). Une piste faible a la detection (reecrite, dans Tracks) ne compte
    # pas, meme guerie : sur une zone dont l ecart change par paliers, elle deplacait la mediane de la relecture sans aucun
    # effet de la correction (banc : relecture identique sur les pistes de E0, zone pourtant gardee) ; une piste devenue
    # faible sort des deux medianes. E0 (detection) reste celui de la ligne des zones, du sens du critere et du conseil
    # (Get-WriteZoneHeadAdvice) ; journal : E0P et, s il differe de E0, le nombre de pistes appariees
    # 12.13 : tete entiere (Head, Get-WriteHeadZones) jugee par Complete-WriteHeadZone, a la passe 1 puis, apres une
    # seconde etape, a la passe 2 : 'keep' (gardee), 'back' (reprise : pistes reecrites a la passe suivante) ou 'more'
    # (seconde etape : zone encore 'pending', pistes reecrites avec la correction ajustee). Rep.ZonePass reste vrai tant
    # qu une zone attend son jugement ; Rep.PassFix et Rep.PassBack : pistes de la passe suivante reecrites avec une
    # correction, ou dont la correction est reprise (libelles de la passe, Get-RepPassWhat)
    $back = New-Object System.Collections.Generic.List[string]
    $fixK = New-Object System.Collections.Generic.List[string]
    $nMin = [int]$script:WriteZoneMinTracks
    foreach ($z in @($rep.Zones)) {
        if ([string]$z.State -ne 'pending') { continue }
        if ($z.Head) {
            $hr = [string](Complete-WriteHeadZone $rep $z)
            if ($hr -cne 'keep') { foreach ($k in @($z.Tracks)) { if (-not $back.Contains([string]$k)) { $back.Add([string]$k) }; if ($hr -ceq 'more' -and -not $fixK.Contains([string]$k)) { $fixK.Add([string]$k) } } }
            continue
        }
        $v0 = New-Object System.Collections.Generic.List[double]; $v1 = New-Object System.Collections.Generic.List[double]
        if ($z.E0Map) { foreach ($k in @($z.E0Map.Keys)) { $e = Get-WriteZoneGap $rep ([string]$k); if ($null -ne $e) { $v0.Add([double]$z.E0Map[$k]); $v1.Add([double]$e) } } }
        $np = $v1.Count; $z.NP = $np
        $ok = $false; $sg = [math]::Sign([double]$z.E0)
        if ($np -gt 0) { $z.E0P = [double](Get-Median $v0); $z.E1 = [double](Get-Median $v1) }
        if ($np -ge $nMin) {
            $ok = (([double]$z.E0P - [double]$z.E1) * $sg -ge [double]$script:WriteZoneAccept * [math]::Abs([int]$z.Dz) -and [double]$z.E1 * $sg -ge -[double]$script:WriteZoneMinNs)
        }
        $z.State = $(if ($ok) { 'ok' } else { 'back' })
        $e0 = Format-UiNum ([double]$z.E0) '+0.0;-0.0;0.0'; $dz = '{0:+0;-0;0}' -f [int]$z.Dz
        if ($np -lt $nMin) { Append-Log ((T "Zone écartée de l'attendu, {0} : écart médian {1} ns avant la correction de {2} ns, {3} piste(s) saine(s) aux deux relectures, il en faut {4} : correction reprise, courbe d'origine sur ces cylindres, pistes réécrites à la passe suivante.") -f (Format-WriteZone $z), $e0, $dz, "$np", "$nMin") }
        else {
            $e0p = Format-UiNum ([double]$z.E0P) '+0.0;-0.0;0.0'; $e1 = Format-UiNum ([double]$z.E1) '+0.0;-0.0;0.0'
            $same = ([double]$z.E0P -eq [double]$z.E0)
            if ($ok -and $same) { Append-Log ((T "Zone écartée de l'attendu, {0} : écart médian {1} ns avant, {2} ns après la correction de {3} ns (relecture par le lecteur {4}) : correction gardée.") -f (Format-WriteZone $z), $e0p, $e1, $dz, "$($rep.TargetSrc)") }
            elseif ($ok) { Append-Log ((T "Zone écartée de l'attendu, {0} : écart médian {1} ns avant, {2} ns après la correction de {3} ns (relecture par le lecteur {4}, sur les {5} pistes saines aux deux relectures) : correction gardée.") -f (Format-WriteZone $z), $e0p, $e1, $dz, "$($rep.TargetSrc)", "$np") }
            elseif ($same) { Append-Log ((T "Zone écartée de l'attendu, {0} : écart médian {1} ns avant, {2} ns après la correction de {3} ns (relecture par le lecteur {4}) : correction reprise, courbe d'origine sur ces cylindres, pistes réécrites à la passe suivante.") -f (Format-WriteZone $z), $e0p, $e1, $dz, "$($rep.TargetSrc)") }
            else { Append-Log ((T "Zone écartée de l'attendu, {0} : écart médian {1} ns avant, {2} ns après la correction de {3} ns (relecture par le lecteur {4}, sur les {5} pistes saines aux deux relectures) : correction reprise, courbe d'origine sur ces cylindres, pistes réécrites à la passe suivante.") -f (Format-WriteZone $z), $e0p, $e1, $dz, "$($rep.TargetSrc)", "$np") }
        }
        if (-not $ok) { foreach ($k in @($z.Tracks)) { if (-not $back.Contains([string]$k)) { $back.Add([string]$k) } } }
    }
    $rep.ZonePass = (@(@($rep.Zones) | Where-Object { $_ -and [string]$_.State -eq 'pending' }).Count -gt 0)
    $rep.PassFix = @($fixK); $rep.PassBack = @($back | Where-Object { -not $fixK.Contains([string]$_) })
    if ($rep.HeadPrecompOrig) {
        foreach ($h in 0, 1) {
            # 12.13 : zones gardees, et tete entiere en seconde etape ('pending' : sa correction ajustee, DzMap)
            $hz = @(@($rep.Zones) | Where-Object { [int]$_.H -eq $h -and ([string]$_.State -eq 'ok' -or [string]$_.State -eq 'pending') })
            $rep.HeadPrecomp[$h] = $(if ($hz.Count -gt 0) { Get-WriteZoneSpec ([string]$rep.HeadPrecompOrig[$h]) $hz ([int]$rep.ZoneHard) } else { $rep.HeadPrecompOrig[$h] })
        }
    }
    # Tableau rendu entier (virgule), meme vide ou d une seule piste, comme Sort-TrackKeys
    $next = Sort-TrackKeys @(@($weak) + @($back) | Select-Object -Unique)
    return ,$next
}

function Complete-WriteHeadZone($rep, $z) {
    # 12.13 : jugement d une tete entiere corrigee ($z, Get-WriteHeadZones) sur la relecture par le lecteur qui ecrit
    # (Complete-WriteZonePass), pistes appariees : celles de E0Map encore SAINES a la relecture (Get-WriteZoneGap), NP,
    # medianes de leur ecart avant et apres. Constantes et essais : 040. Rend 'keep', 'back' ou 'more'.
    # Etape 1 (Step 1, passe 1) : E0P avant, E1 apres ; reponse Resp = (E0P - E1) x signe(E0) / |Dz| (Dz : correction
    # reellement ecrite, Set-WriteHeadApplied). Moins de WriteZoneMinTracks pistes appariees, ou reponse sous
    # WriteHeadRespMin (la disquette ne reagit pas) : reprise ('back', State 'back', courbe d origine). Sinon gardee ; si
    # |E1| atteint encore WriteHeadMoreNs ns (ecart restant, ou attendu depasse) et que deux passes restent (Rep.Round + 2
    # <= Rep.Max : la seconde etape, puis son repli), seconde etape ('more') : DzMap multipliee par E0P / (E0P - E1)
    # (extrapolation lineaire vers un ecart nul, WriteHeadMaxMult au plus, WriteHeadCapNs ns au plus par cylindre), DzMap1
    # garde la premiere, E0Map devient l ecart des pistes appariees a cette relecture, State reste 'pending', Step 2 ;
    # sans changement du profil (borne de la courbe), pas de seconde etape. Sans seconde etape : attendu depasse de plus
    # de WriteZoneMinNs ns : reprise ; sinon gardee ('keep', State 'ok').
    # Etape 2 (passe suivante) : E2 apres ; gardee si |E2| < |E1| des memes pistes et pas plus de WriteZoneMinNs ns de
    # l autre cote ; sinon retour a la premiere correction (State 'ok', Step 1, DzMap1), ou a la courbe d origine si la
    # premiere depassait l attendu de plus de WriteZoneMinNs ns (State 'back') : 'back' dans les deux cas, pistes
    # reecrites a la passe suivante. EEnd : ecart median des pistes appariees sous la correction gardee ($null : reprise).
    # Une ligne de journal par jugement
    $nMin = [int]$script:WriteZoneMinTracks; $h = [int]$z.H; $lim = [double]$script:WriteZoneMinNs
    $v0 = New-Object System.Collections.Generic.List[double]; $v1 = New-Object System.Collections.Generic.List[double]; $m1 = @{}
    if ($z.E0Map) { foreach ($k in @($z.E0Map.Keys)) { $e = Get-WriteZoneGap $rep ([string]$k); if ($null -ne $e) { $v0.Add([double]$z.E0Map[$k]); $v1.Add([double]$e); $m1[[string]$k] = [double]$e } } }
    $np = $v1.Count; $z.NP = $np
    $sg = [math]::Sign([double]$z.E0)
    $ep = 0.0; $en = 0.0
    if ($np -gt 0) { $ep = [double](Get-Median $v0.ToArray()); $en = [double](Get-Median $v1.ToArray()) }
    $fmt = '+0.0;-0.0;0.0'; $src = "$($rep.TargetSrc)"; $dzT = Format-WriteHeadDz $z
    $ept = Format-UiNum $ep $fmt; $ent = Format-UiNum $en $fmt
    if ([int]$z.Step -ge 2) {
        $z.E2 = $(if ($np -gt 0) { $en } else { $null })
        if ($np -ge $nMin -and [math]::Abs($en) -lt [math]::Abs($ep) -and $en * $sg -ge -$lim) {
            $z.State = 'ok'; $z.EEnd = $en
            Append-Log ((T "Tête {0}, correction ajustée ({1}) : écart médian {2} ns avant, {3} ns après (relecture par le lecteur {4}) : correction gardée.") -f "$h", $dzT, $ept, $ent, $src)
            return 'keep'
        }
        $why = $(if ($np -lt $nMin) { (T '{0} piste(s) saine(s) aux deux relectures, il en faut {1}') -f "$np", "$nMin" } else { (T 'écart médian {0} ns avant, {1} ns après (relecture par le lecteur {2}), sans nouveau rapprochement') -f $ept, $ent, $src })
        if ($null -ne $z.E1 -and [double]$z.E1 * $sg -ge -$lim -and $z.DzMap1) {
            $z.DzMap = $z.DzMap1; $z.Step = 1; $z.State = 'ok'; $z.EEnd = [double]$z.E1
            $rep.HeadPrecomp[$h] = Get-WriteZoneSpec ([string]$rep.HeadPrecompOrig[$h]) @($z) ([int]$rep.ZoneHard)
            Set-WriteHeadApplied $rep $z
            Append-Log ((T "Tête {0}, correction ajustée ({1}) : {2} ; première correction ({3}) reprise, pistes réécrites à la passe suivante.") -f "$h", $dzT, $why, (Format-WriteHeadDz $z))
        } else {
            $z.State = 'back'; $z.EEnd = $null
            Append-Log ((T "Tête {0}, correction ajustée ({1}) : {2} ; courbe d'origine reprise, pistes réécrites à la passe suivante.") -f "$h", $dzT, $why)
        }
        return 'back'
    }
    if ($np -gt 0) { $z.E0P = $ep; $z.E1 = $en }
    if ($np -lt $nMin) {
        $z.State = 'back'; $z.EEnd = $null
        Append-Log ((T "Tête {0} écartée de l'attendu : écart médian {1} ns avant la correction de {2}, {3} piste(s) saine(s) aux deux relectures, il en faut {4} : correction reprise, courbe d'origine, pistes réécrites à la passe suivante.") -f "$h", (Format-UiNum ([double]$z.E0) $fmt), $dzT, "$np", "$nMin")
        return 'back'
    }
    $gain = ($ep - $en) * $sg
    $resp = 0.0; if ([math]::Abs([int]$z.Dz) -ge 1) { $resp = $gain / [math]::Abs([int]$z.Dz) }
    $z.Resp = $resp
    $rt = Format-UiNum $resp '0.00'
    if ($resp -lt [double]$script:WriteHeadRespMin) {
        $z.State = 'back'; $z.EEnd = $null
        Append-Log ((T "Tête {0} écartée de l'attendu : écart médian {1} ns avant, {2} ns après la correction de {3} (relecture par le lecteur {4}) : la disquette ne répond pas assez à la correction (réponse {5}, il faut {6} au moins) ; correction reprise, courbe d'origine, pistes réécrites à la passe suivante.") -f "$h", $ept, $ent, $dzT, $src, $rt, (Format-UiNum ([double]$script:WriteHeadRespMin) '0.00'))
        return 'back'
    }
    if ([math]::Abs($en) -ge [double]$script:WriteHeadMoreNs -and [int]$rep.Round + 2 -le [int]$rep.Max) {
        $mult = [math]::Min([double]$script:WriteHeadMaxMult, $ep / ($ep - $en))
        $cap = [double]$script:WriteHeadCapNs
        $m2 = @{}
        foreach ($c in @($z.DzMap.Keys)) { $m2[[int]$c] = [int][math]::Round([math]::Max(-$cap, [math]::Min($cap, $mult * [int]$z.DzMap[$c]))) }
        $cur = [string]$rep.HeadPrecomp[$h]
        $cand = @{ C0 = [int]$z.C0; C1 = [int]$z.C1; Dz = 0; DzMap = $m2 }
        $nsp = [string](Get-WriteZoneSpec ([string]$rep.HeadPrecompOrig[$h]) @($cand) ([int]$rep.ZoneHard))
        if ($nsp -cne $cur) {
            $z.DzMap1 = $z.DzMap; $z.DzMap = $m2; $z.Step = 2; $z.Mult = $mult; $z.E0Map = $m1
            $rep.HeadPrecomp[$h] = $nsp
            Set-WriteHeadApplied $rep $z
            Append-Log ((T "Tête {0} écartée de l'attendu : écart médian {1} ns avant, {2} ns après la correction de {3} (relecture par le lecteur {4}, réponse {5}) : correction gardée et ajustée ({6}) pour l'écart restant, pistes réécrites à la passe {7}/{8} puis relues.") -f "$h", $ept, $ent, $dzT, $src, $rt, (Format-WriteHeadDz $z), "$([int]$rep.Round + 1)", "$($rep.Max)")
            return 'more'
        }
    }
    if ($en * $sg -lt -$lim) {
        $z.State = 'back'; $z.EEnd = $null
        Append-Log ((T "Tête {0} écartée de l'attendu : écart médian {1} ns avant, {2} ns après la correction de {3} (relecture par le lecteur {4}) : l'attendu est dépassé ; correction reprise, courbe d'origine, pistes réécrites à la passe suivante.") -f "$h", $ept, $ent, $dzT, $src)
        return 'back'
    }
    $z.State = 'ok'; $z.EEnd = $en
    Append-Log ((T "Tête {0} écartée de l'attendu : écart médian {1} ns avant, {2} ns après la correction de {3} (relecture par le lecteur {4}, réponse {5}) : correction gardée.") -f "$h", $ept, $ent, $dzT, $src, $rt)
    return 'keep'
}

function Get-WriteHeadFixText($rep) {
    # 12.13 : tetes entieres corrigees du controle (Rep.Zones, Head) : @{ Verdict ; Card }, suites du verdict
    # (Complete-WriteCheck) et de la ligne de l asymetrie attendue de la carte (Show-WriteCheckTable), '' sans tete
    # entiere. Gardee (State 'ok') : ecart median des pistes appariees avant (E0P) et sous la correction gardee (EEnd) ;
    # reprise ('back') : ecart median a la detection ; non jugee ('pending' : passe interrompue par une erreur de gw)
    $r = @{ Verdict = ''; Card = '' }
    if (-not $rep) { return $r }
    $fmt = '+0.0;-0.0;0.0'
    foreach ($z in @(@($rep.Zones) | Where-Object { $_ -and $_.Head } | Sort-Object -Property @{ Expression = { [int]$_.H } })) {
        $st = [string]$z.State
        if ($st -eq 'ok' -and $null -ne $z.EEnd) {
            $r.Verdict += (T " ; tête {0} écartée de l'attendu, corrigée : écart médian de {1} à {2} ns") -f "$($z.H)", (Format-UiNum ([double]$z.E0P) $fmt), (Format-UiNum ([double]$z.EEnd) $fmt)
            $r.Card += (T ' ; tête {0} corrigée') -f "$($z.H)"
        } elseif ($st -eq 'pending') {
            $r.Verdict += (T " ; tête {0} écartée de l'attendu : correction non jugée, ses pistes ont pu être réécrites avec la correction") -f "$($z.H)"
            $r.Card += (T ' ; tête {0} : correction non jugée') -f "$($z.H)"
        } else {
            $r.Verdict += (T " ; tête {0} écartée de l'attendu (écart médian {1} ns) : correction non gardée, courbe d'origine") -f "$($z.H)", (Format-UiNum ([double]$z.E0) $fmt)
            $r.Card += (T ' ; tête {0} non corrigée') -f "$($z.H)"
        }
    }
    return $r
}

function Get-WriteZoneCount($rep) {
    # 12.11 rc7 (R16) : zones du controle (Rep.Zones) : N, Ok (correction gardee), Pend (non jugees : passe 1 interrompue
    # par une erreur de gw, avant ou apres la reecriture de leurs pistes avec la correction)
    $zs = @(@($rep.Zones) | Where-Object { $_ -and -not $_.Head })
    return @{ N = $zs.Count; Ok = @($zs | Where-Object { [string]$_.State -eq 'ok' }).Count; Pend = @($zs | Where-Object { [string]$_.State -eq 'pending' }).Count }
}

function Show-WriteCheckTable($rep) {
    if ($null -ne $script:UiMarks) { Add-UiMark (T 'tableau du contrôle') }
    # Etat final de chaque piste controlee (derniere mesure) dans l onglet Qualite, avec reecritures et retries
    $keys = Sort-TrackKeys @($rep.State.Keys)
    # 12.11 rc4 (R10) : ecriture pour un lecteur cible avec le facteur par cylindre (Rep.AsymExcess) : le lecteur qui a
    # ecrit relit une disquette ecrite expres au-dessus de son propre besoin. Chaque piste lisible recoit son asymetrie
    # attendue et l ecart mesuree - attendue, que le score et la couleur de la case « Asym. » jugent a la place de la
    # valeur mesuree (Set-TrackAsymExpected, 190). Pose ici, a l affichage du resultat : l etat des pistes, les pistes
    # faibles et les reecritures (Invoke-WriteCheckAnalysis) sont decides avant et n en dependent pas. AsymFor : lecteur
    # cible et lecteur qui a relu, gardes avec le resultat pour sa phrase (journal, infobulle de la carte, export).
    # AsymHead : tete de la piste qui porte une asymetrie attendue ('0' ou '1', tiree de sa cle), pour le jugement tete
    # par tete du resume (Get-AsymSummary, 190 : courbe ecrite et facteur de la disquette sont par tete)
    $asymFor = $null
    # 12.15 rc3 : piste dont la derniere ecriture vient du flux de la table par motif, qui change expres son asymetrie :
    # mesuree, montree, mais non jugee (AsymSkip : ni score, ni couleur, ni resume, 190)
    if ($rep.Pat) { foreach ($k in $keys) { $m = $rep.State[$k]; if ($m -and -not $m.Bad -and $rep.Pat.Flux.ContainsKey([string]$k)) { $m.AsymSkip = $true; $m.Score = Get-TrackScore $m } } }
    # 12.11 rc7 (R16) : gain de la tete de chaque piste (Get-RepAsymGain : 2 x pente mesuree sur l image, sinon le repli)
    if ($rep.AsymExcess) {
        foreach ($k in $keys) { $e = Get-RepAsymExcess $rep $k; if ($null -ne $e) { Set-TrackAsymExpected $rep.State[$k] $e (Get-RepAsymGain $rep $k); if ($rep.State[$k] -and $null -ne $rep.State[$k].AsymExp) { $rep.State[$k].AsymHead = [string](@($k -split '\.')[1]) } } }
        [void](Set-AsymHeadTrend $rep.State)   # 12.13 : score sur la tendance de l ecart de chaque tete (190)
        $asymFor = @{ Target = [string]$rep.Target; Src = [string]$rep.TargetSrc }
    }
    $last = @{}; $total = 0.0; $count = 0; $nBad = 0; $scItems = @(); $scAll = @()   # 12.12 : scores des pistes lisibles (Get-ScoreVerdict, 190)
    # 12.8 (lot 3b) : icone d etat de 16 px devant le texte de la colonne Etat
    # rc9 : plus large quand une piste porte un etat du contenu (Set-ContentVerdicts), dit a la suite de son etat
    $lvAl.Columns[1].Width = $(if (@($rep.State.Values | Where-Object { $_.Content }).Count -gt 0) { 372 } elseif (@($rep.State.Values | Where-Object { $_.Weak }).Count -gt 0 -or ($rep.IpfProt -and $rep.IpfProt.Count -gt 0)) { 302 } else { 222 })
    # 12.11 rc6 (R14) : colonnes « Attendue » et « Ecart » quand une piste porte une asymetrie attendue (Set-AlExpColumns,
    # 190) ; sans elle, tableau de toujours
    $expCols = [bool]($asymFor -and @($keys | Where-Object { $rep.State[$_] -and $null -ne $rep.State[$_].AsymExp }).Count -gt 0)
    Set-AlExpColumns $expCols
    $lvAl.BeginUpdate()
    try {
        $lvAl.Items.Clear()
        foreach ($k in $keys) {
            $m = $rep.State[$k]
            $mark = ''
            if ($rep.Rewrites.ContainsKey($k)) { $mark = ((T " (réécrite x{0})") -f "$($rep.Rewrites[$k])") }
            elseif ($rep.Retries.ContainsKey($k)) { $mark = ((T " (essais x{0})") -f "$($rep.Retries[$k])") }
            if ([string]$m.Content -ceq 'diff' -and $rep.Content -and $rep.Content.Orig) {   # 12.15 (etape 12p) : copie comparee a l original
                $mark += $(if ($rep.Content.SlipOnly -and $rep.Content.SlipOnly.ContainsKey([string]$k)) { (T ", décalée près de l'index") } else { (T ", contenu différent de l'original") })
            }
            elseif ([string]$m.Content -ceq 'diff') { $mark += (T ", illisible : contenu différent de l'image") }
            elseif ([string]$m.Content -ceq 'none') { $mark += (T ', contenu non vérifié') }
            elseif ([string]$m.Content -ceq 'nocmp') { $mark += (T ', contenu non vérifié') }   # 12.15 rc3 : piste du flux prepare
            # 12.13 rc7 : piste protegee d un IPF (Rep.IpfProt) ; version finale : etat « NON JUGÉE » (New-AlignRow -Prot, 190)
            $ipr = [bool]($rep.IpfProt -and $rep.IpfProt.ContainsKey([string]$k))
            if ($ipr) { $mark += (T ', protégée (IPF)') }
            $row = New-AlignRow $k $m $mark '-' -1 -Prot:$ipr
            if ($expCols) { $row = Add-AlExpCells $row $m }
            [void]$lvAl.Items.Add($row)
            if ($m.Bad) { $last[$k] = @{ Score = 9999; Jitter = 0; Asym = 0; Err = 0; Stab = 0; Cell = 0 }; $nBad++; continue }
            $last[$k] = @{ Score = $m.Score; Jitter = $m.J; Asym = $m.Asym; Err = $m.Ooc; Stab = $m.Stab; Cell = $m.Cell }
            $total += $m.Score; $count++; $scAll += @{ Key = [string]$k; Score = $m.Score; Weak = [bool]$m.Weak }
            # Relecture finale : piste dite illisible parce que son contenu differe de l image : hors du verdict sur la pire piste.
            # 12.13 rc7 : piste protegee d un IPF (Rep.IpfProt, non jugee) aussi : ses intervalles voulus ne font pas la pire piste
            if ([string]$m.Content -cne 'diff' -and [string]$m.Content -cne 'nocmp' -and -not ($rep.IpfProt -and $rep.IpfProt.ContainsKey([string]$k))) { $scItems += @{ Key = [string]$k; Score = $m.Score; Weak = [bool]$m.Weak } }
        }
    } finally { $lvAl.EndUpdate() }
    Set-AlNumColumnWidths                                 # 12.11 (version finale) : colonnes des nombres a leur plus longue case (195)
    # Bandeau des zones instables d apres la derniere mesure du controle (efface celui d une mesure precedente)
    $inIgn = { param($k) $rep.Ignore -and $rep.Ignore.ContainsKey($k) }
    $defK = @($keys | Where-Object { $rep.State[$_].CopyDefect })
    $srcK = @($keys | Where-Object { $rep.State[$_].Weak -and (& $inIgn $_) -and $rep.SrcWeak -and $rep.SrcWeak.ContainsKey($_) })
    $ipfP = { param($k) $rep.IpfProt -and $rep.IpfProt.ContainsKey($k) }   # 12.13 rc7 : piste protegee d un IPF
    $crtK = @($keys | Where-Object { $rep.State[$_].Weak -and (& $inIgn $_) -and -not ($rep.SrcWeak -and $rep.SrcWeak.ContainsKey($_)) -and -not (& $ipfP $_) })
    $ipwK = @($keys | Where-Object { $rep.State[$_].Weak -and (& $ipfP $_) })
    $unkK = @($keys | Where-Object { $rep.State[$_].Unjudged -and -not (& $inIgn $_) })
    Set-UnstableBanner @(
        $(if ($defK.Count -gt 0) { (T "Zone instable sur la copie, défaut probable du support (la source n'en contient pas) : {0}") -f "$(Format-TrackList $defK)" }),
        $(if ($srcK.Count -gt 0) { (T "Zone instable de la source (protection probable, non reproductible) : {0}") -f "$(Format-TrackList $srcK)" }),
        $(if ($crtK.Count -gt 0) { (T "Zone instable sur une piste déjà critique dans la source : {0}") -f "$(Format-TrackList $crtK)" }),
        $(if ($ipwK.Count -gt 0) { (T "Zone instable sur une piste protégée de l'image IPF, non jugée : {0}") -f "$(Format-TrackList $ipwK)" }),
        $(if ($unkK.Count -gt 0) { (T "Zone instable non jugée (la source peut contenir une protection) : {0}") -f "$(Format-TrackList $unkK)" }))
    $script:AlignLast = $last
    $script:AlignLastInfo = New-AlignLastInfo $last ([string]$cmbDrive.Text)   # 12.11 rc3 (R7) : lecteur qui a relu (liste du bandeau inactive pendant le controle)
    # 12.8 (lot 3) : resultat du controle sur la carte de l onglet Qualite ; son etat (COPIE SAINE, pistes faibles) suit
    # dans Complete-WriteCheck (Set-QualityCheckState)
    $res = @{ Kind = 'check'; Score = $null; Lvl = 3; Count = $count; Bad = $nBad; Health = -1; CheckLvl = -1; Weak = 0; HealthText = ''; HealthSub = ''; Avg = $null; Worst = ''; WorstWeak = $false; NAt = $null }
    $script:LastCheckScore = $null                        # 12.12 rc9 : score gardee pour le bilan (Complete-WriteCheck)
    if ($count -gt 0) {
        # 12.12 (demande de l utilisateur du 30/11/2026) : score et niveau de la pire piste lisible (Get-ScoreVerdict,
        # 190), score moyen a la suite
        $sv = Get-ScoreVerdict $scItems
        if (-not $sv) { $sv = Get-ScoreVerdict $scAll }   # toutes les pistes lisibles different de l image : verdict sur elles
        $avg = [math]::Round($total / $count, 0)
        $res.Score = $sv.Score; $res.Lvl = $sv.Lvl; $res.Avg = $avg; $res.Worst = $sv.Key; $res.WorstWeak = $sv.Weak; $res.NAt = $sv.NAt
        $res.ScoreText = ((T "Contrôle après écriture : score {0} ({1}), {2} ; {3} ; score moyen {4} sur {5} piste(s) lisible(s)") -f "$($sv.Score)", "$($script:AlNames[$sv.Lvl])", (Get-ScoreWorstLabel $sv.Key $sv.Weak -Long), (Get-ScoreCountText $sv.NAt $sv.N $sv.Lvl), "$avg", "$count")
    } else {
        $res.ScoreText = (T 'Aucune piste analysable')
    }
    if ($null -ne $res.Score) { $script:LastCheckScore = @{ Score = $res.Score; Lvl = $res.Lvl; Worst = $res.Worst; Avg = $res.Avg } }
    # 12.11 : resume de l asymetrie des pistes lisibles (Get-AsymSummary : signe commun, part du score moyen) : infobulle
    # de la carte et journal ; l en-tete de l export le recalcule sur les lignes du tableau, meme fonction
    # 12.11 rc4 (R10) : ecriture pour un lecteur cible avec asymetrie attendue : phrase du jugement de l ecart (-For)
    if ($asymFor) { $res.AsymFor = $asymFor }
    $asum = Get-AsymSummary @($keys | ForEach-Object { $rep.State[$_] })
    $res.AsymText = Get-AsymSummaryText $asum -For $asymFor
    # 12.11 rc6 (R14) : ligne de l asymetrie attendue sur la carte (Get-AsymExpLine, 190), forme longue et sans le nom du
    # lecteur cible, et son jugement (couleur) ; '' sans asymetrie attendue : carte de toujours
    $res.AsymLine = Get-AsymExpLine $asum $asymFor; $res.AsymLineShort = Get-AsymExpLine $asum $asymFor -Short
    $res.AsymJudge = $(if ($res.AsymLine) { [string]$asum.Judge } else { '' })
    # 12.11 rc7 (R16) : zones ecartees de l attendu corrigees (Get-WriteZoneCount) a la suite de la ligne de la carte.
    # Relecture rc7 : AsymLineBare, forme courte sans elles, derniere forme de la carte (Render-QualityCard, 195) : une
    # ligne trop longue perd le nombre de zones (repris par le verdict, infobulle) plutot que d etre coupee
    # Rendu de la rc8 : AsymLineCompact (ni le nom du lecteur cible ni « pour le lecteur cible ») suivie des zones, avant
    # AsymLineBare : le nombre de zones tient a la taille par defaut
    $zc = Get-WriteZoneCount $rep
    # 12.13 : tetes entieres corrigees a la suite (Get-WriteHeadFixText), avec ou sans zone locale
    $zt = ''; if ($zc.N -gt 0) { $zt = (T ' ; zones corrigées : {0} sur {1}') -f "$($zc.Ok)", "$($zc.N)" }
    $zt += [string](Get-WriteHeadFixText $rep).Card
    if ($res.AsymLine -and $zt) { $res.AsymLineBare = $res.AsymLineShort; $res.AsymLineCompact = (Get-AsymExpLine $asum $asymFor -Compact) + $zt; $res.AsymLine += $zt; $res.AsymLineShort += $zt }
    # 12.14 rc2 : pistes lisibles a asymetrie non mesuree (Test-AsymNA, 190 : trop peu d intervalles de 3 ou de 4 cellules ;
    # case « Asym. » « - », rien dans leur score, hors du resume) : une ligne par controle, sur l etat final des pistes.
    # Ici, avec la phrase du resume, et non avec les lignes des hors classe de Invoke-WriteCheckAnalysis : cette fonction
    # decide des pistes faibles et des reecritures sans rien lire de l asymetrie
    $naK = @($keys | Where-Object { Test-AsymNA $rep.State[$_] })
    if ($naK.Count -gt 0) { Append-Log ((T "Contrôle après écriture : asymétrie non mesurée sur {0} piste(s), qui portent trop peu d'intervalles de 3 ou de 4 cellules (piste de remplissage ou presque vide) ; elle ne compte pas dans leur score : {1}.") -f "$($naK.Count)", "$(Format-TrackList $naK)") }
    if ($res.AsymText) { Append-Log ((T "Contrôle après écriture : {0}") -f $res.AsymText) }
    Set-QualityResult $res
}

function Complete-WriteCheck([switch]$GwError) {
    $rep = $script:Rep; $script:Rep = $null
    if (-not $rep) { return }
    if ($rep.Pat) { Remove-PatternFiles $rep.Pat }        # 12.15 rc3 : fichiers temporaires de la table par motif (143)
    Show-WriteCheckTable $rep
    $ctl = Get-ContentCheckText $rep; if ($ctl) { Append-Log $ctl }   # 12.12 : verification du contenu
    $n = $rep.State.Count
    $weak = @(@($rep.Weak) | Where-Object { $_ })
    $nRew = $rep.Rewrites.Count
    # Pistes ignorees (non reproductibles ou deja critiques) : ni saines ni faibles, signalees a part ; de meme les pistes
    # a zone instable non jugee
    # 12.13 rc7 : pistes protegees d un IPF (Rep.IpfProt) : toutes non jugees, quel que soit leur etat, citees a part
    $ipfK = @(@($rep.State.Keys) | Where-Object { $rep.IpfProt -and $rep.IpfProt.ContainsKey($_) })
    # 12.15 rc3 (A3) : copie d une restauration : pistes non formatees de l original (Rep.Unf) et pistes non comparees a
    # l original (Get-RepUncompared), jamais comptees saines, citees a part a la fin quel que soit le verdict
    $unfK = @(@($rep.State.Keys) | Where-Object { $rep.Unf -and $rep.Unf.ContainsKey([string]$_) })
    $uncK = @(Get-RepUncompared $rep @($rep.State.Keys))
    $ignK = @(@($rep.State.Keys) | Where-Object { (Test-RepIgnored $rep $_) -and $unfK -notcontains $_ -and $uncK -notcontains $_ -and ($rep.State[$_].Bad -or $rep.State[$_].Level -ge 1 -or $rep.State[$_].Weak) -and -not ($rep.IpfProt -and $rep.IpfProt.ContainsKey($_)) })
    $unjK = @(@($rep.State.Keys) | Where-Object { $unfK -notcontains $_ -and $uncK -notcontains $_ -and $rep.State[$_].Unjudged -and -not $rep.State[$_].Bad -and $rep.State[$_].Level -lt 1 -and -not ($rep.Ignore -and $rep.Ignore.ContainsKey($_)) -and -not ($rep.IpfProt -and $rep.IpfProt.ContainsKey($_)) })
    $nOk = $n - $ignK.Count - $unjK.Count - $ipfK.Count - $unfK.Count - $uncK.Count
    # 12.15 rc3 (double compte) : copie comparee a l original : pistes au contenu different ($dfK, dites par
    # Get-ContentVerdict) et pistes seulement faibles ($wkO) nommees une fois ; saines ($nSn) : ni les unes ni les autres
    $cq = $rep.Content; $dfK = @(); if ($cq -and $cq.Orig -and -not $cq.Why -and -not $GwError) { $dfK = @(@($rep.State.Keys) | Where-Object { [string]$rep.State[$_].Content -ceq 'diff' }) }
    # 12.15 rc3 : table par motif : pistes du flux prepare lisibles, sans autre defaut que d etre restees non comparees a
    # l image ($ncP) : nommees par le dernier filet, pas dites faibles : la disquette n est pas en cause
    $ncP = @(); if ($rep.Pat -and -not $GwError -and -not $rep.Safety) { $ncP = @(Get-PatternOpen $rep | Where-Object { $weak -contains $_ -and [string]$rep.State[$_].Content -ceq 'nocmp' -and $rep.State[$_].CmpOnly }) }
    $wkA = @($weak | Where-Object { $ncP -notcontains $_ })
    $wkO = @($wkA | Where-Object { $dfK -notcontains $_ })
    # 12.15 rc3 : copie de flux : pistes a la limite de la source (Rep.SrcLim, Get-SrcLimitNoRewrite) : ni saines ni imputees a
    # la disquette, citees a part ; $limC, celles que la relecture trouve critiques
    $lim = @(); if ($rep.SrcLim -and $rep.SrcLim.Count -gt 0) { $lim = Sort-TrackKeys @(@($rep.SrcLim.Keys) | Where-Object { $weak -notcontains $_ -and $dfK -notcontains $_ }) }
    $lim = @($lim); $limC = @($lim | Where-Object { [int]$rep.State[$_].Level -ge 2 })
    $nSn = [math]::Max(0, $nOk - $wkO.Count - $dfK.Count - $lim.Count - $ncP.Count)
    # 12.8.2 : pistes deja hors norme dans la source (Rep.SrcOver) citees a part des pistes non reproductibles ou critiques
    $ovrK = @($ignK | Where-Object { $rep.SrcOver -and $rep.SrcOver.ContainsKey($_) })
    $ignC = @($ignK | Where-Object { -not ($rep.SrcOver -and $rep.SrcOver.ContainsKey($_)) })
    # Pistes non comptees, a la suite de chaque compte des pistes saines (12.15 rc3 : aussi quand des pistes different)
    $ncS = ''
    if ($ignC.Count -gt 0) { $ncS += ((T ", {0} piste(s) non reproductible(s) ou déjà critique(s) non comptée(s) : {1}") -f "$($ignC.Count)", "$(Format-TrackList (Sort-TrackKeys $ignC))") }
    if ($ovrK.Count -gt 0) { $ncS += ((T ", {0} piste(s) déjà hors norme dans l'original non comptée(s) : {1}") -f "$($ovrK.Count)", "$(Format-TrackList (Sort-TrackKeys $ovrK))") }
    if ($ipfK.Count -gt 0) { $ncS += ((T ", {0} piste(s) protégée(s) contre la copie dans l'image IPF non jugée(s) : {1}") -f "$($ipfK.Count)", "$(Format-TrackList (Sort-TrackKeys $ipfK))") }
    if ($unjK.Count -gt 0) { $ncS += ((T ", {0} piste(s) à zone instable non jugée(s) : {1}") -f "$($unjK.Count)", "$(Format-TrackList (Sort-TrackKeys $unjK))") }
    $wkEnd = $false   # 12.15 rc2 (B2) : pistes encore faibles apres les passes de reecriture (verdict de la restauration)
    $cv = Get-ContentVerdict $rep ([bool]$GwError)   # verification du contenu : son texte est ajoute plus bas
    if ($GwError) {
        # gw a echoue pendant une passe de reecriture : les pistes de la passe restent faibles
        # 12.10 (lot 1, I-5) : verdict neutre, l usure du support n est pas presumee
        $txt = ((T "CONTRÔLE APRÈS ÉCRITURE interrompu par une erreur gw à la passe {0}/{1} : {2} piste(s) faible(s) ou non remesurée(s) : {3}  ->  disquette ou lecteur en défaut, non distingués") -f "$($rep.Round)", "$($rep.Max)", "$($weak.Count)", "$(Format-TrackList $weak)"); $lvl = 3
    } elseif ($n -eq 0) {
        $txt = (T 'CONTRÔLE APRÈS ÉCRITURE : aucune piste mesurée.'); $lvl = 3
    } elseif ($weak.Count -eq 0) {
        $txt = ((T "CONTRÔLE APRÈS ÉCRITURE : {0}/{1} pistes saines") -f "$nSn", "$n") + $ncS
        if ($nRew -gt 0) { $txt += ((T ", après réécriture de {0} piste(s) en {1} passe(s)") -f "$nRew", "$($rep.Round)") }
        $lvl = 0; $wkEnd = ($lim.Count -gt 0)   # 12.15 rc3 : le verdict de la restauration les juge (Get-RestoreWeakOrigin, 300)
    } elseif ($rep.Safety -and $dfK.Count -gt 0) {
        $txt = ((T "CONTRÔLE APRÈS ÉCRITURE : {0}/{1} pistes faibles ou au contenu différent de l'original, réécriture automatique non lancée (plus de la moitié des pistes)  ->  vérifier le format, la disquette et le lecteur") -f "$($weak.Count)", "$n"); $lvl = 3
    } elseif (($dfK.Count -gt 0 -or $ncP.Count -gt 0) -and $wkO.Count -eq 0) {
        # 12.15 rc3 : aucune piste seulement faible : pas de « 0 piste(s) encore faible(s) » ; la suite nomme les differentes
        $txt = ((T "CONTRÔLE APRÈS ÉCRITURE : {0}/{1} pistes saines") -f "$nSn", "$n") + $ncS; $lvl = 3
        if ($rep.Max -eq 0) { $txt += (T " (réécriture automatique désactivée)") }
        elseif ($nRew -gt 0) { $txt += ((T ", après réécriture de {0} piste(s) en {1} passe(s)") -f "$nRew", "$($rep.Round)") }
    } elseif ($rep.Safety -and $rep.Pat -and @(Get-PatternNoCmp $rep).Count -gt 0) {   # 12.15 rc3
        $txt = ((T "CONTRÔLE APRÈS ÉCRITURE : {0}/{1} pistes faibles ou au contenu non vérifié, réécriture automatique non lancée (plus de la moitié des pistes)") -f "$($weak.Count)", "$n"); $lvl = 3
    } elseif ($rep.Safety) {
        $txt = ((T "CONTRÔLE APRÈS ÉCRITURE : {0}/{1} pistes faibles, réécriture automatique non lancée (plus de la moitié des pistes)  ->  vérifier le format, la disquette et le lecteur") -f "$($weak.Count)", "$n"); $lvl = 3
    } elseif ($rep.Max -eq 0) {
        $txt = ((T "CONTRÔLE APRÈS ÉCRITURE : {0}/{1} piste(s) faible(s) : {2}  (réécriture automatique désactivée)") -f "$($wkO.Count)", "$n", "$(Format-TrackList $wkO)"); $lvl = 2
    } else {
        # 12.10 (lot 1, I-5) : verdict neutre (esprit du libelle 12.8 de la calibration) : l usure n est pas presumee, une
        # autre disquette reste conseillee
        # 12.15 rc2 (B2) : restauration en copie de flux : sans le conseil, que le verdict de la restauration donne selon l etat
        # de l original sur ces pistes (Get-RestoreWeakOrigin, Finish-Restore, 300)
        if ($script:Restore -and [string]$script:Restore.Mode -eq 'flux') { $txt = ((T "CONTRÔLE APRÈS ÉCRITURE : {0} piste(s) encore faible(s) après {1} passe(s) de réécriture : {2}") -f "$($wkO.Count)", "$($rep.Round)", "$(Format-TrackList $wkO)"); $lvl = 3 }
        # Etape 12u : une piste au contenu encore different : le conseil (autre disquette) est donne une fois, par $cv.Text
        elseif ($cv.Disk) { $txt = ((T "CONTRÔLE APRÈS ÉCRITURE : {0} piste(s) encore faible(s) après {1} passe(s) de réécriture : {2} (autre type de disquette ou usure, non distingués)") -f "$($wkA.Count)", "$($rep.Round)", "$(Format-TrackList $wkA)"); $lvl = 3 }
        else { $txt = ((T "CONTRÔLE APRÈS ÉCRITURE : {0} piste(s) encore faible(s) après {1} passe(s) de réécriture : {2}  ->  autre type de disquette ou usure, non distingués ; essayez une autre disquette") -f "$($wkA.Count)", "$($rep.Round)", "$(Format-TrackList $wkA)"); $lvl = 3 }
        $wkEnd = $true
    }
    # 12.10 : ecriture pour un lecteur cible (Rep.Target, Rep.TargetSrc : Start-ImageWrite) : le verdict rappelle que la
    # relecture est celle du lecteur qui a ecrit, pas celle du lecteur cible
    # 12.11 rc7 (R16) : zones ecartees de l attendu (Get-WriteZoneCount) : corrigees sur combien, et celles non jugees
    # (passe 1 interrompue par une erreur de gw : leurs pistes ont pu etre reecrites avec la correction, ou pas encore)
    # 12.12 rc8 : critere renforce d une ecriture pour un lecteur cible : pistes qui comptent encore des erreurs : dites dans
    # le verdict (avant les zones, dont la carte de l onglet Qualite lit la fin), qui passe au niveau « a surveiller » (2)
    # quand il etait sain : la disquette est deconseillee
    # rc9 (etape 2) : verification du contenu : pistes dont le contenu differe encore de l image, ou comparaison en
    # defaut pour une ecriture sans la verification de gw (Get-ContentVerdict) : erreur, dite avant le reste ; la
    # verification de gw est alors gardee pour la suite de la seance (Set-ContentOff)
    if ($cv.Text) { $txt += $cv.Text; if ([int]$cv.Level -gt $lvl) { $lvl = [int]$cv.Level } }
    # 12.15 rc3 : dernier filet de la table par motif : une piste du flux prepare, que gw ne verifie pas, sans comparaison
    # reussie de son contenu (Get-PatternOpen, 143) : erreur, quelle que soit la cause
    # Etape 12h : $pOpen decide (niveau, PatOnly) ; $pNv, sans les pistes au contenu different, deja nommees : dans les textes
    $pOpen = @(); $pNv = @(); if ($rep.Pat) { $pOpen = @(Get-PatternOpen $rep); $pNv = @(Get-PatternOpen $rep -NoDiff) }
    if ($pOpen.Count -gt 0) { $lvl = 3 }
    if ($pNv.Count -gt 0) { $txt += (T ' ; ') + (Get-PatternOpenText $rep -NoAdvice:([bool]$cv.Redo)) }
    # Erreur de gw : Get-ContentVerdict ne dit rien ; s il ne reste que des pistes differentes, elles et le conseil sont dits ici
    elseif ($pOpen.Count -gt 0 -and $GwError) { $txt += ((T " ; contenu de {0} piste(s) encore différent de l'image : {1}. Réécrivez l'image.") -f "$($pOpen.Count)", "$(Format-TrackList $pOpen)") }
    # 12.15 rc3 : pistes a la limite de la source : a verifier, a refaire si la relecture en trouve une critique
    if ($lim.Count -gt 0) {
        $txt += ((T " ; {0} piste(s) à la limite de la source, non comptée(s) comme saine(s) : {1} (jitter déjà au-delà de {2} ns dans la source : une autre disquette n'y changerait probablement rien)") -f "$($lim.Count)", "$(Format-TrackList $lim)", "$($script:JitterStdOk)")
        if ($limC.Count -gt 0) { $txt += ((T " ; critique(s) à la relecture parmi elles : {0}") -f "$(Format-TrackList $limC)") }
        $limLv = $(if ($limC.Count -gt 0) { 3 } else { 2 }); if ($limLv -gt $lvl) { $lvl = $limLv }
    }
    # 12.15 rc3 : capture ecrite telle quelle : pistes encore faibles, au contenu different et au jitter deja eleve dans la
    # source (Rep.SrcDiff, Get-SrcLimitNoRewrite) : la disquette n est pas seule en cause
    $srcD = @(); if ($rep.SrcDiff -and -not $GwError) { $srcD = @($weak | Where-Object { $rep.SrcDiff.ContainsKey([string]$_) }) }
    if ($srcD.Count -gt 0) { $txt += ((T " ; {0} piste(s) faible(s) au contenu différent de l'image et au jitter déjà au-delà de {1} ns dans la source : {2} (la source peut être en cause autant que la disquette)") -f "$($srcD.Count)", "$($script:JitterStdOk)", "$(Format-TrackList (Sort-TrackKeys $srcD))") }
    # 12.15 rc3 (A3) : non formatees et non comparees : a la suite, verdict sain ou non
    if (-not $GwError -and $unfK.Count -gt 0) { $txt += ((T " ; {0} piste(s) non formatée(s) sur l'original, non comptée(s) : {1}") -f "$($unfK.Count)", "$(Format-TrackList (Sort-TrackKeys $unfK))") }
    # Comparaison non faite pour toute la copie : seules les pistes hors norme sont dans $uncK, et aucune n est comparee
    $cmpNo = [bool](-not $cq -or -not $cq.Orig -or $cq.Why)
    $cmpS = $null; if ($cq -and $cq.Orig) { $cmpS = Get-ContentCmpSummary $rep }
    if (-not $GwError -and $uncK.Count -gt 0 -and $cmpNo) { $txt += ((T " ; copie non comparée à l'original (un décalage n'y serait pas vu) ; {0} piste(s) déjà hors norme dans l'original, non comptée(s) comme saine(s) : {1}") -f "$($uncK.Count)", "$(Format-TrackList (Sort-TrackKeys $uncK))") }
    if (-not $GwError -and -not $cmpNo -and @($cmpS.Near).Count -gt 0) { $txt += ((T " ; {0} piste(s) comparée(s) sauf près des endroits irréguliers de l'original (une différence n'y serait pas distinguée) : {1}") -f "$(@($cmpS.Near).Count)", "$(Format-TrackList @($cmpS.Near))") }
    if (-not $GwError -and $uncK.Count -gt 0 -and -not $cmpNo) { $txt += ((T " ; {0} piste(s) non comparée(s) à l'original (un décalage n'y serait pas vu), non comptée(s) comme saine(s) : {1}") -f "$($uncK.Count)", "$(Format-TrackList (Sort-TrackKeys $uncK))") }
    if (-not $GwError) { Set-ContentOff $rep }
    $stx = Get-TargetStrictText $rep ([bool]$GwError)
    if ($stx.Text) { $txt += $stx.Text; if ($stx.Warn -and $lvl -lt 2) { $lvl = 2 } }
    # 12.12 rc10 : ecriture pour un lecteur cible au facteur non mesure sur la disquette et a l asymetrie eloignee de
    # l attendu (Get-TargetAsymWarn) : disquette deconseillee pour le lecteur cible, comme le critere renforce
    $taw = Get-TargetAsymWarn $rep ([bool]$GwError)
    if ($taw.Text) { $txt += $taw.Text; if ($lvl -lt 2) { $lvl = 2 } }
    $zc = Get-WriteZoneCount $rep
    if ($zc.Pend -gt 0) { $txt += ((T " ; zones écartées de l'attendu : {0} corrigée(s) sur {1}, {2} non jugée(s), leurs pistes ont pu être réécrites avec la correction") -f "$($zc.Ok)", "$($zc.N)", "$($zc.Pend)") }
    elseif ($zc.N -gt 0) { $txt += ((T " ; zones écartées de l'attendu corrigées : {0} sur {1}") -f "$($zc.Ok)", "$($zc.N)") }
    $txt += [string](Get-WriteHeadFixText $rep).Verdict     # 12.13 : tetes entieres corrigees, reprises ou non jugees
    if ($rep.Target) { $txt += ((T " (relu par le lecteur {0}, pas par le lecteur cible {1})") -f "$($rep.TargetSrc)", "$($rep.Target)") }
    Append-Log $txt
    if ($stx.Note) { Append-Log $stx.Note }               # 12.12 rc8 : critere renforce satisfait, dit a part
    # 12.11 rc8 (R17) : ecriture pour un lecteur cible : memoire de l ecriture gardee (verdict R10, courbe finale et zones),
    # ou retiree apres une erreur de gw (Complete-TargetWriteMemory, 172) ; rien pour une autre ecriture
    # 12.15 rc3 (etape 12j) : disquette a refaire (niveau 3) : elle n attend pas la mesure qui apprend la table par motif (143)
    if ($lvl -ge 3 -and $script:TargetWritePending -and $script:TargetWritePending.Pat) { $script:TargetWritePending.Pat.Redo = $true }
    Complete-TargetWriteMemory (-not $GwError) $rep
    # Bilan exploitable par la restauration (accroche : le controle vide la chaine d etapes, rien ne le suit)
    $short = if ($GwError) { (T 'contrôle interrompu par une erreur gw') } elseif ($lvl -eq 0) { (T "{0}/{1} pistes saines") -f "$nSn", "$n" }
             elseif ($n -eq 0) { (T 'aucune piste mesurée') } else { (T "{0} piste(s) faible(s) : {1}") -f "$($wkA.Count)", "$(Format-TrackList $wkA)" }
    # 12.12 rc8 : pistes toutes saines, mais critere renforce non satisfait : le bilan court le dit (sans lui, « 0 piste
    # faible » au niveau 2)
    if ($stx.Warn -and -not $GwError -and $n -gt 0 -and $weak.Count -eq 0) { $short = (T "{0}/{1} pistes saines, disquette déconseillée pour le lecteur cible") -f "$nOk", "$n" }
    if ($taw.Warn -and -not $GwError -and $n -gt 0 -and $weak.Count -eq 0) { $short = (T "{0}/{1} pistes saines, disquette déconseillée pour le lecteur cible") -f "$nOk", "$n" }
    if ($cv.Short) { $short = [string]$cv.Short }         # rc9 : le contenu d abord (different de l image, ou non verifie)
    if ($cv.Short -and $dfK.Count -gt 0 -and $wkO.Count -gt 0) { $short += (T ' ; ') + ((T "{0} piste(s) faible(s) : {1}") -f "$($wkO.Count)", "$(Format-TrackList $wkO)") }   # 12.15 rc3
    if ($pNv.Count -gt 0) {
        $pTxt = ((T '{0} piste(s) du flux préparé non vérifiée(s) : {1}') -f "$($pNv.Count)", "$(Format-TrackList $pNv)")
        $wkP = @($wkA | Where-Object { $pNv -notcontains $_ })
        if ($pNv.Count + $wkP.Count -le [int]$script:CheckListMax) {
            if ($GwError -or $cv.Short -or $wkA.Count -gt 0) { $short += (T ' ; ') + $pTxt } else { $short = $pTxt }
        } else {
            # Trop de pistes pour l ecran de fin : leur nombre sur le total ; le journal les nomme (les 24 premieres et le
            # nombre des autres, Format-TrackList). Garde-fou aux pistes differentes : le texte du contenu a deja ce compte
            $pTxt = ((T '{0} piste(s) du flux préparé non vérifiée(s) sur {1} (voir le journal)') -f "$($pNv.Count)", "$([math]::Max($n, $pNv.Count))")
            $nDf = @(@($rep.State.Values) | Where-Object { $_ -and [string]$_.Content -ceq 'diff' }).Count
            if ($GwError) { $short = ((T 'erreur de gw ; {0} piste(s) sur {1} non vérifiée(s) (voir le journal)') -f "$($pNv.Count)", "$([math]::Max($n, $pNv.Count))") }
            elseif ($cv.ShortN) { $short = [string]$cv.ShortN + (T ' ; ') + $pTxt }
            elseif ($rep.Safety -and $cv.Short -and $nDf -gt 0) { $short = [string]$cv.Short + (T ' (voir le journal)') }
            elseif ($wkP.Count -gt 0) { $short = ((T '{0} piste(s) faible(s)') -f "$($wkP.Count)") + (T ' ; ') + $pTxt }
            else { $short = $pTxt }
        }
    } elseif ($pOpen.Count -gt [int]$script:CheckListMax -and $rep.Safety -and $cv.Short -and -not $GwError) { $short = [string]$cv.Short + (T ' (voir le journal)') }   # toutes differentes : texte d avant
    if ($lim.Count -gt 0 -and -not $GwError) {
        if ($weak.Count -eq 0 -and -not $cv.Short) { $short = (T "{0}/{1} pistes saines") -f "$nSn", "$n" }
        $short += (T ' ; ') + ((T "{0} piste(s) à la limite de la source : {1}") -f "$($lim.Count)", "$(Format-TrackList $lim)")
    }
    # 12.11 : barre d etat en fin de sequence (Set-SeqEnd, 110) : le bilan court du controle, a la place de « Lecture
    # termine(e) » et du compteur de la derniere relecture ; icone du niveau (0 : ok, 3 : err, sinon neutre). En
    # restauration, la relecture de comparaison puis le verdict de la restauration le remplacent
    Set-SeqEnd ((T "Contrôle après écriture : {0}") -f "$short") $(if ($lvl -le 0) { 'ok' } elseif ($lvl -ge 3) { 'err' } else { 'idle' })
    # 12.8 (lot 3) : verdict sur la carte de l onglet Qualite (texte complet dans l infobulle) et dans l onglet Ecriture,
    # avec l icone d etat (niveau 0 : h0, 2 : h1, 3 : h2) et son encre
    # Etape 12u : $mini : forme breve de $short pour une petite fenetre, du meme avis que lui ; « faible(s) » pour les seules
    # pistes faibles ($wkA), jamais pour des pistes non comparees ; vide : la carte renvoie a l infobulle
    $mini = ''; $seeT = (T " · voir l'infobulle")
    if (-not $GwError -and $n -gt 0) {
        if ($cv.Short) { if ($cv.ShortN) { $mini = [string]$cv.ShortN + $seeT } }
        elseif ($pNv.Count -eq 0) {
            if (($stx.Warn -or $taw.Warn) -and $weak.Count -eq 0) { if ($lim.Count -eq 0) { $mini = ((T '{0}/{1} saines, déconseillée (lecteur cible)') -f "$nOk", "$n") } }
            elseif ($wkA.Count -gt 0) { $mini = ((T '{0} piste(s) faible(s)') -f "$($wkA.Count)") + $seeT }
        }
    }
    # Titre de la carte : une piste lisible, sans autre defaut que d etre restee non comparee, n y est pas dite faible (meme
    # filtre que PatOnly, plus bas) ; sans autre piste faible, le titre est celui du niveau (Get-QualStateTitle, 195)
    $wkT = @($weak | Where-Object { -not $rep.State[$_] -or [string]$rep.State[$_].Content -cne 'nocmp' -or -not $rep.State[$_].CmpOnly })
    Set-QualityCheckState $lvl $txt $short $wkT.Count $mini
    Set-WCalVerdict $txt $(if ($lvl -le 0) { 'h0' } elseif ($lvl -le 2) { 'h1' } else { 'h2' })
    # 12.12 rc9 : pistes saines, score (Show-WriteCheckTable ; finale : celui de la pire piste, et sa piste) et etat de chaque piste (Get-CheckTrackMap), pour
    # l ecran de fin de la page « Ecrire » (147). rc10 : pistes saines = pistes comptees moins les pistes encore faibles
    # (la rc9 ne les retirait pas : « 160 sur 160 » sous un verdict « a refaire »)
    $sc = $script:LastCheckScore
    # 12.15 rc3 : PatOnly : seule raison du verdict, des pistes du flux prepare restees non comparees a l image, sans autre
    # defaut (garde-fou compris) : l ecran de fin conseille de reecrire la meme disquette (Get-WrResult, 147)
    $patO = ($pOpen.Count -gt 0 -and -not $GwError -and $lim.Count -eq 0 -and -not $stx.Warn -and -not $taw.Warn -and
             @(@(@($pOpen) + @($weak)) | Where-Object { -not $rep.State[$_] -or [string]$rep.State[$_].Content -cne 'nocmp' -or -not $rep.State[$_].CmpOnly }).Count -eq 0)
    $script:LastCheck = @{ Ok = ($lvl -eq 0); Level = $lvl; Text = $txt; Short = $short; Weak = (Sort-TrackKeys @(@($weak) + $lim)); Measured = ($n - $ipfK.Count); Rounds = $rep.Round; Rewrites = $nRew; GwError = [bool]$GwError
                           GwVerFail = [bool]($GwError -and $script:GwVerifyFail)   # etape 12p : gw arrete sur une piste refusee a sa verification
                           Healthy = $nSn; Uncmp = $uncK; Unf = $unfK; NotCnt = @(@($ignK) + @($unjK)); Score = $(if ($sc) { $sc.Score } else { $null }); ScoreLvl = $(if ($sc) { [int]$sc.Lvl } else { 3 }); Map = (Get-CheckTrackMap $rep)
                           Worst = $(if ($sc) { [string]$sc.Worst } else { '' }); Zones = $rep.ZoneRes   # 12.15 rc2 (B1) : zones jugees
                           # 12.15 rc3 : pistes a la limite de la source (aussi dans Weak) ; LimOnly : seule raison du verdict
                           SrcLim = $lim; LimOnly = ($lim.Count -gt 0 -and $weak.Count -eq 0 -and -not $GwError -and [int]$cv.Level -eq 0 -and -not $stx.Warn -and -not $taw.Warn)
                           Pat = $(if ($rep.Pat) { $rep.Pat.Flux.Count } else { 0 }); PatOnly = [bool]$patO   # 12.15 rc3 : pistes finalement ecrites avec la table par motif
                           PatN = $(if ($rep.Pat) { [int]$rep.Pat.N0 } else { 0 })   # etape 12i : celles ecrites avec elle au lancement
                           Cmp = $cmpS; WeakEnd = ($wkEnd -and [int]$cv.Level -eq 0 -and -not $stx.Warn -and -not $taw.Warn) }   # 12.15 rc2 (A3, B2)
    if ($script:Restore) {
        if ($GwError) { Stop-Restore $(if ($script:GwHangWr) { [string]$script:GwHangWhy } else { (T 'erreur gw pendant le contrôle des pistes') }) } else { Invoke-RestoreNext }      # 12.16 : reecriture arretee par le surveillant
        return
    }
    # 12.10 (lot 1, E11) : retour a l onglet d avant le controle. 12.12 rc9 : l onglet Qualite reste affiche a la fin
    # (resultat de la disquette ecrite), comme en 12.8 ; ecriture lancee de la page « Ecrire » : son ecran de fin
    Exit-CheckTab -Stay
}

function Get-CheckTrackMap($rep) {
    # 12.12 rc9 : etat final de chaque piste du controle, pour la carte des pistes de l ecran de fin (page « Ecrire », 147) :
    # cle 'cylindre.tete' -> 'skip' (non comptee : non reproductible ou deja critique dans la source, zone instable non
    # jugee), 'bad' (rc10 : illisible, ou contenu different de l image), 'weak' (critique, ou encore faible a la fin :
    # Rep.Weak, comme le verdict), 'watch' (a surveiller), 'rew' (reecrite par le controle, saine a sa derniere mesure),
    # 'ok'. Derniere mesure de chaque piste (Rep.State), comme le tableau. rc12 (essai de l utilisateur du 30/11/2026 :
    # piste verte sur la carte, le verdict la disant encore en erreur) : piste d une ecriture pour un lecteur cible qui
    # compte encore des erreurs apres les passes de reecriture (Rep.StrictLeft, critere renforce) : a surveiller, comme
    # le verdict (Get-TargetStrictText)
    # 12.15 rc3 (A3) : piste non comparee a l original ou non formatee : 'skip' ; piste hors norme au contenu different : 'bad'
    # Etape 12g : 'nocmp' : piste du flux prepare, lisible, dont rien n a verifie le contenu (Get-PatternOpen, 143)
    $m = @{}
    if (-not $rep -or -not $rep.State) { return $m }
    $nk = @{}; foreach ($k in @(Get-RepUncompared $rep @($rep.State.Keys))) { $nk[[string]$k] = $true }
    $wk = @{}; foreach ($k in @($rep.Weak)) { if ($k) { $wk[[string]$k] = $true } }
    $sl = @{}; if ([int]$rep.Round -gt 0) { foreach ($k in @($rep.StrictLeft)) { if ($k) { $sl[[string]$k] = $true } } }
    $op = @{}; if ($rep.Pat) { foreach ($k in @(Get-PatternOpen $rep)) { $op[[string]$k] = $true } }
    foreach ($k in @($rep.State.Keys)) {
        $s = $rep.State[$k]
        if (-not $s) { continue }
        $ign = [bool]((Test-RepIgnored $rep ([string]$k)) -or $nk.ContainsKey([string]$k) -or ($rep.Unf -and $rep.Unf.ContainsKey([string]$k)))
        if ($ign -or ($s.Unjudged -and -not $s.Bad -and [int]$s.Level -lt 1)) { $m[[string]$k] = 'skip' }
        elseif ($s.Bad -or [string]$s.Content -ceq 'diff') { $m[[string]$k] = 'bad' }
        elseif ([string]$s.Content -ceq 'nocmp') { $m[[string]$k] = 'nocmp' }
        elseif ([int]$s.Level -ge 2 -or $wk.ContainsKey([string]$k)) { $m[[string]$k] = 'weak' }
        elseif ($op.ContainsKey([string]$k)) { $m[[string]$k] = 'nocmp' }
        elseif ([int]$s.Level -eq 1 -or $sl.ContainsKey([string]$k)) { $m[[string]$k] = 'watch' }
        elseif ($rep.Rewrites -and $rep.Rewrites.ContainsKey($k)) { $m[[string]$k] = 'rew' }
        else { $m[[string]$k] = 'ok' }
    }
    return $m
}

function Update-RepPartial {
    # Passe interrompue par gw : une relecture terminee implique que les ecritures de la passe l ont precedee.
    # Les pistes remesurees prennent leur nouvelle mesure ; les autres restent « faibles ou non remesurees ».
    $rep = $script:Rep
    $remeasured = @{}
    $fake = Test-RepFakeIndex $rep
    foreach ($scp in @($rep.Scps)) {
        if (-not (Test-Path -LiteralPath $scp)) { continue }
        try { $t = Read-ScpFile $scp -NoIndexZone:$fake } catch { continue }
        foreach ($tn in @($t.Keys)) {
            $k = "$([math]::Floor([int]$tn / 2)).$([int]$tn % 2)"
            if (@($rep.Weak) -notcontains $k) { continue }
            $mm = Get-TrackMetrics $t[$tn]; Set-CopyUnstable $rep $k $mm
            # rc9 : piste dont le contenu differait de l image : la passe interrompue ne l a pas recomparee, elle reste critique
            if ($rep.State[$k] -and [string]$rep.State[$k].Content -ceq 'diff') { $mm.Content = 'diff'; if ([int]$mm.Level -lt 2) { $mm.Level = 2 } }
            # 12.15 rc3 : piste du flux prepare, reecrite par lui dans cette passe, ou que gw n a pas reecrite depuis l image : non comparee
            if ($rep.Pat -and $rep.Pat.Flux.ContainsKey($k) -and [string]$mm.Content -cne 'diff') { $mm.Content = 'nocmp'; if ([int]$mm.Level -lt 2) { $mm.Level = 2 } }
            if ($rep.ZoneRef -and $rep.ZoneRef.ContainsKey($k)) { $mm.AllSkip = $true }   # 12.15 rc3 : comme Set-RepZoneVerdicts, non rappelee ici
            $rep.State[$k] = $mm
            $rep.Rewrites[$k] = 1 + $(if ($rep.Rewrites.ContainsKey($k)) { [int]$rep.Rewrites[$k] } else { 0 })
            $remeasured[$k] = $true
        }
    }
    # Revue 12.8.2 : pistes faibles de la passe effacees en haute frequence (lignes « Erasing Track », EraseLog de la passe)
    # sans ligne « Writing Track » ensuite, ni remesure : vierges, et non plus a leur mesure d avant la passe ; marquees
    # illisibles (absentes de la relecture), une ligne de journal
    $el = $script:EraseLog
    if ($el -and [string]$el.Owner -eq 'check' -and [int]$el.Round -eq [int]$rep.Round) {
        $blank = Sort-TrackKeys @(@($rep.Weak) | Where-Object { $el.Erased.ContainsKey([string]$_) -and -not $el.Written.ContainsKey([string]$_) -and -not $remeasured.ContainsKey($_) })
        foreach ($k in $blank) { $mm = Get-TrackMetrics @(); $mm.Missing = $true; $rep.State[$k] = $mm }
        if (@($blank).Count -gt 0) { Append-Log ((Get-RepBlankText $rep) -f "$(Format-TrackList $blank)") }
    }
    $rep.Weak = Sort-TrackKeys @(@($rep.Weak) | Where-Object { -not $remeasured.ContainsKey($_) -or $rep.State[$_].Bad -or $rep.State[$_].Level -ge 1 })
}

function Get-RepBlankText($rep) {
    # 12.15 rc3 : ligne des pistes effacees et non reecrites d une passe arretee (Update-RepPartial, Stop-WriteCheck) : apres un
    # effacement renforce (Rep.HardPass), qui commence par des effacements simples, elle ne dit plus « en haute frequence »
    # Etape 12p : restauration (Rep.Rst, Set-RestoreRepRules, 300) : jamais « reecrivez l image », qui recouvrirait les cylindres
    # preserves d un original ; sur l original, Fail-Restore dit que faire ; sur une copie : relancer la restauration
    # 12.16 : de meme pour une ecriture arretee par le surveillant et limitee par le champ Pistes : son avis redit ce champ (110)
    if ($rep.Rst -or ($script:GwHangWr -and $script:WriteSel)) {
        $t = if ($rep.HardPass) { (T "Contrôle après écriture : piste(s) effacée(s) et non réécrite(s) après l'arrêt de gw : {0}. Elles sont vierges sur la disquette.") }
             else { (T "Contrôle après écriture : piste(s) effacée(s) en haute fréquence et non réécrite(s) après l'arrêt de gw : {0}. Elles sont vierges sur la disquette.") }
        if ($rep.Rst -and -not $rep.Rst.OnOriginal) { $t += (T " Relancez la restauration.") }
        return $t
    }
    if ($rep.HardPass) { return (T "Contrôle après écriture : piste(s) effacée(s) et non réécrite(s) après l'arrêt de gw : {0}. Elles sont vierges sur la disquette : réécrivez l'image.") }
    return (T "Contrôle après écriture : piste(s) effacée(s) en haute fréquence et non réécrite(s) après l'arrêt de gw : {0}. Elles sont vierges sur la disquette : réécrivez l'image.")
}

function Test-WriteErased {
    # Etape 12p : vrai quand l effacement qui precede une ecriture (EraseLog 'write') a efface au moins une piste a coup sur, rien
    # n etant encore ecrit : gw annonce chaque piste avant de l effacer (une seule annoncee : disquette protegee en ecriture,
    # peut-etre rien d efface), donc deux pistes annoncees, ou une passe entiere deja faite
    $el = $script:EraseLog
    if (-not $el -or [string]$el.Owner -ne 'write' -or ($el.Written -and $el.Written.Count -gt 0)) { return $false }
    return [bool](($el.Erased -and $el.Erased.Count -gt 1) -or ($script:ErasePass -and [int]$script:ErasePass.Done -gt 1))
}

function Get-WriteErasedOne {
    # Etape 12r : cle « c.h » de la seule piste annoncee par l effacement qui precede une ecriture (EraseLog 'write'), quand rien
    # n est efface a coup sur (Test-WriteErased) ni ecrit : gw l annonce avant de l effacer, elle l a donc peut-etre ete ; '' sinon
    $el = $script:EraseLog
    if (-not $el -or [string]$el.Owner -ne 'write' -or ($el.Written -and $el.Written.Count -gt 0) -or (Test-WriteErased)) { return '' }
    if ($el.Erased -and $el.Erased.Count -eq 1) { return [string]@($el.Erased.Keys)[0] }
    return ''
}

function Get-WriteStopEraseText {
    # 12.15 rc2 (D8-c) : arret (bouton « Arreter », 540) pendant l effacement, simple ou haute frequence, qui precede une ecriture
    # (EraseLog 'write' de Start-ImageWrite, 140) : commande gw erase en cours ou derniere lancee, commandes d ecriture
    # encore dans la file, aucune piste ecrite. Rend la ligne du journal (passe k sur N d un effacement en N passes,
    # ErasePass), '' sinon. A appeler avant que la file soit videe. Etape 12q : ecriture rapide : ses effacements seuls sont dans
    # la file, son ecriture est une etape de la chaine (EraseLog.Step, 140) ; la chercher la, et non compter les etapes : un
    # suivi reste d une ecriture arretee ne vaut pas pour l effacement d une autre operation
    # Etape 12r : une seule piste annoncee : peut-etre effacee, nommee ; aucune : rien n est efface
    $el = $script:EraseLog
    if (-not $el -or [string]$el.Owner -ne 'write' -or -not $script:GwIsErase) { return '' }
    if ($el.Written -and $el.Written.Count -gt 0) { return '' }
    if ((-not $script:WriteQueue -or $script:WriteQueue.Count -eq 0) -and -not ($el.Step -and $script:Chain -and $script:Chain.Contains($el.Step))) { return '' }
    if (-not (Test-WriteErased)) {
        $k1 = [string](Get-WriteErasedOne)
        if ($k1) { return ((T "Écriture arrêtée pendant l'effacement : rien n'a été écrit ; la piste {0} a peut-être été effacée.") -f $k1) }
        return (T "Écriture arrêtée avant l'effacement de la première piste : rien n'a été effacé ni écrit.")
    }
    $ep = $script:ErasePass
    # 12.15 rc3 : passe renforcee des pistes difficiles (Hard.In, 160), hors du compte : texte sans numero de passe
    if ($ep -and [int]$ep.N -gt 1 -and [int]$ep.Per -gt 0 -and [int]$ep.Done -gt 0 -and -not ($ep.Hard -and $ep.Hard.In)) {
        $k = [int][math]::Min([int]$ep.N, [math]::Ceiling([int]$ep.Done / [double]$ep.Per))
        return ((T "Écriture arrêtée pendant l'effacement (passe {0} sur {1}) : rien n'a été écrit ; les pistes déjà effacées sont vierges.") -f "$k", "$($ep.N)")
    }
    return (T "Écriture arrêtée pendant l'effacement : rien n'a été écrit ; les pistes déjà effacées sont vierges.")
}

function Stop-WriteCheck([switch]$GwError, [switch]$Erasing, [switch]$Warm, [switch]$Writing) {
    # Abandon (bouton Arreter, erreur gw, operation incomplete, fichier manquant) : rien n est reecrit ensuite.
    # Erreur gw pendant une passe de reecriture : verdict et tableau avec les mesures deja acquises.
    # 12.15 rc2 (D8-c) : -Erasing, arret pendant l effacement qui precede l ecriture (Get-WriteStopEraseText) : rien n est
    # ecrit, ni « Controle apres ecriture interrompu. » ni la ligne du contenu non verifie (ligne de l appelant, 540)
    # 12.16 : -Warm, lecture de prechauffage arretee par le surveillant (600) : de meme ; libelle de Stop-WriteWarmup garde
    # -Writing, ecriture de l image arretee par le surveillant (600) : le controle n a pas commence, rien n en est dit ; ni
    # « Reecrivez l image » : l avis dit quoi reecrire (Get-GwWriteStopText, 110), parfois une partie seulement ; libelle de
    # l onglet : pose par la fin de la barre (Get-WriteProgEnd, 160), ou ici pour une restauration, qui n a pas cette barre
    if (-not $script:Rep) { return }
    if ($GwError -and $script:Rep.Round -gt 0 -and $script:Rep.State.Count -gt 0) { Update-RepPartial; Complete-WriteCheck -GwError; return }
    # Relecture rc7 (R16) : arret pendant une passe de reecriture (Arreter) : pistes de la passe effacees en haute frequence
    # et pas encore reecrites (EraseLog de la passe, Read-GwOutput), vierges sur la disquette ; meme ligne que
    # Update-RepPartial. Depuis la correction par zones, une passe peut effacer des pistes saines, jusqu a une tete entiere
    $rep = $script:Rep; $el = $script:EraseLog; $blank = @()
    if ([int]$rep.Round -gt 0 -and $el -and [string]$el.Owner -eq 'check' -and [int]$el.Round -eq [int]$rep.Round) {
        $blank = Sort-TrackKeys @(@($rep.Weak) | Where-Object { $el.Erased.ContainsKey([string]$_) -and -not $el.Written.ContainsKey([string]$_) })
    }
    $script:Rep = $null
    Exit-CheckTab                                         # 12.10 (lot 1, E11) : sans effet si la relecture n a pas commence
    if ($Erasing) { Set-WCalVerdict (T "Écriture arrêtée pendant l'effacement : rien n'a été écrit.") 'h1' }
    elseif (-not $Warm -and -not $Writing) {
        Set-WCalVerdict (T 'Contrôle après écriture interrompu.') 'h1'     # 12.8 (lot 3) : icone d etat dans l onglet Ecriture
        Append-Log (T 'Contrôle après écriture interrompu.')
    }
    elseif ($Writing -and $rep.Rst) { Set-WCalVerdict (T 'Écriture interrompue') 'h2' }
    # rc9 : ecriture sans la verification de gw (Rep.ByContent), arretee avant toute comparaison : rien n a verifie le contenu
    # pistes dont le contenu differe encore de l image (Set-ContentVerdicts), que l arret laisse sans reecriture
    $cdx = Sort-TrackKeys @(@($rep.State.Keys) | Where-Object { $rep.State[$_] -and [string]$rep.State[$_].Content -ceq 'diff' })
    # 12.15 rc3 : table par motif : fichiers temporaires supprimes ; pistes du flux prepare non verifiees (Get-PatternOpen, 143),
    # arret pendant l ecriture : celles que gw a deja ecrites (aucune pendant l effacement ou le prechauffage)
    if ($rep.Pat) {
        Remove-PatternFiles $rep.Pat
        $pTxt = Get-PatternOpenText $rep -WrittenOnly:([int]$rep.Round -eq 0) -NoAdvice:$Writing
        if ($pTxt -and -not $Erasing -and -not $script:GwWrProtFirst) { Append-Log $pTxt }      # 12.16 : disquette protegee, rien n est ecrit (600)
        # Etape 12h : piste differente deja reecrite par la commande arretee : dite non verifiee, pas encore differente
        $pNv = @(Get-PatternOpen $rep -NoDiff); $cdx = @($cdx | Where-Object { $pNv -notcontains [string]$_ })
    }
    if (@($cdx).Count -gt 0) {
        # 12.15 (etape 12p) : copie comparee a l original ; relancer la restauration ne se conseille pas sur l original lui-meme
        # (Rep.Rst : $script:Restore est deja nul apres « Arreter », 540)
        $tx = (T "Contrôle interrompu : le contenu de {0} piste(s) diffère encore de l'image : {1}. Réécrivez l'image.")
        if ($rep.Content -and $rep.Content.Orig) {
            $tx = (T "Contrôle interrompu : le contenu de {0} piste(s) diffère encore de l'original : {1}.")
            if (-not ($rep.Rst -and $rep.Rst.OnOriginal)) { $tx += (T " Relancez la restauration.") }
        }
        Append-Log ($tx -f "$(@($cdx).Count)", "$(Format-TrackList $cdx)")
    }
    if (-not $script:GwWrProtFirst -and -not $Warm -and -not $Writing) {      # 12.16 : de meme
        if (-not $Erasing -and $rep.ByContent -and (-not $rep.Content -or $rep.Content.Done.Count -eq 0)) { Append-Log (T "La vérification de gw n'était pas demandée pour cette écriture : le contenu de la disquette n'est pas vérifié. Réécrivez l'image.") }
    }
    Complete-TargetWriteMemory $false                     # 12.11 rc8 (R17) : ecriture pour un lecteur cible non gardee (172)
    if (@($blank).Count -gt 0) { Append-Log ((Get-RepBlankText $rep) -f "$(Format-TrackList $blank)") }
    Set-QualityStale $(if ($Warm) { 'nowrite' } elseif ($Writing) { 'written' } else { 'checkabort' })      # 12.8 (lot 3a) : resultat de l onglet Qualite perime ; 12.16 : rien n a ete ecrit, ou ecriture sans controle commence
    if ($script:Restore) { Stop-Restore (T 'contrôle des pistes interrompu') }
}
