# ============================== FONCTIONS : ECRITURE LENTE : FILE ET PRECHAUFFAGE ===

function Get-WriteWarmupTSpec([string]$userTs, [int[]]$heads, [string]$image) {
    # Pistes du prechauffage d une ecriture lente : un cylindre sur 10 de la zone ecrite, son premier et son dernier
    # (comme le test standard de la calibration), tetes ecrites, elements step, hswap, h0.off et h1.off du champ Pistes
    # conserves (memes pistes physiques que l ecriture). Zone : c= du champ Pistes, sinon cylindres de l image
    # (Get-ImageCylinders), sinon 40 cylindres, valables sur tout lecteur (40 pistes et step=2 compris)
    $hs = if (@($heads).Count -ge 2) { '0-1' } else { "$(@($heads)[0])" }
    $extras = Get-TSpecExtras $userTs
    $cyls = @()
    $m = [regex]::Match(":$userTs", ':\s*c\s*=\s*([^:]*)')
    if ($m.Success -and $m.Groups[1].Value.Trim()) {
        foreach ($r in ($m.Groups[1].Value -split ',')) {
            if ($r -match '^\s*(\d+)\s*-\s*(\d+)\s*$') { $cyls += @([int]$Matches[1]..[int]$Matches[2]) }
            elseif ($r -match '^\s*(\d+)\s*$') { $cyls += [int]$Matches[1] }
            else { return "c=$($m.Groups[1].Value.Trim()):h=$hs$extras" }      # forme non lue : c= repris tel quel
        }
    } else {
        $n = Get-ImageCylinders $image
        if ($null -eq $n) { $n = 40 }
        $cyls = @(0..([math]::Max(1, [math]::Min(84, [int]$n)) - 1))
    }
    $s = @($cyls | Sort-Object -Unique)
    $pick = @(@($s | Where-Object { $_ % 10 -eq 0 }) + @($s[0], $s[-1]))
    return "c=$(Format-CylList ([int[]]$pick)):h=$hs$extras"
}

function Invoke-WriteQueueNext {
    # Ecriture lente : commande gw write suivante (une par tete) ; pistes et retries de la precedente cumules pour le controle.
    # 12.8.2 : la file commence par les commandes gw erase --hfreq de l effacement avant l ecriture (Start-ImageWrite,
    # ecriture rapide comprise), precedees en 12.15 rc3 des passes simples, sans --hfreq, d une ecriture soignee
    if ($script:WriteQueue.Count -eq 0) { return }
    Merge-RepRetries
    $cmd = [string[]]$script:WriteQueue.Dequeue()
    # 12.15 : effacement en N passes (ErasePass, Start-ImageWrite, 140) : ligne de journal au lancement de la premiere
    # commande de chaque passe ; 12.15 rc3 : la ligne dit la nature de la passe (Plain : les premieres, effacement simple)
    $ep = $script:ErasePass
    # 12.15 rc3 : passes renforcees des pistes difficiles (Hard, Get-HardErasePlan, 150), avant puis apres celles du reglage :
    # une ligne au lancement de chaque groupe, et hors du compte « passe k sur N » (In : 'pre', 'post', '' sinon)
    $er = ($ep -and @($cmd).Count -gt 0 -and [string]$cmd[0] -ceq 'erase' -and [int]$ep.Per -gt 0)
    if ($er -and $ep.Hard) {
        $hd = $ep.Hard; $i = [int]$hd.Seen; $hd.Seen = $i + 1
        $n0 = [int]$hd.Pre * [int]$hd.Per; $n1 = $n0 + [int]$ep.N * [int]$ep.Per
        $hd.In = $(if ($i -lt $n0) { 'pre' } elseif ($i -ge $n1) { 'post' } else { '' })
        if ($hd.In -ceq 'pre' -and $i -eq 0) { Append-Log ((T "Effacement renforcé des pistes difficiles ({0}) : {1} effacement(s) simple(s) de ces seules pistes, avant l'effacement de toutes les pistes.") -f (Format-TrackList $hd.Keys), "$($hd.Pre)") }
        if ($hd.In -ceq 'post' -and $i -eq $n1) { Append-Log ((T "Effacement renforcé des pistes difficiles ({0}) : {1} effacement(s) haute fréquence de ces seules pistes, après l'effacement de toutes les pistes.") -f (Format-TrackList $hd.Keys), "$($hd.Post)") }
        if ($hd.In) { $er = $false }
    }
    if ($er) {
        $k = [int][math]::Floor([int]$ep.Done / [int]$ep.Per) + 1
        if ([int]$ep.N -gt 1 -and [int]$ep.Done % [int]$ep.Per -eq 0 -and $k -le [int]$ep.N) { Append-Log ($(if ($k -le [int]$ep.Plain) { (T 'Effacement simple : passe {0} sur {1}.') } else { (T 'Effacement haute fréquence : passe {0} sur {1}.') }) -f "$k", "$($ep.N)") }
        $ep.Done = [int]$ep.Done + 1
    }
    Start-Gw $cmd
}

function Start-WriteWarmup([string]$tspec, [bool]$noWarm) {
    if ($null -ne $script:UiMarks) { Add-UiMark (T 'préchauffage et lancement') }
    # Prechauffage du lecteur avant une ecriture lente (fin de Start-ImageWrite, chaine d ecriture prete : onglet Ecriture,
    # Bibliotheque, restauration, reprise apres une calibration) : memes regles que celui de la calibration
    # (CalWarmupMinutes, Get-CalWarmupPlan : duree reduite ou prechauffage saute si le lecteur vient de servir, calibration
    # qui precede comprise ; lectures gw read sans ecriture, echecs toleres). Sans prechauffage (reglage a 0, case
    # « Prechauffer le lecteur » decochee, prechauffage passe pendant la calibration qui precede, lecteur deja actif) :
    # chaine lancee tout de suite. Sinon la chaine d ecriture est mise de cote (WriteWarm.Rest) pendant les lectures, puis
    # reprise telle quelle (Invoke-WriteWarmup) ; libelle et barre de l onglet Ecriture retablis a la fin.
    $script:WriteWarm = $null
    $drv = $cmbDrive.Text
    if ([double]$script:CalWarmupMinutes -le 0) { Invoke-NextChainStep; return }
    if (-not $chkWWarm.Checked) { Append-Log ((T "Préchauffage du lecteur {0} non demandé (case « Préchauffer le lecteur avant l'écriture lente » décochée) : écriture lente tout de suite.") -f "$drv"); Invoke-NextChainStep; return }
    if ($noWarm) { Append-Log ((T "Préchauffage du lecteur {0} passé à votre demande pendant la calibration : écriture lente tout de suite.") -f "$drv"); Invoke-NextChainStep; return }
    $plan = Get-CalWarmupPlan (Get-GwDriveKey (@('read') + (Get-CommonArgs))) ([double]$script:CalWarmupMinutes)
    $actTxt = Format-CalDuration ([math]::Round($plan.Active)); $idleTxt = Format-CalDuration ([math]::Round($plan.Idle))
    if ($plan.Skip) {
        Append-Log ((T "Préchauffage du lecteur {0} sauté : lecteur déjà en activité pendant {1} (dernière commande terminée il y a {2}).") -f "$drv", "$actTxt", "$idleTxt")
        Invoke-NextChainStep; return
    }
    # 12.15 rc2 (D8-j) : duree annoncee « environ » : le prechauffage s arrete avant une lecture qui depasserait la duree
    # de plus d une demi-lecture (Invoke-WriteWarmup), ou plus tot sur demande ; il dure donc rarement la duree exacte
    $durTxt = (T 'environ {0}') -f (Format-CalDuration ([math]::Round($plan.Sec)))
    if ($plan.Reduced) { Append-Log ((T "Préchauffage du lecteur {0} : {1} de lecture sans écriture avant l'écriture lente, pour stabiliser sa température (durée réduite : lecteur déjà en activité pendant {2}, dernière commande terminée il y a {3}).") -f "$drv", "$durTxt", "$actTxt", "$idleTxt") }
    else { Append-Log ((T "Préchauffage du lecteur {0} : {1} de lecture sans écriture avant l'écriture lente, pour stabiliser sa température.") -f "$drv", "$durTxt") }
    if (-not (Test-Path -LiteralPath $script:TempDir)) { [void](New-Item -ItemType Directory -Path $script:TempDir -Force) }
    $scp = Join-Path $script:TempDir 'write-warmup.scp'
    # Options d index et de densite de l ecriture (Get-WriteFormatArgs) : --fake-index et --densel par Get-DriveReadArgs,
    # --hard-sectors et --gen-tg43 ajoutees ici quand l ecriture les utilise (gw read 1.23 les declare, dans les memes
    # groupes exclusifs que gw write : --hard-sectors / --fake-index, --densel / --gen-tg43)
    $ro = @(Get-DriveReadArgs)
    if ($chkWHard.Checked) { $ro += '--hard-sectors' }
    if ($chkWTG43.Checked) { $ro += '--gen-tg43' }
    Hide-WCalVerdict                                      # 12.8 (FIX3) : verdict du controle precedent, non retabli a la fin
    $script:WriteWarm = @{
        Drive = $drv; Rest = @($script:Chain.ToArray()); WarmSec = [double]$plan.Sec; WarmStart = (Get-Date)
        WarmReads = 0; WarmFails = 0; WarmFailRun = 0; WarmDurs = @(); WarmReadStart = $null; WarmSkip = $false; WarmScp = $scp
        WarmArgs = @(@('read') + (Get-CommonArgs) + $ro + @('--revs=3', "--tracks=$tspec", "`"$scp`""))
        LblText = $lblWCal.Text; LblVisible = $lblWCal.Visible; PbVisible = $pbWCal.Visible
    }
    $script:Chain.Clear()
    $pbWCal.Value = 0; $pbWCal.Visible = $true; $lblWCal.Visible = $true
    Invoke-WriteWarmup
}

function Invoke-WriteWarmup {
    # Lecture de prechauffage suivante, ou fin : meme regle que Invoke-CalibWarmup (CalWarmupMinReads lectures au moins,
    # arret a la duree ou avant une lecture qui la depasserait de plus d une demi-lecture), sur demande (bouton « Passer le
    # prechauffage » : apres la lecture en cours) ou apres CalWarmupMaxFails lectures de suite sans aboutir (code non nul,
    # ou code 0 et lecture incomplete : l ecriture commence et signale le defaut s il persiste). Fin : chaine d ecriture
    # mise de cote reprise telle quelle
    $w = $script:WriteWarm
    if (-not $w) { return }
    $failed = $false
    if ($w.WarmReadStart -is [datetime]) {
        $w.WarmDurs += ((Get-Date) - $w.WarmReadStart).TotalSeconds; $w.WarmReadStart = $null
        $code = [int]$script:GwLastCode
        if ($code -ne 0 -or [bool]$script:GwLastIncomplete) {
            $w.WarmFails++; $w.WarmFailRun++
            if ($w.WarmFails -eq 1) { Append-Log ((T "Préchauffage du lecteur {0} : la lecture n'a pas abouti (code {1}) ; sans effet sur l'écriture, le préchauffage continue.") -f "$($w.Drive)", "$code") }
        } else { $w.WarmFailRun = 0 }
        $failed = ([int]$w.WarmFailRun -ge $script:CalWarmupMaxFails)
    }
    if (Test-Path -LiteralPath $w.WarmScp) { Remove-Item -LiteralPath $w.WarmScp -Force -ErrorAction SilentlyContinue }
    $left = $w.WarmSec - ((Get-Date) - $w.WarmStart).TotalSeconds
    $avg = if (@($w.WarmDurs).Count -gt 0) { (@($w.WarmDurs) | Measure-Object -Average).Average } else { 0.0 }
    if ($failed -or ($w.WarmSkip -and $w.WarmReads -ge 1) -or ($w.WarmReads -ge $script:CalWarmupMinReads -and ($left -le 0 -or $left -lt $avg / 2))) {
        $elTxt = Format-CalDuration ([math]::Round(((Get-Date) - $w.WarmStart).TotalSeconds))
        if ($failed) { Append-Log ((T "Préchauffage du lecteur {0} arrêté après {1} lectures de suite sans aboutir (Greaseweazle, lecteur ou disquette absent ?) : l'écriture commence, elle signalera le défaut s'il persiste.") -f "$($w.Drive)", "$($w.WarmFailRun)") }
        elseif ($w.WarmFails -gt 0) { Append-Log ((T "Préchauffage du lecteur {0} terminé : {1} lecture(s) en {2}, dont {3} sans aboutir (sans effet sur l'écriture).") -f "$($w.Drive)", "$($w.WarmReads)", "$elTxt", "$($w.WarmFails)") }
        else { Append-Log ((T "Préchauffage du lecteur {0} terminé : {1} lecture(s) en {2}.") -f "$($w.Drive)", "$($w.WarmReads)", "$elTxt") }
        $script:WriteWarm = $null
        # Libelle et barre de l onglet Ecriture comme avant le prechauffage (ecriture, controle apres ecriture)
        $lblWCal.Text = $w.LblText; $lblWCal.Visible = [bool]$w.LblVisible; $pbWCal.Visible = [bool]$w.PbVisible
        if ($script:Restore -and $script:Restore.Cur -eq 5) { Set-RsStep 5 'run' }      # detail « prechauffage » retire
        $script:Chain.Clear()
        foreach ($s in @($w.Rest)) { $script:Chain.Enqueue($s) }
        Invoke-NextChainStep; return
    }
    $w.WarmReads++; $w.WarmReadStart = Get-Date; $script:GwLastCode = 0; $script:GwLastIncomplete = $false
    Update-WriteWarmupProgress
    $script:Chain.Clear()
    $script:Chain.Enqueue({ Start-Gw ([string[]]$script:WriteWarm.WarmArgs) -Soft })
    $script:Chain.Enqueue({ Invoke-WriteWarmup })
    Invoke-NextChainStep
}

function Update-WriteWarmupProgress {
    # Barre et libelle de l onglet Ecriture pendant le prechauffage d une ecriture lente (minuteur) : duree ecoulee sur la
    # duree prevue, avancement et temps restant en tete (libelle coupe a la largeur de l onglet) ; passe a la demande : fin
    # de la lecture en cours
    $w = $script:WriteWarm
    if (-not $w) { return }
    $g = Get-WarmupLeft $w
    # 12.11 (L11) : ecriture suivie par la barre de l onglet (Start-WriteProgress) : la barre est celle de toute
    # l operation, prechauffage compris (Get-WriteProgPct), et ne recule pas quand l ecriture commence ; le libelle garde
    # l avancement du prechauffage. Restauration : barre du prechauffage seul, comme en 12.10
    $pbWCal.Value = $(if ($script:WriteProg) { Get-WriteProgPct } else { $g.Pct })
    $lblWCal.Text = if ($w.WarmSkip) { (T 'Préchauffage du lecteur {0} passé : fin de la lecture en cours.') -f "$($w.Drive)" }
                    else { (T "Préchauffage avant l'écriture : {2} %, reste environ {3} (lecteur {0}, lecture {1}, sans écriture)") -f "$($w.Drive)", "$($w.WarmReads)", "$($g.Pct)", (Format-CalDuration ([math]::Round($g.Left))) }
}

function Stop-WriteWarmup {
    # Abandon pendant le prechauffage d une ecriture lente (Arreter, gw non lance, erreur d etape, restauration en echec) :
    # chaine d ecriture mise de cote abandonnee, rien n est ecrit ; sans effet hors prechauffage (idempotent)
    if (-not $script:WriteWarm) { return }
    $script:WriteWarm = $null
    $pbWCal.Visible = $false
    $lblWCal.Text = (T 'Préchauffage interrompu : écriture annulée.')
    Append-Log (T 'Écriture annulée : préchauffage du lecteur interrompu.')
}

# --- 12.11 (L11) : barre de l onglet Ecriture pendant une ecriture et son controle --------------------------------------
# Une ecriture lancee par Start-ImageWrite (140 : bouton ECRIRE, Bibliotheque, fin d une calibration ou d une mesure) suit
# une seule barre, qui ne recule pas : prechauffage d une ecriture lente (temps ecoule sur la duree prevue), ecriture
# (effacements et ecritures de la file, ou ecriture rapide : plan de l etape, Get-ProgPlanFrac, 110, d apres les pistes que
# gw annonce et traite), puis passes du controle apres ecriture (relecture de toutes les pistes, reecritures). Chaque etape
# compte pour son poids estime (Get-GwCmdUnits, $script:ProgCost : secondes estimees, proportions seulement ; prechauffage :
# sa duree prevue). Le libelle donne l etape en cours : texte du prechauffage (Update-WriteWarmupProgress), « Ecriture :
# x % » (avancement de l ecriture seule), textes des passes du controle (Invoke-RepNextCmd, 170) ; a la fin, verdict du
# controle, « Ecriture terminee. » ou « Ecriture interrompue : voir le journal. », barre masquee. Restauration exclue :
# onglet verrouille, ligne d avancement et barre d etat propres (Update-RestoreProgress, 300). Affichage seulement : rien
# ici ne lance, n arrete ni ne juge une operation, aucune commande n est modifiee.

function Get-WriteProgUnits($cmds, [bool]$check) {
    # Poids estimes : @{ Write (commandes $cmds) ; Check (relecture de toutes les pistes ecrites par le controle, 3 tours,
    # comme Add-RepReads, 170 ; 0 sans controle) ; Tracks (pistes estimees par commande, pour New-ProgPlan ; -1 quand
    # --tracks les donne) }. Commande gw write dont --tracks ne donne pas c= et h= (champ Pistes vide, ou sans c=) :
    # cylindres de c=, sinon 80, fois les tetes de h=, sinon 2 ; l annonce de gw corrige l estimation (Update-Progress)
    $tr = New-Object System.Collections.Generic.List[int]
    $w = 0.0; $nw = 0
    foreach ($c in @($cmds)) {
        $a = [string[]]@($c)
        $u = Get-GwCmdUnits $a
        $n = -1
        if ($a.Count -gt 0 -and [string]$a[0] -ceq 'write') {
            if ([int]$u.Tracks -le 0) {
                $ts = ''
                foreach ($x in $a) { if ([string]$x -clike '--tracks=*') { $ts = ([string]$x).Substring(9) } }
                $nc = 80; $nh = 2
                if ($ts -match '(?:^|:)c=([\d,\-]+)') { $nc = Get-SpecCount $Matches[1] }
                if ($ts -match '(?:^|:)h=([\d,\-]+)') { $nh = Get-SpecCount $Matches[1] }
                $n = [int][math]::Max(1, $nc * $nh)
                $u = Get-GwCmdUnits $a $n
            }
            $nw += [int]$u.Tracks
        }
        $tr.Add($n)
        $w += [double]$u.Units
    }
    $r = if ($check -and $nw -gt 0) { [double](Get-GwCmdUnits ([string[]]@('read', '--revs=3')) $nw).Units } else { 0.0 }
    return @{ Write = $w; Check = $r; Tracks = $tr.ToArray() }
}

function Get-WriteProgText($pct, [bool]$check) {
    # Libelle de l onglet pendant l ecriture : avancement de l ecriture seule, controle de toutes les pistes annonce ensuite
    if ($check) { return ((T 'Écriture : {0} %, contrôle de toutes les pistes ensuite') -f "$pct") }
    return ((T 'Écriture : {0} %') -f "$pct")
}

function Start-WriteProgress($cmds, [bool]$check) {
    # Start-ImageWrite (140), file construite, avant le lancement de la premiere commande : plan des commandes de l ecriture
    # ($cmds : effacements et ecritures de la file, ou ecriture rapide ; pistes estimees quand --tracks ne les donne pas),
    # etat de l operation, libelle et barre a zero. $check : controle de toutes les pistes ensuite (Get-WriteCheckPlan, sans
    # raison qui l empeche). Restauration : rien, l onglet garde l affichage de la 12.10
    $script:WriteProg = $null
    if ($script:Restore) { return }
    $u = Get-WriteProgUnits $cmds $check
    New-ProgPlan $cmds $u.Tracks
    $t = Get-WriteProgText 0 $check
    $script:WriteProg = @{ Check = $check; Warm = 0.0; Write = [math]::Max(1.0, [double]$u.Write); CheckEst = [double]$u.Check
                           Done = 0.0; Pass = 0.0; Seg = 'write'; F = 0.0; Max = 0; Text = $t }
    $lblWCal.Text = $t; $lblWCal.Visible = $true
    $pbWCal.Value = 0; $pbWCal.Visible = $true
}

function Step-WriteProgress($cmds) {
    # Start-RepPending (170) : passe du controle (relecture de toutes les pistes, puis chaque passe de reecriture) : plan de
    # ses commandes ($cmds, file de la passe, non modifiee) ; poids des etapes faites gardes. Une passe de reecriture,
    # imprevisible, allonge l operation : la barre attend sur place
    $wp = $script:WriteProg
    if (-not $wp) { return }
    if ($wp.Seg -eq 'check') { $wp.Done = [double]$wp.Done + [double]$wp.Pass }
    $u = Get-WriteProgUnits $cmds $false
    $wp.Seg = 'check'; $wp.Pass = [math]::Max(1.0, [double]$u.Write)
    New-ProgPlan $cmds $u.Tracks
}

function Get-WriteProgPct {
    # Valeur de la barre, de 0 a 99 tant que l operation tourne, jamais decroissante (Max) : (poids des etapes faites +
    # fraction de l etape en cours x son poids) / poids de toutes les etapes. Prechauffage (WriteWarm) : temps ecoule sur la
    # duree prevue (Get-WarmupLeft, 270), ecriture et controle a venir ; ecriture : fraction du plan (Get-ProgPlanFrac, 0
    # tant qu aucune commande n est recue), controle estime a venir ; passe du controle : fraction de son plan. Une etape
    # plus longue que prevu fait attendre la barre sur place
    $wp = $script:WriteProg
    if (-not $wp) { return 0 }
    $ww = $script:WriteWarm
    if ($ww) {
        if ($wp.Seg -ne 'warm') { $wp.Seg = 'warm'; $wp.Warm = [math]::Max(1.0, [double]$ww.WarmSec) }
        $f = [double](Get-WarmupLeft $ww).Pct / 100.0
        $a = 0.0; $cur = [double]$wp.Warm; $rest = [double]$wp.Write + [double]$wp.CheckEst
    } else {
        if ($wp.Seg -eq 'warm') { $wp.Seg = 'write' }
        $pf = Get-ProgPlanFrac
        $f = if ($null -ne $pf) { [double]$pf } else { 0.0 }
        if ($wp.Seg -eq 'check') { $a = [double]$wp.Warm + [double]$wp.Write + [double]$wp.Done; $cur = [double]$wp.Pass; $rest = 0.0 }
        else { $wp.F = $f; $a = [double]$wp.Warm; $cur = [double]$wp.Write; $rest = [double]$wp.CheckEst }
    }
    $den = $a + $cur + $rest
    $v = if ($den -gt 0) { [int][math]::Floor(100.0 * ($a + $f * $cur) / $den) } else { 0 }
    $v = [math]::Max(0, [math]::Min(99, $v))
    if ($v -lt [int]$wp.Max) { $v = [int]$wp.Max } else { $wp.Max = $v }
    return $v
}

function Update-WriteProgress {
    # Minuteur principal (600), apres le prechauffage : valeur de la barre et libelle de l ecriture ; fin de l operation
    # (plus de gw, d etape en attente ni de controle) : Complete-WriteProgress. Pendant le prechauffage, barre et libelle
    # viennent d Update-WriteWarmupProgress ; pendant le controle, le libelle est celui de sa passe (Invoke-RepNextCmd)
    $wp = $script:WriteProg
    if (-not $wp -or $script:WriteWarm) { return }
    # 12.15 rc4 : commande qui va etre relancee (GwPortRetry, 110 : effacement qui ne repondait plus ; etape 12p : port perdu
    # aussi), derniere commande comprise : pas fini
    if (-not ($script:GwProc -or $script:Chain.Count -gt 0 -or $script:Rep -or $script:GwPortRetry)) { Complete-WriteProgress; return }
    # 12.11 (L11) : libelle pris par une autre etape avant la fin de gw (Arreter : Stop-WriteWarmup, Stop-WriteCheck ; gw
    # tue mais pas encore fini) : ni barre ni libelle de l ecriture, la fin le garde (Get-WriteProgEnd)
    if ($wp.Seg -ne 'check' -and [string]$lblWCal.Text -cne [string]$wp.Text) { return }
    $v = Get-WriteProgPct
    if ($pbWCal.Value -ne $v) { $pbWCal.Value = $v }
    if ($wp.Seg -ne 'write') { return }
    $t = Get-WriteProgText ([int][math]::Floor(100.0 * [double]$wp.F)) ([bool]$wp.Check)
    $wp.Text = $t
    if ([string]$lblWCal.Text -cne $t) { $lblWCal.Text = $t }
}

function Get-WriteProgEnd($wp) {
    # Fin de l operation : texte du libelle, ou $null quand une autre etape l a pris (verdict du controle, prechauffage
    # interrompu, controle sans piste a relire), qui est garde. Ecriture terminee : commandes prevues toutes finies (plan de
    # l ecriture entier, Get-ProgPlanFrac) et la derniere sans echec (ProgFailed : code non nul, gw non lance ;
    # GwLastIncomplete : code 0 mais operation incomplete, 600) ; sinon interrompue (erreur, arret, gw introuvable)
    # 12.12 rc9 : issue notee (WriteProgEndOk : ecriture terminee), lue par Complete-WriteProgress pour la page « Ecrire »
    # Etape 12p : WriteProgWrote : commandes d ecriture de l image toutes finies sans echec, quoi qu il arrive ensuite (controle
    # commence, ou libelle pris par une autre etape)
    $script:WriteProgEndOk = $false; $script:WriteProgWrote = $false
    if (-not $wp) { return $null }
    if ($wp.Seg -eq 'check') { $script:WriteProgWrote = $true }
    else {
        $pf = Get-ProgPlanFrac
        $script:WriteProgWrote = ($null -ne $pf -and [double]$pf -ge 1.0 - 1e-9 -and -not $script:ProgFailed -and -not $script:GwLastIncomplete)
    }
    if ([string]$lblWCal.Text -cne [string]$wp.Text) { return $null }
    if (-not $script:WriteProgWrote) { return (T 'Écriture interrompue : voir le journal.') }
    $script:WriteProgEndOk = $true
    return (T 'Écriture terminée.')
}

function Complete-WriteProgress {
    # Fin de l operation (Update-WriteProgress) : libelle de fin (Get-WriteProgEnd), barre masquee, plan de l ecriture retire
    $wp = $script:WriteProg; $script:WriteProg = $null
    if (-not $wp) { return }
    $t = Get-WriteProgEnd $wp
    # 12.12 rc9 : issue gardee pour l ecran de fin de la page « Ecrire » (Get-WrResult, 147 : ecriture sans controle)
    # Etape 12p : Wrote, ecriture finie (Get-WriteProgEnd) ; Seg, phase en cours a la fin ; Ver, bilan de verification de gw (110)
    $script:WriteProgLast = @{ Text = [string]$t; Ok = [bool]$script:WriteProgEndOk; Check = [bool]$wp.Check; Wrote = [bool]$script:WriteProgWrote; Seg = [string]$wp.Seg; Ver = [string]$wp.Ver }
    if ($t) { $lblWCal.Text = $t; $lblWCal.Visible = $true }
    $pbWCal.Visible = $false
    if (-not $script:Cal) { $script:ProgPlan = $null }
}
