# --- Textes de la 12.12 ----------------------------------------------------------------------------------------------
# Suite de la table $script:I18n (010-i18n) : cle francaise -> texte anglais, memes regles que 019-i18n-1211 (placeholders
# {n} identiques, aucune cle de T() sans entree, aucune cle d un autre module redefinie). Une section par lot de la 12.12.

# Regle unique de la courbe ecrite pour un lecteur cible et recalage par tete (rc5 ; 140 : Get-TargetTransferSummary ;
# 172 : Get-TargetWriteKLearnWhy ; 120 : Load-Config)
$script:I18n['c{0} : écart de la disquette à la courbe du lecteur reporté pour moitié en proportion, pour moitié en ns'] = 'c{0}: gap between the disk and the drive curve carried over half in proportion, half in ns'
$script:I18n["tête {0} : écriture faite avec la règle d'une version précédente, réécrivez la disquette avec cette version"] = 'head {0}: write made with the rule of an earlier version, write the disk again with this version'
$script:I18n["Recalage des courbes croisées : la règle d'écriture pour un lecteur cible change dans cette version. {0} écriture(s) relue(s) convertie(s) à la nouvelle règle, {1} oubliée(s) (facteur de la disquette inconnu, ou courbe croisée recalibrée depuis) ; le recalage se complète à la prochaine relecture par le lecteur cible."] = 'Cross curve adjustments: the write rule for a target drive changes in this version. {0} read-back write(s) converted to the new rule, {1} dropped (disk factor unknown, or cross curve recalibrated since); the adjustment is completed by the next read-back by the target drive.'

# Journal exporte apres une troncature : lignes de l application retirees de l affichage (110 : Export-LogFile)
$script:I18n["[Lignes de l'application retirées du journal affiché, sans les commandes ni la sortie de gw : {0} ligne(s).]"] = '[Application lines removed from the displayed log, without gw commands and output: {0} line(s).]'
$script:I18n['[Fin des lignes retirées. Suite : journal affiché.]'] = '[End of the removed lines. Next: displayed log.]'

# Vitesse : durees au journal quand « Chrono » est cochee (110 : Add-UiTiming ; 120, 220, 600)
$script:I18n['Durée : {0}, {1} s{2}'] = 'Duration: {0}, {1} s{2}'
$script:I18n['enregistrement de la configuration'] = 'saving the configuration'
$script:I18n["profil de l'image et ligne « Ce qui va se passer »"] = 'image profile and "What will happen" line'
$script:I18n['fenêtre sans réponse'] = 'window not responding'
# Correction par zones (lecteur cible) decochee par defaut : infobulle (520), migration (120), zones citees (170)
$script:I18n["Décochée par défaut depuis la 12.12 : les relectures par un lecteur cible n'ont pas confirmé ces écarts. Décochée, le contrôle cite les zones au journal sans les corriger."] = 'Unchecked by default since 12.12: read-backs by a target drive did not confirm these gaps. When unchecked, the check lists the zones in the log without correcting them.'
$script:I18n["Case « Corriger les zones écartées de l'attendu (lecteur cible) » décochée, une seule fois : elle n'est plus cochée par défaut dans cette version. Les relectures par un lecteur cible n'ont pas confirmé les écarts vus par le lecteur qui écrit, et la correction éloignait la disquette de ce que lit le lecteur cible. La case reste dans les options avancées de l'onglet « Écriture »."] = '"Correct zones away from the expected value (target drive)" box unchecked, once only: it is no longer checked by default in this version. Read-backs by a target drive did not confirm the gaps seen by the writing drive, and the correction moved the disk away from what the target drive reads. The box remains in the advanced options of the "Write" tab.'
$script:I18n['{0} : écart médian {1} ns'] = '{0}: median gap {1} ns'
$script:I18n["Contrôle après écriture : {0} zone(s) écartée(s) de l'attendu à la relecture par le lecteur {1} ({2}), non corrigée(s) : seule une relecture par le lecteur {3} dit ce qu'il lira."] = 'Post-write check: {0} zone(s) away from the expected value when read back by drive {1} ({2}), not corrected: only a read-back by drive {3} tells what it will read.'
# Verification du contenu par l application, etape 1 (170)
$script:I18n['gw convert non lancé ({0})'] = 'gw convert not started ({0})'
$script:I18n['gw convert non lancé'] = 'gw convert not started'
$script:I18n['gw convert non terminé après {0} s'] = 'gw convert not finished after {0} s'
$script:I18n['gw convert a rendu le code {0}'] = 'gw convert returned code {0}'
$script:I18n['fichier de référence absent'] = 'reference file missing'
$script:I18n['fichier de référence illisible'] = 'reference file unreadable'
$script:I18n['vérification du contenu'] = 'content verification'
$script:I18n[' ; {0} piste(s) non comparée(s)'] = '; {0} track(s) not compared'
$script:I18n["Vérification du contenu (à l'essai) : non faite, {0}. La vérification de gw et le contrôle n'en dépendent pas."] = 'Content verification (on trial): not done, {0}. The gw verification and the check do not depend on it.'
$script:I18n["Vérification du contenu (à l'essai) : {0} piste(s) comparée(s) au flux que gw tire de l'image, aucune différence{1}."] = 'Content verification (on trial): {0} track(s) compared with the flux gw derives from the image, no difference{1}.'
$script:I18n["Vérification du contenu (à l'essai) : {0} piste(s) comparée(s) au flux que gw tire de l'image, {1} différente(s) : {2}{3}. Ce constat ne change ni l'état des pistes ni les réécritures."] = 'Content verification (on trial): {0} track(s) compared with the flux gw derives from the image, {1} different: {2}{3}. This finding changes neither the state of the tracks nor the rewrites.'
# Vitesse : durees des analyses de flux (170, 190, 276)
$script:I18n['analyse des pistes relues au contrôle'] = 'analysis of the tracks read back by the check'
$script:I18n['analyse du flux de la mesure'] = 'analysis of the measurement flux'
$script:I18n["analyse d'une passe de la mesure sur l'image"] = 'analysis of one pass of the measurement on the image'
# Interface, lot A : rail, page « Disquettes », pages provisoires « Lecteurs » et « Parametres » (100, 540)
$script:I18n['Disquettes'] = 'Disks'
$script:I18n['Paramètres'] = 'Settings'
$script:I18n['Journal'] = 'Log'
$script:I18n['Affiche ou masque le journal.'] = 'Shows or hides the log.'
$script:I18n['Sauvegarder'] = 'Back up'
$script:I18n['Restaurer'] = 'Restore'
$script:I18n['Vérifier'] = 'Check'
$script:I18n['Comparer'] = 'Compare'
$script:I18n['Convertir'] = 'Convert'
$script:I18n['Nettoyer'] = 'Clean'
$script:I18n["Lire une disquette et garder son image sur l'ordinateur."] = 'Read a disk and keep its image on the computer.'
$script:I18n["Copier une disquette d'origine sur une disquette vierge, avec les contrôles les plus stricts."] = 'Copy an original disk to a blank disk, with the strictest checks.'
$script:I18n["Mesurer la qualité d'une disquette, piste par piste."] = 'Measure the quality of a disk, track by track.'
$script:I18n['Dire si une disquette est identique à une image.'] = 'Tell whether a disk is identical to an image.'
$script:I18n["Changer le format d'une image de disquette."] = 'Change the format of a disk image.'
$script:I18n['Nettoyer les têtes du lecteur. Disquette de nettoyage uniquement.'] = 'Clean the drive heads. Cleaning disk only.'
$script:I18n['Écrire une image choisie dans un fichier…'] = 'Write an image chosen from a file…'
$script:I18n['Que voulez-vous faire avec une disquette ?'] = 'What do you want to do with a disk?'
$script:I18n['Pour écrire un jeu sur une disquette, passez par la Bibliothèque.'] = 'To write a game to a disk, go through the Library.'
$script:I18n['Lecteurs enregistrés'] = 'Registered drives'
$script:I18n['Noms, connexions et calibrations de chaque lecteur.'] = 'Names, connections and calibrations of each drive.'
$script:I18n['Vos lecteurs'] = 'Your drives'
$script:I18n["Le lecteur branché se choisit dans le bandeau ; le lecteur auquel une disquette est destinée, dans la page d'écriture."] = 'The connected drive is chosen in the banner; the drive a disk is intended for, in the write page.'
$script:I18n['Outils de la carte et du lecteur'] = 'Board and drive tools'
$script:I18n['Tester la carte, mesurer la vitesse du lecteur, effacer une disquette, mettre à jour le firmware.'] = 'Test the board, measure the drive speed, erase a disk, update the firmware.'
$script:I18n['Délais du lecteur'] = 'Drive delays'
$script:I18n['Régler les délais que le Greaseweazle applique au lecteur. Réservé au mode expert.'] = 'Set the delays the Greaseweazle applies to the drive. Expert mode only.'
$script:I18n['Lancer une commande gw écrite à la main. Réservé au mode expert.'] = 'Run a hand-written gw command. Expert mode only.'
$script:I18n["Les options de l'écriture se règlent dans la page d'écriture, lien « Options avancées… »."] = 'The write options are set in the write page, "Advanced options…" link.'

# Interface, lot B : Bibliotheque, liste des jeux en quatre affichages (510 : page ; 130 : Update-Library,
# Update-LibFormatChoices, Update-LibLangChoices, Update-LibCountText ; 540 : invite de la recherche)
$script:I18n['Rechercher un jeu…'] = 'Search for a game…'
$script:I18n['Tous les formats'] = 'All formats'
$script:I18n['Toutes les langues'] = 'All languages'
$script:I18n['Affichage :'] = 'View:'
$script:I18n['Grandes icônes'] = 'Large icons'
$script:I18n['Petites icônes'] = 'Small icons'
$script:I18n['Détails'] = 'Details'
$script:I18n['Dossiers'] = 'Folders'
$script:I18n["Affichage de la Bibliothèque : les jeux en grandes icônes, en petites icônes ou avec leurs colonnes (Détails).`n« Dossiers » montre l'arborescence des dossiers, des fichiers et du contenu des archives ZIP."] = "Library view: the games as large icons, as small icons or with their columns (Details).`n`"Folders`" shows the tree of folders, files and ZIP archive contents."
$script:I18n['Jeu'] = 'Game'
$script:I18n['Langues'] = 'Languages'
$script:I18n['Dossier et options'] = 'Folder and options'
$script:I18n["Montre ou masque le bandeau du dossier de la Bibliothèque : dossier des images, actualisation, index, liste de référence et options de la recherche."] = 'Shows or hides the Library folder strip: image folder, refresh, index, reference list and search options.'
$script:I18n['Actualiser la Bibliothèque'] = 'Refresh the Library'
$script:I18n["Recherche sur le nom des fichiers : plusieurs mots = tous requis (ex. : monkey 2 fr). La casse est ignorée ; la ponctuation compte : king quest trouve KingsQuest et King's Quest, kings ne trouve pas King's.`nCase « Aussi dans les dossiers » : les mots peuvent aussi être dans le nom des dossiers.`nRésultats au fil de la frappe une fois l'index construit. Vide = tous les jeux du dossier."] = "Search on file names: several words = all required (e.g. monkey 2 fr). Case is ignored; punctuation counts: king quest finds KingsQuest and King's Quest, kings does not find King's.`n""Also in folders"" box: the words may also be in folder names.`nResults as you type once the index is built. Empty = all the games of the folder."
$script:I18n["Pour commencer :`r`n1. Choisissez le dossier de vos images (bouton « Dossier et options », puis le bouton au bout du champ « Dossier : »).`r`n2. Cherchez un jeu, ou parcourez la liste.`r`n3. Choisissez une disquette du jeu puis « Écriture rapide » ou « Écriture lente »."] = "To get started:`r`n1. Choose the folder of your images (""Folder and options"" button, then the button at the end of the ""Folder:"" field).`r`n2. Search for a game, or browse the list.`r`n3. Choose a disk of the game, then ""Fast write"" or ""Slow write""."
$script:I18n['{0} jeu(x), {1} fichier(s)'] = '{0} game(s), {1} file(s)'
$script:I18n['{0} jeu(x), {1} fichier(s) affiché(s), {2} masqué(s)'] = '{0} game(s), {1} file(s) shown, {2} hidden'
$script:I18n['analyse des noms {0}/{1}'] = 'analysing names {0}/{1}'
$script:I18n['{0} archive(s) ZIP non examinée(s) : précisez la recherche'] = '{0} ZIP archive(s) not examined: narrow the search'
$script:I18n["{0} fichier(s) dont le nom correspond ; {1} analysé(s) ; {2} masqué(s) par les filtres ; {3} affiché(s), dans {4} jeu(x)."] = '{0} file(s) with a matching name; {1} analysed; {2} hidden by the filters; {3} shown, in {4} game(s).'
# rc8 : separateurs de la Bibliotheque ; fin d une operation de la Bibliotheque (l onglet Ecriture garde l image et les reglages)
$script:I18n['Faites glisser pour élargir ou rétrécir le panneau du jeu. Double-clic : largeur automatique.'] = 'Drag to widen or narrow the game panel. Double-click: automatic width.'
$script:I18n['Faites glisser pour agrandir ou réduire la liste des fichiers du jeu. Double-clic : hauteur automatique.'] = "Drag to enlarge or reduce the list of the game's files. Double-click: automatic height."
$script:I18n["Bibliothèque : écriture refusée. L'onglet Écriture garde l'image et les réglages de l'opération : {0}, {1}."] = 'Library: write refused. The Write tab keeps the image and the settings of the operation: {0}, {1}.'
$script:I18n["Bibliothèque : écriture refusée. L'onglet Écriture garde l'image {0} et les réglages de l'opération ({1})."] = 'Library: write refused. The Write tab keeps the image {0} and the settings of the operation ({1}).'
$script:I18n["Bibliothèque : opération arrêtée. L'onglet Écriture garde l'image et les réglages de l'opération : {0}, {1}. L'écriture de {0} n'est peut-être pas complète : pour la reprendre, cliquez sur ÉCRIRE LA DISQUETTE dans l'onglet Écriture, ou relancez-la depuis la Bibliothèque."] = 'Library: operation stopped. The Write tab keeps the image and the settings of the operation: {0}, {1}. The write of {0} may be incomplete: to resume it, click WRITE THE DISK in the Write tab, or start it again from the Library.'
$script:I18n["Bibliothèque arrêtée : l'image {0} n'est peut-être pas entièrement écrite. Pour reprendre : ÉCRIRE LA DISQUETTE, les réglages de l'opération sont gardés ({1})."] = 'Library stopped: the image {0} may not be entirely written. To resume: WRITE THE DISK, the settings of the operation are kept ({1}).'
$script:I18n["Bibliothèque : rien n'a été écrit. L'onglet Écriture garde l'image et les réglages de l'opération : {0}, {1}."] = 'Library: nothing was written. The Write tab keeps the image and the settings of the operation: {0}, {1}.'
$script:I18n["Bibliothèque : rien n'a été écrit. L'onglet Écriture garde l'image {0} et les réglages de l'opération ({1})."] = 'Library: nothing was written. The Write tab keeps the image {0} and the settings of the operation ({1}).'
$script:I18n["Bibliothèque : opération terminée. L'onglet Écriture garde l'image et les réglages de l'opération : {0}, {1}."] = 'Library: operation finished. The Write tab keeps the image and the settings of the operation: {0}, {1}.'
$script:I18n["Bibliothèque terminée : l'onglet Écriture garde l'image {0} et les réglages de l'opération ({1})."] = 'Library finished: the Write tab keeps the image {0} and the settings of the operation ({1}).'
# rc8 : rail (retour a l operation en cours)
$script:I18n['En cours…'] = 'In progress…'
$script:I18n["Revient à la page de l'opération en cours (écriture, lecture, mesure, calibration)."] = 'Goes back to the page of the operation in progress (write, read, measurement, calibration).'
# rc8 : critere renforce du controle d une ecriture pour un lecteur cible
$script:I18n["Écriture pour le lecteur cible {0} : {1} piste(s) saine(s) où le contrôle compte des erreurs, réécrite(s) aussi, passe {2}/{3} : {4}"] = 'Write for the target drive {0}: {1} healthy track(s) on which the check counts errors, rewritten too, pass {2}/{3}: {4}'
$script:I18n[" ; pour le lecteur cible {0} : {1} pistes saines comptent des erreurs, trop pour les réécrire (plus de {2}) : disquette ou lecteur bruité  ->  préférez une autre disquette pour un lecteur que l'application ne relira pas"] = '; for the target drive {0}: {1} healthy tracks count errors, too many to rewrite them (more than {2}): noisy disk or drive  ->  prefer another disk for a drive that the application will not read back'
$script:I18n[" ; pour le lecteur cible {0} : {1} piste(s) comptent encore des erreurs après {2} passe(s) de réécriture : {3}  ->  préférez une autre disquette pour un lecteur que l'application ne relira pas"] = '; for the target drive {0}: {1} track(s) still count errors after {2} rewrite pass(es): {3}  ->  prefer another disk for a drive that the application will not read back'
$script:I18n[" ; pour le lecteur cible {0} : {1} piste(s) comptent des erreurs et ne sont pas réécrites : {2}  ->  préférez une autre disquette pour un lecteur que l'application ne relira pas"] = '; for the target drive {0}: {1} track(s) count errors and are not rewritten: {2}  ->  prefer another disk for a drive that the application will not read back'
$script:I18n['Écriture pour le lecteur cible {0} : aucune erreur comptée sur les pistes relues.'] = 'Write for the target drive {0}: no error counted on the tracks read back.'
$script:I18n['Écriture pour le lecteur cible {0} : aucune erreur comptée sur les pistes jugées ({1} non jugée(s)).'] = 'Write for the target drive {0}: no error counted on the tracks judged ({1} not judged).'
$script:I18n['{0}/{1} pistes saines, disquette déconseillée pour le lecteur cible'] = '{0}/{1} healthy tracks, disk not advised for the target drive'
# rc9 : mode expert, nettoyage du dossier temporaire
$script:I18n["Décoché : les pages « Délais » et « Commande libre » ne sont pas proposées.`nCoché : toutes les pages le sont."] = "Unchecked: the `"Delays`" and `"Free command`" pages are not offered.`nChecked: all pages are."
$script:I18n["Dossier temporaire : {0} dossier(s) d'archives extraites lors de séances précédentes supprimé(s)."] = 'Temporary folder: {0} folder(s) of archives extracted during previous sessions deleted.'
