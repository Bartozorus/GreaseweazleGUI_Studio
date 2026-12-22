# ============================== FONCTIONS : ASSISTANT D ALIGNEMENT DU LECTEUR (12.14) ==============================
# 12.14 : page « Assistant d alignement » (532), rubrique « Lecteurs ». Besoin : un lecteur demonte puis remonte dont le
# capteur de piste 0 a ete deplace ; regler ce capteur d abord, l alignement des tetes ensuite, en regardant l ecran.
# Ce que l application peut constater (firmware et hote gw, gw 1.23) :
#  - le firmware ne cherche le capteur de piste 0 qu au premier deplacement apres une mise sous tension, un « gw reset »
#    ou un changement de type de bus : il recule d un pas a la fois (256 au plus) jusqu a ce que la broche 26 (TRK0) soit
#    active ; ce cran devient le cylindre 0 (sinon « Track 0 not found »), puis il compte les pas. Pour interroger le
#    capteur : s eloigner (gw seek N), gw reset, puis lire ;
#  - l hote gw verifie la broche 26 apres chaque deplacement (« Track0 signal absent after seek to cylinder 0 »,
#    « Track0 signal asserted after seek to cylinder N ») ;
#  - le cylindre reellement sous la tete se lit dans les en-tetes de secteurs d une disquette de reference au format
#    standard ([ScpStats]::SectorIds, 030 : AmigaDOS ou IBM MFM).
# Ce qu elle ne voit pas : la marge du capteur a l interieur d un pas (aucune mesure analogique). Les textes le disent.
# Parties : fonctions sans interface (verdicts, plan, commandes : tests\logic-alignement-assistant.ps1), moteur (chaine
# d etapes $script:Chain, comme Start-AlignCycle, 190), affichage (page de 532). Etat : $script:AlAssist (040).

# --- Fonctions sans interface ----------------------------------------------------------------------------------------
function Format-AlignOffset($off) {
    # Ecart signe en cylindres : « 0 », « +1 », « −1 » (signe moins typographique) ; inconnu : tiret
    if ($null -eq $off) { return [string][char]0x2013 }
    $o = [int]$off
    if ($o -gt 0) { return "+$o" }
    if ($o -lt 0) { return ([string][char]0x2212 + [string](0 - $o)) }
    return '0'
}

function Get-AlignTrackId($ids, [int]$cyl, [int]$head) {
    # En-tetes de secteurs d un tour ([ScpStats]::SectorIds : quadruplets a plat genre, cylindre, tete, secteur) ->
    # cylindre reellement sous la tete. N : en-tetes reconnus ; Cyl : cylindre majoritaire, $null sans au moins AlignIdMin
    # en-tetes d accord ou si leur part est sous AlignIdShare ; Offset : cylindre lu - cylindre demande ; Kind (1 AmigaDOS,
    # 2 IBM) et Head : ceux des en-tetes du cylindre majoritaire ; Share : part de ce cylindre parmi les en-tetes
    $r = @{ N = 0; Kind = 0; Cyl = $null; Head = $null; Offset = $null; Share = 0.0 }
    if ($null -eq $ids) { return $r }
    $a = @($ids)
    $n = [int][math]::Floor($a.Count / 4)
    if ($n -le 0) { return $r }
    $r.N = $n
    $byCyl = @{}
    for ($i = 0; $i -lt $n; $i++) { $c = [int]$a[4 * $i + 1]; if ($byCyl.ContainsKey($c)) { $byCyl[$c]++ } else { $byCyl[$c] = 1 } }
    $best = $null; $bestN = 0
    foreach ($k in @($byCyl.Keys | Sort-Object)) { if ([int]$byCyl[$k] -gt $bestN) { $bestN = [int]$byCyl[$k]; $best = [int]$k } }
    $r.Share = [double]$bestN / $n
    $k1 = 0; $h1 = 0
    for ($i = 0; $i -lt $n; $i++) {
        if ([int]$a[4 * $i + 1] -ne $best) { continue }
        if ([int]$a[4 * $i] -eq 1) { $k1++ }
        if ([int]$a[4 * $i + 2] -eq 1) { $h1++ }
    }
    $r.Kind = $(if ($k1 * 2 -ge $bestN) { 1 } else { 2 })
    if ($bestN -lt [int]$script:AlignIdMin -or $r.Share -lt [double]$script:AlignIdShare) { return $r }
    $r.Cyl = [int]$best; $r.Offset = [int]$best - $cyl
    $r.Head = $(if ($h1 * 2 -gt $bestN) { 1 } else { 0 })
    return $r
}

function Get-AlignOffsetAdvice([int]$off) {
    # Conseil d un ecart non nul, dit par le sens de deplacement de la tete (jamais « avant / arriere » du lecteur).
    # Ecart positif : la tete s arrete sur un cylindre trop interieur, le capteur se declenche trop tot pendant le recul
    # vers la piste 0 ; negatif : trop tard, la tete depasse la piste 0
    $n = [math]::Abs($off)
    if ($off -gt 0) { return ((T "Le capteur se déclenche trop tôt : la tête s'arrête {0} cylindre(s) avant la piste 0. Déplacez le capteur dans le sens où la tête s'éloigne du centre de la disquette (vers la piste 0), puis contrôlez de nouveau.") -f "$n") }
    if ($off -lt 0) { return ((T "Le capteur se déclenche trop tard : la tête dépasse la piste 0 de {0} cylindre(s). Déplacez le capteur dans le sens où la tête se rapproche du centre de la disquette, puis contrôlez de nouveau.") -f "$n") }
    return ''
}

function Get-AlignHomeVerdict($rows) {
    # Verdict d un retour au capteur. $rows : une ligne par piste lue, @{ Cyl (demande) ; Head ; Id (Get-AlignTrackId) }.
    # State : ok (ecart 0 sur toutes les pistes qui portent des en-tetes, deux au moins), offset (meme ecart non nul
    # partout), mixed (ecarts differents), noid (aucun en-tete reconnu), few (une seule piste exploitable). Read : pistes
    # exploitables ; Blank : pistes sans en-tete non expliquees (avec un ecart negatif, les cylindres demandes qui tombent
    # avant la piste 0 n ont rien a lire : admis). Level : ok, warn, bad (couleur du bandeau) ; Big : ecart en grand
    $v = @{ State = 'noid'; Offset = $null; Text = ''; Advice = ''; Level = 'warn'; Big = '?'; Read = 0; Blank = 0 }
    $all = @($rows | Where-Object { $_ })
    $use = @($all | Where-Object { $_.Id -and $null -ne $_.Id.Cyl })
    $v.Read = $use.Count
    if ($use.Count -eq 0) {
        $v.Text = (T 'Aucun en-tête de secteur reconnu')
        $v.Advice = (T "Aucune des pistes lues ne porte d'en-tête AmigaDOS ou PC lisible. Vérifiez qu'une disquette de référence au format standard est insérée. Si elle l'est, la tête est peut-être loin de la piste 0, ou l'alignement des têtes est à reprendre (étape 2).")
        return $v
    }
    $offs = @($use | ForEach-Object { [int]$_.Id.Offset } | Sort-Object -Unique)
    if ($offs.Count -gt 1) {
        $v.State = 'mixed'
        $v.Text = (T 'Résultat incohérent : écarts différents selon les pistes')
        $v.Advice = ((T "Les pistes lues ne donnent pas le même écart ({0}). La disquette n'est peut-être pas au format standard sur toutes ses pistes, ou le lecteur perd des pas : essayez une autre disquette de référence.") -f (@($offs | ForEach-Object { Format-AlignOffset $_ }) -join ', '))
        return $v
    }
    $off = [int]$offs[0]
    $v.Offset = $off
    $v.Blank = @($all | Where-Object { -not ($_.Id -and $null -ne $_.Id.Cyl) -and ([int]$_.Cyl + $off) -ge 0 }).Count
    if ($use.Count -lt 2) {
        $one = $use[0]
        $v.State = 'few'; $v.Big = (Format-AlignOffset $off)
        $v.Text = (T 'Une seule piste lue : résultat à confirmer')
        $v.Advice = ((T "Seul le cylindre demandé {0} porte des en-têtes : ceux du cylindre {1} (écart {2}). Relancez le contrôle, ou essayez une autre disquette de référence.") -f "$([int]$one.Cyl)", "$([int]$one.Id.Cyl)", (Format-AlignOffset $off))
        if ($off -ne 0) { $v.Advice += ' ' + (T "Si l'écart se confirme :") + ' ' + (Get-AlignOffsetAdvice $off) }
        return $v
    }
    $v.Big = (Format-AlignOffset $off)
    if ($off -eq 0) {
        $v.State = 'ok'; $v.Level = 'ok'
        $v.Text = (T 'Capteur correct : retour au cylindre 0')
        $v.Advice = ((T "Le cylindre lu est le cylindre demandé sur {0} piste(s). Le capteur est dans le bon pas : centrez-le dans sa marge (méthode pour centrer le capteur), puis testez la répétabilité.") -f "$($use.Count)")
    } else {
        $v.State = 'offset'; $v.Level = 'bad'
        $n = [math]::Abs($off)
        $v.Text = $(if ($off -gt 0) { ((T 'Capteur décalé de {0} cylindre(s) : tête trop près du centre') -f "$n") } else { ((T 'Capteur décalé de {0} cylindre(s) : tête au-delà de la piste 0') -f "$n") })
        $v.Advice = (Get-AlignOffsetAdvice $off)
    }
    if ($v.Blank -gt 0) { $v.Advice += ' ' + ((T '{0} piste(s) lue(s) sans en-tête reconnu.') -f "$($v.Blank)") }
    return $v
}

function Get-AlignGwFault([string[]]$lines, [int]$code) {
    # Echec d une commande gw de l assistant, d apres ses lignes et son code retour : $null (aucun), ou @{ Kind ; Cyl ;
    # Text }. Kind : notrk0 (« Track 0 not found » : le firmware n a pas trouve le capteur), trk0absent / trk0asserted
    # (controle de la broche 26 par l hote apres un deplacement, Cyl = cylindre du message), other (code non nul, ou ligne
    # « Command Failed » / « FATAL ERROR » avec le code 0 ; Text = derniere ligne utile de gw). Les textes connus sont
    # reconnus quel que soit le code retour
    $last = ''; $fail = ''
    foreach ($l in @($lines)) {
        $t = ([string]$l).Trim()
        if (-not $t) { continue }
        if ($t -match 'Track 0 not found') { return @{ Kind = 'notrk0'; Cyl = $null; Text = $t } }
        if ($t -match 'Track0 signal absent after seek to cylinder (\d+)') { return @{ Kind = 'trk0absent'; Cyl = [int]$Matches[1]; Text = $t } }
        if ($t -match 'Track0 signal asserted after seek to cylinder (\d+)') { return @{ Kind = 'trk0asserted'; Cyl = [int]$Matches[1]; Text = $t } }
        if ($t -match 'FATAL ERROR') { $fail = $t; continue }
        if ($t -match 'Command Failed') { $fail = $t }
        $last = $t
    }
    if ($code -eq 0 -and -not $fail) { return $null }
    if (-not $last) { $last = $fail }
    return @{ Kind = 'other'; Cyl = $null; Text = $last }
}

function Get-AlignFaultVerdict($fault) {
    # Diagnostic d un echec de gw (Get-AlignGwFault) pour le bandeau : toujours rouge
    $v = @{ State = 'fault'; Offset = $null; Text = ''; Advice = ''; Level = 'bad'; Big = '!'; Read = 0; Blank = 0 }
    switch ([string]$fault.Kind) {
        'notrk0' {
            $v.Text = (T 'Capteur de piste 0 introuvable')
            # Relecture 12.14 : gw rend la meme erreur quand aucun lecteur ne repond (Complete-DriveProbe, 110, y lit un
            # lecteur absent) : le conseil fait d abord verifier que la tete se deplace, avant de toucher au capteur
            $v.Advice = (T "Le capteur de piste 0 ne se déclenche pas : il est trop loin dans le sens où la tête s'éloigne du centre, débranché ou en panne. gw répond de même sans lecteur relié et alimenté : vérifiez d'abord que la tête se déplace (claquement en fin de course attendu). Si oui, déplacez le capteur dans le sens où la tête se rapproche du centre de la disquette.")
        }
        'trk0absent' {
            $v.Text = ((T 'Signal de piste 0 absent au cylindre {0}') -f "$([int]$fault.Cyl)")
            $v.Advice = (T "gw a ramené la tête jusqu'au capteur, mais le signal de piste 0 n'est plus actif une fois la tête arrêtée : le capteur est en limite de déclenchement. Déplacez-le très légèrement (méthode pour centrer le capteur), puis contrôlez de nouveau.")
        }
        'trk0asserted' {
            $v.Text = ((T 'Signal de piste 0 actif au cylindre {0}') -f "$([int]$fault.Cyl)")
            # Relecture 12.14 : a AlignTrk0Far cylindres ou plus (cylindre de depart d un controle), la tete etait deja dans
            # la zone ou le capteur est actif quand gw a pris sa position pour la piste 0 (le firmware ne recule pas si le
            # signal est deja actif) : le capteur se declenche bien trop tot, meme sens de correction qu un ecart positif,
            # ou le signal est bloque. Plus pres, le sens n est pas connu (limite de declenchement, ou tete partie d au-dela
            # de la piste 0) : conseil sans sens
            if ([int]$fault.Cyl -ge [int]$script:AlignTrk0Far) { $v.Advice = ((T "Le signal de piste 0 est encore actif à {0} cylindres de la position que gw prend pour la piste 0 : le capteur se déclenche beaucoup trop tôt, ou le signal reste bloqué à l'état actif (capteur, câblage). Déplacez le capteur dans le sens où la tête s'éloigne du centre de la disquette (vers la piste 0), puis contrôlez de nouveau.") -f "$([int]$fault.Cyl)") }
            else { $v.Advice = (T "Le signal de piste 0 est resté actif alors que la tête a quitté le cylindre 0 : capteur en limite de déclenchement, ou signal bloqué à l'état actif (capteur, câblage). Déplacez très légèrement le capteur, puis contrôlez de nouveau.") }
        }
        default {
            $v.Text = (T 'gw a échoué')
            $v.Advice = ((T 'Dernière ligne de gw : {0}') -f "$([string]$fault.Text)") + ' ' + (T 'Voir le journal.')
        }
    }
    return $v
}

function Get-AlignAssistPlan([string]$mode, [int]$pass = 1) {
    # Plan d un cycle : cylindre de depart (la tete s eloigne du capteur), gw reset (le firmware oublie sa position et
    # cherche le capteur au deplacement suivant), pistes lues. home : controle du capteur ; repeat : test de
    # repetabilite, passe 1 a AlignRepeatN, departs successifs AlignRepeatDeparts ; final : controle final, deux tetes,
    # du bord au centre. Mode inconnu : $null
    switch ($mode) {
        'home' { return @{ Mode = 'home'; Pass = 1; Depart = [int]$script:AlignHomeDepart; Cyls = @($script:AlignHomeCyls); Heads = @(0); Revs = 1; Reset = $true } }
        'repeat' {
            $d = @($script:AlignRepeatDeparts)
            $p = [math]::Max(1, [math]::Min([int]$script:AlignRepeatN, $pass))
            return @{ Mode = 'repeat'; Pass = $p; Depart = [int]$d[($p - 1) % $d.Count]; Cyls = @(0, 1); Heads = @(0); Revs = 1; Reset = $true }
        }
        'final' { return @{ Mode = 'final'; Pass = 1; Depart = [int]$script:AlignHomeDepart; Cyls = @($script:AlignFinalCyls); Heads = @(0, 1); Revs = 2; Reset = $true } }
    }
    return $null
}

function Get-AlignAssistCmds($plan, [string[]]$common, [string]$scp) {
    # Commandes gw d un cycle, dans l ordre : seek (depart), reset, read (lecture brute vers le SCP, comme la mesure de
    # qualite). $common : arguments communs (Get-CommonArgs, 110 : --drive, --device eventuel) ; gw reset n accepte que
    # --device. Jamais --force : le controle de la broche 26 par l hote fait partie du diagnostic
    $c = @($common | Where-Object { $_ })
    $dev = @($c | Where-Object { $_ -like '--device=*' })
    $cmds = New-Object System.Collections.Generic.List[object]
    $cmds.Add([string[]](@('seek') + $c + @("$([int]$plan.Depart)")))
    if ($plan.Reset) { $cmds.Add([string[]](@('reset') + $dev)) }
    $h = @($plan.Heads | Sort-Object -Unique)
    $hspec = $(if ($h.Count -gt 1) { "$($h[0])-$($h[$h.Count - 1])" } else { "$($h[0])" })
    $cmds.Add([string[]](@('read') + $c + @("--revs=$([int]$plan.Revs)", "--tracks=c=$(@($plan.Cyls) -join ','):h=$hspec", "`"$scp`"")))
    return $cmds.ToArray()
}

function New-AlignAssistPass($plan, $rows, $fault) {
    # Bilan d un retour du test de repetabilite : ecart du retour (verdict ok, offset ou few), $null si la lecture n est
    # pas concluante ; echec de gw garde tel quel. Cyl0, N0 : cylindre lu et en-tetes au cylindre demande 0
    $p = @{ Pass = [int]$plan.Pass; Depart = [int]$plan.Depart; State = 'fault'; Offset = $null; Fault = $fault; Cyl0 = $null; N0 = 0 }
    if ($fault) { return $p }
    $v = Get-AlignHomeVerdict $rows
    $p.State = [string]$v.State
    if (@('ok', 'offset', 'few') -contains $p.State) { $p.Offset = $v.Offset }
    $r0 = @($rows | Where-Object { $_ -and [int]$_.Cyl -eq 0 })
    if ($r0.Count -gt 0 -and $r0[0].Id) { $p.Cyl0 = $r0[0].Id.Cyl; $p.N0 = [int]$r0[0].Id.N }
    return $p
}

function Get-AlignRepeatVerdict($passes) {
    # Verdict du test de repetabilite. State : stable (tous les retours a l ecart 0, AlignRepeatN retours), unstable
    # (ecarts differents d un retour a l autre : capteur en limite de declenchement), offset (meme ecart non nul a chaque
    # retour), fail (echec de gw, lecture non concluante, test incomplet). Big : retours a l ecart 0 sur le total
    $v = @{ State = 'fail'; Offset = $null; Text = ''; Advice = ''; Level = 'warn'; Big = '?'; Read = 0; Blank = 0 }
    $all = @($passes | Where-Object { $_ })
    $want = [int]$script:AlignRepeatN
    $bad = @($all | Where-Object { $_.Fault })
    if ($bad.Count -gt 0) {
        $f = Get-AlignFaultVerdict $bad[0].Fault
        $v.Level = 'bad'; $v.Big = '!'
        $v.Text = [string]$f.Text
        $v.Advice = ((T 'Retour {0} sur {1} (départ du cylindre {2}) : test interrompu.') -f "$([int]$bad[0].Pass)", "$want", "$([int]$bad[0].Depart)") + ' ' + [string]$f.Advice
        return $v
    }
    $use = @($all | Where-Object { $null -ne $_.Offset })
    $v.Read = $use.Count
    $zero = @($use | Where-Object { [int]$_.Offset -eq 0 }).Count
    $v.Big = "$zero/$want"
    $offs = @($use | ForEach-Object { [int]$_.Offset } | Sort-Object -Unique)
    if ($offs.Count -gt 1) {
        $v.State = 'unstable'; $v.Level = 'bad'
        $v.Text = (T 'Capteur instable : le retour change d''une fois à l''autre')
        $v.Advice = ((T "Écarts relevés : {0}. Le capteur est en limite de déclenchement : recentrez-le (méthode pour centrer le capteur), puis refaites le test.") -f (@($use | ForEach-Object { Format-AlignOffset $_.Offset }) -join ' '))
        return $v
    }
    if ($use.Count -eq 0) {
        $v.Text = (T 'Test de répétabilité non concluant')
        $v.Advice = (T "Aucun retour n'a donné de lecture exploitable. Vérifiez la disquette de référence, puis contrôlez le capteur avant de refaire le test.")
        return $v
    }
    if ($use.Count -lt $all.Count -or $all.Count -lt $want) {
        $v.Offset = [int]$offs[0]
        $v.Text = (T 'Test de répétabilité non concluant')
        $v.Advice = ((T '{0} retour(s) exploitable(s) sur {1} attendus, tous à l''écart {2}. Refaites le test.') -f "$($use.Count)", "$want", (Format-AlignOffset $offs[0]))
        return $v
    }
    $v.Offset = [int]$offs[0]
    if ($v.Offset -eq 0) {
        $v.State = 'stable'; $v.Level = 'ok'
        $v.Text = ((T 'Capteur répétable : {0} retours sur {0} au cylindre 0') -f "$want")
        $v.Advice = (T "La tête revient au cylindre 0 depuis tous les cylindres de départ. Passez au contrôle final (étape 3).")
    } else {
        $v.State = 'offset'; $v.Level = 'bad'
        $v.Text = ((T 'Capteur décalé à chaque retour : {0} cylindre(s)') -f (Format-AlignOffset $v.Offset))
        $v.Advice = (Get-AlignOffsetAdvice $v.Offset)
    }
    return $v
}

function Get-AlignFinalVerdict($rows) {
    # Verdict du controle final : capteur d abord (Get-AlignHomeVerdict sur toutes les pistes lues : decale, incoherent
    # ou illisible, verdict rendu tel quel) ; capteur correct : toutes les pistes des deux tetes lues sur le cylindre
    # demande (ok), ou certaines sans en-tete (partial). Le controle dit sur quel cylindre la tete se trouve, pas la
    # marge de lecture. Relecture 12.14 : en-tetes de l autre tete que la tete demandee (head) : la piste n a pas ete lue
    # par la tete annoncee (selection de tete du lecteur), ou la disquette n est pas au format standard sur ses deux
    # faces ; le verdict ne dit alors pas « tetes 0 et 1 lues »
    $h = Get-AlignHomeVerdict $rows
    if ([string]$h.State -ne 'ok') { return $h }
    $all = @($rows | Where-Object { $_ })
    $wrong = @($all | Where-Object { $_.Id -and $null -ne $_.Id.Cyl -and $null -ne $_.Id.Head -and [int]$_.Id.Head -ne [int]$_.Head })
    if ($wrong.Count -gt 0) {
        $h.State = 'head'; $h.Level = 'warn'; $h.Big = "$($all.Count - $wrong.Count)/$($all.Count)"
        $h.Text = ((T "Capteur correct, mais {0} piste(s) aux en-têtes de l'autre tête") -f "$($wrong.Count)")
        $h.Advice = ((T "Pistes dont les en-têtes portent le numéro de l'autre tête : {0}. Le lecteur n'a peut-être lu qu'une seule tête (sélection de tête, nappe), ou la disquette n'est pas au format standard sur ses deux faces : essayez une autre disquette de référence.") -f (@($wrong | ForEach-Object { "$([int]$_.Cyl).$([int]$_.Head)" }) -join ', '))
        return $h
    }
    $blank = @($all | Where-Object { -not ($_.Id -and $null -ne $_.Id.Cyl) })
    if ($blank.Count -eq 0) {
        $h.Big = 'OK'
        $h.Text = (T 'Capteur correct, têtes 0 et 1 lues sur les bons cylindres')
        $h.Advice = ((T "Les {0} pistes contrôlées, du bord au centre, portent les en-têtes du cylindre demandé. Ce contrôle dit sur quel cylindre la tête se trouve, pas la marge de lecture : pour juger la qualité de lecture, mesurez plusieurs disquettes du commerce dans « Qualité & alignement ».") -f "$($all.Count)")
        return $h
    }
    $h.State = 'partial'; $h.Level = 'warn'; $h.Big = "$($all.Count - $blank.Count)/$($all.Count)"
    $h.Text = ((T 'Capteur correct, mais {0} piste(s) sans en-tête reconnu') -f "$($blank.Count)")
    $h.Advice = ((T "Pistes sans en-tête reconnu : {0}. Essayez une autre disquette de référence ; si les mêmes pistes restent illisibles, reprenez l'alignement des têtes (étape 2).") -f (@($blank | ForEach-Object { "$([int]$_.Cyl).$([int]$_.Head)" }) -join ', '))
    return $h
}

function Get-AlignAssistResult([string]$mode, $plan, $rows, $fault, $passes, [int]$cycle) {
    # Resultat d un cycle, pret a afficher (Show-AlignAssistResult) : verdict du mode (Level, Big, Text, Advice, State,
    # Offset), lignes du tableau (Rows par piste ; Passes par retour pour le test de repetabilite), compteur et heure.
    # Done : le controle est fini (repetabilite : dernier retour ou echec ; sinon chaque cycle est un resultat entier)
    $r = @{ Mode = $mode; State = ''; Level = 'none'; Big = ''; Text = ''; Advice = ''; Offset = $null; Rows = @($rows | Where-Object { $_ })
            Passes = @($passes | Where-Object { $_ }); Fault = $fault; Cycle = $cycle; Pass = 0; Total = 0; Depart = 0; At = (Get-Date); Done = $true }
    if ($plan) { $r.Pass = [int]$plan.Pass; $r.Depart = [int]$plan.Depart }
    $v = $null
    if ($mode -eq 'repeat') {
        $r.Total = [int]$script:AlignRepeatN
        $last = if ($r.Passes.Count -gt 0) { $r.Passes[$r.Passes.Count - 1] } else { $null }
        if ($fault -or $r.Passes.Count -ge $r.Total -or -not $last) { $v = Get-AlignRepeatVerdict $r.Passes }
        else {
            $r.Done = $false; $r.State = 'run'; $r.Big = "$($r.Passes.Count)/$($r.Total)"
            $r.Text = ((T 'Test de répétabilité : retour {0} sur {1}') -f "$($r.Passes.Count)", "$($r.Total)")
            $what = if ($null -ne $last.Offset) { ((T 'écart {0}') -f (Format-AlignOffset $last.Offset)) } else { (T 'lecture non concluante') }
            $r.Advice = ((T 'Dernier retour (départ du cylindre {0}) : {1}.') -f "$([int]$last.Depart)", "$what")
            return $r
        }
    }
    elseif ($fault) { $v = Get-AlignFaultVerdict $fault }
    elseif ($mode -eq 'final') { $v = Get-AlignFinalVerdict $r.Rows }
    else { $v = Get-AlignHomeVerdict $r.Rows }
    $r.State = [string]$v.State; $r.Level = [string]$v.Level; $r.Big = [string]$v.Big; $r.Text = [string]$v.Text; $r.Advice = [string]$v.Advice; $r.Offset = $v.Offset
    return $r
}

function Get-AlignAssistTable($res) {
    # Lignes du tableau d un resultat : @{ C = six textes ; Level = ok | bad | warn | '' }. Par piste : cylindre demande,
    # tete, cylindre lu, en-tetes (nombre et format), ecart, jitter (controle final, double densite). Par retour (test de
    # repetabilite) : retour, cylindre de depart, cylindre lu au cylindre demande 0, en-tetes, ecart du retour
    $out = New-Object System.Collections.Generic.List[object]
    if (-not $res) { return $out.ToArray() }
    $dash = [string][char]0x2013
    if ([string]$res.Mode -eq 'repeat') {
        foreach ($p in @($res.Passes)) {
            $lv = if ($p.Fault) { 'bad' } elseif ($null -eq $p.Offset) { 'warn' } elseif ([int]$p.Offset -eq 0) { 'ok' } else { 'bad' }
            $c2 = if ($null -ne $p.Cyl0) { "$([int]$p.Cyl0)" } else { $dash }
            $c4 = if ($p.Fault) { (T 'échec de gw') } else { (Format-AlignOffset $p.Offset) }
            $out.Add(@{ C = @("$([int]$p.Pass)", "$([int]$p.Depart)", $c2, "$([int]$p.N0)", $c4, ''); Level = $lv })
        }
        return $out.ToArray()
    }
    foreach ($w in @($res.Rows)) {
        $id = $w.Id
        $has = ($id -and $null -ne $id.Cyl)
        $lv = if (-not $has) { 'warn' } elseif ([int]$id.Offset -eq 0) { 'ok' } else { 'bad' }
        # Relecture 12.14 : controle final, en-tetes de l autre tete (Get-AlignFinalVerdict, etat head) : ligne a verifier
        if ($lv -eq 'ok' -and [string]$res.Mode -eq 'final' -and $null -ne $id.Head -and [int]$id.Head -ne [int]$w.Head) { $lv = 'warn' }
        $c2 = if ($has) { "$([int]$id.Cyl)" } elseif ($id -and [int]$id.N -gt 0) { '?' } else { $dash }
        $c3 = if ($id -and [int]$id.N -gt 0) { "$([int]$id.N) " + $(if ([int]$id.Kind -eq 2) { 'PC' } else { 'AmigaDOS' }) } else { '0' }
        $c4 = if ($has) { (Format-AlignOffset $id.Offset) } else { $dash }
        $c5 = if ($null -ne $w.Jitter) { "$([int][math]::Round([double]$w.Jitter))" } else { '' }
        $out.Add(@{ C = @("$([int]$w.Cyl)", "$([int]$w.Head)", $c2, $c3, $c4, $c5); Level = $lv })
    }
    return $out.ToArray()
}

function Get-AlignAssistLogLine($res) {
    # Ligne du journal d un cycle : verdict et, par piste, « cylindre demande.tete>cylindre lu » (tiret : sans en-tete)
    if (-not $res) { return '' }
    $dash = [string][char]0x2013
    $head = switch ([string]$res.Mode) {
        'repeat' { ((T "Assistant d'alignement, répétabilité, retour {0} sur {1} (départ du cylindre {2})") -f "$([int]$res.Pass)", "$([int]$res.Total)", "$([int]$res.Depart)") }
        'final'  { (T "Assistant d'alignement, contrôle final") }
        default  { ((T "Assistant d'alignement, contrôle du capteur n° {0}") -f "$([int]$res.Cycle)") }
    }
    $det = @($res.Rows | ForEach-Object { "$([int]$_.Cyl).$([int]$_.Head)>" + $(if ($_.Id -and $null -ne $_.Id.Cyl) { "$([int]$_.Id.Cyl)" } else { $dash }) }) -join ' '
    $line = $head + (T ' : ') + [string]$res.Text
    if ($res.Fault) { $line += " ($([string]$res.Fault.Text))" } elseif ($det) { $line += " [$det]" }
    return $line
}

function Get-AlignAssistCountText($res, [bool]$running = $false) {
    # Compteur des cycles et heure du dernier resultat (sous les boutons)
    if (-not $res) { return $(if ($running) { (T 'Contrôle en cours…') } else { (T 'Aucun contrôle lancé.') }) }
    $at = if ($res.At -is [datetime]) { $res.At.ToString('HH:mm:ss') } else { '' }
    $t = switch ([string]$res.Mode) {
        'repeat' { ((T 'Retour {0} sur {1} · dernier résultat à {2}') -f "$(@($res.Passes).Count)", "$([int]$res.Total)", "$at") }
        'final'  { ((T 'Contrôle final · résultat à {0}') -f "$at") }
        default  { ((T 'Contrôle n° {0} · dernier résultat à {1}') -f "$([int]$res.Cycle)", "$at") }
    }
    if ($running) { $t += ' · ' + (T 'contrôle en cours…') }
    return $t
}

# --- Moteur : enchainement par $script:Chain ----------------------------------------------------------------------------
# Un cycle = une etape de chaine par commande gw (Invoke-AlignAssistStep) puis l analyse (Invoke-AlignAssistAnalysis).
# Les commandes sont lancees par Start-Gw -Soft : le code retour d une commande n arrete pas la chaine (regle de fin
# existante, Get-GwEndRule), ses lignes sont gardees par $script:GwCapture (Read-GwOutput) et son code par
# $script:GwLastCode (600) ; l etape suivante lit le tout (Get-AlignGwFault) et, sur un echec, saute les commandes
# restantes : l analyse affiche le diagnostic. En continu, la pause entre deux cycles garde l application occupee par une
# etape en attente dans la chaine (Get-AppBusy 'chain') ; le minuteur principal (600) appelle Update-AlignAssistRun, qui
# lance le cycle suivant a son heure et remet l assistant au repos quand la sequence a ete arretee ou abandonnee ailleurs
# (bouton « Arreter » du bas, gw non lance, erreur d etape)
function Test-AlignAssistShown {
    # La page de l assistant est affichee pendant un de ses controles : la zone des pages reste active (Set-Busy, 110 ;
    # Update-PagesEnabled, 147) pour son bouton « Arreter » et pour le bandeau de resultat, lu pendant le reglage. Les
    # boutons de lancement y sont inactifs (Update-AlignAssistButtons)
    return [bool]($script:AlAssist -and $script:AlAssist.Run -and $tabAlign -and $tabs.SelectedTab -eq $tabAlign)
}

function Start-AlignAssist([string]$mode) {
    # Lance un controle : home (capteur ; en continu si la case est cochee), repeat (repetabilite), final. Refuse pendant
    # une autre operation (Get-AppBusy). Rend $true quand le premier cycle est lance
    $a = $script:AlAssist
    if (-not (Get-AlignAssistPlan $mode 1)) { return $false }
    $busy = Get-AppBusy -Text
    if ($busy) { [void](Show-AppMessage ((T "Assistant d'alignement : opération en cours ({0}). Réessayez quand elle est terminée.") -f "$busy") (T "Assistant d'alignement") 'OK' 'Information'); return $false }
    if (-not $script:ScpStatsOk) { [void](Show-AppMessage (T 'Le module d''analyse SCP n''a pas pu être compilé (Add-Type).') (T "Assistant d'alignement") 'OK' 'Warning'); return $false }
    $a.Run = $true; $a.Mode = $mode; $a.Pass = 1; $a.Passes = @(); $a.Cycles = 0; $a.Wait = $null; $a.NextAt = $null; $a.Fault = $null
    $a.Loop = [bool]($mode -eq 'home' -and $chkAsLoop -and $chkAsLoop.Checked)
    $drv = [string]$cmbDrive.Text
    switch ($mode) {
        'repeat' { Append-Log ((T "Assistant d'alignement : test de répétabilité, {1} retours au capteur de piste 0 (lecteur {0}).") -f "$drv", "$([int]$script:AlignRepeatN)") }
        'final'  { Append-Log ((T "Assistant d'alignement : contrôle final, têtes 0 et 1 du bord au centre (lecteur {0}).") -f "$drv") }
        default  { Append-Log (((T "Assistant d'alignement : contrôle du capteur de piste 0 (lecteur {0}).") -f "$drv") + $(if ($a.Loop) { ' ' + (T 'En continu : « Arrêter » pour finir.') } else { '' })) }
    }
    Update-AlignAssistButtons
    Start-AlignAssistCycle
    return [bool]$a.Run
}

function Start-AlignAssistCycle {
    # Un cycle du controle en cours : plan (mode, passe), fichier SCP du dossier temporaire, commandes gw enfilees une par
    # une, puis l analyse. Echec de la preparation : resultat « gw a echoue » avec la cause
    $a = $script:AlAssist
    if (-not $a.Run) { return }
    if ($script:GwProc -and -not $script:GwProc.HasExited) { return }
    $a.Wait = $null; $a.NextAt = $null; $a.Fault = $null; $a.Step = 0
    try {
        $a.Plan = Get-AlignAssistPlan ([string]$a.Mode) ([int]$a.Pass)
        if (-not (Test-Path -LiteralPath $script:TempDir)) { [void](New-Item -ItemType Directory -Path $script:TempDir -Force) }
        $a.Scp = Join-Path $script:TempDir 'align-assist.scp'
        if (Test-Path -LiteralPath $a.Scp) { Remove-Item -LiteralPath $a.Scp -Force }
        $a.Cmds = @(Get-AlignAssistCmds $a.Plan ([string[]]@(Get-CommonArgs)) ([string]$a.Scp))
    } catch {
        $a.Fault = @{ Kind = 'other'; Cyl = $null; Text = "$($_.Exception.Message)" }
        $script:Chain.Clear()
        Invoke-AlignAssistAnalysis
        return
    }
    $script:Chain.Clear()
    for ($i = 0; $i -lt $a.Cmds.Count; $i++) { $script:Chain.Enqueue({ Invoke-AlignAssistStep }) }
    $script:Chain.Enqueue({ Invoke-AlignAssistAnalysis })
    Show-AlignAssistRunning
    Invoke-NextChainStep
}

function Get-AlignAssistCmdFault {
    # Echec de la commande gw qui vient de finir : lignes gardees pendant la commande et code retour (600)
    $lines = @(); if ($script:GwCapture) { $lines = @($script:GwCapture) }
    $script:GwCapture = $null
    return (Get-AlignGwFault ([string[]]$lines) ([int]$script:GwLastCode))
}

function Set-AlignAssistStatus {
    # Barre d etat : Start-Gw -Soft annonce « Prechauffage » (lecture dont le code retour n arrete pas la sequence) ;
    # nom du controle a sa place, repris par Stop-Progress a la fin de la commande
    $verb = switch ([string]$script:AlAssist.Mode) { 'repeat' { (T 'Test de répétabilité') } 'final' { (T 'Contrôle final') } default { (T 'Contrôle du capteur') } }
    $script:ProgOp = $verb
    $stOp.Text = ((T "{0} en cours...") -f "$verb")
}

function Invoke-AlignAssistStep {
    # Etape de la chaine : bilan de la commande gw precedente, puis commande suivante. Apres un echec, les commandes
    # restantes sont sautees (l analyse, derniere etape, affiche le diagnostic). gw non lance (Start-Gw a abandonne la
    # sequence, Reset-GwSequence) : analyse appelee ici, avec la cause
    $a = $script:AlAssist
    if (-not $a.Run) { return }
    if ($a.Step -gt 0 -and -not $a.Fault) { $a.Fault = Get-AlignAssistCmdFault }
    if ($a.Fault) { Invoke-NextChainStep; return }
    $cmd = [string[]]@($a.Cmds[[int]$a.Step]); $a.Step = 1 + [int]$a.Step
    $script:GwCapture = New-Object System.Collections.Generic.List[string]
    Start-Gw $cmd -Soft
    if (-not $script:GwProc) {
        $a.Fault = @{ Kind = 'other'; Cyl = $null; Text = (T "gw n'a pas pu être lancé.") }
        $script:Chain.Clear()
        Invoke-AlignAssistAnalysis
        return
    }
    Set-AlignAssistStatus
}

function Read-AlignAssistRows([string]$path, $plan) {
    # Pistes du plan lues dans le SCP : en-tetes du tour 0 de chaque piste (cellule estimee du flux : double et haute
    # densite), cylindre lu (Get-AlignTrackId). Jitter du tour 0 : seulement quand la cellule estimee par l analyse est
    # celle de la double densite (1 700 a 2 300 ns, comme Read-ScpFile, 190 ; fausse en haute densite). Piste absente du
    # fichier : ligne sans en-tete
    $d = [System.IO.File]::ReadAllBytes($path)
    if ($d.Length -lt 16 -or [System.Text.Encoding]::ASCII.GetString($d, 0, 3) -ne 'SCP') { throw (T 'Fichier SCP invalide') }
    $byTn = @{}
    foreach ($tk in [ScpStats]::AnalyzeFile($d, 0, $false)) { $byTn[[int]$tk.Tn] = $tk }
    $rows = New-Object System.Collections.Generic.List[object]
    foreach ($c in @($plan.Cyls)) {
        foreach ($h in @($plan.Heads)) {
            $tk = $byTn[([int]$c * 2 + [int]$h)]
            $ids = $null; $jit = $null
            if ($tk -and $tk.Flux -and $tk.Flux.Count -gt 0) {
                $ids = [ScpStats]::SectorIds($tk.Flux[0], 0)
                $rv = $tk.Revs[0]
                if ($rv -and -not [double]::IsNaN($rv.Cell) -and $rv.Cell -ge 1700 -and $rv.Cell -le 2300 -and -not [double]::IsNaN($rv.Jitter)) { $jit = [double]$rv.Jitter }
            }
            $rows.Add(@{ Cyl = [int]$c; Head = [int]$h; Id = (Get-AlignTrackId $ids ([int]$c) ([int]$h)); Jitter = $jit })
        }
    }
    return $rows.ToArray()
}

function Invoke-AlignAssistAnalysis {
    # Derniere etape d un cycle : bilan de la derniere commande gw, lecture du SCP, resultat affiche et ecrit au journal
    # (une ligne par cycle), puis la suite : retour suivant du test de repetabilite, pause avant le cycle suivant en
    # continu, ou fin du controle. En continu, un capteur introuvable ou un signal de piste 0 incoherent sont des
    # resultats du reglage (le capteur est en cours de deplacement) : la boucle continue ; toute autre erreur l arrete
    $a = $script:AlAssist
    if (-not $a.Run) { return }
    if ($a.Step -gt 0 -and -not $a.Fault) { $a.Fault = Get-AlignAssistCmdFault }
    $script:GwCapture = $null
    $rows = @()
    if (-not $a.Fault) {
        try { $rows = @(Read-AlignAssistRows ([string]$a.Scp) $a.Plan) }
        catch { $a.Fault = @{ Kind = 'other'; Cyl = $null; Text = ((T 'lecture du fichier SCP impossible : {0}') -f "$($_.Exception.Message)") } }
    }
    $a.Cycles = 1 + [int]$a.Cycles
    if ([string]$a.Mode -eq 'repeat') { $a.Passes = @($a.Passes) + @(New-AlignAssistPass $a.Plan $rows $a.Fault) }
    $res = Get-AlignAssistResult ([string]$a.Mode) $a.Plan $rows $a.Fault $a.Passes ([int]$a.Cycles)
    Show-AlignAssistResult $res
    Append-Log (Get-AlignAssistLogLine $res)
    if ([string]$a.Mode -eq 'repeat' -and -not $res.Done) {
        $a.Pass = 1 + [int]$a.Pass
        Start-AlignAssistCycle
        return
    }
    if ([string]$a.Mode -eq 'repeat') { Append-Log ((T "Assistant d'alignement, répétabilité : {0}") -f "$([string]$res.Text)") }
    $loopOn = [bool]($a.Loop -and [string]$a.Mode -eq 'home' -and $chkAsLoop -and $chkAsLoop.Checked)
    if ($loopOn -and (-not $a.Fault -or [string]$a.Fault.Kind -ne 'other')) { Enter-AlignAssistWait; return }
    Complete-AlignAssistRun
}

function Enter-AlignAssistWait {
    # Pause entre deux cycles en continu : etape en attente dans la chaine (application occupee, aucune autre operation
    # ne demarre), heure du cycle suivant ; barre du bas comme pendant une commande (« Arreter » actif)
    $a = $script:AlAssist
    $a.Wait = { Start-AlignAssistCycle }
    $a.NextAt = (Get-Date).AddSeconds([double]$numAsPause.Value)
    $script:Chain.Clear(); $script:Chain.Enqueue($a.Wait)
    Set-Busy $true
    Show-AlignAssistRunning
}

function Update-AlignAssistRun {
    # Minuteur principal (600), tant qu un controle de l assistant est en cours. Pause du mode continu : cycle suivant a
    # son heure, ou fin si la case « En continu » a ete decochee. Sinon, sans commande gw en cours ni en attente d une
    # nouvelle tentative, la chaine devrait porter les etapes du cycle : vide ou reprise par un autre, le controle a ete
    # arrete ou abandonne (« Arreter », gw non lance, erreur d etape) : assistant remis au repos
    $a = $script:AlAssist
    if (-not $a -or -not $a.Run) { return }
    if ($script:GwProc -or $script:GwPortRetry) { return }
    if ($a.Wait -and $script:Chain.Count -eq 1 -and [object]::ReferenceEquals($script:Chain.Peek(), $a.Wait)) {
        if (-not ($chkAsLoop -and $chkAsLoop.Checked)) { Complete-AlignAssistRun; return }
        if ((Get-Date) -ge $a.NextAt) { Invoke-NextChainStep }
        return
    }
    Complete-AlignAssistRun -Stopped
}

function Stop-AlignAssist {
    # Bouton « Arreter » de la page : meme arret que le bouton du bas (Invoke-WrStop, 147 : gw arrete, chaine videe,
    # « Interrompu » au journal) ; l assistant revient au repos des que gw a rendu la main (Update-AlignAssistRun : tout
    # de suite pendant une pause, au passage suivant du minuteur pendant une commande)
    if (-not $script:AlAssist.Run) { return }
    Invoke-WrStop
    Update-AlignAssistRun
}

function Complete-AlignAssistRun([switch]$Stopped) {
    # Fin d un controle : dernier cycle analyse, arret demande, ou sequence abandonnee (-Stopped). Etat au repos, boutons
    # de lancement actifs, barre du bas au repos si plus rien ne tourne
    $a = $script:AlAssist
    if ($a.Wait -and $script:Chain.Count -eq 1 -and [object]::ReferenceEquals($script:Chain.Peek(), $a.Wait)) { $script:Chain.Clear() }
    $a.Run = $false; $a.Wait = $null; $a.NextAt = $null; $a.Fault = $null; $a.Loop = $false
    if ($Stopped) {
        Append-Log (T "Assistant d'alignement : contrôle arrêté.")
        if ($lblAsCount) { $lblAsCount.Text = ((T 'Contrôle arrêté à {0}.') -f (Get-Date -Format 'HH:mm:ss')) }
    } elseif ($lblAsCount) { $lblAsCount.Text = (Get-AlignAssistCountText $a.Shown $false) }
    Update-AlignAssistButtons
    if (-not $script:GwProc -and -not (Get-AppBusy)) { Set-Busy $false }
}

# --- Affichage (page de 532) ----------------------------------------------------------------------------------------------
function Get-AlignAssistStepOf([string]$mode) {
    # Etape de la page qui montre le resultat d un mode : 3 pour le controle final, 1 sinon
    if ($mode -eq 'final') { return 3 }
    return 1
}

function Update-AlignAssistButtons {
    # Pendant un controle : boutons de lancement, etapes et guide inactifs, « Arreter » actif ; au repos, l inverse
    if (-not $btnAsHome) { return }
    $run = [bool]$script:AlAssist.Run
    foreach ($b in @($btnAsHome, $btnAsRepeat, $btnAsFinal, $btnAsGuide, $btnAsStep1, $btnAsStep2, $btnAsStep3)) { if ($b.Enabled -eq $run) { $b.Enabled = -not $run } }
    if ($btnAsStop.Enabled -ne $run) { $btnAsStop.Enabled = $run }
}

function Show-AlignAssistRunning {
    # Cycle lance ou pause du mode continu : le dernier resultat reste affiche (lu pendant le reglage), le compteur dit
    # qu un controle est en cours
    if (-not $lblAsCount) { return }
    $a = $script:AlAssist
    $shown = if ($a.Shown -and (Get-AlignAssistStepOf ([string]$a.Shown.Mode)) -eq (Get-AlignAssistStepOf ([string]$a.Mode))) { $a.Shown } else { $null }
    if (-not $shown) { Show-AlignAssistResult $null -Running }
    else { $lblAsCount.Text = (Get-AlignAssistCountText $shown $true) }
}

function Set-AlignAssistColumns([string]$mode) {
    # Colonnes du tableau a la largeur du tableau, parts selon le mode du resultat affiche (en-tetes et contenus mesures
    # en Segoe UI 9, dans les deux langues) : par piste (home), avec la colonne « Jitter ns » (final), par retour (repeat :
    # « echec de gw » dans la colonne de l ecart)
    if (-not $lvAs -or $lvAs.Columns.Count -lt 6) { return }
    $base = @(116, 44, 86, 90, 44, 0)
    if ($mode -eq 'final') { $base = @(116, 44, 86, 90, 44, 58) }
    elseif ($mode -eq 'repeat') { $base = @(56, 56, 86, 62, 84, 0) }
    $sum = 0; foreach ($b in $base) { $sum += $b }
    # Largeur prise sur le tableau entier, bords et barre de defilement toujours retires : la largeur cliente change
    # selon que la barre est montree ou non (controle final, 16 pistes), et les colonnes changeraient avec elle
    $avail = [math]::Max(200, [int]$lvAs.Width - 2 * [System.Windows.Forms.SystemInformation]::Border3DSize.Width - 2 - [System.Windows.Forms.SystemInformation]::VerticalScrollBarWidth)
    for ($i = 0; $i -lt 6; $i++) {
        $w = [int][math]::Floor($base[$i] * $avail / $sum)
        if ($lvAs.Columns[$i].Width -ne $w) { $lvAs.Columns[$i].Width = $w }
    }
}

function Show-AlignAssistResult($res, [switch]$Running) {
    # Bandeau, conseil, tableau et compteur d un resultat deja calcule (Get-AlignAssistResult) : seule fonction qui les
    # remplit. $null : aucun resultat pour l etape affichee (-Running : premier controle en cours). Le resultat est garde
    # par etape ($script:AlAssist.Res) pour etre remontre quand on revient a l etape ; un resultat d une autre etape que
    # celle affichee change d etape
    if (-not $pnlAsBanner) { return }
    $a = $script:AlAssist
    if ($res) {
        $st = Get-AlignAssistStepOf ([string]$res.Mode)
        $a.Res[$st] = $res
        if ([int]$a.StepNo -ne $st) { Set-AlignAssistStepView $st }
    }
    $a.Shown = $res
    $level = if ($res) { [string]$res.Level } else { 'none' }
    $back = [System.Drawing.Color]::FromArgb(232, 238, 247); $ink = $script:Theme.Accent2
    switch ($level) {
        'ok'   { $back = $script:AlColors[0]; $ink = $script:AlFg[0] }
        'warn' { $back = $script:AlColors[2]; $ink = $script:AlFg[2] }
        'bad'  { $back = $script:AlColors[3]; $ink = $script:AlFg[3] }
    }
    $pnlAsBanner.BackColor = $back; $lblAsBig.ForeColor = $ink; $lblAsTitle.ForeColor = $ink
    if ($res) {
        $lblAsBig.Text = [string]$res.Big; $lblAsTitle.Text = [string]$res.Text; $lblAsAdvice.Text = [string]$res.Advice
    } else {
        $lblAsBig.Text = ''
        $lblAsTitle.Text = $(if ($Running) { (T 'Contrôle en cours…') } else { (T 'Aucun contrôle lancé') })
        $lblAsAdvice.Text = $(if ($Running) { '' } else { (T 'Insérez la disquette de référence, puis lancez le contrôle.') })
    }
    $tip.SetToolTip($lblAsTitle, [string]$lblAsTitle.Text); $tip.SetToolTip($lblAsAdvice, [string]$lblAsAdvice.Text)
    $byPass = [bool]($res -and [string]$res.Mode -eq 'repeat')
    $lvAs.BeginUpdate()
    try {
        $lvAs.Items.Clear()
        $lvAs.Columns[0].Text = $(if ($byPass) { (T 'Retour') } else { (T 'Cylindre demandé') })
        $lvAs.Columns[1].Text = $(if ($byPass) { (T 'Départ') } else { (T 'Tête') })
        foreach ($w in @(Get-AlignAssistTable $res)) {
            $it = New-Object System.Windows.Forms.ListViewItem([string]$w.C[0])
            for ($i = 1; $i -lt 6; $i++) { [void]$it.SubItems.Add([string]$w.C[$i]) }
            switch ([string]$w.Level) {
                'ok'   { $it.BackColor = [System.Drawing.Color]::FromArgb(224, 244, 228) }
                'bad'  { $it.BackColor = [System.Drawing.Color]::FromArgb(251, 226, 224) }
                'warn' { $it.BackColor = [System.Drawing.Color]::FromArgb(253, 240, 214) }
            }
            [void]$lvAs.Items.Add($it)
        }
    } finally { $lvAs.EndUpdate() }
    # Test de repetabilite : dernier retour montre ; par piste, le tableau reste en haut (cylindre 0 d abord)
    if ($byPass -and $lvAs.Items.Count -gt 0) { $lvAs.EnsureVisible($lvAs.Items.Count - 1) }
    # Places refaites : le conseil prend la hauteur de son texte, les colonnes suivent le mode du resultat
    Update-AlignAssistLayout
    $lblAsCount.Text = (Get-AlignAssistCountText $res ([bool]($Running -or $a.Run)))
}

function Set-AlignAssistStepView([int]$n) {
    # Etape affichee (1 capteur de piste 0, 2 alignement des tetes, 3 controle final) : bouton d etape en evidence,
    # textes de l etape, controles de l etape montres, les autres masques ; places refaites. Sans toucher au resultat
    if (-not $tabAlign -or -not $btnAsStep1) { return }
    $a = $script:AlAssist
    $s = [math]::Max(1, [math]::Min(3, $n)); $a.StepNo = $s
    $k = 0
    foreach ($b in @($btnAsStep1, $btnAsStep2, $btnAsStep3)) {
        $k++; $on = ($k -eq $s)
        if ([string]$b.Tag -cne "$on") { $b.Tag = "$on"; Set-Btn $b '' $(if ($on) { 'primary' } else { 'normal' }) }
    }
    switch ($s) {
        1 { $lblAsHow.Text = $script:AsTexts.How1; $lblAsText.Text = $script:AsTexts.Method }
        2 { $lblAsHow.Text = ''; $lblAsText.Text = $script:AsTexts.Heads }
        3 { $lblAsHow.Text = $script:AsTexts.How3; $lblAsText.Text = $script:AsTexts.Final }
    }
    foreach ($c in @($btnAsHome, $chkAsLoop, $lblAsPause, $numAsPause, $btnAsRepeat, $lblAsMethodT)) { $c.Visible = ($s -eq 1) }
    $btnAsFinal.Visible = ($s -eq 3); $btnAsGuide.Visible = ($s -eq 2)
    foreach ($c in @($lblAsHow, $btnAsStop, $lblAsCount, $pnlAsBanner, $lblAsAdvice, $lvAs)) { $c.Visible = ($s -ne 2) }
    Update-AlignAssistLayout
}

function Show-AlignAssistStep([int]$n) {
    # Clic sur une etape : sa vue et son dernier resultat. Sans effet pendant un controle
    if (-not $tabAlign -or $script:AlAssist.Run) { return }
    Set-AlignAssistStepView $n
    Show-AlignAssistResult $script:AlAssist.Res[[int]$script:AlAssist.StepNo]
}

function Update-AlignAssistPage {
    # Page montree : lecteur regle = lecteur du bandeau, etape et resultat courants, places
    if (-not $tabAlign -or -not $lblAsDrive) { return }
    $d = [string]$cmbDrive.Text
    $lblAsDrive.Text = ((T 'Lecteur réglé : {0}') -f $(if ($d) { $d } else { [string][char]0x2013 }))
    Update-AlignAssistButtons
    Update-AlignAssistLayout
}

function Show-AlignAssistGuide {
    # Etape 2 : page « Qualite & alignement » avec la case « Mode reglage du lecteur (guide) » cochee (guide existant,
    # Update-AlignGuide, 190, inchange)
    if ($chkAlGuide -and -not $chkAlGuide.Checked) { $chkAlGuide.Checked = $true }
    Show-Tab $tabAl; Update-NavRail
}

function Update-AlignAssistLayout {
    # Places de la page selon sa taille et l etape : en-tete et etapes sur toute la largeur ; etapes 1 et 3 : colonne de
    # gauche (boutons, compteur, texte de l etape, defilant quand il ne tient pas), colonne de droite (bandeau, conseil,
    # tableau jusqu au bas de la page) ; etape 2 : texte sur toute la largeur, puis le bouton du guide
    if (-not $tabAlign -or -not $lvAs -or -not $script:AlAssist) { return }
    $s = [int]$script:AlAssist.StepNo
    $W = [math]::Max(760, [int]$tabAlign.ClientSize.Width); $H = [math]::Max(330, [int]$tabAlign.ClientSize.Height)
    $m = 12; $f = $form.Font
    $wrap = [System.Windows.Forms.TextFormatFlags]::WordBreak -bor [System.Windows.Forms.TextFormatFlags]::NoPrefix
    # Lecteur regle a la largeur de son texte ; a sa suite, jusqu au bord de la page, le rappel du lecteur branche
    $wd = [math]::Min(($W - 2 * $m), [System.Windows.Forms.TextRenderer]::MeasureText([string]$lblAsDrive.Text, $lblAsDrive.Font).Width + 4)
    $lblAsDrive.SetBounds($m, 8, $wd, 20)
    if ($lblAsDriveHint) { $lblAsDriveHint.SetBounds(($m + $wd + 6), 8, [math]::Max(0, $W - 2 * $m - $wd - 6), 20) }
    $lblAsDisk.SetBounds($m, 30, ($W - 2 * $m), 36)
    $bw = [int](($W - 2 * $m - 16) / 3)
    $btnAsStep1.SetBounds($m, 70, $bw, 30); $btnAsStep2.SetBounds(($m + $bw + 8), 70, $bw, 30); $btnAsStep3.SetBounds(($m + 2 * ($bw + 8)), 70, $bw, 30)
    $sb = [System.Windows.Forms.SystemInformation]::VerticalScrollBarWidth
    if ($s -eq 2) {
        $tw = $W - 2 * $m
        $th = [System.Windows.Forms.TextRenderer]::MeasureText([string]$lblAsText.Text, $f, (New-Object System.Drawing.Size(($tw - $sb - 2), 4000)), $wrap).Height + 6
        $ph = [math]::Max(40, [math]::Min($th, $H - 108 - 34 - 20))
        $pnlAsText.SetBounds($m, 108, $tw, $ph)
        $lblAsText.SetBounds(0, $pnlAsText.AutoScrollPosition.Y, ($tw - $sb - 2), $th)
        $btnAsGuide.SetBounds($m, ($pnlAsText.Bottom + 10), (Get-DlgButtonWidth ([string]$btnAsGuide.Text) 'Diagnostic' 160), 34)
        return
    }
    $lblAsHow.SetBounds($m, 106, ($W - 2 * $m), 36)
    # Colonne de gauche de 340 px, reduite jusqu a 320 px dans une page etroite pour laisser 464 px au tableau (colonnes
    # du controle final entieres a la taille par defaut de la fenetre)
    $yC = 148; $wl = [math]::Max(320, [math]::Min(340, $W - 3 * $m - 464))
    $wStop = Get-DlgButtonWidth ([string]$btnAsStop.Text) 'Stop' 100
    $btnAsStop.SetBounds(($m + $wl - $wStop), $yC, $wStop, 34)
    $yT = $yC + 42
    if ($s -eq 1) {
        $btnAsHome.SetBounds($m, $yC, ($wl - 8 - $wStop), 34)
        $chkAsLoop.Location = New-Object System.Drawing.Point($m, ($yC + 44))
        $lblAsPause.Location = New-Object System.Drawing.Point(($chkAsLoop.Right + 16), ($yC + 46))
        $numAsPause.SetBounds(($lblAsPause.Right + 4), ($yC + 42), 48, 25)
        $btnAsRepeat.SetBounds($m, ($yC + 74), $wl, 34)
        $yT = $yC + 116
    } else {
        $btnAsFinal.SetBounds($m, $yC, ($wl - 8 - $wStop), 34)
    }
    $lblAsCount.SetBounds($m, $yT, $wl, 20)
    $yT += 24
    if ($s -eq 1) { $lblAsMethodT.SetBounds($m, $yT, $wl, 20); $yT += 22 }
    $th = [System.Windows.Forms.TextRenderer]::MeasureText([string]$lblAsText.Text, $f, (New-Object System.Drawing.Size(($wl - $sb - 2), 4000)), $wrap).Height + 6
    $pnlAsText.SetBounds($m, $yT, $wl, [math]::Max(30, $H - 8 - $yT))
    $lblAsText.SetBounds(0, $pnlAsText.AutoScrollPosition.Y, ($wl - $sb - 2), $th)
    $xR = $m + $wl + 12; $wR = $W - $m - $xR
    $pnlAsBanner.SetBounds($xR, $yC, $wR, 76)
    $lblAsBig.SetBounds(0, 0, 112, 76); $lblAsTitle.SetBounds(112, 0, ($wR - 118), 76)
    # Conseil a la hauteur de son texte : quatre lignes reservees quand la page le permet (le tableau ne bouge pas d un
    # resultat a l autre), six au plus ; le tableau prend le reste, avec au moins son en-tete et deux lignes
    $yA = $yC + 80
    $ah = [System.Windows.Forms.TextRenderer]::MeasureText([string]$lblAsAdvice.Text, $f, (New-Object System.Drawing.Size(($wR - 6), 4000)), $wrap).Height + 4
    $room = $H - 8 - $yA - 4
    $ah = [math]::Max($(if ($room -ge 172) { 72 } else { 38 }), [math]::Min($ah, 106))
    $ah = [math]::Max(38, [math]::Min($ah, $room - 66))
    $lblAsAdvice.SetBounds($xR, $yA, $wR, $ah)
    $lvAs.SetBounds($xR, ($yA + $ah + 4), $wR, [math]::Max(44, $H - 8 - ($yA + $ah + 4)))
    Set-AlignAssistColumns $(if ($script:AlAssist.Shown) { [string]$script:AlAssist.Shown.Mode } elseif ($s -eq 3) { 'final' } else { 'home' })
}
