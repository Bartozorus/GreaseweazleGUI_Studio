# ============================== FONCTIONS : BIBLIOTHEQUE =======================

function Start-LibWrite([string]$mode, $sel = $null) {
    # Ecriture rapide ou lente de l image selectionnee : parametres de l onglet Ecriture appliques, calibration
    # automatique si elle manque pour la famille de l image, puis ecriture (onglet Ecriture affiche pour le suivi).
    # 12.10 : ecriture pour un lecteur cible (liste « Lecteur cible » de l onglet Ecriture) : courbe croisee telle quelle,
    # refusee sans courbe croisee (Test-TargetWriteAllowed, Start-ImageWrite : fenetre et journal), comme le bouton ECRIRE
    # 12.12 rc9 (page « Ecrire », 147) : $sel, image deja resolue par la page (Get-WrSelection) ; $mode 'custom' (« Sur
    # mesure ») : reglages de l onglet Ecriture tels quels, ecriture du bouton ECRIRE de l onglet (Start-WriteTabWrite).
    # Ecriture lancee de la page : suivie sur elle, l onglet Ecriture n est pas affiche
    if ($script:GwProc -and -not $script:GwProc.HasExited) { return }
    # 12.10 (lot 1, R1-corrections-revue, constat e) : surcharge encore active (operation de la Bibliotheque, restauration) :
    # Enter-OpOverride la reprendrait sans remettre son etat (Started, Written, image gardee) et la sequence de la seconde
    # operation couperait la premiere. Operation de la Bibliotheque finie, surcharge pas encore levee par le minuteur
    # (Update-OpOverride) : levee ici ; sinon refus, avant toute extraction d archive
    if ($script:OpOverride) {
        if ($script:OpOverride.Kind -eq 'library' -and $script:OpOverride.Started -and (Test-OpIdle)) { Exit-OpOverride }
        else { Show-LibNotice (T 'Une opération est déjà en cours : attendez sa fin ou cliquez sur « Arrêter ».'); return }
    }
    if (-not $sel) { $sel = Resolve-LibSelection }
    if (-not $sel) { return }
    if (-not $sel.IsImage) {
        # 12.8 (lot 4a) : message dans le journal et le panneau de details, plus de boite de message
        Show-LibNotice (T 'Ce fichier n''est pas un format image reconnu par gw.'); return
    }
    Append-Log ((T "Image sélectionnée : {0}") -f "$($sel.Path)")
    # 12.8 (D4) : operation suivie par la surcharge ; 12.12 rc8 : le prereglage reste dans l onglet Ecriture a la fin
    # de l operation (Exit-OpOverride, 140), il n est plus retabli
    Enter-OpOverride 'library'
    # Etape 12p : reglages d avant le prereglage de la page « Ecrire » (WrTabKeep, 147) : gardes tant que rien n est ecrit
    # (refus, annulation), oublies a la fin d une operation qui a ecrit (Exit-OpOverride, 140 : l onglet garde les siens)
    if ($mode -ne 'custom') {
        $keep = $script:WrTabKeep; if ($keep) { $keep = @{ Own = (Merge-WrTabKeep $keep (Save-WriteTabState)) } }
        Set-WritePreset $mode $sel.Path $sel.Source
        if ($keep) { $keep.Set = Save-WriteTabState; $script:WrTabKeep = $keep }
    }
    elseif ([string]$txtWFile.Text -cne [string]$sel.Path) { $txtWFile.Text = $sel.Path; $script:PresetSource = $sel.Source }
    Save-LibKeepImg                                 # image de l operation, pour savoir si elle a ete ecrite (avis de fin)
    Update-PrecompForImage $sel.Path
    if (-not ($tabWr -and $tabs.SelectedTab -eq $tabWr)) { Show-Tab $tabW }
    if ($mode -eq 'custom') { Start-WriteTabWrite } else { Start-PresetWrite $mode }
    # Rien de lance (refus, calibration annulee, fichier introuvable) : fin tout de suite. Image secteur sans format :
    # Start-PresetWrite demande de le choisir dans l onglet Ecriture, le prereglage y reste (comme en 12.7)
    if (Test-OpIdle) {
        $needFmt = (Test-NeedsFormat $txtWFile.Text) -and -not ($cmbWFmt.Text -and $cmbWFmt.Text -ne '(auto)')
        Exit-OpOverride -Keep:$needFmt
    } elseif ($script:OpOverride) { $script:OpOverride.Started = $true }
}

function Set-LibWriteEnabled([bool]$on) { $btnLibFast.Enabled = $on; $btnLibSlow.Enabled = $on }

function Show-LibNotice([string]$text) {
    # 12.8 (lot 4a) : message de la Bibliotheque dans le journal et en tete du panneau de details (aucune boite de message)
    Append-Log ((T 'Bibliothèque : {0}') -f $text)
    $txtLibInfo.Text = $text + "`r`n`r`n" + $script:LibInfoBase
}

# ============================== BIBLIOTHEQUE : LOGIQUE =========================
function Format-Size([long]$bytes) {
    if ($bytes -ge 1048576) { return ((T '{0:N1} Mo') -f ($bytes / 1MB)) }
    if ($bytes -ge 1024)    { return ((T '{0:N0} Ko') -f ($bytes / 1KB)) }
    return ((T "{0} o") -f "$bytes")
}

function Get-FileKind([string]$name) {
    $e = [System.IO.Path]::GetExtension($name).ToLower()
    if ($e -eq '.zip')               { return 'zip' }
    if ($script:ImgExt -contains $e) { return 'image' }
    if ($script:DocExt -contains $e) { return 'doc' }
    return 'other'
}

function Get-KindPrefix([string]$kind) { return '' }   # remplace par les icones de l'arborescence

function Get-IoPath([string]$p) {
    # 12.12 : chemin donne aux lectures de .NET. A partir de 248 caracteres, forme etendue (\\?\C:\..., ou
    # \\?\UNC\serveur\partage\...) : sans elle, Windows refuse a l exe (.NET Framework) tout chemin de 260 caracteres et
    # plus, ce qui est le cas de la plupart des archives d une collection TOSEC rangee sur un partage. Forme etendue
    # essayee une fois ; refusee (anciennes regles de chemin de .NET) : chemin rendu tel quel, comme avant la 12.12
    if (-not $p -or $p.Length -lt 248 -or $p.StartsWith('\\?\')) { return $p }
    if ($null -eq $script:IoPathExt) {
        try { $script:IoPathExt = ([System.IO.Path]::GetFullPath('\\?\C:\a') -ceq '\\?\C:\a') } catch { $script:IoPathExt = $false }
    }
    if (-not $script:IoPathExt) { return $p }
    $q = $p.Replace('/', '\')
    if ($q.StartsWith('\\')) { return '\\?\UNC\' + $q.Substring(2) }
    if ($q.Length -ge 3 -and $q.Substring(1, 2) -ceq ':\') { return '\\?\' + $q }
    return $p
}

function Get-PlainPath([string]$p) {
    # Chemin rendu par .NET pour une forme etendue (Get-IoPath) : forme courante, celle des fiches et de l affichage
    if (-not $p -or -not $p.StartsWith('\\?\')) { return $p }
    if ($p.StartsWith('\\?\UNC\')) { return '\\' + $p.Substring(8) }
    return $p.Substring(4)
}

function Get-ZipEntries([string]$zipPath) {
    # Entrees d une archive (dossiers exclus) ; Index : rang dans l archive, celui du repertoire central (12.8, lot 4b)
    $out = @()
    try {
        $zip = [System.IO.Compression.ZipFile]::OpenRead((Get-IoPath $zipPath))
        try {
            $ix = 0
            foreach ($e in $zip.Entries) {
                $ei = $ix; $ix++
                if ($e.FullName.EndsWith('/')) { continue }
                $out += [pscustomobject]@{ FullName = $e.FullName; Length = $e.Length; Kind = (Get-FileKind $e.Name); Index = $ei }
            }
        } finally { $zip.Dispose() }
    } catch {
        Append-Log ((T "ZIP illisible ({0}) : {1}") -f "$([System.IO.Path]::GetFileName($zipPath))", "$($_.Exception.Message)")
    }
    return $out
}

function New-LibNode([string]$text, $tagHash) {
    $n = New-Object System.Windows.Forms.TreeNode
    $n.Text = $text
    $n.Tag  = $tagHash
    $k = $tagHash.Kind
    if ($k -eq 'zipentry') { $k = $tagHash.FileKind }
    if (@('dir','zip','image','doc','other') -notcontains $k) { $k = 'blank' }
    $n.ImageKey = $k; $n.SelectedImageKey = $k
    return $n
}

function New-Placeholder { return (New-LibNode (T '(chargement...)') @{ Kind='placeholder' }) }

function Expand-LibNode($node) {
    if (-not $node -or -not $node.Tag) { return }
    if ($node.Nodes.Count -ne 1 -or $node.Nodes[0].Tag.Kind -ne 'placeholder') { return }

    $form.Cursor = [System.Windows.Forms.Cursors]::WaitCursor
    $treeLib.BeginUpdate()
    try {
        $node.Nodes.Clear()
        if ($node.Tag.Kind -eq 'dir') {
            Populate-LibDir $node
        } elseif ($node.Tag.Kind -eq 'zip') {
            $list = New-Object System.Collections.Generic.List[System.Windows.Forms.TreeNode]
            foreach ($e in (Get-ZipEntries $node.Tag.Path)) {
                if ($chkLibImgOnly.Checked -and $e.Kind -ne 'image') { continue }
                $list.Add((New-LibNode "$(Get-KindPrefix $e.Kind)$($e.FullName)  ($(Format-Size $e.Length))" `
                    @{ Kind='zipentry'; ZipPath=$node.Tag.Path; Entry=$e.FullName; Size=$e.Length; FileKind=$e.Kind; Idx=$e.Index }))
            }
            if ($list.Count -eq 0) { $list.Add((New-LibNode (T '(aucune image)') @{ Kind='none' })) }
            $node.Nodes.AddRange($list.ToArray())
        }
    } finally {
        $treeLib.EndUpdate()
        $form.Cursor = [System.Windows.Forms.Cursors]::Default
    }
}

function Populate-LibDir($node) {
    $path = $node.Tag.Path
    $list = New-Object System.Collections.Generic.List[System.Windows.Forms.TreeNode]
    try {
        foreach ($d in (Get-ChildItem -LiteralPath $path -Directory -ErrorAction Stop | Sort-Object Name)) {
            $sub = New-LibNode $d.Name @{ Kind='dir'; Path=$d.FullName }
            [void]$sub.Nodes.Add((New-Placeholder))
            $list.Add($sub)
        }
        foreach ($f in (Get-ChildItem -LiteralPath $path -File -ErrorAction Stop | Sort-Object Name)) {
            $kind = Get-FileKind $f.Name
            if ($chkLibImgOnly.Checked -and $kind -ne 'image' -and $kind -ne 'zip') { continue }
            $n = New-LibNode "$(Get-KindPrefix $kind)$($f.Name)  ($(Format-Size $f.Length))" @{ Kind=$kind; Path=$f.FullName; Size=$f.Length }
            if ($kind -eq 'zip') { [void]$n.Nodes.Add((New-Placeholder)) }
            $list.Add($n)
        }
    } catch {
        Append-Log ((T "Lecture impossible de {0} : {1}") -f "$path", "$($_.Exception.Message)")
    }
    if ($list.Count -gt 0) { $node.Nodes.AddRange($list.ToArray()) }
}

# --- Recherche asynchrone : s execute dans un runspace separe, l UI ne gele pas
function Stop-LibSearch {
    if ($script:LibPS) {
        try { $script:LibPS.Stop() } catch { }
        try { $script:LibPS.Dispose() } catch { }
    }
    $script:LibPS = $null
    $script:LibAsync = $null
}

function Start-LibSearch([string]$root, [string]$filter, [bool]$imgOnly) {
    # Recherche de repli (index rapide indisponible) : sur-ensemble, chaque mot dans le chemin relatif ; la regle des mots
    # (nom du fichier, ou chemin avec « Aussi dans les dossiers ») s applique a la fin (Complete-LibSearch), comme pour l index
    Stop-LibSearch
    if (-not $script:LibRunspace -or $script:LibRunspace.RunspaceStateInfo.State -ne 'Opened') {
        $script:LibRunspace = [runspacefactory]::CreateRunspace()
        $script:LibRunspace.Open()
    }
    $script:LibSearchFilter = $filter; $script:LibSearchInDirs = [bool]$chkLibInDirs.Checked
    $ps = [powershell]::Create()
    $ps.Runspace = $script:LibRunspace
    [void]$ps.AddScript({
        param($root, $filter, $imgExt, $docExt, $imgOnly)
        $words = @($filter.Split([char[]]@(' '), [System.StringSplitOptions]::RemoveEmptyEntries))
        $rl = $root.TrimEnd('\').Length + 1
        $out = New-Object System.Collections.Generic.List[object]
        Get-ChildItem -LiteralPath $root -File -Recurse -ErrorAction SilentlyContinue |
            ForEach-Object {
                $rel = if ($_.FullName.Length -gt $rl) { $_.FullName.Substring($rl) } else { $_.Name }
                foreach ($w in $words) { if ($rel.IndexOf($w, [System.StringComparison]::OrdinalIgnoreCase) -lt 0) { return } }
                $e = [System.IO.Path]::GetExtension($_.Name).ToLower()
                $kind = if ($e -eq '.zip') { 'zip' } elseif ($imgExt -contains $e) { 'image' } elseif ($docExt -contains $e) { 'doc' } else { 'other' }
                if ($imgOnly -and $kind -ne 'image' -and $kind -ne 'zip') { return }
                $out.Add([pscustomobject]@{ Name = $_.Name; FullName = $_.FullName; Length = $_.Length; Kind = $kind })
            }
        $out.ToArray()
    }).AddArgument($root).AddArgument($filter).AddArgument($script:ImgExt).AddArgument($script:DocExt).AddArgument($imgOnly)
    $script:LibPS = $ps
    $script:LibAsync = $ps.BeginInvoke()

    $lblLibCount.Text = (T 'recherche en cours...')
    $btnLibFilter.Enabled = $false
    $btnLibRefresh.Enabled = $false
    $form.Cursor = [System.Windows.Forms.Cursors]::AppStarting
}

function Complete-LibSearch {
    $root = $txtLibRoot.Text
    $results = @()
    try { $results = @($script:LibPS.EndInvoke($script:LibAsync)) } catch { Append-Log ((T "Recherche : {0}") -f "$($_.Exception.Message)") }
    Stop-LibSearch
    $btnLibFilter.Enabled = $true
    $btnLibRefresh.Enabled = $true
    $form.Cursor = [System.Windows.Forms.Cursors]::Default
    $rootT = $root.TrimEnd('\')
    $ents = [System.Collections.Generic.List[object]]::new()
    foreach ($f in $results) {
        if (-not $f) { continue }
        $rel = $f.FullName
        if ($rel.Length -gt $rootT.Length) { $rel = $rel.Substring($rootT.Length).TrimStart('\') }
        $ents.Add([pscustomobject]@{ Rel = $rel; Size = [long]$f.Length; Kind = $f.Kind })
    }
    $sorted = @($ents | Sort-Object Rel)
    # Tableau garde tel quel (un seul element : pas de deroulement en chaine)
    [string[]]$rels = @(); if ($sorted.Count -gt 0) { $rels = [string[]]@($sorted.Rel) }
    Set-LibResults $root $sorted (Select-LibMatches $rels $script:LibSearchFilter $script:LibSearchInDirs)
}

function Get-LibIndexFile([string]$root) {
    $md5 = [System.Security.Cryptography.MD5]::Create()
    $h = [BitConverter]::ToString($md5.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($root.TrimEnd('\').ToLowerInvariant()))).Replace('-','').Substring(0,16)
    return (Join-Path $script:IndexDir "index-$h.tsv")
}

function Test-LibIndexReady([string]$root) {
    if (-not $script:FastIndexOk) { return $false }
    return ([FastIndex]::Root -eq $root.TrimEnd('\') -and [FastIndex]::Count -gt 0)
}

function Start-LibIndex([bool]$force) {
    if (-not $script:FastIndexOk) { return }
    $root = $txtLibRoot.Text
    if (-not $root -or -not (Test-Path -LiteralPath $root)) { return }
    if ([FastIndex]::Busy) { return }
    $file = Get-LibIndexFile $root
    if (-not $force -and (Test-LibIndexReady $root)) { return }
    if (-not $force -and (Test-Path -LiteralPath $file)) {
        try { if ([FastIndex]::Load($file, $root)) { Show-LibIndexStatus; return } } catch { Append-Log ((T "Index illisible, reconstruction : {0}") -f "$($_.Exception.Message)") }
    }
    # 12.8 (lot 4a) : reindexation demandee : blocs INFO et jeux relus (fichiers ajoutes, remplaces ou deplaces)
    # 12.12 (lot B) : vignettes cherchees de nouveau aussi (une image de boite a pu etre ajoutee)
    if ($force) { $script:LibIpfCache = @{}; $script:LibSetCache = @{}; $script:LibRecCache = @{}; $script:LibDatState = @{}; $script:LibDatZip = @{}; $script:LibCoverInfo = @{} }
    if ($force -and $null -ne $script:LibStrPool) { $script:LibStrPool.Clear() }    # 12.13 : textes partages des fiches retirees
    [FastIndex]::StartBuild($root, $file)
    $script:LibIndexing = $true
    $btnLibReindex.Enabled = $false
    Append-Log ((T "Bibliothèque : indexation de {0} en arrière-plan...") -f "$root")
}

function Show-LibIndexStatus {
    if (-not $script:FastIndexOk -or [FastIndex]::Count -eq 0) { return }
    $tip.SetToolTip($lblLibCount, ((T "Index : {0} fichiers, construit le {1}.") -f "$([FastIndex]::Count)", "$([FastIndex]::Built.ToString('dd/MM/yyyy HH:mm'))"))
    # 12.12 (lot B) : la liste des jeux a son propre compteur (Update-LibCountText)
    if (-not $script:LibListMode) { $lblLibCount.Text = ((T "Index : {0} fichiers") -f "$('{0:N0}' -f [FastIndex]::Count)") }
}

function Show-LibIndexResults([string]$root, [string]$filter) {
    if ($null -ne $script:UiMarks) { Add-UiMark (T "bibliothèque, recherche dans l'index") }
    # 12.8 (lot 4a, A3 § 4.2 n° 8) : l index cherche chaque mot dans le chemin relatif complet, sans limite (FastIndex
    # inchange : sur-ensemble) ; la regle des mots s applique ensuite au nom du fichier, ou au chemin avec « Aussi dans les
    # dossiers » (Select-LibMatches).
    # 12.12 (lot B) : recherche vide : tous les jeux de la racine, images et archives seulement (les documents se
    # cherchent par leur nom) ; toutes les correspondances sont analysees, par tranches (Show-LibResults, Step-LibScan)
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $res = [FastIndex]::Search($filter, ([bool]$chkLibImgOnly.Checked -or -not $filter), [int]::MaxValue)
    [string[]]$rels = @(); if ($res.Count -gt 0) { $rels = [string[]]@($res.Rel) }
    $all = Select-LibMatches $rels $filter ([bool]$chkLibInDirs.Checked)
    $script:LibIndexHits = $res.Count; $script:LibFilterMs = $sw.ElapsedMilliseconds
    Set-LibResults $root $res $all
}

function Set-StartProfileButtons {
    # 12.15 rc2 (D8-q) : boutons d ecriture de l image de l onglet Ecriture (« ECRIRE LA DISQUETTE » de l onglet et de la
    # page « Ecrire », Update-WrPage, 147) inactifs tant que le profil de la derniere image n est pas calcule au demarrage
    # ($script:StartProfilePending, Invoke-StartDeferred) ; libelle du profil qui le dit. Cloture de l etape 2 : calcul fini
    # et libelle encore « en cours » (aucune image : Update-CurveButton ne touche pas le libelle ; calcul en echec) : texte
    # d accueil de l onglet (520) sans image, vide apres un echec
    $on = -not [bool]$script:StartProfilePending
    if ($btnWrite) { $btnWrite.Enabled = $on }
    if ($lblWProfileInfo) {
        $wait = (T "Calcul du profil de l'image en cours...")
        if (-not $on) { $lblWProfileInfo.Text = $wait }
        elseif ([string]$lblWProfileInfo.Text -ceq $wait) {
            if ($txtWFile -and [string]$txtWFile.Text) { $lblWProfileInfo.Text = '' }
            else { $lblWProfileInfo.Text = (T 'Choisissez une image : le format et la précompensation seront déduits automatiquement.') }
        }
    }
    if ($tabWr -and $tabs -and $tabs.SelectedTab -eq $tabWr) { Update-WrPage }
}

function Invoke-StartDeferred {
    # 12.15 rc2 (D8-q) : demarrage plus rapide. Appelee par le minuteur principal (600) tant qu il reste a faire, une fois la
    # fenetre affichee ($script:UiReady) : d abord le profil de la derniere image (Update-PrecompForImage, 220 ; aucune
    # operation en cours), boutons d ecriture inactifs jusqu a sa fin (Set-StartProfileButtons) ; a un tour suivant, la
    # liste de la Bibliotheque (Update-Library) si sa page est affichee, sinon a son premier affichage (510). Un seul des
    # deux par tour : la fenetre repond entre les deux
    if (-not $script:UiReady) { return }
    if ($script:StartProfilePending) {
        if (Get-AppBusy) { return }
        try {
            if ($txtWFile.Text) { Update-PrecompForImage $txtWFile.Text } else { Update-CurveButton '' }
        } finally { $script:StartProfilePending = $false; Set-StartProfileButtons }
        return
    }
    if ($script:LibStartPending -and $tabs.SelectedTab -eq $tabL) { Update-Library }
}

function Update-Library {
    if ($null -ne $script:UiMarks) { Add-UiMark (T 'bibliothèque, dossier') }
    $script:LibStartPending = $false   # 12.15 rc2 (D8-q) : liste faite (Invoke-StartDeferred)
    Stop-LibSearch
    Stop-LibWork
    $btnLibFilter.Enabled = $true
    $btnLibRefresh.Enabled = $true
    $form.Cursor = [System.Windows.Forms.Cursors]::Default
    $treeLib.Nodes.Clear()
    Clear-LibGames
    $script:LibAll = $null; $script:LibCand = $null; $script:LibCounts = $null; $script:LibSetCache = @{}
    Clear-LibDetails
    $lblLibCount.Text = ''

    $root = $txtLibRoot.Text
    $filter = $txtLibFilter.Text.Trim()
    # 12.12 (lot B) : l affichage choisi decide : liste des jeux (grandes icones, petites icones, liste, details) ou
    # arborescence (« Dossiers »). La recherche ne filtre que la liste des jeux (Set-LibSearchView y ramene la page)
    Set-LibView $script:LibView
    if (-not $root -or -not (Test-Path -LiteralPath $root)) {
        if ($root) { $lblLibCount.Text = (T 'racine introuvable') }
        $txtLibInfo.Text = (T "Pour commencer :`r`n1. Choisissez le dossier de vos images (bouton « Dossier et options », puis le bouton au bout du champ « Dossier : »).`r`n2. Cherchez un jeu, ou parcourez la liste.`r`n3. Choisissez une disquette du jeu puis « Écrire sur disquette ».")   # 12.14 : bouton de la 12.12
        # Sans dossier regle, le bandeau « Dossier et options » s ouvre de lui-meme
        Set-LibRootShown $true
        return
    }

    if ($null -ne $script:UiMarks) { Add-UiMark (T 'bibliothèque, index') }
    if ($script:LibListMode) {
        if ($script:FastIndexOk) {
            if (Test-LibIndexReady $root) { Show-LibIndexResults $root $filter; return }
            Start-LibIndex $false
            if (Test-LibIndexReady $root) { Show-LibIndexResults $root $filter; return }
            $script:LibPendingSearch = $true
            $lblLibCount.Text = (T 'indexation en cours...')
            return
        }
        # Index rapide indisponible : recherche de repli, images et archives seulement quand la recherche est vide
        Start-LibSearch $root $filter ([bool]$chkLibImgOnly.Checked -or -not $filter)
        return
    }
    # Navigation : l'index est charge (ou construit) en arriere-plan pour que la premiere recherche soit instantanee
    if ($script:FastIndexOk -and -not (Test-LibIndexReady $root)) { Start-LibIndex $false }

    $treeLib.BeginUpdate()
    try {
        $rootNode = New-LibNode (Split-Path -Leaf $root) @{ Kind='dir'; Path=$root }
        [void]$treeLib.Nodes.Add($rootNode)
        Populate-LibDir $rootNode
        $rootNode.Expand()
        $lblLibCount.Text = ((T "{0} élément(s)") -f "$($rootNode.Nodes.Count)")
    } finally { $treeLib.EndUpdate() }
    Show-LibIndexStatus
}

function Show-LibSelection($node) {
    # Arborescence : panneau de details de l element choisi (12.8 : meme panneau que la liste des resultats)
    if (-not $node -or -not $node.Tag -or @('placeholder', 'none') -contains $node.Tag.Kind) { Clear-LibDetails; return }
    Show-LibDetails (Get-LibNodeRecord $node.Tag)
}

function Expand-ZipEntry([string]$zipPath, [string]$entry) {
    # Entree d une archive extraite dans le dossier temporaire. 12.12 : un sous-dossier par archive (empreinte de son
    # chemin) : deux archives peuvent contenir une entree du meme nom, et le fichier extrait de l une n est plus jamais
    # remplace par celui de l autre (l onglet Ecriture garde desormais l image d une operation de la Bibliotheque)
    $md5 = [System.Security.Cryptography.MD5]::Create()
    try { $h = [BitConverter]::ToString($md5.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($zipPath.ToLowerInvariant()))).Replace('-', '').Substring(0, 10) } finally { $md5.Dispose() }
    $dir = Join-Path $script:TempDir ('zip-' + $h)
    if (-not (Test-Path -LiteralPath $dir)) { [void](New-Item -ItemType Directory -Path $dir -Force) }
    $dest = Join-Path $dir ([System.IO.Path]::GetFileName($entry))
    $zip = [System.IO.Compression.ZipFile]::OpenRead((Get-IoPath $zipPath))
    try {
        $e = $zip.Entries | Where-Object { $_.FullName -eq $entry } | Select-Object -First 1
        if (-not $e) { throw ((T "Entrée introuvable dans l'archive : {0}") -f "$entry") }
        [System.IO.Compression.ZipFileExtensions]::ExtractToFile($e, $dest, $true)
    } finally { $zip.Dispose() }
    return $dest
}

function Clear-ZipTemp {
    # 12.12 rc9 (demarrage) : dossiers des entrees d archive extraites lors des seances precedentes (zip-<10 chiffres
    # hexadecimaux>, crees par Expand-ZipEntry dans le dossier temporaire) supprimes, sauf celui de l image encore affichee
    # dans l onglet Ecriture, qui la garde depuis la rc8. Rien d autre n est touche. Rend le nombre de dossiers supprimes
    $n = 0
    try {
        if (-not $script:TempDir -or -not (Test-Path -LiteralPath $script:TempDir)) { return 0 }
        $keep = ''
        $img = [string]$txtWFile.Text
        if ($img) { try { $keep = [string][System.IO.Path]::GetDirectoryName($img) } catch { $keep = '' } }
        foreach ($d in @(Get-ChildItem -LiteralPath $script:TempDir -Directory -ErrorAction SilentlyContinue)) {
            if ($d.Name -notmatch '^zip-[0-9A-F]{10}$') { continue }
            if ($keep -and $d.FullName -ieq $keep) { continue }
            try { Remove-Item -LiteralPath $d.FullName -Recurse -Force -ErrorAction Stop; $n++ } catch { }
        }
    } catch { }
    return $n
}

function Get-LibWriteTarget {
    # 12.8 (lot 4a) : element vise par l ecriture : ligne de la liste (recherche saisie) ou noeud de l arborescence ;
    # archive ZIP : entree image choisie dans la liste des documents et entrees du panneau
    $t = $null
    if ($script:LibListMode) { if ($lvLib.SelectedItems.Count -gt 0) { $t = $lvLib.SelectedItems[0].Tag } }
    else { $n = $treeLib.SelectedNode; if ($n -and $n.Tag) { $t = $n.Tag } }
    if ($t -and $t.Kind -eq 'zip') {
        $s = $script:LibSub
        if ($s -and $s.Kind -eq 'zipentry' -and $s.FileKind -eq 'image' -and $s.ZipPath -eq $t.Path) { return $s }
        return $null
    }
    return $t
}

function Resolve-LibSelection {
    # Image ou document selectionne : chemin (entree d archive extraite dans TempDir) et source unique (fichier, ou
    # archive + entree : deux archives peuvent extraire le meme nom de fichier)
    $t = Get-LibWriteTarget
    if (-not $t) { return $null }
    if ($t.Kind -eq 'zipentry') {
        $form.Cursor = [System.Windows.Forms.Cursors]::WaitCursor
        try {
            $p = Expand-ZipEntry $t.ZipPath $t.Entry
            Append-Log ((T "Extrait : {0} -> {1}") -f "$($t.Entry)", "$p")
            # FIX4B (revue du lot 4, C3) : image extraite controlee contre la taille et le CRC-32 annonces par l archive
            # (ZipArchive ne verifie pas les donnees) : une image alteree n est jamais ecrite, meme si la liste de reference
            # dit l archive « officiel »
            if ($t.FileKind -eq 'image') {
                $chk = Test-LibZipEntryData $t.ZipPath $t.Idx $t.Entry $p
                if ($chk -and -not $chk.Ok) {
                    try { [System.IO.File]::Delete($p) } catch { }
                    Show-LibNotice ((T "Image altérée dans l'archive : CRC-32 {0} au lieu de {1}. Écriture annulée.") -f $chk.Got, $chk.Want)
                    return $null
                }
            }
            return @{ Path = $p; IsImage = ($t.FileKind -eq 'image'); Source = "$($t.ZipPath)|$($t.Entry)" }
        } catch {
            Append-Log ((T "Extraction impossible : {0}") -f "$($_.Exception.Message)")
            return $null
        } finally { $form.Cursor = [System.Windows.Forms.Cursors]::Default }
    }
    if ($t.Kind -eq 'image' -or $t.Kind -eq 'doc' -or $t.Kind -eq 'other') {
        return @{ Path = $t.Path; IsImage = ($t.Kind -eq 'image'); Source = $t.Path }
    }
    return $null
}

# ============================== BIBLIOTHEQUE : LISTE DES RESULTATS (12.8, LOT 4A) =
# Recherche saisie : ListView Details groupee par titre court (groupes non repliables : ListViewGroup.CollapsedState
# n existe pas en .NET Framework), colonnes Variante, Disq., Version, Langue, Etat, Format, Taille, Dossier ; tri par
# colonne ; badges (pastille du format et pictogramme d etat du lot 3) ; filtres Format, Langue, copies modifiees,
# originaux. Travail differe (bloc INFO des IPF, disquettes manquantes) par tranches au minuteur principal : ni runspace
# ni bloc C# nouveau, l interface reste disponible pendant la lecture d un partage.

function Get-LibViewCodes { return @('large', 'small', 'details', 'tree') }

function Set-LibView([string]$v) {
    # 12.12 (lot B) : affichage de la Bibliotheque. Liste des jeux $lvGames (virtuelle) : large, grandes icones ; small,
    # petites icones (images de 24 px, un titre par ligne, colonne a la largeur du plus long titre : Update-LibGameColumn) ;
    # details, colonnes Jeu, Disquettes, Format, Langues, Etat. tree : arborescence des dossiers. rc8 : l affichage
    # « Liste » de la rc7 (images de 16 px), trop proche des petites icones, est retire ('list' vaut 'small')
    if ($v -eq 'list') { $v = 'small' }
    if ((Get-LibViewCodes) -notcontains $v) { $v = 'large' }
    $was = $script:LibView
    $script:LibView = $v
    $list = ($v -ne 'tree')
    if ($list) { $script:LibViewGames = $v }
    $script:LibListMode = $list
    if ($list) {
        $small = if ($v -eq 'small') { $imgLibGameM } else { $imgLibGameS }
        if (-not [object]::ReferenceEquals($lvGames.SmallImageList, $small)) { $lvGames.SmallImageList = $small }
        $view = switch ($v) { 'large' { [System.Windows.Forms.View]::LargeIcon } 'details' { [System.Windows.Forms.View]::Details } default { [System.Windows.Forms.View]::List } }
        if ($lvGames.View -ne $view) { $lvGames.View = $view }
        if ($v -eq 'details' -and $lvGames.Columns.Count -gt 0) {
            $cw = if ($script:LibGameColW -gt 0) { [int]$script:LibGameColW } else { 230 }
            $wasR = $script:LibRendering; $script:LibRendering = $true
            try { $lvGames.Columns[0].Width = $cw } finally { $script:LibRendering = $wasR }
        }
        # Etat et lectures a la demande : lignes refaites pour l affichage choisi (Get-LibGameItem)
        if ($was -ne $v) { foreach ($g in $script:LibGames) { $g.Item = $null }; if ($lvGames.IsHandleCreated) { $lvGames.Invalidate() } }
        # 12.13 : le tri par colonne est propre a l affichage « Details » : ordre des titres en le quittant, tri a preparer
        # de nouveau en y revenant
        if ($was -ne $v -and $script:LibGameSort.Col -ge 0 -and ([bool]$script:LibGameSort.Applied -ne (Test-LibGameSortOn))) { Reset-LibGameSort; Update-LibGameList -Force }
    }
    $lvGames.Visible = $list; $treeLib.Visible = -not $list
    foreach ($c in @($cmbLibFmt, $cmbLibLang, $chkLibHideMod, $chkLibOrig)) { $c.Enabled = $list }
    $i = [array]::IndexOf((Get-LibViewCodes), $v)
    if ($cmbLibView.Items.Count -gt $i -and $cmbLibView.SelectedIndex -ne $i) {
        $wasR = $script:LibRendering; $script:LibRendering = $true
        try { $cmbLibView.SelectedIndex = $i } finally { $script:LibRendering = $wasR }
    }
    Update-LibLayout
}

function Get-LibTitleFitWidth {
    # Largeur de titre (px) que la colonne des petites icones doit montrer en entier : le plus long titre jusqu a 100 jeux ;
    # au-dela, celle de 98 % des titres (longueurs comptees a l arrivee des jeux, 6,4 px par caractere), sans depasser le
    # plus long : sur 23 000 jeux, quelques titres de 800 px regleraient sinon la colonne de tous les autres (116 px de
    # mediane). Un titre plus long est coupe ; il reste entier dans son infobulle
    $n = [int]$script:LibTitleN; $w = [int]$script:LibTitleW
    if ($n -lt 100) { return $w }
    $skip = [int][math]::Floor($n * 0.02); $h = $script:LibTitleLens; $c = 0
    for ($i = $h.Length - 1; $i -ge 0; $i--) {
        $c += $h[$i]
        if ($c -gt $skip) { return [int][math]::Min($w, [math]::Ceiling($i * 6.4)) }
    }
    return $w
}

function Update-LibGameColumn {
    # 12.12 rc8 : petites icones (affichage « List » de Windows, rempli colonne par colonne) : la colonne prend la largeur
    # des titres (Get-LibTitleFitWidth), image de 24 px et marges comprises, bornee a $script:LibSmallColMax et a la
    # largeur de la liste. La rc7 la fixait a 210 px : des titres coupes a cote d une place vide. A regler apres le
    # changement de liste d images et d affichage (sinon Windows la remet a 120 px)
    if ($script:LibView -ne 'small' -or $lvGames.Columns.Count -eq 0) { return }
    $max = [int][math]::Max(160, [math]::Min([int]$script:LibSmallColMax, $lvGames.ClientSize.Width - 6))
    $cw = [int][math]::Max(160, [math]::Min($max, (Get-LibTitleFitWidth) + 36))
    if ($lvGames.Columns[0].Width -eq $cw) { return }
    $wasR = $script:LibRendering; $script:LibRendering = $true
    try { $lvGames.Columns[0].Width = $cw } finally { $script:LibRendering = $wasR }
}

function Set-LibPaneWidth([int]$w) {
    # 12.12 rc8 : largeur du panneau du jeu reglee a la souris (separateur entre la liste et le panneau), bornee a la
    # page d aujourd hui (260 px au moins, 220 px laisses a la liste) ; 0 : largeur automatique
    if ($w -gt 0) { $w = [int][math]::Max(260, [math]::Min($w, [int]$tabL.ClientSize.Width - 248)) }
    $script:LibPaneW = [int][math]::Max(0, $w)
    Update-LibLayout
}

function Set-LibFilesHeight([int]$h) {
    # 12.12 rc8 : hauteur de la liste des fichiers du jeu reglee a la souris (separateur sous la liste) ; 0 : hauteur
    # automatique. Bornes appliquees par Update-LibPanelLayout
    $script:LibFilesH = [int][math]::Max(0, $h)
    Update-LibPanelLayout
}

function Set-LibSearchView {
    # Recherche saisie depuis l affichage « Dossiers » : la page revient au dernier affichage en liste de jeux (la recherche
    # ne filtre pas l arborescence)
    if ($script:LibView -eq 'tree' -and $txtLibFilter.Text.Trim()) { Set-LibView $script:LibViewGames }
}

function Set-LibRootShown([bool]$on) {
    # Bandeau « Dossier et options » (dossier de la Bibliotheque, actualisation, index, liste de reference, options de la
    # recherche) : replie par defaut, deplie par son bouton ou quand aucun dossier n est regle
    if ($script:LibRootShown -eq $on -and $pnlLibRoot.Visible -eq $on) { return }
    $script:LibRootShown = $on
    $pnlLibRoot.Visible = $on
    Update-LibLayout
}

function Update-LibLayout {
    # 12.12 (lot B) : mise en place de toute la page d apres sa taille, sans ancrage (les controles ancres des deux cotes
    # gardaient une taille fausse quand la page passait sous sa taille de conception). De haut en bas : bandeau « Dossier et
    # options » (deplie), ligne de la recherche, ligne des filtres et de l affichage, puis la liste (jeux ou arborescence)
    # a gauche avec son compteur, et le panneau du jeu a droite (35 % de la largeur, de 304 a 560 px : a la taille par
    # defaut de la fenetre, la liste garde la place de trois grandes icones par rangee)
    $w = [int]$tabL.ClientSize.Width; $h = [int]$tabL.ClientSize.Height
    if ($w -lt 200 -or $h -lt 120) { return }
    $m = 10; $y = 8
    if ($script:LibRootShown) {
        $pw0 = $w - 12
        $pnlLibRoot.SetBounds(6, $y, $pw0, 62)
        $x = $pw0 - 4
        $x -= $btnLibReindex.Width; $btnLibReindex.SetBounds($x, 2, $btnLibReindex.Width, 26)
        $x -= $btnLibRefresh.Width + 6; $btnLibRefresh.SetBounds($x, 2, $btnLibRefresh.Width, 26)
        $x -= $btnLibRoot.Width + 6; $btnLibRoot.SetBounds($x, 2, $btnLibRoot.Width, 26)
        $tx = $lblLibRoot.Right + 6
        $txtLibRoot.SetBounds($tx, 3, [math]::Max(60, $x - 6 - $tx), $txtLibRoot.Height)
        $x = 4
        $btnLibDat.SetBounds($x, 32, $btnLibDat.Width, 26); $x += $btnLibDat.Width + 6
        $lblLibDat.SetBounds($x, 37, 190, 18); $x += 194
        $btnLibDatClear.SetBounds($x, 32, $btnLibDatClear.Width, 26); $x += $btnLibDatClear.Width + 14
        $chkLibInDirs.Location = New-Object System.Drawing.Point($x, 35); $x += $chkLibInDirs.Width + 10
        $chkLibImgOnly.Location = New-Object System.Drawing.Point($x, 35)
        $y += 66
    }
    # Recherche, formats, langues ; a droite, le bouton du bandeau
    $bx = $w - $m - $btnLibFolder.Width
    $btnLibFolder.SetBounds($bx, $y, $btnLibFolder.Width, 26)
    $fw = [int][math]::Max(150, [math]::Min(300, $bx - $m - 8 - $btnLibFilter.Width - 6 - $cmbLibFmt.Width - 6 - $cmbLibLang.Width - 12))
    $txtLibFilter.SetBounds($m, ($y + 1), $fw, $txtLibFilter.Height)
    $x = $m + $fw + 4
    $btnLibFilter.SetBounds($x, $y, $btnLibFilter.Width, 26); $x += $btnLibFilter.Width + 8
    $cmbLibFmt.Location = New-Object System.Drawing.Point($x, ($y + 1)); $x += $cmbLibFmt.Width + 6
    $cmbLibLang.Location = New-Object System.Drawing.Point($x, ($y + 1))
    $y += 30
    # Filtres ; a droite, l affichage
    $chkLibOrig.Location = New-Object System.Drawing.Point($m, ($y + 3))
    $chkLibHideMod.Location = New-Object System.Drawing.Point(($chkLibOrig.Right + 14), ($y + 3))
    $cmbLibView.Location = New-Object System.Drawing.Point(($w - $m - $cmbLibView.Width), ($y + 1))
    $lblLibView.Location = New-Object System.Drawing.Point(($cmbLibView.Left - $lblLibView.Width - 4), ($y + 5))
    $y += 30
    # Liste et panneau
    $pw = [int][math]::Max(304, [math]::Min(560, [math]::Round($w * 0.35)))
    # rc8 : largeur reglee a la souris (Set-LibPaneWidth), tant que la page la permet
    if ($script:LibPaneW -gt 0) { $pw = [int][math]::Max(260, [math]::Min([int]$script:LibPaneW, [math]::Max(260, $w - 248))) }
    $px = $w - $m - $pw
    $lw = [int][math]::Max(120, $px - 8 - $m)
    $lh = [int][math]::Max(40, $h - $y - 24)
    $lvGames.SetBounds($m, $y, $lw, $lh)
    $splLibV.SetBounds(($px - 7), $y, 6, $lh)
    Update-LibGameColumn
    # Affichage « Details » : la colonne « Jeu » prend la place que laissent les autres (150 px au moins), tant que
    # l utilisateur ne l a pas reglee
    if ($script:LibView -eq 'details' -and -not $script:LibGameColUser -and $lvGames.Columns.Count -eq 5) {
        # rc8 : la colonne « Etat » suit aussi la largeur de la liste (18 %, de 110 a 230 px) : a 110 px, un etat
        # comme « inconnu [cr ABC] » etait coupe dans une liste large
        $sw = [int][math]::Max(110, [math]::Min(230, [math]::Round($lw * 0.18)))
        if ($lvGames.Columns[4].Width -ne $sw) {
            $wasR = $script:LibRendering; $script:LibRendering = $true
            try { $lvGames.Columns[4].Width = $sw } finally { $script:LibRendering = $wasR }
        }
        $rest = 0; for ($j = 1; $j -lt 5; $j++) { $rest += $lvGames.Columns[$j].Width }
        $cw = [int][math]::Max(150, $lw - $rest - 22)
        if ($lvGames.Columns[0].Width -ne $cw) {
            $wasR = $script:LibRendering; $script:LibRendering = $true
            try { $lvGames.Columns[0].Width = $cw } finally { $script:LibRendering = $wasR }
        }
        $script:LibGameColW = $cw
    }
    $treeLib.SetBounds($m, $y, $lw, $lh)
    $lblLibCount.SetBounds($m, ($y + $lh + 3), $lw, 18)
    # Titre du jeu ; a sa droite, « Ouvrir » et « Ouvrir le dossier » en icones ; en bas, le bouton d ecriture (12.12 rc9 :
    # « Ecrire sur disquette », qui ouvre la page « Ecrire » ; l ancien bouton « Ecriture rapide » reste masque)
    $lblLibTitle.SetBounds($px, ($y + 3), ($pw - 68), 18)
    $btnLibOpen.SetBounds(($px + $pw - 64), $y, 30, 24); $btnLibExplore.SetBounds(($px + $pw - 30), $y, 30, 24)
    $by = $h - 6 - 34
    $btnLibSlow.SetBounds($px, $by, $pw, 34)
    Update-LibPanelLayout
}

function Get-LibFormatCode([string]$ext, [string]$kind) {
    # Format affiche : extension en majuscules (4 lettres au plus), ZIP pour une archive
    if ($kind -eq 'zip') { return 'ZIP' }
    if (-not $ext) { return '' }
    $c = $ext.TrimStart('.').ToUpperInvariant()
    if ($c.Length -gt 4) { $c = $c.Substring(0, 4) }
    return $c
}

function Get-LibFormatColor([string]$fmt) {
    # Couleur de la pastille du format : IPF Accent, ADF Floppy, ZIP Zip, flux (SCP, HFE...) WarnInk, documents Muted,
    # autres images secteur Ok ; texte blanc (contraste >= 3:1, element graphique)
    if ($fmt -eq 'IPF') { return $script:Theme.Accent }
    if ($fmt -eq 'ADF') { return $script:Theme.Floppy }
    if ($fmt -eq 'ZIP') { return $script:Theme.Zip }
    if (@('SCP', 'HFE', 'A2R', 'RAW', 'CTR', 'DMK') -contains $fmt) { return $script:Theme.WarnInk }
    if (@('PDF', 'TXT', 'JPG', 'JPEG', 'PNG', 'GIF', 'NFO', 'MD') -contains $fmt) { return $script:Theme.Muted }
    return $script:Theme.Ok
}

function Get-LibRecord([string]$rel, [long]$size, [string]$kind) {
    # Fiche d un fichier de la liste ; nom analyse une fois (cache par chemin relatif et taille)
    $r = $script:LibRecCache[$rel]
    if ($r -and $r.Size -eq $size -and $r.Kind -eq $kind) { return $r }
    $i = $rel.LastIndexOf('\')
    $name = $rel.Substring($i + 1)
    $relDir = if ($i -gt 0) { $rel.Substring(0, $i) } else { '' }
    $dirName = if ($relDir) { $relDir.Substring($relDir.LastIndexOf('\') + 1) } else { $script:LibRootLeaf }
    $info = Get-LibNameInfo $name $dirName
    $path = $script:LibRoot + '\' + $rel
    $dirFull = if ($relDir) { $script:LibRoot + '\' + $relDir } else { $script:LibRoot }
    $setId = "$dirFull|$($info.SetKey)"
    # 12.13 (memoire) : dossier et jeu de disquettes en un seul exemplaire pour toutes leurs fiches ($script:LibStrPool) ;
    # Pend (Add-LibScanRec) pose des la creation : une cle ajoutee ensuite doublait la place de la table
    $sp = $script:LibStrPool
    if ($null -ne $sp) {
        if ($relDir) { $t = $sp[$relDir]; if ($null -eq $t) { $sp[$relDir] = $relDir } else { $relDir = $t } }
        $t = $sp[$setId]; if ($null -eq $t) { $sp[$setId] = $setId } else { $setId = $t }
    }
    $r = @{ Rel = $rel; Path = $path; Name = $name; RelDir = $relDir; Size = $size; Kind = $kind; Ext = $info.Ext
            Fmt = (Get-LibFormatCode $info.Ext $kind); Info = $info; SetId = $setId; Item = $null; StateText = ''; Pend = $false }
    # 12.13 (memoire, etape 2) : fiche compacte, memes cles et memes acces (GwRec, 030 ; schema de 040, absent : Hashtable)
    if ($null -ne $script:LibRecSchema) { $r = [GwRec]::From($script:LibRecSchema, $r) }
    $script:LibRecCache[$rel] = $r
    return $r
}

function Get-LibNodeRecord($tag) {
    # Fiche d un element de l arborescence (dossier, fichier, archive, entree d archive)
    if (-not $tag) { return $null }
    if ($tag.Kind -eq 'dir') { return @{ Kind = 'dir'; Path = $tag.Path } }
    if ($tag.Kind -eq 'zipentry') { return (Get-LibEntryRecord $tag) }
    if (-not $tag.Path) { return $null }
    $name = [System.IO.Path]::GetFileName($tag.Path); $dir = [System.IO.Path]::GetDirectoryName($tag.Path)
    $info = Get-LibNameInfo $name ([System.IO.Path]::GetFileName($dir))
    return @{ Kind = $tag.Kind; Path = $tag.Path; Name = $name; Size = [long]$tag.Size; Ext = $info.Ext; Fmt = (Get-LibFormatCode $info.Ext $tag.Kind)
              Info = $info; SetId = "$dir|$($info.SetKey)"; RelDir = $dir; Rel = $tag.Path; Item = $null; StateText = '' }
}

function Get-LibEntryRecord($e) {
    # Fiche d une entree d archive ZIP (arborescence, ou entree choisie dans le panneau)
    $name = $e.Entry.Substring($e.Entry.LastIndexOf('/') + 1)
    $info = Get-LibNameInfo $name ''
    return @{ Kind = 'zipentry'; ZipPath = $e.ZipPath; Entry = $e.Entry; Size = [long]$e.Size; FileKind = $e.FileKind; Name = $name; Idx = $e.Idx
              Ext = $info.Ext; Fmt = (Get-LibFormatCode $info.Ext $e.FileKind); Info = $info; Path = $e.ZipPath; SetId = ''; Item = $null; StateText = '' }
}

function Get-LibIpfKey($r) {
    if ($r.Kind -eq 'zipentry') { return "$($r.ZipPath)|$($r.Entry)|$($r.Size)" }
    return "$($r.Path)|$($r.Size)"
}

function Read-LibBytes($r, [long[]]$at, [int[]]$len) {
    # Octets aux positions croissantes $at d un fichier, ou d une entree de ZIP (flux decompresse en memoire, sans
    # extraction). Fichier partage en lecture (FileShare.ReadWrite) ; element $null si la lecture est incomplete
    $res = New-Object 'object[]' $at.Count
    $zip = $null; $s = $null
    try {
        if ($r.Kind -eq 'zipentry') {
            $zip = [System.IO.Compression.ZipFile]::OpenRead((Get-IoPath $r.ZipPath))
            $e = $zip.GetEntry($r.Entry)
            if (-not $e) { return ,$res }
            $s = $e.Open()
        } else {
            $s = [System.IO.File]::Open((Get-IoPath $r.Path), [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
        }
        $pos = [long]0
        for ($i = 0; $i -lt $at.Count; $i++) {
            if ($s.CanSeek) { [void]$s.Seek($at[$i], [System.IO.SeekOrigin]::Begin); $pos = $at[$i] }
            else {
                $skip = New-Object byte[] 65536
                while ($pos -lt $at[$i]) { $k = $s.Read($skip, 0, [int][math]::Min(65536, $at[$i] - $pos)); if ($k -le 0) { break }; $pos += $k }
                if ($pos -lt $at[$i]) { break }
            }
            $buf = New-Object byte[] $len[$i]; $got = 0
            while ($got -lt $len[$i]) { $k = $s.Read($buf, $got, $len[$i] - $got); if ($k -le 0) { break }; $got += $k }
            $pos += $got
            if ($got -eq $len[$i]) { $res[$i] = $buf }
        }
    } catch { } finally {
        if ($s) { $s.Dispose() }
        if ($zip) { $zip.Dispose() }
    }
    return ,$res
}

function Get-LibIpf($r) {
    # Bloc INFO d un IPF (108 premiers octets), en cache par chemin et taille
    $k = Get-LibIpfKey $r
    $o = $script:LibIpfCache[$k]
    if ($o) { return $o }
    $b = Read-LibBytes $r @(0) @(108)
    $o = Get-IpfInfoBlock $b[0]
    $script:LibIpfCache[$k] = $o
    return $o
}

function Get-LibAdf($r) {
    # Bloc de demarrage (1 024 octets) et bloc racine (880, ou 1760 en haute densite) d un ADF
    $size = [long]$r.Size
    $hd = ($size -gt 0 -and $size % 22528 -eq 0 -and $size / 11264 -gt 84)
    $rootAt = if ($hd) { [long]1760 * 512 } else { [long]880 * 512 }
    $b = Read-LibBytes $r @(0, $rootAt) @(1024, 512)
    return (Get-AdfInfo $b[0] $b[1] $size)
}

function Get-LibRowState($r) {
    # Colonne « Etat » et badge : identification par la liste de reference (12.8, lot 4b : officiel, modifie, inconnu ;
    # « … » en attente), puis, pour un IPF, bloc INFO (lu en differe), puis mentions TOSEC du nom. Pictogramme (lot 3) :
    # h2 image defectueuse ([b] [o] [u] [v]) ou CRC faux ; h1 copie modifiee (mention du nom, ou modifie d apres la liste) ;
    # h0 officiel d apres la liste ; sps structure SPS (disquette du logo) ; h0 image verifiee [!] ; user IPF utilisateur
    # (disquette grise) ; hq bloc INFO illisible ; aucun sinon
    $i = $r.Info; $parts = @(); $icon = ''
    $ds = Get-LibDatQuick $r
    $dk = if ($ds) { [string]$ds.State } else { '' }
    if ($dk -and $dk -ne 'wait') { $parts += (Get-LibDatWord $dk) }
    $ipfKind = ''
    if ($r.Ext -eq '.ipf' -and $r.Kind -ne 'zip') {
        $ipf = $script:LibIpfCache[(Get-LibIpfKey $r)]
        $ipfKind = if ($ipf) { $ipf.Kind } else { 'wait' }
    }
    switch ($ipfKind) {
        'sps'   { $parts += 'SPS' }
        'user'  { $parts += (T 'utilisateur') }
        'crc'   { $parts += (T 'CRC faux') }
        'none'  { $parts += '?' }
        'other' { $parts += '?' }
        'wait'  { $parts += '…' }
    }
    if ($dk -eq 'wait' -and $ipfKind -ne 'wait') { $parts = @('…') + $parts }
    if ($i.FlagText) { $parts += $i.FlagText }
    if ($i.State -eq 'bad' -or $ipfKind -eq 'crc') { $icon = 'h2' }
    elseif ($i.State -eq 'mod' -or $dk -eq 'mod') { $icon = 'h1' }
    elseif ($dk -eq 'ok') { $icon = 'h0' }
    elseif ($ipfKind -eq 'sps') { $icon = 'sps' }
    elseif ($i.State -eq 'ok') { $icon = 'h0' }
    elseif ($ipfKind -eq 'user') { $icon = 'user' }
    elseif ($ipfKind -eq 'none' -or $ipfKind -eq 'other') { $icon = 'hq' }
    $col = $script:Theme.Muted
    switch ($icon) { 'h2' { $col = Get-QualInk 3 } 'h1' { $col = $script:Theme.WarnInk } 'sps' { $col = $script:Theme.Accent } 'h0' { $col = Get-QualInk 0 } }
    if (-not $icon -and $i.FlagText) { $col = [System.Drawing.SystemColors]::WindowText }
    return @{ Text = ($parts -join ' '); Icon = $icon; Color = $col; Ipf = $ipfKind; Dat = $dk }
}

function Get-LibStateIcon([string]$icon) {
    # Pictogramme d etat de 16 px : ceux du lot 3 (h0, h1, h2, hq), disquette du logo pour la structure SPS, grisee pour un
    # IPF utilisateur ; en cache avec les ressources de la qualite (liberees a la fermeture)
    if ($icon -ne 'sps' -and $icon -ne 'user') { return (Get-QualityIcon $icon 16) }
    $k = "ilib$icon"
    $o = $script:QualGdi[$k]
    if ($o) { return $o }
    if ($icon -eq 'user') { $o = New-QualityGreyBitmap (Get-LibStateIcon 'sps') }
    else {
        $o = New-Object System.Drawing.Bitmap(16, 16, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $g = [System.Drawing.Graphics]::FromImage($o)
        try { $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias; Draw-PictoFloppy $g 0 0 16 $false } finally { $g.Dispose() }
    }
    $script:QualGdi[$k] = $o
    return $o
}

function New-LibBadge([string]$fmt, [string]$icon) {
    # Badge de 42 x 16 px de la colonne « Variante » : pastille du format, puis pictogramme d etat
    $bmp = New-Object System.Drawing.Bitmap(42, 16, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    try {
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
        if ($fmt) {
            $rr = New-RoundRect 0.5 2 24 12 3
            $g.FillPath((Get-QualBrush (Get-LibFormatColor $fmt)), $rr); $rr.Dispose()
            $f = Get-QualFont 'Segoe UI' $(if ($fmt.Length -gt 3) { 5 } else { 6 }) 'Bold'
            $g.DrawString($fmt, $f, (Get-QualBrush ([System.Drawing.Color]::White)), (New-Object System.Drawing.RectangleF(0, 2, 25, 12)), (Get-QualSf 'center'))
        }
        if ($icon) { $g.DrawImage((Get-LibStateIcon $icon), 26, 0, 16, 16) }
    } finally { $g.Dispose() }
    return $bmp
}

function Get-LibBadgeKey($r, $st) {
    $k = "$($r.Fmt)|$($st.Icon)"
    if (-not $imgLibBadge.Images.ContainsKey($k)) { $imgLibBadge.Images.Add($k, (New-LibBadge $r.Fmt $st.Icon)) }
    return $k
}

function Set-LibResults([string]$root, $cand, [string[]]$all) {
    # Nouvelle recherche : $cand, candidats de l index ou de la recherche de repli (Rel, Size, Kind ; ordre des chemins) ;
    # $all, chemins relatifs retenus par la regle des mots ; puis liste
    Stop-LibWork
    $rootT = $root.TrimEnd('\')
    if ($script:LibRoot -ne $rootT) {
        $script:LibRecCache = @{}; $script:LibSetCache = @{}
        if ($null -ne $script:LibStrPool) { $script:LibStrPool.Clear() }    # 12.13 : textes partages des fiches retirees
    }
    $script:LibRoot = $rootT
    $script:LibRootLeaf = [System.IO.Path]::GetFileName($rootT)
    $script:LibCand = $cand
    $script:LibAll = [string[]]@(); if ($null -ne $all) { $script:LibAll = [string[]]$all }
    # FIX4B (revue du lot 4, C4) : nouvelle recherche ou « Actualiser » : etats d identification lus dans les fichiers
    # revalides en differe (un fichier modifie a taille egale, un ADF ou un emulateur enregistre une partie, n est plus
    # dit « officiel ») ; pas a chaque tri ou filtre
    $script:LibDatRecheck = $true
    Update-LibFormatChoices
    Show-LibResults
}

function Update-LibFormatChoices {
    # Formats presents dans les correspondances (extensions, operateurs vectorises) ; choix courant garde, meme absent
    $cur = if ($cmbLibFmt.SelectedIndex -gt 0) { [string]$cmbLibFmt.SelectedItem } else { '' }
    $set = @{}
    if ($script:LibAll.Count -gt 0) {
        $ext = [string[]](($script:LibAll -replace '^.*\\', '') -replace '^[^.]*$', '' -replace '^.*\.', '')
        foreach ($x in [System.Collections.Generic.HashSet[string]]::new($ext, [System.StringComparer]::OrdinalIgnoreCase)) {
            if (-not $x) { continue }
            $c = $x.ToUpperInvariant(); if ($c.Length -gt 4) { $c = $c.Substring(0, 4) }
            $set[$c] = $true
        }
    }
    if ($cur) { $set[$cur] = $true }
    $script:LibRendering = $true
    try {
        $cmbLibFmt.BeginUpdate()
        $cmbLibFmt.Items.Clear(); [void]$cmbLibFmt.Items.Add((T 'Tous les formats'))
        foreach ($f in @($set.Keys | Sort-Object)) { [void]$cmbLibFmt.Items.Add($f) }
        $cmbLibFmt.SelectedIndex = $(if ($cur) { $cmbLibFmt.Items.IndexOf($cur) } else { 0 })
        $cmbLibFmt.EndUpdate()
    } finally { $script:LibRendering = $false }
}

function Update-LibLangChoices($recs, $langs = $null) {
    # Langues presentes dans les fiches analysees (indiquees, ou langue du pays) ; choix courant garde, meme absent.
    # 12.12 (lot B) : $langs, langues deja relevees par l analyse des noms (cles), a la place des fiches
    $cur = if ($cmbLibLang.SelectedIndex -gt 0) { [string]$cmbLibLang.SelectedItem } else { '' }
    $set = @{}
    if ($null -ne $langs) { foreach ($l in @($langs.Keys)) { $set[[string]$l] = $true } }
    else { foreach ($r in $recs) { foreach ($l in $r.Info.LangList) { $set[$l] = $true } } }
    if ($cur) { $set[$cur] = $true }
    $script:LibRendering = $true
    try {
        $cmbLibLang.BeginUpdate()
        $cmbLibLang.Items.Clear(); [void]$cmbLibLang.Items.Add((T 'Toutes les langues'))
        foreach ($l in @($set.Keys | Sort-Object)) { [void]$cmbLibLang.Items.Add($l) }
        $cmbLibLang.SelectedIndex = $(if ($cur) { $cmbLibLang.Items.IndexOf($cur) } else { 0 })
        $cmbLibLang.EndUpdate()
    } finally { $script:LibRendering = $false }
}

function Update-LibFilters {
    # Filtre change : liste des jeux refaite depuis les fiches en cache (aucune nouvelle recherche)
    if ($script:LibRendering -or -not $script:LibListMode -or $null -eq $script:LibAll) { return }
    Show-LibResults -Keep
}

function Get-LibSortValue($r, [int]$col) {
    # Partie de cle de tri croissant d une colonne (comparaison ordinale) : nombres sur des chiffres fixes, textes en
    # minuscules. Ordre decroissant : Get-LibDescKeys
    $num = $null
    switch ($col) {
        0 { $s = $(if ($r.Info.Variant) { $r.Info.Variant } else { $r.Info.Base }) }
        1 { $num = [long]$r.Info.DiskNo }
        2 { $s = [string]$r.Info.Version }
        3 { $s = [string]$r.Info.Langs }
        4 { $s = [string](Get-LibRowState $r).Text }
        5 { $s = [string]$r.Fmt }
        6 { $num = [long]$r.Size }
        default { $s = [string]$r.RelDir }
    }
    if ($null -ne $num) { return $num.ToString('D15') }
    return $s.ToLowerInvariant() + [char]0
}

function Get-LibDescKeys([string[]]$vals) {
    # Cles de tri decroissant : rang de chaque valeur dans l ordre ordinal croissant, inverse et ecrit sur 7 chiffres
    # (valeurs egales : meme rang, departagees ensuite par le nom du fichier). Aucune transformation caractere par caractere
    $s = [string[]]$vals.Clone()
    [Array]::Sort([Array]$s, [System.Collections.IComparer][System.StringComparer]::Ordinal)
    $rank = [System.Collections.Generic.Dictionary[string, int]]::new([System.StringComparer]::Ordinal)
    foreach ($v in $s) { if (-not $rank.ContainsKey($v)) { $rank[$v] = $rank.Count } }
    $top = $rank.Count
    $out = New-Object 'string[]' $vals.Length
    for ($i = 0; $i -lt $vals.Length; $i++) { $out[$i] = ($top - $rank[$vals[$i]]).ToString('D7') }
    return ,$out
}

function Get-LibSetSortValue($r, [string]$sep) {
    # FIX4B (revue du lot 4, constat 1) : ordre dans un groupe : images et archives avant les documents, puis jeu de
    # disquettes (variante du jeu, version, langue, mentions, extension), puis disquette. Les disquettes d un meme jeu restent
    # contigues : la copie [cr] allemande en deux disquettes ne s intercale plus entre celles de l original en trois
    $i = $r.Info
    $rank = if ($r.Kind -eq 'doc' -or $r.Kind -eq 'other') { '1' } else { '0' }
    return ($rank + $sep + ([string]$i.SetVariant).ToLowerInvariant() + $sep + ([string]$i.Version).ToLowerInvariant() + $sep + [string]$i.Langs + $sep +
            ([string]$i.FlagText).ToLowerInvariant() + $sep + [string]$r.Ext + $sep + ([long]$i.DiskNo).ToString('D4'))
}

function Sort-LibRecords($recs) {
    # Groupes dans l ordre des titres ; dans un groupe : colonne choisie (croissant ou decroissant), puis jeu de disquettes
    # et disquette (Get-LibSetSortValue) ; nom du fichier en dernier. Cle composee triee par [Array]::Sort (ordinal,
    # natif) : Sort-Object avec des blocs de script prenait plusieurs secondes pour 2 000 lignes sous Windows PowerShell 5.1
    $col = [int]$script:LibSort.Col; $desc = [bool]$script:LibSort.Desc
    $n = $recs.Count
    $keys = New-Object 'string[]' $n; $arr = New-Object 'object[]' $n
    $sep = [string][char]1
    $vals = $null
    if ($col -ge 0) {
        $vals = New-Object 'string[]' $n
        for ($i = 0; $i -lt $n; $i++) { $vals[$i] = Get-LibSortValue $recs[$i] $col }
        if ($desc) { $vals = Get-LibDescKeys $vals }
    }
    for ($i = 0; $i -lt $n; $i++) {
        $r = $recs[$i]; $arr[$i] = $r
        $v = Get-LibSetSortValue $r $sep
        if ($null -ne $vals) { $v = $vals[$i] + $sep + $v }
        $keys[$i] = $r.Info.SortKey + $sep + $r.Info.Key + $sep + $v + $sep + $r.Name.ToLowerInvariant()
    }
    # Surcharge non generique imposee : sinon PowerShell lie Sort<TKey,TValue> sur une copie des lignes (cles seules triees)
    [Array]::Sort([Array]$keys, [Array]$arr, [System.Collections.IComparer][System.StringComparer]::Ordinal)
    return ,$arr
}

function Set-LibSort([int]$col) {
    # Clic sur un en-tete : tri par cette colonne, puis ordre inverse au clic suivant (fleche dans l en-tete)
    if ($script:LibSort.Col -eq $col) { $script:LibSort.Desc = -not $script:LibSort.Desc } else { $script:LibSort.Col = $col; $script:LibSort.Desc = $false }
    for ($j = 0; $j -lt $lvLib.Columns.Count; $j++) {
        $t = $script:LibColTitles[$j]
        $c = $lvLib.Columns[$j]
        if ($j -eq $col) {
            $t += $(if ($script:LibSort.Desc) { ' ▼' } else { ' ▲' })
            # FIX4B (revue du lot 4) : colonne elargie si son titre et la fleche n y tiennent pas (« Langue ▲ »)
            $need = Get-LibColumnWidth $t
            if ($c.Width -lt $need) { $c.Width = $need; $script:LibColAuto[$j] = $need }
        } elseif ($script:LibColAuto[$j] -and $c.Width -eq $script:LibColAuto[$j] -and $j -lt $script:LibColW.Count) {
            # Colonne qui n est plus triee : largeur de depart rendue (sauf si l utilisateur l a changee entre-temps)
            $c.Width = $script:LibColW[$j]; $script:LibColAuto[$j] = 0
        }
        $c.Text = $t
    }
    # 12.12 (lot B) : la liste triee est celle des fichiers du jeu choisi (panneau de droite) ; la liste des jeux reste
    # dans l ordre des titres
    if (-not $script:LibRendering -and $script:LibGameCur) { Show-LibGame $script:LibGameCur -Keep }
}

# 12.13 : tri de la liste des jeux par colonne (affichage « Details »). Les colonnes d un jeu ne sont calculees qu a
# l affichage de sa ligne : pour trier, il faut celles de tous les jeux (environ 3 s pour 23 000 jeux). Elles sont donc
# calculees par tranches (Step-LibGameSort : la premiere au clic, la suite au minuteur), et la liste n est triee qu a la
# fin ; une liste courte l est aussitot. Tri par « Etat » (revue de la rc1) : les etats pas encore lus dans les fichiers
# (bloc INFO d un IPF, identification par la liste de reference) sont demandes pour tous les jeux de la liste, pas
# seulement pour ceux qui s affichent, $script:LibSortAhead lectures d avance au plus (les lectures du jeu choisi et des
# lignes affichees gardent ainsi la tete du travail differe) ; la liste n est triee qu a la fin de ces lectures, et reste
# d ici la dans l ordre des titres, avec « tri x/N » au compteur. Les disquettes manquantes (lecture d un dossier par
# jeu de disquettes) ne sont demandees que pour ces jeux : lues plus tard pour un autre, elles completent le texte de
# sa ligne sans la deplacer (meme rang ; prochain clic sur l en-tete).

function Test-LibGameSortOn {
    # Tri par colonne demande et applicable : affichage « Details », colonne autre que « Jeu », ou « Jeu » en ordre inverse
    $st = $script:LibGameSort
    return ($script:LibView -eq 'details' -and ([int]$st.Col -gt 0 -or ([int]$st.Col -eq 0 -and [bool]$st.Desc)))
}

function Reset-LibGameSort {
    # Tri par colonne a preparer de nouveau (nouvelle liste de jeux, autre colonne, retour a l affichage « Details ») :
    # Pos 0. Sans objet, ou tri par titre (aucune colonne a calculer) : Pos -1
    $script:LibGameSort.Pos = $(if ((Test-LibGameSortOn) -and [int]$script:LibGameSort.Col -gt 0) { 0 } else { -1 })
    $script:LibGameSort.Wait = $false
}

function Get-LibGameSortKeys([string[]]$keys, $arr) {
    # Cles de tri des jeux $arr par la colonne choisie (comparaison ordinale), $keys etant leurs cles de titre : valeur de
    # la colonne, puis cle du titre (a valeur egale, ordre des titres). Disquettes : nombre sur des chiffres fixes ;
    # formats et langues : texte de la colonne, en minuscules ; etat : rang du meilleur fichier (Get-LibStateRank :
    # officiel d abord, image defectueuse a la fin, jeu sans image de disquette apres tous), puis texte de la colonne.
    # Ordre inverse : Get-LibDescKeys. Colonnes d un jeu remises a calculer depuis la preparation : calculees ici
    $col = [int]$script:LibGameSort.Col; $n = $arr.Length
    $vals = New-Object 'string[]' $n
    for ($i = 0; $i -lt $n; $i++) {
        if ($col -le 0) { $vals[$i] = $keys[$i]; continue }
        $s = $arr[$i].Sum; if (-not $s) { $s = Get-LibGameSummary $arr[$i] }
        if ($col -eq 1) { $d = 0; [void][int]::TryParse([string]$s.Disks, [ref]$d); $vals[$i] = $d.ToString('D5') }
        elseif ($col -eq 2) { $vals[$i] = ([string]$s.Fmt).ToLowerInvariant() }
        elseif ($col -eq 3) { $vals[$i] = ([string]$s.Langs).ToLowerInvariant() }
        else { $vals[$i] = ([int]$s.Rank).ToString('D2') + ([string]$s.State).ToLowerInvariant() }
    }
    if ($script:LibGameSort.Desc) { $vals = Get-LibDescKeys $vals }
    $sep = [string][char]1
    $out = New-Object 'string[]' $n
    for ($i = 0; $i -lt $n; $i++) { $out[$i] = $vals[$i] + $sep + $keys[$i] }
    return ,$out
}

function Show-LibGameOrder {
    # Liste des jeux remise dans l ordre demande (colonne triee, ou titres), jeu choisi ramene a l ecran, compteur
    Update-LibGameList -Force
    if ($lvGames.IsHandleCreated -and $lvGames.SelectedIndices.Count -eq 1) { try { $lvGames.EnsureVisible([int]$lvGames.SelectedIndices[0]) } catch { } }
    Update-LibCountText
}

function Step-LibGameSort([int]$budgetMs = 100, [switch]$Quiet) {
    # Une tranche de la preparation du tri par colonne : colonnes (Get-LibGameSummary) des jeux qui ne les ont pas, dans
    # l ordre de leur arrivee, $budgetMs au plus ; a la fin, liste triee (-Quiet : a l appelant de la refaire). Rien
    # pendant l analyse des noms (des jeux arrivent encore) : la preparation attend sa fin. Rend $true tant qu il en reste.
    # Tri par « Etat » : lectures des jeux dont un etat reste a lire demandees au passage (Add-LibWorkItems, une fois par
    # liste affichee), $script:LibSortAhead d avance au plus : au-dela, la tranche s arrete sur ce jeu. Des lectures
    # attendues (Wait) : a la fin du passage, leur fin est attendue (Pos = nombre de jeux), puis un nouveau passage
    # recalcule par tranches les colonnes des jeux lus ; il ne demande plus rien (tout l a ete), et le tri est applique.
    # Seconde revue de la rc1 : « Originaux seulement » : tant que des fiches masquees attendent leur lecture, elles
    # peuvent rejoindre un jeu, nouveau ou deja parcouru (Update-LibPending) : ces lectures sont attendues aussi ; les
    # jeux arrives d ici la sont parcourus a leur suite, et le nouveau passage demande ce qui manque aux jeux completes
    $st = $script:LibGameSort
    if ($st.Pos -lt 0) { return $false }
    if (-not (Test-LibGameSortOn)) { $st.Pos = -1; return $false }
    $sc = $script:LibScan
    if ($sc -and $sc.Pos -lt $sc.Ents.Length) { return $true }
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $l = $script:LibGameList; $n = $l.Count; $i = [int]$st.Pos
    $byState = ([int]$st.Col -eq 4)
    if ($byState -and $sc -and [int]$sc.Pending -gt 0 -and $script:LibWork.Count -gt 0) { $st.Wait = $true }
    while ($i -lt $n) {
        $g = $l[$i]
        if (-not $g.Sum) { [void](Get-LibGameSummary $g) }
        if ($byState -and $g.Sum.Pending) {
            if ($script:LibWork.Count -ge $script:LibSortAhead) { break }
            foreach ($r in $g.Recs) { Add-LibWorkItems $r 'all' }
            if ($script:LibWork.Count -gt 0) { $st.Wait = $true }
        }
        $i++
        if (($i % 16) -eq 0 -and $sw.ElapsedMilliseconds -ge $budgetMs) { break }
    }
    if ($i -lt $n) { $st.Pos = $i; if (-not $Quiet) { Update-LibCountText }; return $true }
    if ($st.Wait) {
        $st.Pos = $n
        if ($script:LibWork.Count -eq 0) { $st.Wait = $false; $st.Pos = 0 }
        if (-not $Quiet) { Update-LibCountText }
        return $true
    }
    $st.Pos = -1
    if (-not $Quiet) { Show-LibGameOrder }
    return $false
}

function Set-LibGameSort([int]$col) {
    # Clic sur un en-tete de la liste des jeux : tri par cette colonne, puis ordre inverse au clic suivant (fleche dans
    # l en-tete, comme la liste des fichiers : Set-LibSort). Colonne elargie si son titre et la fleche n y tiennent pas,
    # largeur de depart rendue ensuite (sauf « Jeu » et « Etat », reglees par Update-LibLayout)
    if ($col -lt 0 -or $col -ge $lvGames.Columns.Count) { return }
    $st = $script:LibGameSort
    if ($st.Col -eq $col) { $st.Desc = -not $st.Desc } else { $st.Col = $col; $st.Desc = $false }
    $wasR = $script:LibRendering; $script:LibRendering = $true
    try {
        for ($j = 0; $j -lt $lvGames.Columns.Count -and $j -lt $script:LibGameColTitles.Count; $j++) {
            $t = [string]$script:LibGameColTitles[$j]; $c = $lvGames.Columns[$j]
            if ($j -eq $col) {
                $t += $(if ($st.Desc) { ' ▼' } else { ' ▲' })
                $need = Get-LibColumnWidth $t
                if ($j -ge 1 -and $j -le 3 -and $c.Width -lt $need) { $c.Width = $need; $script:LibGameColAuto[$j] = $need }
            } elseif ($script:LibGameColAuto[$j] -and $c.Width -eq $script:LibGameColAuto[$j] -and $j -lt $script:LibGameColW0.Count) {
                $c.Width = [int]$script:LibGameColW0[$j]; $script:LibGameColAuto[$j] = 0
            }
            $c.Text = $t
        }
    } finally { $script:LibRendering = $wasR }
    Update-LibLayout
    Reset-LibGameSort
    if ($st.Pos -ge 0) { [void](Step-LibGameSort 150 -Quiet) }
    Show-LibGameOrder
}

function Get-LibColumnWidth([string]$title, [int]$min = 0) {
    # Largeur d une colonne de la liste : titre mesure dans la police de la liste (celle de la fenetre tant que la liste
    # n est pas placee dans l onglet), plus les marges de l en-tete
    $f = if ($lvLib -and $lvLib.Parent) { $lvLib.Font } else { $form.Font }
    $w = [System.Windows.Forms.TextRenderer]::MeasureText($title, $f).Width + 14
    return [int][math]::Max($min, $w)
}

function New-LibListItem($r) {
    $i = $r.Info
    $st = Get-LibRowState $r
    $it = [System.Windows.Forms.ListViewItem]::new($(if ($i.Variant) { $i.Variant } else { $i.Base }))
    $it.UseItemStyleForSubItems = $false
    [void]$it.SubItems.Add((Get-LibDiskText $i))
    [void]$it.SubItems.Add([string]$i.Version)
    $sl = $it.SubItems.Add([string]$i.Langs); if ($i.LangDerived) { $sl.ForeColor = $script:Theme.Muted }
    $ss = $it.SubItems.Add($st.Text); $ss.ForeColor = $st.Color
    [void]$it.SubItems.Add([string]$r.Fmt)
    [void]$it.SubItems.Add((Format-Size $r.Size))
    [void]$it.SubItems.Add($(if ($r.RelDir) { $r.RelDir } else { '.' }))
    $it.ImageKey = Get-LibBadgeKey $r $st
    $it.ToolTipText = $r.Rel
    $it.Tag = $r
    $r.Item = $it; $r.StateText = $st.Text
    return $it
}

function Update-LibRowState($r, [switch]$Detached) {
    # Bloc INFO lu (en differe ou a la selection) : colonne « Etat » et badge de la ligne mis a jour sur place ; -Detached :
    # ligne gardee d un affichage precedent, remise a jour avant d etre reutilisee. 12.12 (lot B) : les colonnes du jeu
    # de la fiche sont a recalculer, que la fiche ait une ligne dans la liste du panneau ou non
    if (-not $Detached) { Update-LibGameOf $r }
    $it = $r.Item
    if (-not $it) { return }
    if (-not $Detached -and -not $it.ListView) { return }
    $st = Get-LibRowState $r
    if ($it.SubItems[4].Text -eq $st.Text) { return }
    $it.SubItems[4].Text = $st.Text; $it.SubItems[4].ForeColor = $st.Color
    $it.ImageKey = Get-LibBadgeKey $r $st
    $r.StateText = $st.Text
}

function Get-LibMissingText($m, [switch]$Short) {
    # Disquettes manquantes : « manque 3 (jeu de 3) » ; -Short, colonne « Etat » de la liste (100 px) : « manque 3 », le
    # nombre de disquettes du jeu reste dans l infobulle de la ligne et dans le panneau
    if ($m.Known -and -not $Short) { return ((T 'manque {0} (jeu de {1})') -f (Format-LibDiskList $m), $m.Total) }
    return ((T 'manque {0}') -f (Format-LibDiskList $m))
}

function New-LibMissingItem($r, $m) {
    # Ligne « disquettes manquantes » d un jeu, a la fin de son groupe (A3 § 4.2 n° 5) : variante du jeu, texte dans la
    # colonne « Etat » en WarnInk, pictogramme « ! » du lot 3. L en-tete d un groupe n est jamais modifie apres son ajout :
    # sous .NET Framework, ListViewGroup.Header recree la poignee de la liste (toutes les lignes reinserees).
    # FIX4B (revue du lot 4) : texte court dans la colonne (forme longue dans l infobulle et le panneau) ; variante du jeu,
    # sans les crochets propres a une disquette
    $t = Get-LibMissingText $m -Short
    $it = [System.Windows.Forms.ListViewItem]::new($(if ($r.Info.SetVariant) { $r.Info.SetVariant } else { $r.Info.Title }))
    $it.UseItemStyleForSubItems = $false
    [void]$it.SubItems.Add('')
    [void]$it.SubItems.Add([string]$r.Info.Version)
    [void]$it.SubItems.Add([string]$r.Info.Langs)
    $ss = $it.SubItems.Add($t); $ss.ForeColor = $script:Theme.WarnInk
    [void]$it.SubItems.Add([string]$r.Fmt)
    [void]$it.SubItems.Add('')
    [void]$it.SubItems.Add($(if ($r.RelDir) { $r.RelDir } else { '.' }))
    $it.ImageKey = Get-LibBadgeKey @{ Fmt = '' } @{ Icon = 'h1' }
    $it.ToolTipText = (T 'Jeu incomplet : {0}') -f (Get-LibMissingText $m)
    $it.Tag = @{ Kind = 'missing'; Rel = "missing|$($r.SetId)"; Name = ''; Info = $r.Info; Missing = $m; SetId = $r.SetId; Fmt = $r.Fmt; RelDir = $r.RelDir; Path = $r.Path }
    return $it
}

function Add-LibMissingRow($r) {
    # Jeu de disquettes incomplet (cache) : ligne ajoutee apres ses disquettes dans la liste des fichiers du jeu choisi, une
    # seule fois, sans recreer la liste ; colonnes du jeu a recalculer. 12.12 (lot B) : cette liste n a plus de groupes
    $m = $script:LibSetCache[$r.SetId]
    if (-not $m -or -not $m.Missing -or $m.Missing.Count -eq 0) { return }
    Update-LibGameOf $r
    if (-not $r.Item -or -not $r.Item.ListView) { return }
    $at = -1
    for ($j = 0; $j -lt $lvLib.Items.Count; $j++) {
        $t = $lvLib.Items[$j].Tag
        if ($t.SetId -ne $r.SetId) { continue }
        if ($t.Kind -eq 'missing') { return }
        $at = $j
    }
    $it = New-LibMissingItem $r $m
    if ($at -ge 0 -and $at + 1 -lt $lvLib.Items.Count) { [void]$lvLib.Items.Insert(($at + 1), $it) } else { [void]$lvLib.Items.Add($it) }
}

# ============================== BIBLIOTHEQUE : LISTE DES JEUX (12.12, INTERFACE, LOT B) ==
# Un jeu = les fichiers d un meme titre (cle de titre de l analyse des noms : les groupes de la liste 12.8). Liste virtuelle
# $lvGames en quatre affichages (Set-LibView) ; l arborescence reste l affichage « Dossiers ». Les fichiers du jeu choisi
# (variantes et disquettes) sont dans la liste $lvLib du panneau de droite, d ou partent le panneau de details et
# l ecriture, inchanges. Noms analyses par tranches, sans plafond : la premiere tout de suite, la suite au minuteur.
# Lectures de fichiers (bloc INFO des IPF, disquettes manquantes, liste de reference) a la demande : jeu choisi, jeux
# affiches en « Details » ; avec « Originaux seulement », ce que le filtre doit connaitre (archives ZIP : les
# $script:LibWorkMax premieres). Vignettes cherchees pour les jeux affiches, $script:LibCoverMax gardees.

function Clear-LibGames {
    # Liste des jeux et liste des fichiers du jeu choisi videes ; analyse des noms en cours abandonnee
    $script:LibScan = $null
    $script:LibGames = @(); $script:LibGameByKey = @{}; $script:LibGameCur = $null; $script:LibGameDirty = $false
    $script:LibGameKeys.Clear(); $script:LibGameList.Clear(); $script:LibResolved.Clear(); $script:LibCoverAsk.Clear()
    Reset-LibGameSort
    $script:LibZipSkipped = 0; $script:LibTitleW = 0; $script:LibTitleN = 0; [Array]::Clear($script:LibTitleLens, 0, $script:LibTitleLens.Length)
    $was = $script:LibRendering; $script:LibRendering = $true
    try {
        if ($lvGames.IsHandleCreated) { $lvGames.SelectedIndices.Clear() }
        $lvGames.VirtualListSize = 0
        $lvLib.Items.Clear(); $lvLib.Groups.Clear()
    } finally { $script:LibRendering = $was }
}

function Test-LibRecShown($r, $f) {
    # Filtres de la liste sur une fiche : 'shown', 'hidden', ou 'pending' (« Originaux seulement » : etat pas encore lu).
    # $f : Lang, HideMod, Orig, DatOn (liste de reference chargee : fichiers officiels ; sinon IPF de structure SPS)
    $i = $r.Info
    if ($f.Lang -and $i.LangList -notcontains $f.Lang) { return 'hidden' }
    if ($f.HideMod -and $i.Modified) { return 'hidden' }
    if ($f.Orig -and $f.DatOn) {
        $dq = Get-LibDatQuick $r
        if (-not $dq) { return 'hidden' }
        if ($dq.State -eq 'wait') { return 'pending' }
        if ($dq.State -ne 'ok') { return 'hidden' }
    } elseif ($f.Orig) {
        if ($r.Ext -ne '.ipf' -or $r.Kind -eq 'zip') { return 'hidden' }
        $ipf = $script:LibIpfCache[(Get-LibIpfKey $r)]
        if (-not $ipf) { return 'pending' }
        if ($ipf.Kind -ne 'sps') { return 'hidden' }
    }
    return 'shown'
}

function Add-LibGameRec($r) {
    # Fiche rangee dans le jeu de son titre (cree au besoin : titre de son premier fichier) ; colonnes du jeu a recalculer.
    # rc8 : largeur du plus long titre tenue a jour pour les petites icones (seuls les titres assez longs pour le depasser
    # sont mesures) ; jeu deja affiche : sa seule ligne est redessinee
    $k = [string]$r.Info.Key
    $g = $script:LibGameByKey[$k]
    if (-not $g) {
        $g = @{ Key = $k; Title = [string]$r.Info.Title; Sort = [string]$r.Info.SortKey; Recs = [System.Collections.Generic.List[object]]::new(); Sum = $null; Item = $null; Slot = -1; CoverAsked = $false }
        $script:LibGameByKey[$k] = $g
        $script:LibGameKeys.Add(([string]$r.Info.SortKey + [char]1 + $k)); $script:LibGameList.Add($g)
        $script:LibGameDirty = $true
        $script:LibTitleLens[[math]::Min(159, $g.Title.Length)]++; $script:LibTitleN++
        if ($g.Title.Length * 11 -gt $script:LibTitleW) {
            $tw = [System.Windows.Forms.TextRenderer]::MeasureText([string]$g.Title, $lvGames.Font, [System.Drawing.Size]::new(8000, 100), [System.Windows.Forms.TextFormatFlags]::NoPrefix).Width
            if ($tw -gt $script:LibTitleW) { $script:LibTitleW = [int]$tw }
        }
    } elseif ($g.Sum -or $g.Item) {
        $g.Sum = $null; $g.Item = $null
        if (-not $script:LibGameDirty) { Update-LibGameRow $g }
    }
    $g.Recs.Add($r)
    return $g
}

function New-LibScan($cand, [string[]]$fm) {
    # Analyse des noms d une liste : candidats retenus (Rel, Size, Kind), ranges par nom de fichier (sans casse) pour que
    # les titres arrivent a peu pres dans l ordre alphabetique et que la liste des jeux grandisse vers le bas. Tri natif
    # des noms ; boucle par fichier seulement quand le filtre Format ou la regle des mots a ecarte des candidats
    $ents = @()
    if ($null -ne $cand -and $null -ne $fm -and $fm.Count -gt 0) {
        $all = @($cand)
        if ($fm.Count -ne $all.Count) {
            $set = [System.Collections.Generic.HashSet[string]]::new([string[]]$fm, [System.StringComparer]::Ordinal)
            $sel = [System.Collections.Generic.List[object]]::new()
            foreach ($e in $all) { if ($set.Contains([string]$e.Rel)) { $sel.Add($e) } }
            $all = $sel.ToArray()
        }
        if ($all.Count -gt 1) {
            [string[]]$names = [string[]]@($all.Rel) -replace '^.*\\', ''
            $arr = New-Object 'object[]' $all.Count; [Array]::Copy($all, $arr, $all.Count)      # copie : les candidats ne sont jamais reordonnes
            [Array]::Sort([Array]$names, [Array]$arr, [System.Collections.IComparer][System.StringComparer]::OrdinalIgnoreCase)
            $all = $arr
        }
        $ents = $all
    }
    return @{ Ents = [object[]]$ents; Pos = 0; Recs = [System.Collections.Generic.List[object]]::new(); Langs = @{}; LangsShown = -1
              Shown = 0; Hidden = 0; FmtHidden = 0; Pending = 0; ZipAsked = 0; RecheckAsked = 0; Recheck = $false; KeepKey = ''; KeepRel = ''; KeepPick = $false; Done = $false }
}

function Add-LibScanRec($r, $sc, $f) {
    # Une fiche de la liste : langues presentes, filtres, jeu. « Originaux seulement » et etat pas encore lu : fiche
    # masquee, sa lecture demandee (bloc INFO sans liste de reference, identification avec), les archives ZIP dans la
    # limite de $script:LibWorkMax ; elle rejoint son jeu des que l etat est lu (Update-LibPending)
    foreach ($l in $r.Info.LangList) { $sc.Langs[[string]$l] = $true }
    $t = Test-LibRecShown $r $f
    $r.Pend = $false
    if ($t -eq 'shown') {
        [void](Add-LibGameRec $r); $sc.Shown++
        # Nouvelle recherche ou « Actualiser » : etat lu dans le fichier a revalider (fichier modifie a taille egale), pour
        # les $script:LibWorkMax premieres fiches affichees ; les autres le sont quand leur jeu est choisi ou affiche
        if ($sc.Recheck -and $f.DatOn -and $sc.RecheckAsked -lt $script:LibWorkMax) {
            $q = Get-LibDatQuick $r
            if ($q -and $null -ne $q.Ticks) { $sc.RecheckAsked++; Add-LibWorkItems $r 'filter' }
        }
        return
    }
    $sc.Hidden++
    if ($t -ne 'pending') { return }
    if ($r.Kind -eq 'zip') {
        if ($sc.ZipAsked -ge $script:LibWorkMax) { $script:LibZipSkipped++; return }
        $sc.ZipAsked++
    }
    $r.Pend = $true; $sc.Pending++
    Add-LibWorkItems $r 'filter'
}

function Step-LibScan([int]$budgetMs = 80) {
    # Une tranche de l analyse des noms : fiches des candidats suivants (immediat pour une fiche en cache), filtrees et
    # rangees dans leur jeu. Rend $true tant qu il reste des candidats
    $sc = $script:LibScan
    if (-not $sc -or $sc.Pos -ge $sc.Ents.Length) { return $false }
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $n = $sc.Ents.Length; $f = $script:LibFilter
    while ($sc.Pos -lt $n) {
        $e = $sc.Ents[$sc.Pos]; $sc.Pos++
        $r = Get-LibRecord ([string]$e.Rel) ([long]$e.Size) ([string]$e.Kind)
        $sc.Recs.Add($r)
        Add-LibScanRec $r $sc $f
        if (($sc.Pos -band 31) -eq 0 -and $sw.ElapsedMilliseconds -ge $budgetMs) { break }
    }
    return ($sc.Pos -lt $n)
}

function Step-LibScanTick([int]$budgetMs = 80) {
    # Tour de minuteur pendant l analyse des noms : une tranche de $budgetMs ; liste, choix de langue et compteur rafraichis
    # au plus toutes les 600 ms, et a la fin. rc8 : les lectures de fichiers ont leur tranche au meme tour (minuteur, 600) ;
    # liste a refaire apres une identification (FIX4B, C4) : a la fin de l analyse si les lectures sont deja finies
    $more = Step-LibScan $budgetMs
    if ($more -and ((Get-Date) - $script:LibScanShownAt).TotalMilliseconds -lt 600) { return }
    $script:LibScanShownAt = Get-Date
    # 12.13 : fin de l analyse des noms avec un tri par colonne demande : premiere tranche du calcul des colonnes ; une
    # liste courte est triee a ce tour, une longue a la fin des tranches suivantes (minuteur, 600)
    if (-not $more -and $script:LibGameSort.Pos -ge 0 -and -not (Step-LibGameSort 60 -Quiet)) { $script:LibGameDirty = $true }
    Update-LibGameList
    if (-not $more) { Update-LibScanLangs }
    Update-LibCountText
    if (-not $more -and $script:LibWork.Count -eq 0 -and $script:LibOrigPending -and $chkLibOrig.Checked) { $script:LibOrigPending = $false; Show-LibResults -Keep }
}

function Update-LibScanLangs {
    # Liste « Langue » : langues des fiches analysees jusqu ici (refaite seulement si une langue s est ajoutee)
    $sc = $script:LibScan
    if (-not $sc -or $sc.LangsShown -eq $sc.Langs.Count) { return }
    $sc.LangsShown = $sc.Langs.Count
    Update-LibLangChoices $null $sc.Langs
}

function Show-LibResults([switch]$Keep) {
    if ($null -ne $script:UiMarks) { Add-UiMark (T 'bibliothèque, liste') }
    # 12.12 (lot B) : liste des jeux. Filtre Format sur toutes les correspondances (chemins), puis fiches de TOUTES les
    # correspondances : fiches en cache et noms analyses pendant 300 ms tout de suite, la suite par tranches au minuteur
    # (Step-LibScanTick). Filtres Langue, copies modifiees et originaux a chaque fiche (Test-LibRecShown) ; -Keep : jeu et
    # fichier choisis gardes s ils sont encore affiches
    Stop-LibWork
    [void](Get-LibDat)      # 12.8 (lot 4b) : liste de reference enregistree, lue a la premiere demande
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $fmtSel = if ($cmbLibFmt.SelectedIndex -gt 0) { [string]$cmbLibFmt.SelectedItem } else { '' }
    $langSel = if ($cmbLibLang.SelectedIndex -gt 0) { [string]$cmbLibLang.SelectedItem } else { '' }
    $keepKey = ''; $keepRel = ''; $keepPick = $false
    if ($Keep) {
        if ($script:LibGameCur) { $keepKey = [string]$script:LibGameCur.Key }
        if ($lvLib.SelectedItems.Count -gt 0) { $keepRel = [string]$lvLib.SelectedItems[0].Tag.Rel }
        # Revue de la rc1 : touche de deplacement tenue : le jeu a retrouver est celui de la ligne choisie
        $pick = Get-LibGamePicked
        if ($pick) { $keepKey = [string]$pick.Key; $keepRel = ''; $keepPick = $true }
    }
    # FIX4B (revue du lot 4) : les fichiers d un autre format comptent parmi les masques (compteur et infobulle)
    [string[]]$fm = @(); if ($null -ne $script:LibAll) { $fm = $script:LibAll }
    $total = $fm.Count
    if ($fmtSel -and $fm.Count -gt 0) { $fm = [string[]]@($fm -match ('(?i)\.' + [regex]::Escape($fmtSel) + '[^.\\]*$')) }
    Clear-LibGames
    $script:LibFilter = @{ Lang = $langSel; HideMod = [bool]$chkLibHideMod.Checked; Orig = [bool]$chkLibOrig.Checked; DatOn = (Test-LibDatOn) }
    # FIX4B (C4) : nouvelle recherche ou « Actualiser » : etats lus dans les fichiers revalides ; pas a chaque filtre
    $recheck = [bool]$script:LibDatRecheck; $script:LibDatRecheck = $false
    $sc = New-LibScan $script:LibCand $fm
    $sc.Recheck = $recheck; $sc.FmtHidden = $total - $fm.Count; $sc.KeepKey = $keepKey; $sc.KeepRel = $keepRel; $sc.KeepPick = $keepPick
    $script:LibScan = $sc
    $script:LibOrigPending = $false
    [void](Step-LibScan 300)
    $script:LibParseMs = $sw.ElapsedMilliseconds
    $script:LibScanShownAt = Get-Date
    # 12.13 : tri par colonne demande et noms deja tous analyses (liste courte) : colonnes calculees, liste triee d emblee
    if ($script:LibGameSort.Pos -ge 0) { [void](Step-LibGameSort 100 -Quiet) }
    Update-LibGameList -Force
    Update-LibScanLangs
    $script:LibRenderMs = $sw.ElapsedMilliseconds
    $script:LibTimes = [ordered]@{ fiches = $script:LibParseMs; total = $script:LibRenderMs }
    if (-not $script:LibGameCur) { Clear-LibDetails; Update-LibPanelLayout }
    Update-LibCountText
}

function Update-LibGameList([switch]$Force) {
    # Jeux remis dans l ordre des titres (tri natif des cles) et taille de la liste virtuelle ; le jeu choisi le reste (son
    # rang change quand des jeux arrivent). Apres un filtre (-Keep de Show-LibResults), le jeu garde est rechoisi des qu il
    # reparait
    if (-not $Force -and -not $script:LibGameDirty) { return }
    $script:LibGameDirty = $false
    $keys = $script:LibGameKeys.ToArray(); $arr = $script:LibGameList.ToArray()
    # 12.13 : tri par colonne (affichage « Details », Set-LibGameSort) quand les colonnes de tous les jeux sont connues
    # (Pos -1) ; d ici la, et dans les autres affichages, ordre des titres
    $byCol = ($script:LibGameSort.Pos -lt 0 -and (Test-LibGameSortOn))
    if ($arr.Length -gt 1) {
        if ($byCol) { $keys = Get-LibGameSortKeys $keys $arr }
        [Array]::Sort([Array]$keys, [Array]$arr, [System.Collections.IComparer][System.StringComparer]::Ordinal)
    }
    $script:LibGameSort.Applied = $byCol
    # Revue de la rc1 : touche de deplacement tenue (Get-LibGamePicked) : le jeu a garder est celui de la ligne choisie,
    # que le panneau ne montre pas encore ; son rang est lu avant le changement de tableau
    $pick = Get-LibGamePicked
    $script:LibGames = $arr
    $cur = $script:LibGameCur; $back = $null
    $sc = $script:LibScan
    # Seconde revue de la rc1 : liste reconstruite pendant la touche tenue (Show-LibResults -Keep, KeepPick) : tant que
    # le jeu a retrouver n a pas reparu et que le panneau est vide, il prime sur la ligne que la touche a choisie depuis
    if ($pick -and -not ($sc -and $sc.KeepPick -and $sc.KeepKey -and -not $cur)) { $cur = $pick }
    if (-not $cur -and $sc -and $sc.KeepKey) {
        $back = $script:LibGameByKey[[string]$sc.KeepKey]
        if ($back) { $sc.KeepKey = ''; $cur = $back } elseif ($sc.Pos -ge $sc.Ents.Length) { $sc.KeepKey = '' }
    }
    $i = -1
    if ($cur) { $i = [Array]::IndexOf($arr, $cur) }
    $was = $script:LibRendering; $script:LibRendering = $true
    try {
        # rc8 : la liste n est plus redessinee d office a chaque rafraichissement (clignotement pendant toute l analyse
        # des noms) : Windows la redessine quand son nombre de lignes change, dans son double tampon (510) ; la
        # selection n est refaite que si le rang du jeu choisi a change
        $same = ($lvGames.VirtualListSize -eq $arr.Length)
        $selNow = -1
        if ($lvGames.IsHandleCreated -and $lvGames.SelectedIndices.Count -eq 1) { $selNow = [int]$lvGames.SelectedIndices[0] }
        if ($selNow -ne $i -or -not $same) {
            if ($lvGames.IsHandleCreated) { $lvGames.SelectedIndices.Clear() }
            if (-not $same) { $lvGames.VirtualListSize = $arr.Length }
            # Revue de la rc1 : la ligne qui a le focus suit la ligne choisie (les fleches partent de la ligne qui a le
            # focus, restee a l ancien rang apres un tri ou l arrivee de jeux) ; sans defilement de la liste
            if ($lvGames.IsHandleCreated -and $i -ge 0) { [void]$lvGames.SelectedIndices.Add($i); try { $lvGames.Items[$i].Focused = $true } catch { } }
        }
        if ($same -and $lvGames.IsHandleCreated) { $lvGames.Invalidate() }
        Update-LibGameColumn
    } finally { $script:LibRendering = $was }
    if ($back -and $i -ge 0) {
        Show-LibGame $back -Keep
        if ($lvGames.IsHandleCreated) { try { $lvGames.EnsureVisible($i) } catch { } }
    }
}

function Get-LibGamePicked {
    # 12.13 : touche de deplacement tenue (Invoke-LibGamePick, panneau en attente) : jeu de la ligne choisie dans la liste,
    # que le panneau ne montre pas encore ; $null sinon
    if (-not $script:LibPanePending -or -not $lvGames.IsHandleCreated -or $lvGames.SelectedIndices.Count -ne 1) { return $null }
    $p = [int]$lvGames.SelectedIndices[0]
    if ($p -ge 0 -and $p -lt $script:LibGames.Length) { return $script:LibGames[$p] }
    return $null
}

function Invoke-LibGamePick([switch]$Flush) {
    # 12.13 : jeu choisi dans la liste : ses fichiers dans le panneau de droite. Tant qu une touche de deplacement est
    # tenue (LibNavKey, pose par KeyDown, 510), le panneau attend (LibPanePending) : il est rempli au relachement de la
    # touche ou quand la liste perd le focus (-Flush), pour le seul jeu alors choisi. A la souris et a la frappe d une
    # lettre : aussitot, comme avant. -Flush sans rien en attente : sans effet ; -Flush sans ligne choisie : le panneau
    # garde son jeu et n attend plus rien
    if ($Flush) { if (-not $script:LibPanePending) { return }; $script:LibPanePending = $false }
    if ($script:LibRendering -or $lvGames.SelectedIndices.Count -eq 0) { return }
    if ($script:LibNavKey -and -not $Flush) { $script:LibPanePending = $true; return }
    $script:LibPanePending = $false
    $i = [int]$lvGames.SelectedIndices[0]
    if ($i -ge 0 -and $i -lt $script:LibGames.Length -and -not [object]::ReferenceEquals($script:LibGames[$i], $script:LibGameCur)) { Show-LibGame $script:LibGames[$i] }
}

function Get-LibStateRank($st) {
    # Rang d un etat de fichier pour choisir celui que montre le jeu (le plus petit) : officiel d apres la liste de
    # reference (avec la structure SPS d abord), structure SPS, image verifiee [!], IPF utilisateur, sans mention, bloc INFO
    # illisible, copie modifiee, image defectueuse
    switch ([string]$st.Icon) {
        'h0'   { if ($st.Dat -eq 'ok') { if ($st.Ipf -eq 'sps') { return 0 }; return 1 }; return 3 }
        'sps'  { return 2 }
        'user' { return 4 }
        'hq'   { return 6 }
        'h1'   { return 7 }
        'h2'   { return 8 }
    }
    return 5
}

function Get-LibGameSummary($g) {
    # Colonnes d un jeu, calculees quand sa ligne s affiche et gardees jusqu au prochain changement de ses fichiers ou de
    # leur etat : Disks, plus grand nombre de disquettes d un de ses jeux de disquettes (« Disk 1 of 3 » seul : 3) ; Fmt,
    # formats de ses images (IPF, ADF, puis les autres, ZIP a la fin) ; Langs ; State et Color, etat de son meilleur
    # fichier (Get-LibStateRank), suivi des disquettes manquantes du jeu de ce fichier, et de « … » tant qu un etat reste a
    # lire ; Pending, NeedSet : lectures a demander. Jeu sans image de disquette (documents) : Images = 0
    if ($g.Sum) { return $g.Sum }
    $sets = @{}; $fm = @{}; $lg = @{}; $best = $null; $bestRec = $null; $rank = 99; $pending = $false; $needSet = $false; $nImg = 0
    foreach ($r in $g.Recs) {
        if ($r.Kind -ne 'image' -and $r.Kind -ne 'zip') { continue }
        $nImg++
        $i = $r.Info
        $sid = [string]$r.SetId
        $s = $sets[$sid]; if (-not $s) { $s = @{ Disks = @{}; Tot = 0; Plain = 0 }; $sets[$sid] = $s }
        if ($i.DiskNo -gt 0) {
            $s.Disks[[int]$i.DiskNo] = $true
            if ([int]$i.DiskTot -gt $s.Tot) { $s.Tot = [int]$i.DiskTot }
            if ($sid -and -not $script:LibSetCache.ContainsKey($sid)) { $needSet = $true }
        } else { $s.Plain = 1 }
        if ($r.Fmt) { $fm[[string]$r.Fmt] = $true }
        foreach ($l in $i.LangList) { $lg[[string]$l] = $true }
        if (@($i.LangList).Count -eq 0 -and $i.Multi) { $lg[[string]$i.Multi] = $true }
        $st = Get-LibRowState $r
        if ($st.Ipf -eq 'wait' -or $st.Dat -eq 'wait') { $pending = $true }
        $k = Get-LibStateRank $st
        if ($k -lt $rank) { $rank = $k; $best = $st; $bestRec = $r }
    }
    $disks = 0
    foreach ($s in $sets.Values) { $n = [math]::Max([math]::Max($s.Disks.Count, $s.Tot), $s.Plain); if ($n -gt $disks) { $disks = $n } }
    if ($nImg -eq 0) { foreach ($r in $g.Recs) { if ($r.Fmt) { $fm[[string]$r.Fmt] = $true } } }
    $fl = @($fm.Keys | Sort-Object { if ($_ -eq 'IPF') { '0' } elseif ($_ -eq 'ADF') { '1' } elseif ($_ -eq 'ZIP') { '9' } else { '5' + $_ } })
    if ($fl.Count -gt 4) { $fl = @($fl[0..3]) + '…' }
    $ll = @($lg.Keys | Sort-Object)
    if ($ll.Count -gt 5) { $ll = @($ll[0..4]) + '…' }
    $text = ''; $col = $script:Theme.Muted; $icon = ''
    if ($best) {
        $text = [string]$best.Text; $col = $best.Color; $icon = [string]$best.Icon
        $m = $script:LibSetCache[[string]$bestRec.SetId]
        if ($m -and $m.Missing -and $m.Missing.Count -gt 0) {
            $mt = Get-LibMissingText $m -Short
            $text = if ($text) { "$text, $mt" } else { $mt }
            if ($rank -le 5) { $col = $script:Theme.WarnInk }
        }
        if ($pending -and $text.IndexOf('…') -lt 0) { $text = ("$text …").Trim() }
    }
    $g.Sum = @{ Disks = $(if ($nImg -gt 0) { [string]$disks } else { '' }); Fmt = ($fl -join ', '); Langs = ($ll -join ', '); State = $text; Color = $col; Icon = $icon
                Images = $nImg; Pending = $pending; NeedSet = $needSet; Best = $bestRec; Rank = $rank }
    return $g.Sum
}

function Get-LibGameItem($g) {
    # Ligne d un jeu dans la liste virtuelle, gardee tant que ses colonnes et son image ne changent pas. Affichage
    # « Details » : les lectures qui manquent a ses colonnes sont demandees quand la ligne s affiche
    if ($g.Item) {
        if ($g.Slot -ge 0 -and $g.Slot -lt $script:LibCoverSlots.Count) { $script:LibCoverTick++; $sl = $script:LibCoverSlots[$g.Slot]; $sl.Use = $script:LibCoverTick; $sl.At = [datetime]::UtcNow.Ticks }
        return $g.Item
    }
    $s = Get-LibGameSummary $g
    $it = [System.Windows.Forms.ListViewItem]::new([string]$g.Title)
    $it.UseItemStyleForSubItems = $false
    [void]$it.SubItems.Add([string]$s.Disks); [void]$it.SubItems.Add([string]$s.Fmt); [void]$it.SubItems.Add([string]$s.Langs)
    $ss = $it.SubItems.Add([string]$s.State); $ss.ForeColor = $s.Color
    $it.ImageIndex = Get-LibGameImage $g $s
    $it.ToolTipText = ((T '{0}  ·  {1} fichier(s)') -f $g.Title, $g.Recs.Count)
    $it.Tag = $g
    $g.Item = $it
    if ($script:LibView -eq 'details' -and ($s.Pending -or $s.NeedSet)) { Request-LibGameWork $g }
    return $it
}

function Update-LibGameRow($g) {
    # Ligne d un jeu a redessiner : seul son rectangle est invalide (la liste n a pas de double tampon : la redessiner
    # en entier a chaque vignette ou a chaque etat lu la ferait scintiller). Pas de RedrawItems : en grandes icones, il
    # redemande aussi les lignes voisines, et les vignettes se chargeraient de proche en proche dans toute la liste
    if (-not $lvGames.IsHandleCreated -or -not $script:LibListMode) { return }
    $i = [Array]::IndexOf($script:LibGames, $g)
    if ($i -lt 0 -or $i -ge $lvGames.VirtualListSize) { return }
    try { $lvGames.Invalidate($lvGames.GetItemRect($i)) } catch { $lvGames.Invalidate() }
}

function Update-LibGameOf($r) {
    # Etat d un fichier lu apres l affichage : colonnes de son jeu a recalculer, ligne redessinee
    if (-not $r -or -not $r.Info) { return }
    $g = $script:LibGameByKey[[string]$r.Info.Key]
    if (-not $g -or (-not $g.Sum -and -not $g.Item)) { return }
    $g.Sum = $null; $g.Item = $null
    Update-LibGameRow $g
}

function Show-LibGame($g, [switch]$Keep) {
    # Jeu choisi : ses fichiers (variantes et disquettes) dans la liste du panneau, dans l ordre du tri de cette liste, les
    # disquettes manquantes de chaque jeu de disquettes a sa suite. Le premier fichier (ou celui deja choisi, -Keep) est
    # selectionne : panneau de details et boutons d ecriture comme avant la 12.12. Lectures de ses fichiers en tete du
    # travail differe
    $keepRel = ''
    if ($Keep) {
        if ($lvLib.SelectedItems.Count -gt 0) { $keepRel = [string]$lvLib.SelectedItems[0].Tag.Rel }
        elseif ($script:LibScan -and $script:LibScan.KeepRel) { $keepRel = [string]$script:LibScan.KeepRel; $script:LibScan.KeepRel = '' }
    }
    $script:LibGameCur = $g
    $was = $script:LibRendering; $script:LibRendering = $true
    $lvLib.BeginUpdate()
    try {
        $lvLib.Items.Clear()
        if ($g -and $g.Recs.Count -gt 0) {
            $items = [System.Collections.Generic.List[System.Windows.Forms.ListViewItem]]::new()
            foreach ($r in (Sort-LibRecords $g.Recs)) {
                # Ligne d un affichage precedent reutilisee : seule sa colonne « Etat » est remise a jour
                $it = $r.Item
                if ($it -and -not $it.ListView) { $it.Selected = $false; Update-LibRowState $r -Detached } else { $it = New-LibListItem $r }
                $items.Add($it)
            }
            $lvLib.Items.AddRange($items.ToArray())
        }
    } finally { $lvLib.EndUpdate(); $script:LibRendering = $was }
    Update-LibPanelLayout
    $sel = $null
    if ($keepRel) { foreach ($it in $lvLib.Items) { if ($it.Tag.Rel -eq $keepRel) { $sel = $it; break } } }
    # Par defaut : le premier fichier du meilleur etat (un original avant une copie modifiee), dans l ordre de la liste
    if (-not $sel) {
        $rank = 99
        foreach ($it in $lvLib.Items) {
            $t = $it.Tag
            if ($t.Kind -ne 'image' -and $t.Kind -ne 'zip') { continue }
            $k = Get-LibStateRank (Get-LibRowState $t)
            if ($k -lt $rank) { $rank = $k; $sel = $it }
        }
    }
    if (-not $sel -and $lvLib.Items.Count -gt 0) { $sel = $lvLib.Items[0] }
    if ($sel) {
        # Sans poignee (page pas encore affichee), la selection ne declenche pas l evenement : panneau rempli ici
        $script:LibCur = $null
        $sel.Selected = $true; $sel.Focused = $true
        if ($lvLib.IsHandleCreated) { $sel.EnsureVisible() }
        if (-not $script:LibCur) { Show-LibDetails $sel.Tag }
    } else { Clear-LibDetails }
    if (-not $g) { return }
    $seen = @{}
    foreach ($r in @($g.Recs)) {
        if ($r.Info.DiskNo -le 0 -or -not $r.SetId -or $seen.ContainsKey($r.SetId)) { continue }
        $seen[$r.SetId] = $true
        Add-LibMissingRow $r
    }
    Request-LibGameWork $g
}

function Add-LibWorkItems($r, [string]$what, $into = $null) {
    # Lectures de fichier qui manquent a une fiche, chacune demandee une seule fois par liste affichee. 'filter' : ce que
    # « Originaux seulement » doit connaitre (identification avec une liste de reference, sinon bloc INFO d un IPF) ;
    # 'all' : bloc INFO, identification (etat lu a revalider apres une nouvelle recherche) et disquettes manquantes.
    # $into : liste a remplir (placee ensuite en tete par l appelant) ; sinon a la fin du travail differe
    if ($r.Kind -ne 'image' -and $r.Kind -ne 'zip') { return }
    $k = Get-LibIpfKey $r
    $new = [System.Collections.Generic.List[object]]::new()
    $datOn = Test-LibDatOn
    if ($r.Ext -eq '.ipf' -and $r.Kind -eq 'image' -and ($what -eq 'all' -or -not $datOn) -and -not $script:LibIpfCache.ContainsKey($k) -and -not $script:LibWorkAsked.ContainsKey("i|$k")) {
        $script:LibWorkAsked["i|$k"] = $true; $new.Add(@{ T = 'ipf'; Rec = $r })
    }
    if ($datOn -and -not $script:LibWorkAsked.ContainsKey("d|$k")) {
        $q = Get-LibDatQuick $r
        if ($q -and ($q.State -eq 'wait' -or ($script:LibScan -and $script:LibScan.Recheck -and $null -ne $q.Ticks))) { $script:LibWorkAsked["d|$k"] = $true; $new.Add(@{ T = 'dat'; Rec = $r }) }
    }
    if ($what -eq 'all' -and $r.Info.DiskNo -gt 0 -and $r.SetId -and -not $script:LibSetCache.ContainsKey($r.SetId) -and -not $script:LibWorkAsked.ContainsKey("s|$($r.SetId)")) {
        $script:LibWorkAsked["s|$($r.SetId)"] = $true; $new.Add(@{ T = 'set'; Rec = $r })
    }
    if ($new.Count -eq 0) { return }
    if ($null -ne $into) { $into.AddRange($new); return }
    foreach ($w in $new) { $script:LibWork.Enqueue($w) }
    $script:LibWorkTotal = $script:LibWorkDone + $script:LibWork.Count
}

function Request-LibGameWork($g) {
    # Lectures des fichiers d un jeu (60 au plus) placees en tete du travail differe : jeu choisi, ou jeu affiche en
    # « Details »
    $new = [System.Collections.Generic.List[object]]::new(); $n = 0
    foreach ($r in $g.Recs) {
        if ($r.Kind -ne 'image' -and $r.Kind -ne 'zip') { continue }
        $n++; if ($n -gt 60) { break }
        Add-LibWorkItems $r 'all' $new
    }
    if ($new.Count -eq 0) { return }
    # 12.13 rc3 : file refaite d un bloc par .NET (elements demandes, puis ceux qui attendaient, dans leur ordre). Remise
    # en tete par une boucle, elle coutait un passage sur toute la file a chaque ligne de jeu construite en « Details »
    # et a chaque jeu choisi : 60 a 100 ms pour 60 000 lectures en attente (« Originaux seulement » sur une collection
    # entiere, sans filtre de nom), soit une fenetre figee
    $all = [System.Collections.ArrayList]::new([int]($new.Count + $script:LibWork.Count))
    $all.AddRange($new); $all.AddRange($script:LibWork)
    $script:LibWork = [System.Collections.Queue]::new($all)
    $script:LibWorkTotal = $script:LibWorkDone + $script:LibWork.Count
}

function Update-LibPending([switch]$Force) {
    # « Originaux seulement » : fiches masquees dont l etat vient d etre lu : rangees dans leur jeu si ce sont des
    # originaux, sinon laissees parmi les masquees ; au plus toutes les 1,5 s pendant les lectures, et a leur fin
    if ($script:LibResolved.Count -eq 0) { return }
    if (-not $Force -and ((Get-Date) - $script:LibPendingAt).TotalMilliseconds -lt 1500) { return }
    $script:LibPendingAt = Get-Date
    $sc = $script:LibScan; $f = $script:LibFilter
    $list = $script:LibResolved.ToArray(); $script:LibResolved.Clear()
    if (-not $sc -or -not $f) { return }
    foreach ($r in $list) {
        if (-not $r.Pend) { continue }
        $t = Test-LibRecShown $r $f
        if ($t -eq 'pending') { continue }
        $r.Pend = $false; $sc.Pending--
        if ($t -eq 'shown') { [void](Add-LibGameRec $r); $sc.Shown++; $sc.Hidden-- }
    }
    Update-LibGameList
}

function Update-LibCountText {
    # Compteur : jeux et fichiers affiches, fichiers masques par les filtres, avancement de l analyse des noms et des
    # lectures de fichiers ; avec « Originaux seulement », archives ZIP laissees sans examen
    $sc = $script:LibScan
    if (-not $sc) { return }
    $n = { param($v) '{0:N0}' -f $v }
    $hid = $sc.Hidden + $sc.FmtHidden
    $t = if ($hid -gt 0) { (T '{0} jeu(x), {1} fichier(s) affiché(s), {2} masqué(s)') -f (& $n $script:LibGameList.Count), (& $n $sc.Shown), (& $n $hid) }
         else { (T '{0} jeu(x), {1} fichier(s)') -f (& $n $script:LibGameList.Count), (& $n $sc.Shown) }
    if ($sc.Pos -lt $sc.Ents.Length) { $t += '  ·  ' + ((T 'analyse des noms {0}/{1}') -f (& $n $sc.Pos), (& $n $sc.Ents.Length)) }
    if ($script:LibWork.Count -gt 0) { $t += '  ·  ' + ((T 'analyse {0}/{1}') -f $script:LibWorkDone, $script:LibWorkTotal) }
    if ($script:LibGameSort.Pos -ge 0 -and $sc.Pos -ge $sc.Ents.Length -and $script:LibGameList.Count -gt 0 -and (Test-LibGameSortOn)) { $t += '  ·  ' + ((T 'tri {0}/{1}') -f (& $n $script:LibGameSort.Pos), (& $n $script:LibGameList.Count)) }
    if ($script:LibZipSkipped -gt 0) { $t += '  ·  ' + ((T '{0} archive(s) ZIP non examinée(s) : précisez la recherche') -f (& $n $script:LibZipSkipped)) }
    $lblLibCount.Text = $t
    $all = 0; if ($null -ne $script:LibAll) { $all = $script:LibAll.Count }
    $script:LibCounts = @{ Total = $all; Capped = $sc.Pos; Shown = $sc.Shown; Hidden = $hid; Games = $script:LibGameList.Count; Pending = $sc.Pending; ZipSkipped = $script:LibZipSkipped }
    $tip.SetToolTip($lblLibCount, ((T "{0} fichier(s) dont le nom correspond ; {1} analysé(s) ; {2} masqué(s) par les filtres ; {3} affiché(s), dans {4} jeu(x).") -f (& $n $all), (& $n $sc.Pos), (& $n $hid), (& $n $sc.Shown), (& $n $script:LibGameList.Count)))
}

function Stop-LibWork { $script:LibWork.Clear(); $script:LibWorkDone = 0; $script:LibWorkTotal = 0; $script:LibWorkAsked = @{}; $script:LibResolved.Clear() }

function Step-LibWork([int]$budgetMs = 60) {
    # Une tranche du travail differe (minuteur principal, 200 ms) : $budgetMs au plus, puis la main revient a l interface
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    while ($script:LibWork.Count -gt 0 -and $sw.ElapsedMilliseconds -lt $budgetMs) {
        $w = $script:LibWork.Peek()
        if ($w.T -eq 'dat') {
            # 12.8 (lot 4b) : identification ; CRC-32 d un fichier d un seul tenant (bibliotheque ZIP de .NET)
            [void](Step-LibDatWork $w)
            [void]$script:LibWork.Dequeue(); $script:LibWorkDone++
            if ($w.Rec.Pend) { $script:LibResolved.Add($w.Rec) }
            continue
        }
        [void]$script:LibWork.Dequeue(); $script:LibWorkDone++
        if ($w.T -eq 'ipf') { [void](Get-LibIpf $w.Rec); Update-LibRowState $w.Rec; if ($w.Rec.Pend) { $script:LibResolved.Add($w.Rec) } }
        else {
            $cached = $script:LibSetCache.ContainsKey($w.Rec.SetId)
            [void](Get-LibSetMissing $w.Rec)
            if (-not $cached) { Add-LibMissingRow $w.Rec; Update-LibGameOf $w.Rec }
        }
    }
    if ($script:LibWork.Count -eq 0) {
        $script:LibWorkTotal = 0
        Update-LibPending -Force
        # FIX4B (C4) : etat garde d un fichier modifie depuis, identification refaite : liste refaite a la fin des lectures
        # rc8 : pas pendant l analyse des noms (les lectures n attendent plus sa fin) : Step-LibScanTick s en charge
        $scanOn = ($script:LibScan -and $script:LibScan.Pos -lt $script:LibScan.Ents.Length)
        if (-not $scanOn -and $script:LibOrigPending -and $chkLibOrig.Checked) { $script:LibOrigPending = $false; Show-LibResults -Keep; return }
    } else { Update-LibPending }
    Update-LibCountText
}

# --- Vignettes des jeux ------------------------------------------------------------------------------------------------
# Trois listes d images de meme rang : $imgLibGameL (104 x 78, grandes icones), $imgLibGameM (24 x 24, petites icones),
# $imgLibGameS (16 x 16, liste et details). Au debut, les images fixes : une initiale par lettre (A a Z, puis « # »), et le
# document des jeux sans image de disquette. Ensuite les vignettes chargees, $script:LibCoverMax au plus : au-dela, la
# place de la vignette la moins recemment affichee est reprise.

function New-LibTileBitmap([int]$w, [int]$h, [string]$text, [System.Drawing.Color]$color) {
    $bmp = New-Object System.Drawing.Bitmap($w, $h, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    try {
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
        $light = [System.Drawing.Color]::FromArgb([math]::Min(255, $color.R + 46), [math]::Min(255, $color.G + 46), [math]::Min(255, $color.B + 46))
        $br = New-Object System.Drawing.Drawing2D.LinearGradientBrush((New-Object System.Drawing.Rectangle(0, 0, $w, $h)), $color, $light, 45.0)
        try { $g.FillRectangle($br, 0, 0, $w, $h) } finally { $br.Dispose() }
        if ($text -eq 'doc') {
            $gl = New-GlyphBitmap 'Document' ([int][math]::Max(10, [math]::Round($h * 0.6))) ([System.Drawing.Color]::White)
            try { $g.DrawImage($gl, [int](($w - $gl.Width) / 2), [int](($h - $gl.Height) / 2)) } finally { $gl.Dispose() }
        } else {
            $f = New-Object System.Drawing.Font('Segoe UI', [single][math]::Max(8, [math]::Round($h * 0.5)), [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
            $sf = New-Object System.Drawing.StringFormat
            try {
                $sf.Alignment = [System.Drawing.StringAlignment]::Center; $sf.LineAlignment = [System.Drawing.StringAlignment]::Center
                $g.DrawString($text, $f, [System.Drawing.Brushes]::White, (New-Object System.Drawing.RectangleF(0, 0, $w, $h)), $sf)
            } finally { $sf.Dispose(); $f.Dispose() }
        }
    } finally { $g.Dispose() }
    return $bmp
}

function Get-LibDrawWidth($il) {
    # Largeur du pave dessine dans une image de la liste : $script:LibIconW en grandes icones, toute l image sinon
    $w = [int]$il.ImageSize.Width
    if ([object]::ReferenceEquals($il, $imgLibGameL)) { return [int][math]::Min($w, [int]$script:LibIconW) }
    return $w
}

function Initialize-LibTiles {
    # Images fixes, creees au premier affichage d un jeu : rangs 0 a 25, lettres A a Z ; 26, « # » ; 27, document.
    # rc8 : en grandes icones, l image de la liste est plus large que le pave dessine ($script:LibIconW au centre, le
    # reste transparent) : Windows regle la largeur des cases, donc celle des titres, sur celle de l image
    if ($script:LibTileCount -gt 0) { return }
    $pal = @($script:Theme.Accent, [System.Drawing.Color]::FromArgb(62, 132, 104), $script:Theme.Zip, [System.Drawing.Color]::FromArgb(176, 84, 74),
             [System.Drawing.Color]::FromArgb(58, 124, 150), [System.Drawing.Color]::FromArgb(186, 132, 44))
    $texts = @(65..90 | ForEach-Object { [string][char]$_ }) + '#' + 'doc'
    # Poignee de chaque liste d images creee avant le premier ajout : sans elle, la liste garderait une reference a
    # l image d origine, liberee ici des qu elle est copiee
    foreach ($il in @($imgLibGameL, $imgLibGameM, $imgLibGameS)) { [void]$il.Handle }
    for ($i = 0; $i -lt $texts.Count; $i++) {
        $c = if ($texts[$i] -eq 'doc') { $script:Theme.Muted } else { $pal[$i % $pal.Count] }
        foreach ($il in @($imgLibGameL, $imgLibGameM, $imgLibGameS)) {
            $w = [int]$il.ImageSize.Width; $h = [int]$il.ImageSize.Height
            $iw = Get-LibDrawWidth $il
            $b = New-LibTileBitmap $iw $h $texts[$i] $c
            if ($iw -lt $w) {
                $cv = New-Object System.Drawing.Bitmap($w, $h, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
                $gc = [System.Drawing.Graphics]::FromImage($cv)
                try { $gc.DrawImage($b, [int](($w - $iw) / 2), 0, $iw, $h) } finally { $gc.Dispose(); $b.Dispose() }
                $b = $cv
            }
            try { $il.Images.Add($b) } finally { $b.Dispose() }
        }
    }
    $script:LibTileCount = $texts.Count
}

function Get-LibTileIndex($g, $s) {
    # Image fixe d un jeu : document s il n a aucune image de disquette, sinon l initiale de sa cle de tri (le titre
    # tel qu il est affiche : « Quete du Dragon, La » sous Q)
    if ($s -and $s.Images -eq 0) { return 27 }
    $k = [string]$g.Sort; if (-not $k) { $k = [string]$g.Key }
    if ($k.Length -gt 0) { $c = [int][char]$k.ToUpperInvariant()[0]; if ($c -ge 65 -and $c -le 90) { return ($c - 65) } }
    return 26
}

function Get-LibGameImage($g, $s) {
    # Rang de l image d un jeu dans les trois listes : sa vignette si elle est chargee, sinon son image fixe ; vignette
    # pas encore cherchee, ou dont la place a ete reprise : demandee (Step-LibCovers, au minuteur)
    Initialize-LibTiles
    $ci = $script:LibCoverInfo[[string]$g.Key]
    if ($ci -and $ci.Slot -ge 0 -and $ci.Slot -lt $script:LibCoverSlots.Count -and $script:LibCoverSlots[$ci.Slot].Key -ceq [string]$g.Key) {
        $g.Slot = [int]$ci.Slot
        $script:LibCoverTick++; $sl = $script:LibCoverSlots[$ci.Slot]; $sl.Use = $script:LibCoverTick; $sl.At = [datetime]::UtcNow.Ticks
        return ($script:LibTileCount + [int]$ci.Slot)
    }
    $g.Slot = -1
    if ((-not $ci -or $ci.Path) -and -not $g.CoverAsked -and (-not $s -or $s.Images -gt 0)) {
        $g.CoverAsked = $true; $script:LibCoverAsk.Add($g)
        # File bornee : les demandes les plus anciennes (jeux qui ne sont plus affiches) sont abandonnees
        if ($script:LibCoverAsk.Count -gt 400) { for ($j = 0; $j -lt 100; $j++) { $script:LibCoverAsk[$j].CoverAsked = $false }; $script:LibCoverAsk.RemoveRange(0, 100) }
    }
    return (Get-LibTileIndex $g $s)
}

function Read-LibCoverBitmaps([string]$path) {
    # Image d un jeu reduite aux trois tailles, centree sur fond transparent ; lue par un flux en memoire (le fichier n est
    # jamais verrouille), 16 Mo au plus. $null si elle est illisible
    try {
        $fi = New-Object System.IO.FileInfo((Get-IoPath $path))
        if (-not $fi.Exists -or $fi.Length -gt 16MB) { return $null }
        $ms = New-Object System.IO.MemoryStream(, [System.IO.File]::ReadAllBytes((Get-IoPath $path)))
        try {
            $img = [System.Drawing.Image]::FromStream($ms)
            try {
                $out = @()
                foreach ($il in @($imgLibGameL, $imgLibGameM, $imgLibGameS)) {
                    $w = $il.ImageSize.Width; $h = $il.ImageSize.Height
                    $sc = [math]::Min((Get-LibDrawWidth $il) / $img.Width, $h / $img.Height)
                    $tw = [math]::Max(1, [int]($img.Width * $sc)); $th = [math]::Max(1, [int]($img.Height * $sc))
                    $bmp = New-Object System.Drawing.Bitmap($w, $h, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
                    $g = [System.Drawing.Graphics]::FromImage($bmp)
                    try {
                        $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
                        $g.DrawImage($img, [int](($w - $tw) / 2), [int](($h - $th) / 2), $tw, $th)
                    } finally { $g.Dispose() }
                    $out += $bmp
                }
                return ,$out
            } finally { $img.Dispose() }
        } finally { $ms.Dispose() }
    } catch { return $null }
}

function Get-LibCoverSlot([string]$key) {
    # Place d une vignette dans les listes d images : une nouvelle tant qu il en reste, sinon celle de la vignette la moins
    # recemment affichee, dont le jeu reprend son image fixe. Une vignette affichee depuis moins de
    # $script:LibCoverKeepMs n est jamais reprise (-1 : pas de place) : avec plus de jeux a vignette affiches a la fois que
    # de places, les vignettes se chasseraient l une l autre sans fin
    $script:LibCoverTick++
    $now = [datetime]::UtcNow.Ticks
    if ($script:LibCoverSlots.Count -lt $script:LibCoverMax) {
        $script:LibCoverSlots.Add(@{ Key = $key; Use = $script:LibCoverTick; At = $now })
        return ($script:LibCoverSlots.Count - 1)
    }
    $at = -1; $min = [long]::MaxValue
    for ($j = 0; $j -lt $script:LibCoverSlots.Count; $j++) { if ($script:LibCoverSlots[$j].Use -lt $min) { $min = $script:LibCoverSlots[$j].Use; $at = $j } }
    if ($at -lt 0) { return -1 }
    if (($now - [long]$script:LibCoverSlots[$at].At) -lt ([long]$script:LibCoverKeepMs * 10000)) { return -1 }
    $old = [string]$script:LibCoverSlots[$at].Key
    $oc = $script:LibCoverInfo[$old]; if ($oc) { $oc.Slot = -1 }
    $og = $script:LibGameByKey[$old]; if ($og) { $og.Slot = -1; $og.Item = $null }
    $script:LibCoverSlots[$at] = @{ Key = $key; Use = $script:LibCoverTick; At = $now }
    return $at
}

function New-LibPicMap([string[]]$rels) {
    # Images (jpg, png, gif) d une liste de chemins relatifs, rangees par dossier (chemin relatif en minuscules, '' pour la
    # racine)
    $map = @{}
    if ($null -eq $rels -or $rels.Count -eq 0) { return $map }
    foreach ($rel in @($rels -match '(?i)\.(jpe?g|png|gif)$')) {
        $i = $rel.LastIndexOf('\')
        $d = if ($i -ge 0) { $rel.Substring(0, $i).ToLowerInvariant() } else { '' }
        $l = $map[$d]
        if (-not $l) { $l = [System.Collections.Generic.List[string]]::new(); $map[$d] = $l }
        $l.Add($rel)
    }
    return $map
}

function Get-LibPicMap {
    # 12.12 rc8 : images de la Bibliotheque rangees par dossier, d apres l index : aucun acces au partage. Refaite quand
    # l index change (reindexation, autre dossier) ; les vignettes deja cherchees sont alors oubliees. $null sans index
    if (-not $script:FastIndexOk -or [FastIndex]::Count -eq 0) { return $null }
    $stamp = "$([FastIndex]::Root)|$([FastIndex]::Built.Ticks)|$([FastIndex]::Count)"
    if ($null -ne $script:LibPicMap -and $script:LibPicStamp -ceq $stamp) { return $script:LibPicMap }
    [string[]]$rels = @()
    $res = [FastIndex]::Search('', $false, [int]::MaxValue)
    if ($res.Count -gt 0) { $rels = [string[]]@($res.Rel) }
    if ($null -ne $script:LibPicMap) { $script:LibCoverInfo = @{} }
    $script:LibPicMap = New-LibPicMap $rels; $script:LibPicStamp = $stamp
    return $script:LibPicMap
}

function Find-LibCoverPath($g, $map, [string]$root) {
    # 12.12 rc8 : vignette d un jeu d apres la carte des images (New-LibPicMap) : images de TOUS les dossiers de ses
    # fichiers. La rc7 ne regardait que le dossier de son premier fichier : un jeu publie plusieurs fois, ou present aussi
    # dans une collection d archives, n avait presque jamais d image. Memes regles que les documents associes
    # (Get-LibRelatedDocs) : dossier du jeu (publication SPS, ou dossier au titre du jeu) : toutes ses images ; dossier
    # partage : images au titre du jeu ; medias (media\<titre ou nom>, a cote de l image ou a la racine). Choix par
    # Select-LibThumb. '' si aucune
    $key = [string]$g.Key
    $docs = [System.Collections.Generic.List[object]]::new()
    $seen = @{}
    foreach ($r in $g.Recs) {
        if ($r.Kind -ne 'image' -and $r.Kind -ne 'zip') { continue }
        if ($seen.Count -gt 240 -or $docs.Count -ge 60) { break }
        $rd = [string]$r.RelDir
        $dk = $rd.ToLowerInvariant()
        if (-not $seen.ContainsKey($dk)) {
            $seen[$dk] = $true
            $pics = $map[$dk]
            if ($pics) {
                $dirName = if ($rd) { $rd.Substring($rd.LastIndexOf('\') + 1) } else { [string]$script:LibRootLeaf }
                $gameDir = ($r.Info.Source -eq 'dir') -or ((Get-LibNameInfo $dirName '').Key -eq $key)
                foreach ($p in $pics) {
                    if ($docs.Count -ge 60) { break }
                    if (-not $gameDir -and (Get-LibNameInfo $p.Substring($p.LastIndexOf('\') + 1) $dirName).Key -ne $key) { continue }
                    $docs.Add(@{ Path = ($root + '\' + $p) })
                }
            }
        }
        foreach ($nm in @([string]$r.Info.Title, [string]$r.Info.Base)) {
            if (-not $nm) { continue }
            $ml = 'media\' + $nm.ToLowerInvariant()
            foreach ($mk in @($(if ($dk) { $dk + '\' + $ml } else { $ml }), $ml)) {
                if ($seen.ContainsKey("m|$mk")) { continue }
                $seen["m|$mk"] = $true
                $pics = $map[$mk]
                if ($pics) { foreach ($p in $pics) { if ($docs.Count -lt 60) { $docs.Add(@{ Path = ($root + '\' + $p) }) } } }
            }
        }
    }
    if ($docs.Count -eq 0) { return '' }
    return [string](Select-LibThumb $docs)
}

function Set-LibGameCover($g) {
    # Vignette d un jeu : image choisie parmi celles de tous ses dossiers (Find-LibCoverPath, rc8 ; Select-LibThumb),
    # cherchee une fois par titre ; chargee dans les trois listes d images, puis la ligne du jeu est redessinee
    $key = [string]$g.Key
    $ci = $script:LibCoverInfo[$key]
    if (-not $ci) {
        $path = ''
        $map = Get-LibPicMap
        if ($null -ne $map) { try { $path = Find-LibCoverPath $g $map ([string]$script:LibRoot) } catch { $path = '' } }
        else {
            # Sans index : documents associes lus sur le disque, pour les quatre premiers dossiers du jeu
            $dirs = @{}
            foreach ($r in $g.Recs) {
                if ($r.Kind -ne 'image' -and $r.Kind -ne 'zip') { continue }
                $dk = ([string]$r.RelDir).ToLowerInvariant()
                if ($dirs.ContainsKey($dk)) { continue }
                $dirs[$dk] = $true
                try { $path = [string](Select-LibThumb (Get-LibRelatedDocs $r)) } catch { $path = '' }
                if ($path -or $dirs.Count -ge 4) { break }
            }
        }
        $ci = @{ Path = $path; Slot = -1 }
        $script:LibCoverInfo[$key] = $ci
    }
    if (-not $ci.Path) { return }
    # Place d abord : sans place libre ni reprenable, le jeu garde son initiale et ne redemande plus sa vignette tant
    # que sa ligne n est pas refaite (nouvelle liste, changement d affichage)
    $slot = Get-LibCoverSlot $key
    if ($slot -lt 0) { $g.CoverAsked = $true; return }
    $bmps = Read-LibCoverBitmaps ([string]$ci.Path)
    if (-not $bmps) {
        # Image illisible : vignette abandonnee pour ce titre ; place retiree si elle venait d etre ajoutee (aucune image
        # a ce rang), sinon rendue (la premiere reprise)
        $ci.Path = ''
        if ($slot -eq $script:LibCoverSlots.Count - 1 -and ($script:LibTileCount + $slot) -ge $imgLibGameL.Images.Count) { $script:LibCoverSlots.RemoveAt($slot) }
        else { $script:LibCoverSlots[$slot] = @{ Key = ''; Use = 0; At = 0 } }
        return
    }
    try {
        $idx = $script:LibTileCount + $slot
        $lists = @($imgLibGameL, $imgLibGameM, $imgLibGameS)
        for ($j = 0; $j -lt 3; $j++) {
            if ($idx -lt $lists[$j].Images.Count) { $lists[$j].Images[$idx] = $bmps[$j] } else { $lists[$j].Images.Add($bmps[$j]) }
        }
        $ci.Slot = $slot; $g.Slot = $slot; $g.Item = $null
    } finally { foreach ($b in $bmps) { $b.Dispose() } }
    Update-LibGameRow $g
}

function Step-LibCovers([int]$budgetMs = 30) {
    # Vignettes des jeux affiches, les derniers demandes d abord (la partie visible de la liste), $budgetMs par tour de
    # minuteur (une image au moins)
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    while ($script:LibCoverAsk.Count -gt 0) {
        $n = $script:LibCoverAsk.Count - 1
        $g = $script:LibCoverAsk[$n]; $script:LibCoverAsk.RemoveAt($n)
        $g.CoverAsked = $false
        # Liste refaite depuis la demande : jeu abandonne
        if ([object]::ReferenceEquals($script:LibGameByKey[[string]$g.Key], $g)) { Set-LibGameCover $g }
        if ($sw.ElapsedMilliseconds -ge $budgetMs) { break }
    }
}

function Find-LibGameIndex([string]$text, [int]$start) {
    # Frappe d une lettre dans la liste des jeux : rang du premier jeu dont le titre commence par le texte tape, a partir
    # de $start (puis depuis le debut) ; -1 si aucun
    $n = $script:LibGames.Length
    if (-not $text -or $n -eq 0) { return -1 }
    if ($start -lt 0 -or $start -ge $n) { $start = 0 }
    for ($j = 0; $j -lt $n; $j++) {
        $i = ($start + $j) % $n
        if (([string]$script:LibGames[$i].Title).StartsWith($text, [System.StringComparison]::OrdinalIgnoreCase)) { return $i }
    }
    return -1
}

function Get-LibSetMissing($r) {
    # Disquettes manquantes du jeu de $r, d apres les fichiers de son dossier (meme nom sans la disquette, meme extension) ;
    # cache par jeu. Dossier de publication SPS : tous ses fichiers ; sinon motif « debut du nom* » (filtre par le systeme
    # de fichiers, 500 fichiers au plus)
    if (-not $r -or -not $r.Info -or $r.Info.DiskNo -le 0 -or -not $r.SetId -or $r.Kind -eq 'zipentry') { return $null }
    $id = $r.SetId
    if ($script:LibSetCache.ContainsKey($id)) { return $script:LibSetCache[$id] }
    $res = $null
    try {
        $dir = [System.IO.Path]::GetDirectoryName($r.Path)
        $pat = if ($r.Info.Source -eq 'dir') { '*' } elseif ($r.Info.Prefix) { $r.Info.Prefix + '*' } else { '' }
        if ($pat) {
            $dirName = [System.IO.Path]::GetFileName($dir)
            $list = [System.Collections.Generic.List[object]]::new(); $n = 0; $unknown = 0
            foreach ($f0 in [System.IO.Directory]::EnumerateFiles((Get-IoPath $dir), $pat)) {
                $n++; if ($n -gt 500) { break }
                $f = Get-PlainPath $f0
                $i2 = Get-LibNameInfo ([System.IO.Path]::GetFileName($f)) $dirName
                if ($i2.SetKey -ne $r.Info.SetKey) { continue }
                if ($i2.DiskNo -gt 0) { $list.Add(@{ DiskNo = $i2.DiskNo; DiskTot = $i2.DiskTot; Letter = $i2.DiskLetter }); continue }
                # FIX4B (revue du lot 4, C2) : fichier du meme jeu sans numero de disquette dans le nom (publication SPS :
                # « VolDeNuit.ipf », « JardinSecret_BootDisk.ipf ») : numero lu dans le bloc INFO d un IPF ; sinon, ou bloc
                # illisible, aucun manque signale (la disquette « manquante » est peut-etre celle-la)
                $dn = 0
                if ($i2.Ext -eq '.ipf') {
                    try {
                        $ipf = Get-LibIpf @{ Kind = 'image'; Path = $f; Size = (New-Object System.IO.FileInfo((Get-IoPath $f))).Length }
                        if (($ipf.Kind -eq 'sps' -or $ipf.Kind -eq 'user') -and $ipf.DiskNumber -gt 0 -and $ipf.DiskNumber -le 99) { $dn = [int]$ipf.DiskNumber }
                    } catch { }
                }
                if ($dn -gt 0) { $list.Add(@{ DiskNo = $dn; DiskTot = 0; Letter = $false }) } else { $unknown++ }
            }
            $m = Get-LibMissingDisks @{ s = $list }
            $res = if ($m.ContainsKey('s') -and $unknown -eq 0) { $m['s'] } else { @{ Missing = @(); Total = 0; Known = $false; Letter = $false } }
        }
    } catch { $res = $null }
    $script:LibSetCache[$id] = $res
    return $res
}

# --- Panneau de details ---------------------------------------------------------------------------------------------
function Format-LibIpfDate([long]$d) {
    # Date du bloc INFO (entier AAAAMMJJ) au format JJ/MM/AAAA
    if ($d -lt 19000101 -or $d -gt 29991231) { return '' }
    $s = "$d"
    return "$($s.Substring(6, 2))/$($s.Substring(4, 2))/$($s.Substring(0, 4))"
}

function Get-LibPlatformName([long]$p) {
    switch ($p) {
        1 { return 'Amiga' } 2 { return 'Atari ST' } 3 { return 'PC' } 4 { return 'Amstrad CPC' } 5 { return 'Spectrum' }
        6 { return 'Sam Coupé' } 7 { return 'Archimedes' } 8 { return 'C64' } 9 { return (T 'Atari 8 bits') }
    }
    return "$p"
}

function Get-LibIpfLines($ipf) {
    # Bloc INFO (D18) : « IPF de structure SPS » sans liste, jamais « officiel » (reserve a une correspondance avec une DAT)
    $L = @()
    switch ($ipf.Kind) {
        'sps' {
            $t = (T 'IPF de structure SPS : publication n° {0}, révision {1}') -f $ipf.FileKey, $ipf.FileRev
            if ($ipf.DiskNumber -gt 0) { $t += ((T ', disquette {0}') -f $ipf.DiskNumber) }
            $L += $t
        }
        'user'  { $L += (T 'IPF utilisateur (disk-analyse) : copie personnelle, pas une publication SPS') }
        'crc'   { $L += (T 'IPF : bloc INFO au CRC faux (fichier altéré ou incomplet)') }
        'other' { $L += ((T 'IPF : encodeur inconnu ({0})') -f $ipf.Encoder) }
        default { $L += (T 'IPF : bloc INFO absent ou illisible') }
    }
    if ($ipf.Kind -eq 'sps' -or $ipf.Kind -eq 'user') {
        $p = @()
        $pl = @($ipf.Platforms | ForEach-Object { Get-LibPlatformName $_ }) -join ', '
        if ($pl) { $p += ((T 'Plate-forme : {0}') -f $pl) }
        $d = Format-LibIpfDate $ipf.Date
        if ($d) { $p += ((T 'créé le {0}') -f $d) }
        if ($p.Count -gt 0) { $L += ($p -join ' · ') }
    }
    return $L
}

function Get-LibAdfLines($a) {
    $L = @()
    if ($a.Dos) {
        $fs = $a.Fs; if ($a.Intl) { $fs += ' INTL' }; if ($a.DirCache) { $fs += ' DIRCACHE' }
        $t = (T 'ADF : AmigaDOS {0} (DOS{1})') -f $fs, $a.Flags
        if ($a.RootOk -and $a.Volume) { $t += ((T ', volume « {0} »') -f $a.Volume) }
        elseif (-not $a.RootOk) { $t += (T ', sans bloc racine lisible (chargeur propre)') }
        if ($a.Bootable) { $t += (T ', amorçable') }
        $L += $t
    } elseif ($a.BootRead) {
        $t = T 'ADF : bloc de démarrage non-DOS (chargeur propre, souvent protégé)'
        if ($a.RootOk -and $a.Volume) { $t += ((T ', volume « {0} »') -f $a.Volume) }
        $L += $t
    } else { $L += (T 'ADF : lecture impossible') }
    if ($a.Hd) { $L += (T 'ADF haute densité (bloc racine 1760)') }
    return $L
}

function Get-LibFlagLine($i) {
    # Mentions TOSEC du nom, expliquees
    if (-not $i.FlagText) { return '' }
    $d = @()
    foreach ($f in @($i.Flags | Select-Object -Unique)) {
        $x = switch ($f) {
            'cr' { T 'déplombée' } 'f' { T 'corrigée' } 'h' { T 'modifiée (hack)' } 'm' { T 'modifiée' } 'p' { T 'pirate' }
            't' { T 'entraîneur (trainer)' } 'tr' { T 'traduite' } 'o' { T 'image trop longue (overdump)' }
            'u' { T 'image incomplète (underdump)' } 'v' { T 'virus' } 'b' { T 'image défectueuse (bad dump)' }
            'a' { T 'variante (alternate)' } '!' { T 'image vérifiée' } default { $f }
        }
        $d += $x
    }
    return ((T 'Mentions : {0} ({1})') -f $i.FlagText, ($d -join ', '))
}

function Get-LibNameLines($r) {
    # Ce que dit le nom : variante, disquette, version, langue, mentions
    $i = $r.Info; $L = @()
    if (-not $i) { return $L }
    if ($i.Variant) { $L += ((T 'Variante : {0}') -f $i.Variant) }
    $p = @()
    if ($i.Disk) {
        $d = if ($i.DiskTot -gt 0) { (T 'Disquette {0} sur {1}') -f $i.Disk, $i.DiskTot } else { (T 'Disquette {0}') -f $i.Disk }
        if ($i.Label) { $d += " ($($i.Label))" }
        $p += $d
    }
    if ($i.Version) { $p += ((T 'Version {0}') -f $i.Version) }
    if ($i.Langs) { $p += ((T 'Langue : {0}') -f $i.Langs) }
    if ($p.Count -gt 0) { $L += ($p -join ' · ') }
    $f = Get-LibFlagLine $i
    if ($f) { $L += $f }
    return $L
}

function Get-LibContentLines($r) {
    # Ce que dit le fichier : IPF (bloc INFO) ou ADF (type DOS, volume) ; la ligne de la liste suit
    $L = @()
    try {
        if ($r.Ext -eq '.ipf') { $L += Get-LibIpfLines (Get-LibIpf $r); Update-LibRowState $r }
        elseif ($r.Ext -eq '.adf') { $L += Get-LibAdfLines (Get-LibAdf $r) }
    } catch { $L += ((T 'Lecture impossible : {0}') -f "$($_.Exception.Message)") }
    # 12.8 (lot 4b) : identification par la liste de reference ; CRC-32 d un fichier : calcul en tete du travail differe,
    # ligne remplacee a la fin (Update-LibDatDetails)
    if ((Test-LibDatOn) -and (Test-LibDatEligible $r)) {
        try {
            $s = Resolve-LibDatState $r
            if ($s -and $s.State -eq 'wait') { Request-LibDatWork $r }
            Update-LibRowState $r
        } catch { }
        $d = @(Get-LibDatLines $r)
        if ($d.Count -gt 0) { $L += $d; if ($r.Kind -eq 'image') { $script:LibDatLine = $d -join "`r`n" } }
    }
    return $L
}

function Test-LibPicture([string]$path) { return (@('.jpg', '.jpeg', '.png', '.gif') -contains [System.IO.Path]::GetExtension($path).ToLowerInvariant()) }

function Get-LibRelatedDocs($r) {
    # Documents associes (A3 § 4.2 n° 6) : documents (DocExt) du dossier au titre court du jeu, ou tous ceux du dossier
    # quand c est celui du jeu (dossier de publication SPS, ou dossier au titre du jeu) ; medias selon la convention Pegasus
    # (media\<titre ou nom>\*.png|jpg, a cote de l image ou a la racine). 60 au plus
    $out = [System.Collections.Generic.List[object]]::new()
    if (-not $r -or -not $r.Info) { return ,$out }
    $path = if ($r.Kind -eq 'zipentry') { $r.ZipPath } else { $r.Path }
    if (-not $path) { return ,$out }
    $key = $r.Info.Key
    $seen = @{}
    try {
        $dir = [System.IO.Path]::GetDirectoryName($path)
        $dirName = [System.IO.Path]::GetFileName($dir)
        $gameDir = ($r.Info.Source -eq 'dir') -or ((Get-LibNameInfo $dirName '').Key -eq $key)
        $pat = if ($gameDir) { '*' } elseif ($r.Info.Prefix) { $r.Info.Prefix + '*' } else { '' }
        if ($pat) {
            foreach ($f0 in [System.IO.Directory]::EnumerateFiles((Get-IoPath $dir), $pat)) {
                if ($out.Count -ge 60) { break }
                $f = Get-PlainPath $f0
                if ($script:DocExt -notcontains [System.IO.Path]::GetExtension($f).ToLowerInvariant()) { continue }
                $nm = [System.IO.Path]::GetFileName($f)
                if (-not $gameDir -and (Get-LibNameInfo $nm $dirName).Key -ne $key) { continue }
                $seen[$f.ToLowerInvariant()] = $true
                $out.Add(@{ Kind = 'doc'; Path = $f; Name = $nm })
            }
        }
        $roots = @($dir)
        if ($script:LibRoot -and $script:LibRoot -ne $dir) { $roots += $script:LibRoot }
        foreach ($mr in $roots) {
            foreach ($nm in @($r.Info.Title, $r.Info.Base | Select-Object -Unique)) {
                if (-not $nm) { continue }
                $md = [System.IO.Path]::Combine($mr, 'media', $nm)
                if (-not [System.IO.Directory]::Exists((Get-IoPath $md))) { continue }
                foreach ($f0 in [System.IO.Directory]::EnumerateFiles((Get-IoPath $md))) {
                    if ($out.Count -ge 60) { break }
                    $f = Get-PlainPath $f0
                    if (-not (Test-LibPicture $f) -or $seen.ContainsKey($f.ToLowerInvariant())) { continue }
                    $seen[$f.ToLowerInvariant()] = $true
                    $out.Add(@{ Kind = 'doc'; Path = $f; Name = ('media\' + $nm + '\' + [System.IO.Path]::GetFileName($f)); Media = $true })
                }
            }
        }
    } catch { }
    return ,$out
}

function Select-LibThumb($docs) {
    # Vignette : boxFront des medias, sinon la face avant de la boite (12.12 : « Box_front.jpg » avant « Box_back.jpg » et
    # « Box_front_left.jpg »), sinon une image dont le nom evoque la boite, sinon la premiere image
    $pics = @($docs | Where-Object { Test-LibPicture $_.Path })
    foreach ($d in $pics) { if ([System.IO.Path]::GetFileNameWithoutExtension($d.Path) -ieq 'boxFront') { return $d.Path } }
    foreach ($d in $pics) { $n = [System.IO.Path]::GetFileNameWithoutExtension($d.Path); if ($n -match '(?i)front|cover|jaquette' -and $n -notmatch '(?i)back|side|left|right|top|bottom|spine|dos') { return $d.Path } }
    foreach ($d in $pics) { if ([System.IO.Path]::GetFileName($d.Path) -match '(?i)box|cover|front|jaquette') { return $d.Path } }
    if ($pics.Count -gt 0) { return $pics[0].Path }
    return ''
}

function Set-LibThumb([string]$path) {
    # Vignette chargee par un flux en memoire (le fichier n est jamais verrouille), reduite au cadre ; ancienne liberee
    $old = $picLibThumb.Image; $picLibThumb.Image = $null
    if ($old) { $old.Dispose() }
    $ok = $false
    if ($path) {
        try {
            $fi = New-Object System.IO.FileInfo((Get-IoPath $path))
            if ($fi.Exists -and $fi.Length -le 16MB) {
                $bytes = [System.IO.File]::ReadAllBytes((Get-IoPath $path))
                $ms = New-Object System.IO.MemoryStream(,$bytes)
                try {
                    $img = [System.Drawing.Image]::FromStream($ms)
                    try {
                        # Image de 72 x 72 px, affichee reduite si la page est basse (SizeMode Zoom, Update-LibPanelLayout)
                        $w = 72; $h = 72
                        $sc = [math]::Min([math]::Min($w / $img.Width, $h / $img.Height), 1.0)
                        $tw = [math]::Max(1, [int]($img.Width * $sc)); $th = [math]::Max(1, [int]($img.Height * $sc))
                        $bmp = New-Object System.Drawing.Bitmap($w, $h)
                        $g = [System.Drawing.Graphics]::FromImage($bmp)
                        try {
                            $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
                            $g.DrawImage($img, [int](($w - $tw) / 2), [int](($h - $th) / 2), $tw, $th)
                        } finally { $g.Dispose() }
                        $picLibThumb.Image = $bmp; $ok = $true
                    } finally { $img.Dispose() }
                } finally { $ms.Dispose() }
            }
        } catch { }
    }
    $script:LibThumbPath = if ($ok) { $path } else { '' }
    # Texte d information a cote de la vignette, ou sur toute la largeur sans vignette
    Update-LibPanelLayout
}

function Update-LibPanelLayout {
    # FIX4B (revue du lot 4, constat 2) : colonne de droite ajustee a la hauteur de la page (environ 300 px a la taille par
    # defaut avec le journal, et non 340). Entre le titre et les boutons : liste du bas (documents, entrees d archive) en
    # bas, 2 lignes (3 si la place le permet), masquee quand elle est vide ; texte au-dessus ; vignette a gauche du texte,
    # carree, de la hauteur du texte (72 px au plus), masquee sous 40 px : jamais sur la liste du bas. Appelee a chaque
    # affichage du panneau (Set-LibThumb) et au redimensionnement de la page (apres l ancrage des boutons)
    $x = $lblLibTitle.Left; $w = $btnLibSlow.Right - $x     # 12.12 : largeur du panneau (le titre partage sa ligne avec deux icones)
    $top = $btnLibOpen.Bottom + 3
    $bot = $btnLibSlow.Top - 3                         # 12.12 rc9 : bouton d ecriture affiche (« Ecrire sur disquette »)
    # 12.12 (lot B) : fichiers du jeu choisi (variantes et disquettes) sous le titre : en-tete et 3 a 8 lignes selon leur
    # nombre, 45 % de la hauteur au plus ; masquee dans l affichage « Dossiers » et tant qu aucun jeu n est choisi.
    # Colonnes accordees a la largeur du panneau quand elle change : etroit (moins de 470 px), Variante, Disq. et Etat
    # seulement (le format est dans le badge de la ligne) ; sinon Version, Langue et Format en plus ; la premiere prend
    # la place restante. Taille et dossier : dans le texte du panneau et dans l infobulle de la ligne
    $files = ($script:LibListMode -and $lvLib.Items.Count -gt 0); $split = $false
    if ($files) {
        $avail = [int][math]::Max(0, $bot - $top)
        # rc8 : hauteur reglee a la souris (Set-LibFilesHeight), sinon toutes les lignes jusqu a 12 (4 au moins), 55 % de
        # la hauteur au plus. Hauteur d une ligne et de l en-tete mesurees sur la liste affichee (19 et 26 px sinon : a
        # l ecran, une ligne fait 21 px, et trois fichiers ne tenaient pas dans la liste de la rc7)
        $rh = 19; $hh = 26
        if ($lvLib.IsHandleCreated) { try { $ir = $lvLib.GetItemRect(0); $rh = [int][math]::Max(17, $ir.Height); if ($ir.Top -gt 0) { $hh = [int]$ir.Top + 2 } } catch { } }
        if ($script:LibFilesH -gt 0) { $fh = [int]$script:LibFilesH }
        else {
            $rows = [math]::Max(4, [math]::Min(12, $lvLib.Items.Count))
            $fh = [int][math]::Min($hh + $rh * $rows + 4, [math]::Max(64, [math]::Round($avail * 0.55)))
        }
        # Page tres basse : le texte garde deux lignes (34 px) tant que la liste garde son en-tete et une ligne (46 px) ;
        # en dessous, la liste prend toute la hauteur et le texte est masque. Rien ne se recouvre jamais
        if ($avail - $fh - 6 -lt 34) { $fh = [int][math]::Max(46, $avail - 40) }
        if ($fh -gt $avail) { $fh = $avail }
        $lvLib.SetBounds($x, $top, $w, $fh)
        # Separateur sous la liste (5 px), quand il reste de la place pour le texte
        $split = ($avail - $fh -ge 6)
        if ($split) { $splLibH.SetBounds($x, ($top + $fh), $w, 5) }
        $top += $fh + 6
        if ($script:LibColsFor -ne $w -and $lvLib.Columns.Count -eq 8 -and $script:LibColW.Count -eq 8) {
            $script:LibColsFor = $w
            $narrow = ($w -lt 470)
            $rest = 0
            for ($j = 1; $j -lt 8; $j++) {
                $cw = if ($j -ge 6 -or ($narrow -and @(1, 4) -notcontains $j)) { 0 } else { [int]$script:LibColW[$j] }
                $lvLib.Columns[$j].Width = $cw; $rest += $cw
            }
            # 22 px : bordures et barre de defilement verticale, pour que la liste n ait pas de barre horizontale
            $c0 = [int][math]::Max(70, $w - $rest - 22)
            # rc8 : premiere colonne au-dela de 220 px : la colonne « Etat » en prend jusqu a 120 px (« inconnu [cr ABC] »
            # y etait coupe)
            if ($c0 -gt 220) { $add = [int][math]::Min(120, $c0 - 220); $lvLib.Columns[4].Width = [int]$script:LibColW[4] + $add; $c0 -= $add }
            $lvLib.Columns[0].Width = $c0
        }
    }
    # Visible affecte sans le relire (voir plus bas)
    $lvLib.Visible = $files
    $splLibH.Visible = [bool]($files -and $split)
    $docs = ($lstLibDocs.Items.Count -gt 0)
    if ($docs) {
        $dh = $(if ($bot - $top -ge 170) { 3 } else { 2 }) * $lstLibDocs.ItemHeight + 4
        # 12.12 : pas la place pour la liste du bas et deux lignes de texte : la liste du bas est masquee (l entree image
        # d une archive reste choisie pour l ecriture)
        if ($bot - $top - $dh - 2 -lt 34) { $docs = $false }
        else { $lstLibDocs.SetBounds($x, $bot - $dh, $w, $dh); $bot -= $dh + 2 }
    }
    # Visible affecte sans le relire : la lecture rend faux tant que l onglet est cache (etat propre du controle ignore)
    $lstLibDocs.Visible = $docs
    $ih = [int]($bot - $top)
    if ($ih -lt 16) { $picLibThumb.Visible = $false; $txtLibInfo.Visible = $false; return }
    $txtLibInfo.Visible = $true
    $th = 0
    if ($picLibThumb.Image) { $th = [int][math]::Min(72, $ih); if ($th -lt 40) { $th = 0 } }
    $tx = $x
    if ($th -gt 0) { $picLibThumb.SetBounds($x, $top, $th, $th); $tx = $x + $th + 6 }
    $picLibThumb.Visible = ($th -gt 0)
    $txtLibInfo.SetBounds($tx, $top, $x + $w - $tx, $ih)
}

function Clear-LibDetails {
    $script:LibCur = $null; $script:LibSub = $null; $script:LibSubRecs = @(); $script:LibInfoBase = ''; $script:LibDatLine = ''
    $was = $script:LibRendering; $script:LibRendering = $true
    try { $lstLibDocs.Items.Clear() } finally { $script:LibRendering = $was }
    $lblLibTitle.Text = ''; $txtLibInfo.Clear()
    Set-LibThumb ''
    Set-LibWriteEnabled $false
    $btnLibOpen.Enabled = $false
}

function Show-LibDetails($r) {
    # Panneau de details (A3 § 4.1, § 4.2 n° 4 a 6) : titre ; ce que disent le nom et le fichier (IPF : bloc INFO ; ADF :
    # type DOS et volume) ; disquettes manquantes du jeu ; taille et chemin ; documents associes et vignette. Archive ZIP :
    # ses entrees dans la liste du bas, la premiere image choisie pour l ecriture
    Clear-LibDetails
    if (-not $r) { return }
    if (Test-LibDatEligible $r) { [void](Get-LibDat) }      # 12.8 (lot 4b) : liste lue a la premiere demande
    $script:LibCur = $r
    $L = [System.Collections.Generic.List[string]]::new()
    $title = ''; $docs = $null; $thumb = ''; $subs = @(); $selSub = -1
    switch ($r.Kind) {
        'dir' { $title = [System.IO.Path]::GetFileName($r.Path.TrimEnd('\')); $L.Add((T 'Dossier')); $L.Add($r.Path) }
        'zip' {
            $title = $r.Info.Title
            foreach ($x in (Get-LibNameLines $r)) { $L.Add($x) }
            $ents = @(Get-ZipEntries $r.Path)
            $nImg = @($ents | Where-Object { $_.Kind -eq 'image' }).Count
            $L.Add(((T 'Archive ZIP, {0} : {1} entrée(s), dont {2} image(s)') -f (Format-Size $r.Size), $ents.Count, $nImg))
            # 12.8 (lot 4b) : identification par la liste de reference (repertoire central de l archive)
            $zs = $null
            if (Test-LibDatOn) {
                try { $zs = Resolve-LibDatState $r; Update-LibRowState $r } catch { }
                foreach ($x in (Get-LibDatLines $r)) { $L.Add($x) }
            }
            $m = Get-LibSetMissing $r
            if ($m -and $m.Missing.Count -gt 0) { $L.Add(((T 'Jeu incomplet : {0}') -f (Get-LibMissingText $m))) }
            foreach ($e in $ents) {
                $ew = ''
                if ($zs -and $zs.Zip -and $null -ne $e.Index -and $e.Index -lt $zs.Zip.Entries.Count -and $zs.Zip.Entries[$e.Index] -and $zs.Zip.Dir[$e.Index].Size -eq [long]$e.Length) {
                    $ew = Get-LibDatWord $zs.Zip.Entries[$e.Index].State
                }
                $et = if ($ew) { (T '{0}  (dans l''archive, {1}) : {2}') -f $e.FullName, (Format-Size $e.Length), $ew } else { (T '{0}  (dans l''archive, {1})') -f $e.FullName, (Format-Size $e.Length) }
                $subs += ,@{ Kind = 'zipentry'; ZipPath = $r.Path; Entry = $e.FullName; Size = [long]$e.Length; FileKind = $e.Kind; Idx = $e.Index; Text = $et }
                if ($selSub -lt 0 -and $e.Kind -eq 'image') { $selSub = $subs.Count - 1 }
            }
            $L.Add($r.Path)
            $docs = Get-LibRelatedDocs $r
        }
        'zipentry' {
            $title = $r.Info.Title
            foreach ($x in (Get-LibNameLines $r)) { $L.Add($x) }
            foreach ($x in (Get-LibContentLines $r)) { $L.Add($x) }
            $L.Add(((T "Dans l'archive : {0}") -f [System.IO.Path]::GetFileName($r.ZipPath)))
            $L.Add("$($r.Fmt), $(Format-Size $r.Size)")
            $docs = Get-LibRelatedDocs $r
        }
        'image' {
            $title = $r.Info.Title
            foreach ($x in (Get-LibNameLines $r)) { $L.Add($x) }
            foreach ($x in (Get-LibContentLines $r)) { $L.Add($x) }
            $m = Get-LibSetMissing $r
            if ($m -and $m.Missing.Count -gt 0) { $L.Add(((T 'Jeu incomplet : {0}') -f (Get-LibMissingText $m))) }
            $L.Add("$($r.Fmt), $(Format-Size $r.Size)")
            $L.Add($r.Path)
            $docs = Get-LibRelatedDocs $r
        }
        'doc' {
            $title = $r.Info.Title
            $L.Add(((T "Document ({0}), {1}") -f [System.IO.Path]::GetExtension($r.Path), (Format-Size $r.Size)))
            $L.Add($r.Path)
            if (Test-LibPicture $r.Path) { $thumb = $r.Path }
        }
        'missing' {
            $title = $r.Info.Title
            if ($r.Info.SetVariant) { $L.Add(((T 'Variante : {0}') -f $r.Info.SetVariant)) }
            $L.Add(((T 'Jeu incomplet : {0}') -f (Get-LibMissingText $r.Missing)))
            $L.Add([System.IO.Path]::GetDirectoryName($r.Path))
        }
        default {
            $title = $r.Name
            $L.Add((T 'Fichier non pris en charge'))
            if ($r.Path) { $L.Add($r.Path) }
        }
    }
    if ($docs) {
        foreach ($d in $docs) { $subs += ,@{ Kind = 'doc'; Path = $d.Path; Name = $d.Name; Text = $d.Name } }
        if (-not $thumb) { $thumb = Select-LibThumb $docs }
    }
    $script:LibSubRecs = $subs
    $script:LibRendering = $true
    try { foreach ($s in $subs) { [void]$lstLibDocs.Items.Add($s.Text) } } finally { $script:LibRendering = $false }
    $lblLibTitle.Text = $title
    $script:LibInfoBase = $L -join "`r`n"
    $txtLibInfo.Text = $script:LibInfoBase
    Set-LibThumb $thumb
    Set-LibWriteEnabled ($r.Kind -eq 'image' -or ($r.Kind -eq 'zipentry' -and $r.FileKind -eq 'image'))
    $btnLibOpen.Enabled = ($r.Kind -eq 'doc' -or ($r.Kind -eq 'zipentry' -and $r.FileKind -eq 'doc'))
    if ($selSub -ge 0) { $lstLibDocs.SelectedIndex = $selSub }
}

function Show-LibSubSelection {
    # Element choisi dans la liste du bas : entree d archive (son analyse s ajoute au panneau ; image : cible de l ecriture)
    # ou document (Ouvrir ; image affichee dans la vignette)
    if ($script:LibRendering) { return }
    $i = $lstLibDocs.SelectedIndex
    $s = if ($i -ge 0 -and $i -lt $script:LibSubRecs.Count) { $script:LibSubRecs[$i] } else { $null }
    $script:LibSub = $s
    $cur = $script:LibCur
    $txt = $script:LibInfoBase
    if ($s -and $s.Kind -eq 'zipentry' -and $s.FileKind -eq 'image') {
        $er = Get-LibEntryRecord $s
        $lines = @(Get-LibNameLines $er) + @(Get-LibContentLines $er)
        $txt += "`r`n`r`n" + ((T 'Entrée choisie : {0}') -f $s.Entry)
        if ($lines.Count -gt 0) { $txt += "`r`n" + ($lines -join "`r`n") }
    }
    $txtLibInfo.Text = $txt
    if ($cur -and $cur.Kind -eq 'zip') { Set-LibWriteEnabled ([bool]($s -and $s.Kind -eq 'zipentry' -and $s.FileKind -eq 'image')) }
    $btnLibOpen.Enabled = [bool](Get-LibOpenTarget)
    if ($s -and $s.Kind -eq 'doc' -and (Test-LibPicture $s.Path)) { Set-LibThumb $s.Path }
}

function Get-LibOpenTarget {
    # Document a ouvrir : celui choisi dans la liste du bas, sinon l element selectionne s il est un document
    $s = $script:LibSub
    if ($s -and ($s.Kind -eq 'doc' -or ($s.Kind -eq 'zipentry' -and $s.FileKind -eq 'doc'))) { return $s }
    $c = $script:LibCur
    if ($c -and ($c.Kind -eq 'doc' -or ($c.Kind -eq 'zipentry' -and $c.FileKind -eq 'doc'))) { return $c }
    return $null
}

function Open-LibDoc {
    # Ouvre le document avec l application par defaut (entree d archive extraite dans TempDir)
    $t = Get-LibOpenTarget
    if (-not $t) { return }
    $p = $t.Path
    if ($t.Kind -eq 'zipentry') {
        try { $p = Expand-ZipEntry $t.ZipPath $t.Entry; Append-Log ((T "Extrait : {0} -> {1}") -f "$($t.Entry)", "$p") }
        catch { Append-Log ((T "Extraction impossible : {0}") -f "$($_.Exception.Message)"); return }
    }
    try { Start-Process -FilePath $p } catch { Append-Log ((T "Ouverture impossible : {0}") -f "$($_.Exception.Message)") }
}

function Clear-LibGdi {
    # Fermeture de la fenetre : vignette et badges de la liste
    if ($picLibThumb -and $picLibThumb.Image) { $b = $picLibThumb.Image; $picLibThumb.Image = $null; $b.Dispose() }
    if ($imgLibBadge) { try { $imgLibBadge.Dispose() } catch { } }
    foreach ($il in @($imgLibGameL, $imgLibGameM, $imgLibGameS)) { if ($il) { try { $il.Dispose() } catch { } } }
}

# ============================== BIBLIOTHEQUE : LISTE DE REFERENCE (12.8, LOT 4B) ==
# D19 (A3 § 3.4 B) : liste (DAT) choisie par l utilisateur (bouton « Liste de reference... »), chemin enregistre (reglage
# libDat), lue a la premiere ouverture de l onglet ou a la premiere recherche ; jamais fournie ni telechargee. Images et
# archives ZIP identifiees : liste des resultats par le travail differe du minuteur (CRC-32 d un fichier par la
# bibliotheque ZIP de .NET ; CRC d une entree d archive lu dans son repertoire central), panneau de details a la selection (element mis en tete du travail differe). « Officiel » n apparait qu avec une liste.

function Test-LibDatOn { return [bool]($script:LibDat -and $script:LibDat.Ok) }

function Test-LibDatEligible($r) {
    # Elements identifies : images, archives ZIP et entrees image d une archive (ni documents ni dossiers)
    return [bool]($r -and ($r.Kind -eq 'image' -or $r.Kind -eq 'zip' -or ($r.Kind -eq 'zipentry' -and $r.FileKind -eq 'image')))
}

function Get-LibDatWord([string]$state) {
    switch ($state) { 'ok' { return (T 'officiel') } 'mod' { return (T 'modifié') } 'unk' { return (T 'inconnu') } }
    return '…'
}

function Format-LibDatEntry($e) {
    if (-not $e) { return '' }
    if ($e.Game) { return ((T '« {0} » du jeu « {1} »') -f $e.Name, $e.Game) }
    return ((T '« {0} »') -f $e.Name)
}

function Get-LibDat {
    # Liste chargee (Ok), lue a la premiere demande si un chemin est enregistre ; une seule lecture par chemin (une liste
    # illisible n est relue qu apres un nouveau choix) ; $null sans liste utilisable
    $p = [string](Get-Setting 'libDat')
    if (-not $p) { return $null }
    if (-not $script:LibDat -or $script:LibDat.Path -ne $p) { Import-LibDatNow }
    if (Test-LibDatOn) { return $script:LibDat }
    return $null
}

function Import-LibDatNow {
    # Lecture de la liste enregistree (curseur d attente), ligne de journal, etat a cote du bouton ; etats remis a zero
    $p = [string](Get-Setting 'libDat')
    $script:LibDatState = @{}; $script:LibDatZip = @{}
    if (-not $p) { $script:LibDat = $null; Update-LibDatLabel; return }
    $was = $form.Cursor; $form.Cursor = [System.Windows.Forms.Cursors]::WaitCursor
    try { $d = Read-LibDat $p } finally { $form.Cursor = $was }
    $script:LibDat = $d
    if ($d.Ok) {
        Append-Log ((T 'Liste de référence : {0} ({1}), {2} entrée(s), {3} fichier(s), lue en {4} s.') -f $d.Name, (Get-LibDatFormatText $d), "$('{0:N0}' -f $d.Games)", "$('{0:N0}' -f $d.Roms)", (Format-UiNum ($d.Ms / 1000.0) '0.0'))
    } else {
        Append-Log ((T 'Liste de référence illisible ({0}) : {1}') -f [System.IO.Path]::GetFileName($p), $d.Error)
    }
    Update-LibDatLabel
}

function Get-LibDatFormatText($d) {
    if ($d.Version) { return ((T '{0}, version {1}') -f $d.Format, $d.Version) }
    return [string]$d.Format
}

function Update-LibDatLabel {
    # Etat de la liste a cote du bouton : aucune ; nom du fichier (lue a l ouverture de l onglet) ; « nom, N entree(s) » ;
    # illisible (message dans l infobulle). Bouton de retrait visible avec une liste
    $p = [string](Get-Setting 'libDat')
    $d = $script:LibDat
    $btnLibDatClear.Visible = [bool]$p
    if (-not $p) {
        $lblLibDat.Text = (T 'aucune'); $lblLibDat.ForeColor = $script:Theme.Muted
        $tip.SetToolTip($lblLibDat, (T 'Aucune liste de référence : les fichiers ne sont pas identifiés.'))
        return
    }
    if (-not $d -or $d.Path -ne $p) {
        $lblLibDat.Text = [System.IO.Path]::GetFileName($p); $lblLibDat.ForeColor = $script:Theme.Muted
        $tip.SetToolTip($lblLibDat, ((T "{0}`nLue à l'ouverture de l'onglet Bibliothèque.") -f $p))
        return
    }
    if (-not $d.Ok) {
        $lblLibDat.Text = (T 'liste illisible'); $lblLibDat.ForeColor = (Get-QualInk 3)
        $tip.SetToolTip($lblLibDat, "$p`n$($d.Error)")
        return
    }
    $lblLibDat.Text = (T '{0}, {1} entrée(s)') -f $d.Name, "$('{0:N0}' -f $d.Games)"
    $lblLibDat.ForeColor = [System.Drawing.SystemColors]::ControlText
    $t = (T 'Liste de référence : {0}') -f $d.Name
    if ($d.Description -and $d.Description -ne $d.Name) { $t += "`n" + $d.Description }
    $t += "`n" + ((T '{0} entrée(s), {1} fichier(s) identifiable(s) ({2})') -f "$('{0:N0}' -f $d.Games)", "$('{0:N0}' -f $d.Roms)", (Get-LibDatFormatText $d))
    $t += "`n" + $p
    $tip.SetToolTip($lblLibDat, $t)
}

function Reset-LibDat {
    # Reglage libDat change (choix, retrait, configuration lue, valeurs par defaut) : liste dechargee, relue a la prochaine
    # demande ; etats d identification et travail differe d identification abandonnes
    $script:LibDat = $null; $script:LibDatState = @{}; $script:LibDatZip = @{}
    Update-LibDatLabel
}

function Select-LibDatFile {
    # Bouton « Liste de reference... » : fichier .dat ou .xml choisi par l utilisateur sur son ordinateur
    $d = New-Object System.Windows.Forms.OpenFileDialog
    try {
        $d.Title = (T 'Liste de référence (DAT)')
        $d.Filter = (T 'Listes de référence (*.dat;*.xml)|*.dat;*.xml|Tous les fichiers (*.*)|*.*')
        $cur = [string](Get-Setting 'libDat')
        if ($cur) { try { $d.InitialDirectory = [System.IO.Path]::GetDirectoryName($cur); $d.FileName = [System.IO.Path]::GetFileName($cur) } catch { } }
        if ($d.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) { return }
        Set-LibDatPath $d.FileName
    } finally { $d.Dispose() }
}

function Set-LibDatPath([string]$path) {
    # Liste choisie (lue tout de suite) ou retiree (chemin vide) ; liste des resultats et panneau refaits
    Stop-LibWork
    Set-Setting 'libDat' $path
    if ($path) { Import-LibDatNow } else { Append-Log (T 'Liste de référence retirée.') }
    if ($script:LibListMode -and $null -ne $script:LibAll) { Show-LibResults -Keep }
    elseif ($script:LibCur) { Show-LibDetails $script:LibCur }
}

function Get-LibDatQuick($r) {
    # Etat d identification sans lecture de fichier : en cache, ou decide par la taille et le nom (aucune entree de cette
    # taille) ; @{ State = 'wait' } s il faut lire le fichier ; $null sans liste ou pour un element non identifie
    if (-not (Test-LibDatOn) -or -not (Test-LibDatEligible $r)) { return $null }
    $k = Get-LibIpfKey $r
    $s = $script:LibDatState[$k]
    if ($s) { return $s }
    if ($r.Kind -ne 'zip' -and -not $script:LibDat.BySize.ContainsKey([long]$r.Size)) {
        $s = Get-LibDatMatch $script:LibDat ([long]$r.Size) $r.Name @{}
        $script:LibDatState[$k] = $s
        return $s
    }
    return @{ State = 'wait' }
}

function Get-LibHashStore {
    # Empreintes gardees pour la racine de la Bibliotheque (hash-<md5>.tsv), lues une fois par racine
    $f = Get-LibHashFile ([string]$txtLibRoot.Text)
    if ($script:LibHashFileCur -ne $f -or $null -eq $script:LibHashCache) { $script:LibHashCache = Import-LibHashCache $f; $script:LibHashFileCur = $f }
    return $script:LibHashCache
}

function Get-LibHashCached([string]$path, [long]$size, [long]$ticks) {
    $o = $null
    if ((Get-LibHashStore).TryGetValue((Get-LibHashKey $path $size $ticks), [ref]$o)) { return @{ Crc = $o.Crc; Md5 = $o.Md5; Sha1 = $o.Sha1 } }
    return @{ Crc = ''; Md5 = ''; Sha1 = '' }
}

function Save-LibHash([string]$path, [long]$size, [long]$ticks, $h) {
    $c = Get-LibHashStore
    $c[(Get-LibHashKey $path $size $ticks)] = @{ Crc = $h.Crc; Md5 = $h.Md5; Sha1 = $h.Sha1 }
    Add-LibHashLine $script:LibHashFileCur $path $size $ticks $h
}

function Get-LibZipDat([string]$zipPath) {
    # Archive ZIP identifiee, en cache par chemin, taille et date : repertoire central, etat de chaque entree image et de
    # l archive. Entree dont la liste n a pas de CRC-32 : SHA-1 ou MD5 calcules sur le flux decompresse. $null si illisible
    $fi = New-Object System.IO.FileInfo((Get-IoPath $zipPath))
    if (-not $fi.Exists) { return $null }
    $ck = "$zipPath|$($fi.Length)|$($fi.LastWriteTimeUtc.Ticks)"
    if ($script:LibDatZip.ContainsKey($ck)) { return $script:LibDatZip[$ck] }
    $z = $null
    $ents = Read-LibZipDir $zipPath
    # FIX4B (C1) : liste, meme d une seule entree ; archive sans entree : inconnu, et non illisible
    if ($null -ne $ents) {
        $z = Get-LibZipDatState $script:LibDat $ents
        if ($z.State -eq 'wait') {
            $zip = [System.IO.Compression.ZipFile]::OpenRead((Get-IoPath $zipPath))
            try {
                for ($i = 0; $i -lt $ents.Count; $i++) {
                    $s = $z.Entries[$i]
                    if (-not $s -or $s.State -ne 'wait') { continue }
                    $h = @{ Crc = $ents[$i].Crc; Md5 = ''; Sha1 = '' }; $n = 0
                    while ($s.State -eq 'wait' -and $s.Need -ne 'Crc' -and $n -lt 3 -and $i -lt $zip.Entries.Count) {
                        $st = $zip.Entries[$i].Open()
                        try { $h[$s.Need] = Get-LibHashText $s.Need $st } finally { $st.Dispose() }
                        $s = Get-LibDatMatch $script:LibDat ([long]$ents[$i].Size) $ents[$i].Name $h -Common; $n++
                    }
                    if ($s.State -eq 'wait') { $s = @{ State = 'unk' } }
                    $z.Entries[$i] = $s
                }
            } finally { $zip.Dispose() }
            $z = Measure-LibZipDatState $z.Entries
        }
        $z.Dir = $ents
        $z.Ticks = $fi.LastWriteTimeUtc.Ticks; $z.Len = $fi.Length     # FIX4B (C4) : etat revalide si l archive change
    }
    $script:LibDatZip[$ck] = $z
    return $z
}

function Get-LibZipEntryState($z, $r) {
    # Etat d une entree d archive : rang dans l archive (controle par la taille), sinon nom et taille
    if (-not $z) { return @{ State = 'unk'; Err = (T 'archive illisible') } }
    $i = -1
    if ($null -ne $r.Idx -and $r.Idx -ge 0 -and $r.Idx -lt $z.Dir.Count -and $z.Dir[$r.Idx].Size -eq [long]$r.Size) { $i = [int]$r.Idx }
    else { for ($j = 0; $j -lt $z.Dir.Count; $j++) { if ($z.Dir[$j].Name -ceq [string]$r.Entry -and $z.Dir[$j].Size -eq [long]$r.Size) { $i = $j; break } } }
    if ($i -lt 0 -or -not $z.Entries[$i]) {
        $s = Get-LibDatMatch $script:LibDat ([long]$r.Size) $r.Name @{}
        if ($s.State -eq 'wait') { $s = @{ State = 'unk' } }
        $s.Ticks = $z.Ticks; $s.Len = $z.Len
        return $s
    }
    $e = $z.Entries[$i]
    return @{ State = $e.State; Entry = $e.Entry; Hash = @{ Crc = $z.Dir[$i].Crc; Md5 = ''; Sha1 = '' }; Ticks = $z.Ticks; Len = $z.Len }
}

function Test-LibDatFresh($r, $s) {
    # FIX4B (revue du lot 4, C4) : etat identifie par lecture du fichier (ou de son archive) encore valable si la taille et
    # la date de modification n ont pas change. Etat sans date (decide par la taille seule, ou en erreur) : valable
    if (-not $s -or $null -eq $s.Ticks) { return $true }
    try {
        $p = if ($r.Kind -eq 'zipentry') { [string]$r.ZipPath } else { [string]$r.Path }
        $fi = New-Object System.IO.FileInfo((Get-IoPath $p))
        return [bool]($fi.Exists -and $fi.Length -eq [long]$s.Len -and $fi.LastWriteTimeUtc.Ticks -eq [long]$s.Ticks)
    } catch { return $false }
}

function Resolve-LibDatState($r) {
    # Identification avec lecture : archive ZIP (repertoire central), entree d archive, fichier (empreinte gardee, sinon
    # SHA-1 ou MD5 calcules ici). Etat garde par chemin et taille, avec la date lue (Ticks, Test-LibDatFresh) ;
    # @{ State = 'wait'; Need = 'Crc' }, non garde : CRC-32 du fichier a calculer dans le travail differe (Step-LibDatWork)
    $q = Get-LibDatQuick $r
    $k = Get-LibIpfKey $r
    # FIX4B (C4) : etat garde d un fichier modifie depuis (meme taille, autre date) : identification refaite ; « Originaux
    # seulement » : liste refaite a la fin du travail differe (Step-LibWork)
    if ($q -and $q.State -ne 'wait' -and -not (Test-LibDatFresh $r $q)) {
        [void]$script:LibDatState.Remove($k); $q = Get-LibDatQuick $r; $script:LibOrigPending = $true
    }
    if (-not $q -or $q.State -ne 'wait') { return $q }
    $dat = $script:LibDat
    $s = $null
    try {
        if ($r.Kind -eq 'zip') {
            $z = Get-LibZipDat $r.Path
            $s = if ($z) { @{ State = $z.State; Zip = $z; Ticks = $z.Ticks; Len = $z.Len } } else { @{ State = 'unk'; Err = (T 'archive illisible') } }
        } elseif ($r.Kind -eq 'zipentry') {
            $s = Get-LibZipEntryState (Get-LibZipDat $r.ZipPath) $r
        } else {
            $fi = New-Object System.IO.FileInfo((Get-IoPath $r.Path))
            if (-not $fi.Exists) { $s = @{ State = 'unk'; Err = (T 'fichier introuvable') } }
            else {
                $tk = $fi.LastWriteTimeUtc.Ticks
                $h = Get-LibHashCached $r.Path $fi.Length $tk
                $s = Get-LibDatMatch $dat $fi.Length $r.Name $h; $n = 0
                while ($s.State -eq 'wait' -and $s.Need -ne 'Crc' -and $n -lt 3) {
                    $fs = [System.IO.File]::Open((Get-IoPath $r.Path), [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
                    try { $h[$s.Need] = Get-LibHashText $s.Need $fs } finally { $fs.Dispose() }
                    Save-LibHash $r.Path $fi.Length $tk $h
                    $s = Get-LibDatMatch $dat $fi.Length $r.Name $h; $n++
                }
                if ($s.State -eq 'wait') { return $s }
                $s.Hash = $h; $s.Ticks = $tk; $s.Len = $fi.Length
            }
        }
    } catch { $s = @{ State = 'unk'; Err = "$($_.Exception.Message)" } }
    $script:LibDatState[$k] = $s
    return $s
}

function Request-LibDatWork($r) {
    # Element du panneau dont le CRC-32 reste a calculer : en tete du travail differe
    # 12.13 rc3 : place en tete sans parcourir la file (voir Request-LibGameWork : la boucle calculait en plus la cle de
    # chaque element). Une demande deja en file pour le meme fichier y reste : a son tour, l etat du fichier est connu
    # et Step-LibDatWork ne relit rien
    $all = [System.Collections.ArrayList]::new([int]($script:LibWork.Count + 1))
    [void]$all.Add(@{ T = 'dat'; Rec = $r }); $all.AddRange($script:LibWork)
    $script:LibWork = [System.Collections.Queue]::new($all)
    $script:LibWorkTotal = $script:LibWorkDone + $script:LibWork.Count
}

function Step-LibDatWork($w) {
    # Identification de $w.Rec : etat deja connu, archive, empreinte gardee, ou SHA-1/MD5 ; sinon CRC-32 du fichier
    # (32 Mo au plus), d un seul tenant, par la bibliotheque ZIP native de .NET (Get-LibFileCrc32, aucun calcul en
    # PowerShell). L etat est toujours connu au retour : l appelant retire l element de la file
    $r = $w.Rec
    if (-not (Test-LibDatOn)) { return }
    $k = Get-LibIpfKey $r
    $s = Resolve-LibDatState $r
    if (-not $s -or $s.State -ne 'wait') { Complete-LibDatItem $r; return }
    try {
        $fi = New-Object System.IO.FileInfo((Get-IoPath $r.Path))
        if ($fi.Length -gt 32MB) { throw (T 'fichier trop gros pour le calcul du CRC-32') }
        $tk = $fi.LastWriteTimeUtc.Ticks
        $h = Get-LibHashCached $r.Path $fi.Length $tk
        $h.Crc = Get-LibFileCrc32 $r.Path
        Save-LibHash $r.Path $fi.Length $tk $h
        $s = Get-LibDatMatch $script:LibDat $fi.Length $r.Name $h
        # FIX4B (C7) : CRC-32 egal a celui d une entree qui fournit aussi un SHA-1 ou un MD5 : cette empreinte est calculee
        # tout de suite (Resolve-LibDatState repart du CRC-32 garde) ; le CRC-32 seul ne suffit pas
        if ($s.State -eq 'wait' -and $s.Need -ne 'Crc') {
            $s2 = Resolve-LibDatState $r
            if ($s2 -and $s2.State -ne 'wait') { Complete-LibDatItem $r; return }
        }
        if ($s.State -eq 'wait') { $s = @{ State = 'unk' } }
        $s.Hash = $h; $s.Ticks = $tk; $s.Len = $fi.Length
    } catch { $s = @{ State = 'unk'; Err = "$($_.Exception.Message)" } }
    $script:LibDatState[$k] = $s
    Complete-LibDatItem $r
}

function Complete-LibDatItem($r) {
    # Etat connu : ligne de la liste et panneau de details mis a jour sur place
    Update-LibRowState $r
    Update-LibDatDetails $r
}

function Update-LibDatDetails($r) {
    # Fichier affiche dans le panneau identifie apres l affichage : ses lignes « Liste de reference » remplacees sur place
    $c = $script:LibCur
    if (-not $c -or $c.Kind -ne 'image' -or -not $script:LibDatLine -or (Get-LibIpfKey $c) -ne (Get-LibIpfKey $r)) { return }
    $new = @(Get-LibDatLines $c) -join "`r`n"
    $old = $script:LibDatLine
    if (-not $new -or $new -eq $old) { return }
    $script:LibInfoBase = $script:LibInfoBase.Replace($old, $new)
    $txtLibInfo.Text = $txtLibInfo.Text.Replace($old, $new)
    $script:LibDatLine = $new
}

function Get-LibDatLines($r) {
    # Lignes « Liste de reference » du panneau : etat et entree correspondante de la liste ; archive ZIP : nombre d images
    # officielles ; empreinte calculee ou lue dans l archive
    if (-not (Test-LibDatOn) -or -not (Test-LibDatEligible $r)) { return @() }
    $n = $script:LibDat.Name
    $s = Get-LibDatQuick $r
    $L = @()
    if ($s.Err) { $L += ((T 'Liste de référence ({0}) : non identifié ({1})') -f $n, $s.Err) }
    elseif ($s.Zip) { $L += ((T 'Liste de référence ({0}) : {1}, {2} image(s) officielle(s) sur {3}') -f $n, (Get-LibDatWord $s.State), $s.Zip.OkCount, $s.Zip.Total) }
    else {
        switch ($s.State) {
            'ok'    { $L += ((T 'Liste de référence ({0}) : officiel, {1}') -f $n, (Format-LibDatEntry $s.Entry)) }
            'mod'   { $L += ((T 'Liste de référence ({0}) : modifié, même nom que {1}, contenu différent') -f $n, (Format-LibDatEntry $s.Entry)) }
            'unk'   { $L += ((T 'Liste de référence ({0}) : inconnu, absent de la liste') -f $n) }
            default { $L += ((T 'Liste de référence ({0}) : identification en cours…') -f $n) }
        }
    }
    if ($s.Hash) {
        if ($s.Hash.Sha1) { $L += ((T 'Empreinte {0} : {1}') -f 'SHA-1', $s.Hash.Sha1) }
        elseif ($s.Hash.Md5) { $L += ((T 'Empreinte {0} : {1}') -f 'MD5', $s.Hash.Md5) }
        elseif ($s.Hash.Crc) { $L += ((T 'Empreinte {0} : {1}') -f 'CRC-32', $s.Hash.Crc) }
    }
    return $L
}
