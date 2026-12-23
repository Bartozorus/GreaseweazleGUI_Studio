# Comparateur de secteurs compile a la volee (boucle PowerShell trop lente sur 900 Ko)
$script:FastCompare = $false
try {
    Add-Type -TypeDefinition @'
public static class GwCompare {
    public static int[] DiffSectors(byte[] a, byte[] b, int sectorSize) {
        var list = new System.Collections.Generic.List<int>();
        int n = System.Math.Max(a.Length, b.Length);
        int sectors = (n + sectorSize - 1) / sectorSize;
        for (int sIdx = 0; sIdx < sectors; sIdx++) {
            int start = sIdx * sectorSize;
            int end = System.Math.Min(start + sectorSize, n);
            for (int i = start; i < end; i++) {
                if (i >= a.Length || i >= b.Length || a[i] != b[i]) { list.Add(sIdx); break; }
            }
        }
        return list.ToArray();
    }
    public static long DiffBytes(byte[] a, byte[] b) {
        long d = 0; int n = System.Math.Max(a.Length, b.Length);
        for (int i = 0; i < n; i++) { if (i >= a.Length || i >= b.Length || a[i] != b[i]) d++; }
        return d;
    }
}
'@ -ErrorAction Stop
    $script:FastCompare = $true
} catch { }

# Analyse de flux SCP compilee (onglet Alignement)
$script:ScpStatsOk = $false
try {
    Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
public class ScpRev {
    public double IndexMs; public int NFlux; public double Cell;
    public double Jitter; public double R3; public double R4;
    public int OutOfClass; public int Dropouts;
    public double Shift; public int ShiftN;   // decalage de pic residuel (ns, > 0 = sous-compense) et effectif minimal
    public double ShiftSE;                    // erreur-type du decalage (ns), d apres la dispersion dans les quatre contextes
    public double Gs = double.NaN;            // 12.13 rc2 : gain structurel de l asymetrie (contenu du tour), NaN si non mesure
    public int NSL, NSS, NLS, NLL;            // effectifs : 2T entre deux longs / deux courts, 3T entre deux courts / deux longs
    public int Blocks, Unstable, MaxRun;      // stabilite d un tour a l autre (premier tour) : blocs, blocs instables, plus longue suite
    public int RunPos = -1;                   // debut de cette suite, en pour mille du tour
    // 12.15 rc3 : ecart de tous les intervalles de 2, 3 et 4 cellules a leur longueur (AllDev) : moyenne quadratique et
    // valeur depassee par 1 intervalle sur 1 000 (ns), NaN si non mesures ; AllN : intervalles comptes
    public double AllRms = double.NaN, AllP999 = double.NaN; public int AllN;
    public string[] Finger; public int Rich;  // empreinte de la piste (reconnaissance de l original) et nombre de blocs riches
}
// 12.12 (vitesse) : une piste d un SCP analysee par ScpStats.AnalyzeFile : numero, tours decodes, tours analyses
public class ScpTrack { public int Tn; public List<int[]> Flux; public ScpRev[] Revs; }
// 12.12 finale (vitesse) : bilan d une piste relue de la mesure sur l image (ScpStats.ContentTracks) : champs de
// Get-ContentTrackStats (192) et tours analyses pour l asymetrie (Get-ContentTrackAsym, 276)
public class ContentTrack {
    public int NRev; public double Mfix; public long N; public long Z; public double ZFrac;
    public long[] Cells; public int[] Flux; public double T; public int It; public string[] T0Src; public ScpRev[] Revs;
}
// 12.15 rc2 (restauration en copie de flux) : point de fin d ecriture d une piste, rendu par ScpSplice.Plan. Positions en
// cellules MFM dans la suite des tours 0 a 2 mis bout a bout (Point, Sync), longueurs en cellules ; -1 : sans objet
public class SplicePlan {
    public int Tn;                      // numero de piste (cylindre x 2 + tete)
    public string State = "";           // VIDE, VIDE_NON_PROUVE, DONNEES, DONNEES_SYNCHRO, SANS_SYNCHRO, SANS_SYNCHRO_RICHE,
                                        // UN_TOUR, NON_INDEXE, HORS_DD_OU_VIDE, ILLISIBLE
    public string Choice = "";          // EXCES_PAS, LONGUEUR_BLOC, AUCUNE_ZONE_PROUVEE ; vide : aucune recherche de point
    public double Cell = double.NaN; public int NSync = -1; public double RuptIdx = double.NaN; public int IdxAfterSync = -1;
    public double Point = -1, Sync = -1, BeforeSync = -1, ZoneLen = -1, AdmLen = -1, Margin = -1;
    public double Excess = double.NaN, PtMs = double.NaN;
    public int Stable = -1;             // 1 : meme zone au tour suivant, 0 : zone differente (point refuse), -1 : non verifiable
    public int Trans = -1;              // rang, dans le tour 1, de l intervalle qui finit sur le point ; -1 : aucun
    public long PointNs;                // duree depuis l index du debut du tour 1 jusqu a cette transition (ns)
    public long Splice;                 // valeur du bloc WRSP (tics de la resolution du fichier) ; 0 : ecriture jusqu a l index
    public string Why = "";             // point choisi mais valeur 0 : HORS_TOUR (en-tete du tour 1 plus court que le
                                        // point), SANS_TRANSITION (garde : une synchro du tour 1 a toujours des transitions)
}
// 12.15 rc2 : comparaison d une copie a l original a travers l index (ScpStats.SpliceDiff). DataMiss : blocs differents
// hors zone vide, au mieux des paires de tours de la copie (> 0 : contenu decale ou different pres de l index)
public class SpliceCmp {
    public int DataMiss; public int DataX, DataY, TolX, TolY;   // paire retenue : blocs differents dans chaque sens, toleres
    public int Shift;                   // calage de la paire retenue (intervalles, copie moins original)
    public int Shifts, Anchors;         // calages distincts et blocs uniques retrouves (paire retenue)
    public int RefRev, Pairs;           // tour de l original (0 ou 1) et nombre de paires comparees
    public string Detail = "";          // toutes les paires : « dx/dy(vtx/ty,uN) »
}
public static class ScpStats {
    public static ScpRev Analyze(int[] flux, double indexNs) { return Analyze(flux, indexNs, 0); }
    // cellsPerRev > 0 : motif connu (calibration) -> cellule = duree du tour / nombre de cellules. La mediane des
    // intervalles de deux cellules derive sinon quand le decalage residuel est grand, et fait sortir des intervalles
    // de leur classe (simulation : jusqu a +37 ns sur le decalage mesure a 200 ns de precomp).
    public static ScpRev Analyze(int[] flux, double indexNs, int cellsPerRev) {
        var r = new ScpRev(); r.IndexMs = indexNs / 1e6; r.NFlux = flux.Length; r.Shift = double.NaN; r.ShiftN = 0; r.ShiftSE = double.NaN;
        // 1) estimation de la cellule : mediane des intervalles de 2 cellules.
        //    Fenetre large (3,0 - 5,0 us) valable pour 2 us (AmigaDOS) comme pour 1,89 us (long tracks).
        var c2raw = new List<double>();
        foreach (int f in flux) if (f > 3000 && f < 5000) c2raw.Add(f);
        if (c2raw.Count < 50) { r.Cell = double.NaN; r.Jitter = double.NaN; r.R3 = double.NaN; r.R4 = double.NaN; r.OutOfClass = flux.Length; r.Dropouts = 0; return r; }
        c2raw.Sort(); double cell = (cellsPerRev > 0 && indexNs > 0) ? indexNs / cellsPerRev : c2raw[c2raw.Count / 2] / 2.0;
        // 2) classement de chaque intervalle par son nombre de cellules (arrondi), relatif a la cellule mesuree.
        //    2, 3, 4 cellules = MFM standard ; 5 cellules = marqueur de format (long tracks, syncs speciaux) : pas une erreur.
        //    cls[i] : 2, 3, 4 (MFM), 5 (marqueur tolere), 0 (hors classe ou trou).
        var c2 = new List<double>(); var c3 = new List<double>(); var c4 = new List<double>();
        int n = flux.Length; int[] cls = new int[n];
        int ooc = 0, drop = 0;
        for (int i = 0; i < n; i++) {
            int f = flux[i]; cls[i] = 0;
            if (f >= 20000) { drop++; continue; }
            double q = f / cell; int k = (int)Math.Round(q);
            if (Math.Abs(q - k) > 0.35) { ooc++; continue; }        // trop loin d un multiple entier : erreur
            if (k == 2) { c2.Add(f); cls[i] = 2; } else if (k == 3) { c3.Add(f); cls[i] = 3; } else if (k == 4) { c4.Add(f); cls[i] = 4; }
            else if (k == 5) { cls[i] = 5; /* marqueur, tolere */ } else ooc++;
        }
        r.OutOfClass = ooc; r.Dropouts = drop;
        if (c2.Count < 50) { r.Cell = cell; r.Jitter = double.NaN; r.R3 = double.NaN; r.R4 = double.NaN; return r; }
        r.Cell = cell;
        double m2 = 0; foreach (double v in c2) m2 += v; m2 /= c2.Count;
        double sq = 0; foreach (double v in c2) sq += (v - m2) * (v - m2); r.Jitter = Math.Sqrt(sq / c2.Count);
        double m3 = 0; foreach (double v in c3) m3 += v; m3 = c3.Count > 0 ? m3 / c3.Count : double.NaN;
        double m4 = 0; foreach (double v in c4) m4 += v; m4 = c4.Count > 0 ? m4 / c4.Count : double.NaN;
        r.R3 = m3 / m2; r.R4 = m4 / m2;
        // 3) decalage de pic residuel (ce que corrige la precompensation) : a la lecture, une transition
        //    est repoussee par sa voisine la plus proche. Un 2T encadre par deux intervalles longs (3T/4T)
        //    est donc lu plus long qu un 2T encadre par deux 2T ; un 3T encadre par deux 2T est lu plus
        //    court qu un 3T encadre par deux longs. Shift = demi-somme des deux ecarts (ns) : > 0 sous-
        //    compense, < 0 sur-compense, 0 = reglage ideal. Lineaire en la precomp ecrite.
        //    Les quatre contextes doivent compter au moins 30 occurrences : un estimateur a un seul contexte est
        //    biaise (simulations : de -55 a +27 ns). Erreur-type = demi-racine de la somme des variances des moyennes.
        double sSL = 0, sSS = 0, sLS = 0, sLL = 0, qSL = 0, qSS = 0, qLS = 0, qLL = 0; int nSL = 0, nSS = 0, nLS = 0, nLL = 0;
        for (int i = 1; i < n - 1; i++) {
            int k = cls[i]; if (k != 2 && k != 3) continue;
            int a = cls[i - 1], b = cls[i + 1];
            if (a < 2 || a > 4 || b < 2 || b > 4) continue;
            bool aL = a >= 3, bL = b >= 3; double f = flux[i];
            if (k == 2) { if (aL && bL) { sSL += f; qSL += f * f; nSL++; } else if (!aL && !bL) { sSS += f; qSS += f * f; nSS++; } }
            else        { if (!aL && !bL) { sLS += f; qLS += f * f; nLS++; } else if (aL && bL) { sLL += f; qLL += f * f; nLL++; } }
        }
        r.NSL = nSL; r.NSS = nSS; r.NLS = nLS; r.NLL = nLL;
        r.ShiftN = Math.Min(Math.Min(nSL, nSS), Math.Min(nLS, nLL));
        if (r.ShiftN >= 30) {
            double mSL = sSL / nSL, mSS = sSS / nSS, mLS = sLS / nLS, mLL = sLL / nLL;
            r.Shift = ((mSL - mSS) - (mLS - mLL)) / 2;
            double v = Math.Max(0, qSL / nSL - mSL * mSL) / nSL + Math.Max(0, qSS / nSS - mSS * mSS) / nSS
                     + Math.Max(0, qLS / nLS - mLS * mLS) / nLS + Math.Max(0, qLL / nLL - mLL * mLL) / nLL;
            r.ShiftSE = Math.Sqrt(v) / 2;
        }
        // 12.13 rc2 : gain structurel de l asymetrie. gw ne deplace que les transitions entre un intervalle de 2 cellules
        //    et un intervalle plus long : la precompensation p allonge un 3T (un 4T) de p par voisin de 2 cellules et
        //    raccourcit un 2T de p par voisin long. Avec a3 (a4) le nombre moyen de voisins de 2 cellules d un 3T (4T)
        //    et b2 le nombre moyen de voisins longs d un 2T, l asymetrie (R3 - 1,5) + (R4 - 2) varie de
        //    Gs x p / cellule, Gs = (a3 + a4 + 3,5 x b2) / 2 : 2,75 sur des donnees aleatoires (a3 = a4 = b2 = 1),
        //    0,5 a 0,9 sur une piste AmigaDOS vide (suite de 2T, marques de secteur). Intervalles aux deux voisins
        //    classes seulement ; GsMinN intervalles de 3 et de 4 cellules au moins, sinon NaN (asymetrie non fiable).
        int g2 = 0, g3 = 0, g4 = 0, h2 = 0, h3 = 0, h4 = 0;
        for (int i = 1; i < n - 1; i++) {
            int k = cls[i]; if (k < 2 || k > 4) continue;
            int a = cls[i - 1], b = cls[i + 1]; if (a == 0 || b == 0) continue;
            if (k == 2) { g2++; if (a >= 3) h2++; if (b >= 3) h2++; }
            else if (k == 3) { g3++; if (a == 2) h3++; if (b == 2) h3++; }
            else { g4++; if (a == 2) h4++; if (b == 2) h4++; }
        }
        if (g2 >= 50 && g3 >= GsMinN && g4 >= GsMinN) r.Gs = ((double)h3 / g3 + (double)h4 / g4 + 3.5 * h2 / g2) / 2;
        if (cellsPerRev <= 0) AllDev(flux, cell, r);
        return r;
    }
    public const int GsMinN = 30;
    // 12.15 rc3 : ecart de tous les intervalles a leur longueur, a cote du jitter, qui ne regarde que la dispersion des
    // intervalles de 2 cellules autour de leur moyenne. Affichage et export seulement : aucun jugement ne le lit.
    // Cellule c : celle de Analyze (mediane des 2T), affinee trois fois par c = somme des durees / somme des cellules sur
    // les intervalles de 2 a 4 cellules a 0,35 cellule au plus d un entier (r.Cell ne change pas). Intervalles comptes :
    // 2, 3 ou 4 cellules a AllMaxOff au plus, dont les deux voisins ont 2 a 5 cellules a AllMaxOff au plus ; ni les deux
    // premiers ni les deux derniers du tour (index). Ecart y = duree - k x c ; AllRms = racine(somme des y² / AllN) ;
    // AllP999 : valeur de rang [0,999 x AllN] (depuis 0) des |y| tries. Moins de AllMinN intervalles comptes, ou moins de
    // la moitie du tour (haute densite, bruit) : non mesure
    public const double AllMaxOff = 0.4; public const int AllMinN = 1000;
    static void AllDev(int[] flux, double cell, ScpRev r) {
        int n = flux.Length; double c = cell;
        for (int t = 0; t < 3; t++) {
            double sf = 0; long sk = 0;
            foreach (int f in flux) {
                double q = f / c; if (q < 1.5 || q > 4.5) continue;
                int k = (int)Math.Round(q); if (k < 2 || k > 4 || Math.Abs(q - k) > 0.35) continue;
                sf += f; sk += k;
            }
            if (sk == 0) return;
            c = sf / sk;
        }
        int[] ks = new int[n];
        for (int i = 0; i < n; i++) {
            double q = flux[i] / c; if (q < 1.5 || q > 5.5) continue;
            int k = (int)Math.Round(q); if (k >= 2 && k <= 5 && Math.Abs(q - k) <= AllMaxOff) ks[i] = k;
        }
        var d = new double[n]; int m = 0; double s = 0;
        for (int i = 2; i < n - 2; i++) {
            int k = ks[i]; if (k < 2 || k > 4 || ks[i - 1] == 0 || ks[i + 1] == 0) continue;
            double y = flux[i] - k * c; s += y * y; d[m++] = Math.Abs(y);
        }
        r.AllN = m;
        if (m < AllMinN || 2L * m < n) return;
        Array.Sort(d, 0, m);
        r.AllRms = Math.Sqrt(s / m); r.AllP999 = d[(int)(999L * m / 1000)];
    }
    // --- Pistes non reproductibles et empreinte -------------------------------------------------------------------
    // Classes des intervalles d un tour : '2' a '5' (nombre de cellules), 'x' hors classe ou trou.
    public static string Classes(int[] flux, double cell) {
        var sb = new System.Text.StringBuilder(flux.Length);
        foreach (int f in flux) {
            if (f >= 20000 || cell <= 0) { sb.Append('x'); continue; }
            double q = f / cell; int k = (int)Math.Round(q);
            sb.Append((Math.Abs(q - k) > 0.35 || k < 2 || k > 5) ? 'x' : (char)('0' + k));
        }
        return sb.ToString();
    }
    // Bloc « riche » : aucune classe au-dessus de maxShare du bloc, aucun intervalle hors classe (pas un gap ni un sync)
    static bool Rich(string s, int start, int len, double maxShare) {
        int[] c = new int[128]; int mx = 0;
        for (int i = start; i < start + len; i++) { int k = s[i] & 127; c[k]++; if (c[k] > mx) mx = c[k]; }
        return c['x'] == 0 && mx <= maxShare * len;
    }
    // Stabilite d une piste d un tour a l autre : le premier tour est decoupe en blocs de 64 intervalles, chacun cherche
    // dans les autres tours pres de sa position attendue (decalage suivi, fenetre de +/- 600 intervalles). Un bloc
    // introuvable dans un autre tour est instable. Premier et dernier blocs ignores (bord du tour, index). Une suite de
    // plusieurs blocs instables = bits faibles (protection) ou defaut localise ; un bloc isole = raccord d ecriture.
    // Renvoie { blocs, blocs instables, plus longue suite instable, debut de cette suite en pour mille }.
    public static int[] Instability(List<int[]> revs, double cell) {
        // Deux tours de reference (0 puis 1) : une erreur de lecture du tour de reference rendrait le bloc introuvable
        // partout ailleurs ; on garde le resultat le moins instable. Avec deux tours, une erreur isolee n est pas
        // distinguable d un bit faible.
        var res = new int[] { 0, 0, 0, -1 };
        if (revs == null || revs.Count < 2 || double.IsNaN(cell) || cell <= 0) return res;
        var cls = new List<string>(); foreach (var r in revs) cls.Add(Classes(r, cell));
        int[] a0 = InstabilityRef(cls, 0);
        if (cls.Count < 3) return a0;
        int[] a1 = InstabilityRef(cls, 1);
        return (a1[2] < a0[2] || (a1[2] == a0[2] && a1[1] < a0[1])) ? a1 : a0;
    }
    // Tour de reference decoupe en blocs de 32 intervalles, chacun cherche dans les autres tours pres de sa position
    // attendue (decalage suivi, fenetre de +/- 600 intervalles). Un bloc est instable s il manque dans au moins deux
    // autres tours (une erreur aleatoire ne touche qu un tour ; des bits faibles changent a chaque tour). Premier et
    // dernier blocs ignores (bord du tour, index). Une suite de blocs instables = bits faibles ou defaut localise ; un
    // raccord d ecriture est un defaut physique fixe, relu pareil a chaque tour.
    static int[] InstabilityRef(List<string> cls, int refIdx) {
        const int L = 32, W = 600;
        var res = new int[] { 0, 0, 0, -1 };
        string a = cls[refIdx];
        int nb = a.Length / L; if (nb < 8) return res;
        int[] miss = new int[nb];
        for (int r = 0; r < cls.Count; r++) {
            if (r == refIdx) continue;
            string b = cls[r]; int off = 0;
            for (int i = 1; i < nb - 1; i++) {
                int exp = i * L + off;
                // bloc a sa place attendue : cas le plus frequent, sans recherche
                if (exp >= 0 && exp + L <= b.Length && string.CompareOrdinal(a, i * L, b, exp, L) == 0) continue;
                string blk = a.Substring(i * L, L);
                int s = Math.Max(0, exp - W), e = Math.Min(b.Length, exp + L + W);
                if (e - s < L) { miss[i]++; continue; }
                if (!Rich(a, i * L, L, 0.8)) {
                    if (b.IndexOf(blk, s, e - s, StringComparison.Ordinal) < 0) miss[i]++;
                    continue;
                }
                int best = -1, bestD = int.MaxValue, p = s;
                while (p <= e - L) {
                    int q = b.IndexOf(blk, p, e - p, StringComparison.Ordinal);
                    if (q < 0) break;
                    int d = Math.Abs(q - exp); if (d < bestD) { bestD = d; best = q; }
                    p = q + 1;
                }
                if (best >= 0) off = best - i * L; else miss[i]++;
            }
        }
        int need = Math.Min(2, cls.Count - 1);
        int nbad = 0, run = 0, top = 0, topStart = -1, start = 0;
        for (int i = 0; i < nb; i++) {
            if (miss[i] >= need) { nbad++; if (run == 0) start = i; run++; if (run > top) { top = run; topStart = start; } }
            else run = 0;
        }
        res[0] = nb; res[1] = nbad; res[2] = top; res[3] = topStart < 0 ? -1 : (int)(1000L * topStart / nb);
        return res;
    }
    // Blocs riches presents une seule fois dans le tour : exclut les remplissages periodiques (E5E5 Atari, 4E...) et
    // les en-tetes communs a toute disquette du meme format
    static List<int> Qualified(string a) {
        const int L = 64; var q = new List<int>(); int nb = a.Length / L;
        for (int i = 1; i < nb - 1; i++) {
            if (!Rich(a, i * L, L, 0.6)) continue;
            string blk = a.Substring(i * L, L);
            if (a.IndexOf(blk, StringComparison.Ordinal) != a.LastIndexOf(blk, StringComparison.Ordinal)) continue;
            q.Add(i);
        }
        return q;
    }
    // Empreinte d une piste : jusqu a n blocs qualifies de 64 intervalles du premier tour, repartis sur la piste ;
    // aucune si la piste a moins de 24 blocs qualifies (piste vide ou formatee sans donnees propres : E5E5, 4E...)
    public static string[] Fingerprint(int[] flux, double cell, int n) {
        var outp = new List<string>();
        if (flux == null || double.IsNaN(cell) || cell <= 0) return outp.ToArray();
        string a = Classes(flux, cell); var q = Qualified(a);
        if (q.Count < 24) return outp.ToArray();
        int k = Math.Min(n, q.Count);
        for (int j = 0; j < k; j++) { int i = q[(int)((long)j * q.Count / k)]; outp.Add(a.Substring(i * 64, 64)); }
        return outp.ToArray();
    }
    public static int RichCount(int[] flux, double cell) {
        if (flux == null || double.IsNaN(cell) || cell <= 0) return 0;
        return Qualified(Classes(flux, cell)).Count;
    }
    // Nombre de blocs de l empreinte retrouves dans les tours d une autre lecture. Chaque tour est classe avec la cellule
    // de l original ET avec sa propre cellule : un lecteur de destination d une autre vitesse decale toutes les classes.
    public static int Match(List<int[]> revs, double cell, string[] fp) {
        if (revs == null || fp == null || fp.Length == 0) return 0;
        var sb = new System.Text.StringBuilder();
        foreach (var r in revs) {
            if (r == null) continue;
            if (!double.IsNaN(cell) && cell > 0) { sb.Append(Classes(r, cell)); sb.Append('|'); }
            double c = Analyze(r, 0).Cell;
            if (!double.IsNaN(c) && c > 0) { sb.Append(Classes(r, c)); sb.Append('|'); }
        }
        string s = sb.ToString(); int n = 0;
        foreach (var f in fp) if (s.IndexOf(f, StringComparison.Ordinal) >= 0) n++;
        return n;
    }
    public static int[] Decode(byte[] data, int offset, int count, int resNs) {
        var outp = new List<int>(count); long carry = 0;
        for (int i = 0; i < count; i++) {
            int v = (data[offset + 2 * i] << 8) | data[offset + 2 * i + 1];
            if (v == 0) { carry += 65536; continue; }
            outp.Add((int)((v + carry) * resNs)); carry = 0;
        }
        return outp.ToArray();
    }
    // --- 12.12 (vitesse) : toutes les pistes d un SCP, en parallele ------------------------------------------------------
    // Memes appels que la boucle de Read-ScpFile (190) jusqu a la 12.11, piste par piste : Decode et Analyze de chaque
    // tour puis, hors calibration (cellsPerRev <= 0) et en double densite (cellule du premier tour de 1 700 a 2 300 ns),
    // Instability et, sur demande, Fingerprint et RichCount. Une piste par tache, sans etat partage : resultats
    // identiques a la boucle, rendus dans l ordre des emplacements de la table des pistes. L erreur d une piste (fichier
    // tronque) ressort telle quelle, et non enveloppee par la bibliotheque de taches
    public static ScpTrack[] AnalyzeFile(byte[] d, int cellsPerRev, bool finger) {
        int revs = d[5]; int res = (d[11] + 1) * 25;
        var slots = new List<int>();
        for (int t = 0; t < 168; t++) { if (BitConverter.ToUInt32(d, 16 + 4 * t) != 0) slots.Add(t); }
        var outp = new ScpTrack[slots.Count];
        try {
            System.Threading.Tasks.Parallel.For(0, slots.Count, i => {
                long o = BitConverter.ToUInt32(d, 16 + 4 * slots[i]);
                var tk = new ScpTrack(); tk.Tn = d[o + 3]; tk.Flux = new List<int[]>(revs); tk.Revs = new ScpRev[revs];
                for (int r = 0; r < revs; r++) {
                    uint idx = BitConverter.ToUInt32(d, checked((int)(o + 4 + 12 * r)));
                    uint ln = BitConverter.ToUInt32(d, checked((int)(o + 8 + 12 * r)));
                    uint doff = BitConverter.ToUInt32(d, checked((int)(o + 12 + 12 * r)));
                    int[] flux = Decode(d, checked((int)(o + doff)), checked((int)ln), res);
                    tk.Flux.Add(flux);
                    tk.Revs[r] = Analyze(flux, (double)idx * res, cellsPerRev);
                }
                if (cellsPerRev <= 0 && revs > 0 && !double.IsNaN(tk.Revs[0].Cell) && tk.Revs[0].Cell >= 1700 && tk.Revs[0].Cell <= 2300) {
                    int[] ins = Instability(tk.Flux, tk.Revs[0].Cell);
                    tk.Revs[0].Blocks = ins[0]; tk.Revs[0].Unstable = ins[1]; tk.Revs[0].MaxRun = ins[2]; tk.Revs[0].RunPos = ins[3];
                    if (finger) { tk.Revs[0].Finger = Fingerprint(tk.Flux[0], tk.Revs[0].Cell, 8); tk.Revs[0].Rich = RichCount(tk.Flux[0], tk.Revs[0].Cell); }
                }
                outp[i] = tk;
            });
        } catch (AggregateException ae) { throw ae.Flatten().InnerExceptions[0]; }
        return outp;
    }
    // --- 12.12 finale (vitesse) : marge fixe des pistes de la mesure sur l image, compilee -----------------------------
    // Memes calculs, dans le meme ordre et en doubles, que Get-SortedCountLe / Get-SortedCountLt, Get-FluxRevPrep,
    // Get-FluxMarginCount, Get-FluxMarginQ et Get-ContentTrackStats (192), qui restent la reference (sans type compile, et
    // dans les tests) ; Analyze de chaque tour comme Get-ContentTrackAsym (276). Une piste par tache, sans etat partage :
    // resultats rendus dans l ordre des pistes demandees
    class FluxPrep { public int[] S; public int N; public double T; public double T0; public string T0Src; public long Cells; public long Z; public int Lt15; public int Lt45; }
    static int CountLe(int[] s, double y, int res) {
        double key = Math.Floor(y / res) * res + 1;
        if (key >= int.MaxValue) return s.Length;
        if (key <= 0) return 0;
        int r = Array.BinarySearch(s, (int)key);
        return -r - 1;
    }
    static int CountLt(int[] s, double y, int res) {
        double key = Math.Ceiling(y / res) * res - 1;
        if (key >= int.MaxValue) return s.Length;
        if (key < 0) return 0;
        int r = Array.BinarySearch(s, (int)key);
        return -r - 1;
    }
    static FluxPrep Prep(int[] flux, double durNs, int res, int ncell0) {
        if (flux == null || flux.Length < 3 || durNs <= 0 || ncell0 <= 0) return null;
        int[] s = (int[])flux.Clone(); Array.Sort(s);
        int n = s.Length;
        double t0 = durNs / ncell0; string src = "duree";
        int a = CountLe(s, 3000.0, res); int b = CountLt(s, 5000.0, res);
        if (b - a >= 50) {
            double med = (double)s[a + (int)Math.Floor((b - a) / 2.0)] / 2.0;
            if (Math.Abs(t0 / med - 1.0) > 0.05) { t0 = med; src = "mediane"; }
        }
        long cells = 0;
        int lo = CountLt(s, 0.5 * t0, res);
        int g = 0;
        while (lo < n && g < 4096) {
            double k = Math.Floor(s[lo] / t0 + 0.5);
            int hi = CountLt(s, (k + 0.5) * t0, res);
            cells += (long)k * (hi - lo); lo = hi; g++;
        }
        if (lo < n || cells <= 0) return null;
        double T = durNs / cells;
        int lt15 = CountLt(s, 1.5 * T, res); int lt45 = CountLt(s, 4.5 * T, res);
        var p = new FluxPrep(); p.S = s; p.N = n; p.T = T; p.T0 = t0; p.T0Src = src; p.Cells = cells; p.Z = (long)(lt15 + (n - lt45)); p.Lt15 = lt15; p.Lt45 = lt45;
        return p;
    }
    static long MarginCount(FluxPrep r, double m, int res) {
        int[] s = r.S; double T = r.T;
        long c = r.Z;
        c += CountLe(s, 1.5 * T + m, res) - r.Lt15;
        c += r.Lt45 - CountLt(s, 4.5 * T - m, res);
        c += CountLe(s, 2.5 * T + m, res) - CountLt(s, 2.5 * T - m, res);
        c += CountLe(s, 3.5 * T + m, res) - CountLt(s, 3.5 * T - m, res);
        return c;
    }
    static ContentTrack ContentOne(int[][] revs, double[] durs, int res, int ncell0) {
        var o = new ContentTrack(); var preps = new List<FluxPrep>(); var an = new List<ScpRev>();
        if (revs != null) {
            for (int j = 0; j < revs.Length; j++) {
                if (revs[j] == null) continue;
                FluxPrep p = Prep(revs[j], durs[j], res, ncell0);
                if (p != null) preps.Add(p);
                an.Add(Analyze(revs[j], durs[j]));
            }
        }
        o.Revs = an.ToArray();
        if (preps.Count == 0) {
            o.NRev = 0; o.Mfix = double.NaN; o.N = 0; o.Z = 0; o.ZFrac = double.NaN; o.Cells = new long[0]; o.Flux = new int[0]; o.T = double.NaN; o.It = 0; o.T0Src = new string[0];
            return o;
        }
        // Get-FluxMarginQ : quantile 1e-3, rang exact, dichotomie a 1e-6 ns, 50 iterations au plus
        long n = 0, z = 0; double tMax = 0.0;
        foreach (FluxPrep r in preps) { n += r.N; z += r.Z; if (r.T > tMax) tMax = r.T; }
        long kq = (long)Math.Floor(1e-3 * n);
        long c0 = 0; foreach (FluxPrep r in preps) c0 += MarginCount(r, 0.0, res);
        double mfix; int it = 0;
        if (c0 >= kq + 1) { mfix = 0.0; }
        else {
            double lo = 0.0, hi = 0.5 * tMax;
            while ((hi - lo) > 1e-6 && it < 50) {
                double mid = (lo + hi) / 2; long c = 0;
                foreach (FluxPrep r in preps) c += MarginCount(r, mid, res);
                if (c >= kq + 1) hi = mid; else lo = mid;
                it++;
            }
            mfix = hi;
        }
        double sumT = 0.0; foreach (FluxPrep p in preps) sumT += p.T;
        o.NRev = preps.Count; o.Mfix = mfix; o.N = n; o.Z = z; o.ZFrac = (double)z / (double)n; o.It = it;
        o.Cells = new long[preps.Count]; o.Flux = new int[preps.Count]; o.T0Src = new string[preps.Count];
        for (int i = 0; i < preps.Count; i++) { o.Cells[i] = preps[i].Cells; o.Flux[i] = preps[i].N; o.T0Src[i] = preps[i].T0Src; }
        o.T = sumT / preps.Count;
        return o;
    }
    public static ContentTrack[] ContentTracks(int[][][] tracks, double[][] durs, int res, int ncell0) {
        var outp = new ContentTrack[tracks.Length];
        try {
            System.Threading.Tasks.Parallel.For(0, tracks.Length, i => { outp[i] = ContentOne(tracks[i], durs[i], res, ncell0); });
        } catch (AggregateException ae) { throw ae.Flatten().InnerExceptions[0]; }
        return outp;
    }
    // 12.14 (assistant d alignement, 196) : en-tetes de secteurs d un tour, pour savoir quel cylindre est sous la tete.
    // flux : intervalles d un tour en ns ; cellNs <= 0 : cellule estimee du flux (IdCell). Chaque intervalle est arrondi
    // a 2, 3 ou 4 cellules (hors plage : resynchronisation) ; recherche de deux synchros 0x4489. AmigaDOS (genre 1) : mot
    // long « info » en bits impairs puis pairs (octet de format 0xFF, piste = cylindre x 2 + tete, secteur, secteurs
    // avant l intervalle). IBM MFM (genre 2) : troisieme synchro, marque FE, cylindre, tete, secteur, taille. Aucune
    // somme de controle : bornes de chaque champ. Retour : quadruplets a plat [genre, cylindre, tete, secteur]
    public static int[] SectorIds(int[] flux, double cellNs) {
        var ids = new List<int>();
        if (flux == null || flux.Length < 64) return ids.ToArray();
        double cell = cellNs;
        if (!(cell > 0)) cell = IdCell(flux);
        if (double.IsNaN(cell) || double.IsInfinity(cell) || cell < 300) return ids.ToArray();
        // Suite des cellules MFM : 0, 1, ou 2 = rupture (intervalle hors plage)
        var bits = new List<byte>(flux.Length * 3);
        for (int i = 0; i < flux.Length; i++) {
            int k = (int)Math.Floor(flux[i] / cell + 0.5);
            if (k < 2 || k > 4) { bits.Add(2); continue; }
            for (int j = 1; j < k; j++) bits.Add(0);
            bits.Add(1);
        }
        int n = bits.Count, p = 0, valid = 0; uint reg = 0;
        while (p < n) {
            byte b = bits[p]; p++;
            if (b > 1) { reg = 0; valid = 0; continue; }
            reg = (reg << 1) | (uint)b; if (valid < 32) valid++;
            if (valid < 32 || reg != 0x44894489u) continue;
            if (IdWord(bits, p, 16) == 0x4489) {
                if (IdWord(bits, p + 16, 16) == 0x5554) {
                    int c = IdByte(IdWord(bits, p + 32, 16)), h = IdByte(IdWord(bits, p + 48, 16));
                    int r = IdByte(IdWord(bits, p + 64, 16)), sz = IdByte(IdWord(bits, p + 80, 16));
                    if (c >= 0 && c <= 85 && h >= 0 && h <= 1 && r >= 0 && r <= 40 && sz >= 0 && sz <= 6) {
                        ids.Add(2); ids.Add(c); ids.Add(h); ids.Add(r); p += 80;
                    }
                }
                // Troisieme synchro passee, registre vide : pas de lecture AmigaDOS a cheval sur elle
                p += 16; reg = 0; valid = 0; continue;
            }
            long odd = IdWord(bits, p, 32), even = IdWord(bits, p + 32, 32);
            if (odd < 0 || even < 0) continue;
            long info = ((odd & 0x55555555L) << 1) | (even & 0x55555555L);
            int fmt = (int)((info >> 24) & 0xFF), trk = (int)((info >> 16) & 0xFF);
            int sec = (int)((info >> 8) & 0xFF), gap = (int)(info & 0xFF);
            if (fmt == 0xFF && trk <= 167 && sec <= 21 && gap >= 1 && gap <= 22) {
                ids.Add(1); ids.Add(trk / 2); ids.Add(trk % 2); ids.Add(sec);
                p += 64; reg = 0; valid = 0;
            }
        }
        return ids.ToArray();
    }
    // Mot de « count » cellules a partir de p ; -1 : fin du tour ou rupture dans le mot
    static long IdWord(List<byte> bits, int p, int count) {
        if (p < 0 || p + count > bits.Count) return -1;
        long w = 0;
        for (int i = 0; i < count; i++) { byte b = bits[p + i]; if (b > 1) return -1; w = (w << 1) | (long)b; }
        return w;
    }
    // Octet de donnees d un mot MFM de 16 cellules (bits de donnees aux rangs pairs) ; -1 : mot absent
    static int IdByte(long w) {
        if (w < 0) return -1;
        int v = 0;
        for (int i = 7; i >= 0; i--) v = (v << 1) | (int)((w >> (2 * i)) & 1);
        return v;
    }
    // Cellule estimee d un tour (double et haute densite) : intervalle le plus frequent (histogramme a pas de 50 ns,
    // lisse sur 3 pas), pris pour 2, 3 puis 4 cellules ; hypothese gardee : celle qui range le plus d intervalles a
    // +/- 0,2 cellule de 2, 3 ou 4 cellules (a egalite, la premiere : intervalle court dominant = 2 cellules), puis
    // moyenne des intervalles ranges. NaN : moins de 64 intervalles, ou moins de la moitie ranges
    static double IdCell(int[] flux) {
        const int NB = 400; const double STEP = 50.0;
        var h = new int[NB]; int tot = 0;
        for (int i = 0; i < flux.Length; i++) {
            if (flux[i] <= 0) continue;
            int b = (int)(flux[i] / STEP);
            if (b < NB) { h[b]++; tot++; }
        }
        if (tot < 64) return double.NaN;
        int best = -1; long bestV = 0;
        for (int i = 1; i < NB - 1; i++) {
            long v = (long)h[i - 1] + h[i] + h[i + 1];
            if (v > bestV) { bestV = v; best = i; }
        }
        if (best < 0) return double.NaN;
        double pk = ((best - 0.5) * h[best - 1] + (best + 0.5) * h[best] + (best + 1.5) * h[best + 1]) * STEP / bestV;
        double cellBest = double.NaN, fracBest = 0.0;
        for (int k = 2; k <= 4; k++) {
            double c = pk / k;
            if (c < 300) continue;
            int ok = 0; double sf = 0, sk = 0;
            for (int i = 0; i < flux.Length; i++) {
                double r = flux[i] / c; int q = (int)Math.Floor(r + 0.5);
                if (q < 2 || q > 4 || Math.Abs(r - q) > 0.2) continue;
                ok++; sf += flux[i]; sk += q;
            }
            double frac = (double)ok / flux.Length;
            if (sk > 0 && frac > fracBest + 0.01) { fracBest = frac; cellBest = sf / sk; }
        }
        if (fracBest < 0.5) return double.NaN;
        return cellBest;
    }
    // --- 12.15 rc2 (restauration en copie de flux) : copie comparee a l original a travers l index ----------------------
    // Fenetre qui enjambe l index : fin du tour r et debut du tour r+1 en flux continu, winNs de chaque cote pour
    // l original, winNs + 3 ms pour la copie. Calage sur le contenu : blocs de 32 intervalles riches et uniques de
    // l original, retrouves une seule fois dans la copie, decalage le plus frequent. Puis blocs de 32 dans les deux sens
    // (recherche a +/- 600 intervalles, decalage suivi, comme InstabilityRef). Bloc tolere : dans une zone vide de
    // l original (meme regle que ScpSplice.Plan), ou different seulement la ou l original a un intervalle hors classe ou
    // de 5 cellules, a +/- 80 intervalles (raccord recopie). Reference : tours 0 et 1 de l original, le meilleur ; piste
    // differente si chaque paire de tours de la copie garde un bloc different. cell, cellOrig <= 0 : mediane des
    // intervalles de 3 000 a 5 000 ns du tour 0 de la copie (de l original ; a defaut, cell). null : non comparable
    // (moins de 2 tours, hors double densite, aucune paire calee sur minAnchors blocs uniques au moins).
    // Limite connue : un glissement dans une zone vide (zeros, remplissage) ne se voit pas.
    public static SpliceCmp SpliceDiff(List<int[]> orig, List<int[]> copy, double cell, double cellOrig, double winNs, int minAnchors) {
        if (orig == null || copy == null || orig.Count < 2 || copy.Count < 2 || !(winNs > 0)) return null;
        foreach (int[] a in orig) if (a == null) return null;
        foreach (int[] a in copy) if (a == null) return null;
        if (!(cell > 0)) cell = ScpSplice.MedianCell(copy[0], 100);
        if (double.IsNaN(cell) || cell < 1700 || cell > 2300) return null;
        if (!(cellOrig > 0)) { cellOrig = ScpSplice.MedianCell(orig[0], 100); if (double.IsNaN(cellOrig)) cellOrig = cell; }
        if (minAnchors < 1) minAnchors = 1;
        SpliceCmp best = null;
        for (int rr = 0; rr < Math.Min(2, orig.Count - 1); rr++) {
            SpliceCmp v = SplicePart(orig, copy, rr, cell, cellOrig, winNs, minAnchors);
            if (v != null && (best == null || v.DataMiss < best.DataMiss)) best = v;
        }
        return best;
    }
    class InstPair { public int Nb; public List<int> Miss = new List<int>(); public List<int[]> Offs = new List<int[]>(); }
    static SpliceCmp SplicePart(List<int[]> orv, List<int[]> crv, int rr, double cell, double cellO, double xns, int minAnchors) {
        const int L = 32, M = 700;
        int[] so = Straddle(orv, rr, xns);
        string co = Classes(so, cell);
        var pos = new List<int>();
        string bo = ScpSplice.Bits(new List<int[]> { so }, 1, cellO, new List<int>(), pos);
        var sy = ScpSplice.Syncs(bo);
        var rm = ScpSplice.Merge(ScpSplice.Periodic(bo, 64), 128, 160, sy);
        var ub = new List<int>();
        for (int k = 1; k < co.Length / L - 1; k++) {
            if (Rich(co, k * L, L, 0.8) && CountNo(co, co.Substring(k * L, L)) == 1) ub.Add(k * L);
        }
        SpliceCmp res = null; var det = new System.Text.StringBuilder(); int pairs = 0;
        for (int r = 0; r < crv.Count - 1; r++) {
            int[] sc = Straddle(crv, r, xns + 3e6);
            string cc = Classes(sc, cell);
            var keys = new List<int>(); var cnt = new Dictionary<int, int>(); int anchors = 0;
            foreach (int p0 in ub) {
                string blk = co.Substring(p0, L);
                int q = cc.IndexOf(blk, StringComparison.Ordinal);
                if (q < 0 || CountNo(cc, blk) != 1) continue;
                int s = q - p0;
                if (!cnt.ContainsKey(s)) { cnt[s] = 0; keys.Add(s); }
                cnt[s]++; anchors++;
            }
            if (keys.Count == 0 || anchors < minAnchors) continue;
            int shift = keys[0];
            foreach (int s in keys) if (cnt[s] > cnt[shift]) shift = s;
            // copie gardee M intervalles avant le point de calage (glissement en amont)
            string cc2;
            if (shift - M >= 0) cc2 = Slice(cc, shift - M, shift + co.Length + M);
            else cc2 = new string('?', M - shift) + Slice(cc, 0, co.Length + M + shift);
            InstPair x = InstRefPair(co, cc2, M);
            InstPair y = InstRefPair(Slice(cc2, M, M + co.Length), co, 0);
            if (x == null || y == null) continue;
            int dx = 0, tx = 0, dy = 0, ty = 0;
            foreach (int k in x.Miss) { if (SpliceTol(co, cc2, pos, rm, k, NearOff(x, k, M), M)) tx++; else dx++; }
            foreach (int k in y.Miss) { if (SpliceTol(co, cc2, pos, rm, k, NearOff(x, k, M), M)) ty++; else dy++; }
            pairs++;
            if (det.Length > 0) det.Append(' ');
            det.Append(dx).Append('/').Append(dy).Append("(v").Append(tx).Append('/').Append(ty).Append(",u").Append(keys.Count).Append(')');
            int miss = Math.Max(dx, dy);
            if (res == null || miss < res.DataMiss) {
                res = new SpliceCmp(); res.DataMiss = miss; res.DataX = dx; res.DataY = dy; res.TolX = tx; res.TolY = ty;
                res.Shift = shift; res.Shifts = keys.Count; res.Anchors = anchors; res.RefRev = rr;
            }
        }
        if (res != null) { res.Pairs = pairs; res.Detail = det.ToString(); }
        return res;
    }
    // Fin du tour r (xns au moins) puis debut du tour r+1 (xns au moins) : flux continu a travers l index
    static int[] Straddle(List<int[]> revs, int r, double xns) {
        int[] a = revs[r], b = revs[r + 1];
        double t = 0; int i = a.Length;
        while (i > 0 && t < xns) { i--; t += a[i]; }
        t = 0; int j = 0;
        while (j < b.Length && t < xns) { t += b[j]; j++; }
        var o = new int[a.Length - i + j];
        Array.Copy(a, i, o, 0, a.Length - i); Array.Copy(b, 0, o, a.Length - i, j);
        return o;
    }
    // Sous-chaine bornee comme une tranche [a:b] (bornes ramenees a la chaine, vide si a >= b)
    static string Slice(string s, int a, int b) {
        if (a < 0) a = 0; if (b > s.Length) b = s.Length;
        return a >= b ? "" : s.Substring(a, b - a);
    }
    // Occurrences sans chevauchement de sub dans s, comptees jusqu a 2
    static int CountNo(string s, string sub) {
        int n = 0, p = s.IndexOf(sub, StringComparison.Ordinal);
        while (p >= 0 && n < 2) { n++; p = (p + sub.Length <= s.Length) ? s.IndexOf(sub, p + sub.Length, StringComparison.Ordinal) : -1; }
        return n;
    }
    // Blocs de 32 de a introuvables dans b pres de leur place (+/- 600 intervalles, decalage suivi depuis off0), premier et
    // dernier ignores ; null : moins de 8 blocs
    static InstPair InstRefPair(string a, string b, int off0) {
        const int L = 32, W = 600;
        int nb = a.Length / L; if (nb < 8) return null;
        var r = new InstPair(); r.Nb = nb; int off = off0;
        for (int i = 1; i < nb - 1; i++) {
            int exp = i * L + off;
            if (exp >= 0 && exp + L <= b.Length && string.CompareOrdinal(a, i * L, b, exp, L) == 0) { r.Offs.Add(new int[] { i, off }); continue; }
            string blk = a.Substring(i * L, L);
            int s = Math.Max(0, exp - W), e = Math.Min(b.Length, exp + L + W);
            if (e - s < L) { r.Miss.Add(i); continue; }
            if (!Rich(a, i * L, L, 0.8)) {
                if (b.IndexOf(blk, s, e - s, StringComparison.Ordinal) < 0) r.Miss.Add(i);
                continue;
            }
            int best = -1, bestD = int.MaxValue, p = s;
            while (p <= e - L) {
                int q = b.IndexOf(blk, p, e - p, StringComparison.Ordinal);
                if (q < 0) break;
                int dd = Math.Abs(q - exp); if (dd < bestD) { bestD = dd; best = q; }
                p = q + 1;
            }
            if (best >= 0) { off = best - i * L; r.Offs.Add(new int[] { i, off }); } else r.Miss.Add(i);
        }
        return r;
    }
    // Decalage suivi juste avant le bloc k (dernier bloc retrouve de rang inferieur), relatif a la copie gardee
    static int NearOff(InstPair x, int k, int m) {
        int o = 0; bool found = false;
        foreach (int[] e in x.Offs) { if (e[0] < k) { o = e[1]; found = true; } }
        return found ? o - m : 0;
    }
    // Bloc k tolere : dans une zone vide de l original, ou egal a un bloc de la copie a +/- 80 intervalles du decalage
    // suivi, aux intervalles hors classe ('x') ou de 5 cellules de l original pres
    static bool SpliceTol(string co, string cc2, List<int> pos, List<int[]> rm, int k, int ia, int m) {
        const int L = 32;
        if (k * L < pos.Count) {
            int a = pos[k * L], z = pos[Math.Min(pos.Count - 1, k * L + L - 1)];
            foreach (int[] r in rm) if (r[0] <= a && z <= r[1]) return true;
        }
        string ab = Slice(co, k * L, k * L + L);
        for (int d = ia - 80; d <= ia + 80; d++) {
            int st = m + k * L + d;
            if (st < 0 || st + L > cc2.Length) continue;
            bool same = true;
            for (int i = 0; i < ab.Length; i++) {
                char ca = ab[i];
                if (ca != cc2[st + i] && ca != 'x' && ca != '5') { same = false; break; }
            }
            if (same) return true;
        }
        return false;
    }
    // --- 12.15 rc2 (restauration en copie de flux) : intervalles d un tour ramenes a leur classe ---------------------------
    // Chaque intervalle classe k (2 a 5 cellules, regle de Classes) devient k x cellule locale (somme des intervalles
    // classes / somme de leurs cellules, sur +/- 32 intervalles). Restent bruts : les intervalles hors classe ou trous et,
    // 12.15 rc3, leurs voisins immediats (l intervalle hors classe et ses voisins se partagent souvent une duree juste :
    // voisins ramenes seuls a leur longueur, l endroit s allongeait de 0,3 a 0,4 cellule), exclus aussi de la cellule
    // locale ; ceux qui commencent dans les keepNs du debut du tour ou finissent dans les keepNs de sa fin.
    // Duree gardee (12.15 rc3) : chaque troncon entre deux intervalles bruts garde sa somme d origine, donc tout
    // intervalle brut reste a sa place dans le tour (resNs / 2 pres) ; entre les deux, aucune transition n est deplacee de
    // plus de RegularMaxDrift cellule (hors precompensation, precNs au plus) : au-dela, la transition la plus deplacee
    // revient a sa place et coupe le troncon en deux. Avant : seule la somme du tour entier etait gardee.
    // Duree locale (12.15 rc3, cloture) : la duree de 2 a RegularSpan intervalles de suite ne change pas de plus de
    // RegularMaxLocal cellule (hors precompensation) : au-dela, ces intervalles restent bruts. Cas vu : trois intervalles
    // courts de suite, chacun juste dans sa classe, tous ramenes a 2 cellules : l endroit s allongeait de 0,65 cellule sans
    // qu aucune transition ne soit deplacee de plus de 0,5.
    // Precompensation precNs (bornee a 0 .. 0,15 x cell), regle
    // de gw : chaque transition entre un intervalle de 2 cellules et un intervalle de 3 ou 4 cellules est avancee dans
    // l intervalle de 2 cellules (2T raccourci de precNs par voisin long, 3T et 4T allonges de precNs par voisin de 2
    // cellules), jamais pres d un intervalle brut. Arrondi a resNs avec report de l erreur, intervalles bruts inchanges :
    // duree du tour conservee a resNs / 2 pres, sauf quand la garde de classe ramene des intervalles bruts a l arrondi
    // (l ecart peut alors depasser resNs / 2). Classe de chaque intervalle gardee (avec cell) : un intervalle que la
    // cellule locale ferait changer de classe reste brut (piste bruitee, ou cell qui n est pas celle du tour), une paire
    // que la precompensation ferait changer de classe n en recoit pas. cell : cellule du tour (Analyze ou MedianCell), pas
    // celle d un autre profil. flux null : tableau vide ; cell non positive : copie inchangee.
    public const int RegularHalf = 32;
    public const double RegularMaxDrift = 0.5;
    public const int RegularSpan = 10;
    public const double RegularMaxLocal = 0.25;
    public static int[] Regularize(int[] flux, double cell, int keepNs, int precNs) { return Regularize(flux, cell, keepNs, precNs, 25); }
    public static int[] Regularize(int[] flux, double cell, int keepNs, int precNs, int resNs) {
        if (flux == null) return new int[0];
        int n = flux.Length; int[] outp = (int[])flux.Clone();
        if (n == 0 || double.IsNaN(cell) || double.IsInfinity(cell) || cell <= 0 || resNs <= 0) return outp;
        int[] ks = new int[n]; bool[] raw = new bool[n];
        long tot = 0; foreach (int f in flux) tot += f;
        long t = 0;
        for (int i = 0; i < n; i++) {
            int f = flux[i]; long st = t; t += f;
            int k = 0;
            if (f < 20000) {
                double q = f / cell; int kr = (int)Math.Round(q);
                if (Math.Abs(q - kr) <= 0.35 && kr >= 2 && kr <= 5) k = kr;
            }
            ks[i] = k;
            raw[i] = k == 0 || st < keepNs || t > tot - keepNs;
        }
        // nx : voisin immediat d un intervalle hors classe, brut lui aussi et hors de la cellule locale
        bool[] nx = new bool[n];
        for (int i = 0; i < n; i++) {
            if (ks[i] == 0 || !((i > 0 && ks[i - 1] == 0) || (i + 1 < n && ks[i + 1] == 0))) continue;
            nx[i] = true; raw[i] = true;
        }
        double[] pf = new double[n + 1]; long[] pk = new long[n + 1];
        for (int i = 0; i < n; i++) { bool u = ks[i] > 0 && !nx[i]; pf[i + 1] = pf[i] + (u ? flux[i] : 0); pk[i + 1] = pk[i] + (u ? ks[i] : 0); }
        double[] v = new double[n], v0 = new double[n];
        for (int i = 0; i < n; i++) {
            if (raw[i]) continue;
            int a = Math.Max(0, i - RegularHalf), b = Math.Min(n, i + RegularHalf + 1);
            v0[i] = ks[i] * (pf[b] - pf[a]) / (pk[b] - pk[a]);
        }
        // Troncons [i, e[ sans intervalle brut ni coupure (cut[i] : la transition a la fin de i garde sa place) : somme
        // remise a celle d origine ; un intervalle qui changerait de classe redevient brut (le troncon est alors coupe,
        // et repris tel quel) ; sinon, transition deplacee de plus de RegularMaxDrift cellule : coupure a la plus
        // deplacee. Chaque reprise ajoute un intervalle brut ou une coupure au moins : la boucle finit. Puis duree locale :
        // un groupe de 2 a RegularSpan intervalles dont la duree change de plus de RegularMaxLocal cellule redevient brut,
        // et tout est refait (un intervalle brut de plus au moins a chaque tour : la boucle finit aussi)
        bool[] cut = new bool[n]; double[] dv = new double[n + 1];
        bool again = true;
        while (again) {
            for (int i = 0; i < n; i++) v[i] = raw[i] ? flux[i] : v0[i];
            int p0 = 0;
            while (p0 < n) {
                if (raw[p0]) { p0++; continue; }
                int e = p0; double s0 = 0, s1 = 0;
                while (e < n && !raw[e]) { s0 += flux[e]; s1 += v[e]; e++; if (cut[e - 1]) break; }
                double sc = s1 > 0 ? s0 / s1 : 1;
                bool moved = false;
                for (int i = p0; i < e; i++) if (RegClass(v[i] * sc, cell) != ks[i]) { raw[i] = true; v[i] = flux[i]; moved = true; }
                if (moved) continue;
                double dev = 0, worst = RegularMaxDrift * cell; int at = -1;
                for (int i = p0; i < e - 1; i++) { dev += v[i] * sc - flux[i]; if (Math.Abs(dev) > worst) { worst = Math.Abs(dev); at = i; } }
                if (at >= 0) { cut[at] = true; continue; }
                for (int i = p0; i < e; i++) v[i] *= sc;
                p0 = e;
            }
            again = false;
            for (int i = 0; i < n; i++) dv[i + 1] = dv[i] + v[i] - flux[i];
            for (int i = 0; i + 2 <= n; i++) {
                double wl = RegularMaxLocal * cell + 1e-6; int wn = 0;
                for (int w = 2; w <= RegularSpan && i + w <= n; w++) { double x = Math.Abs(dv[i + w] - dv[i]); if (x > wl) { wl = x; wn = w; } }
                if (wn == 0) continue;
                for (int j = i; j < i + wn; j++) if (!raw[j]) { raw[j] = true; again = true; }
                i += wn - 1;
            }
        }
        double p = precNs; if (p < 0) p = 0; if (p > 0.15 * cell) p = 0.15 * cell;
        if (p > 0) {
            for (int i = 0; i + 1 < n; i++) {
                if (raw[i] || raw[i + 1]) continue;
                int a = ks[i], b = ks[i + 1]; double d = 0;
                if (a == 2 && (b == 3 || b == 4)) d = -p;
                else if (b == 2 && (a == 3 || a == 4)) d = p;
                if (d == 0 || RegClass(v[i] + d, cell) != a || RegClass(v[i + 1] - d, cell) != b) continue;
                v[i] += d; v[i + 1] -= d;
            }
        }
        double err = 0;
        for (int i = 0; i < n; i++) {
            if (raw[i]) continue;
            double w = Math.Round((v[i] + err) / resNs) * resNs;
            if (w < resNs) w = resNs;
            if (RegClass(w, cell) != ks[i]) w = flux[i];
            err += v[i] - w; outp[i] = (int)w;
        }
        return outp;
    }
    // 12.15 rc3 : intervalles ambigus d un tour (New-FluxWriteImage, 192) : dans une classe (RegClass), mais a plus de
    // maxOff cellule de sa valeur ; bouts du tour que Regularize laisse bruts (keepNs) non comptes. Regularize donnerait a
    // chacun une longueur nette que l original n a peut-etre pas (bits faibles, zone d une protection)
    public static int Ambiguous(int[] flux, double cell, int keepNs, double maxOff) {
        if (flux == null || double.IsNaN(cell) || double.IsInfinity(cell) || cell <= 0) return 0;
        long tot = 0; foreach (int f in flux) tot += f;
        long t = 0; int m = 0;
        foreach (int f in flux) {
            long st = t; t += f;
            if (st < keepNs || t > tot - keepNs) continue;
            int k = RegClass(f, cell);
            if (k > 0 && Math.Abs(f / cell - k) > maxOff) m++;
        }
        return m;
    }
    // Classe d un intervalle comme Classes : 2 a 5 cellules a 0,35 cellule pres, sinon 0 (hors classe ou trou)
    static int RegClass(double f, double cell) {
        if (f >= 20000) return 0;
        double q = f / cell; int k = (int)Math.Round(q);
        return (Math.Abs(q - k) > 0.35 || k < 2 || k > 5) ? 0 : k;
    }
}
// --- 12.15 rc2 (restauration en copie de flux) : point de fin d ecriture dans un espace prouve vide -----------------------
// gw 1.23 ecrit un flux brut de l index a l index : si l index tombe dans des donnees, la jonction de fin d ecriture y
// decale les donnees de l ecart de vitesse. Le bloc WRSP d un SCP lui donne, par piste, un autre point de fin. Plan
// cherche ce point sans connaitre le format, sur les tours 0 a nrev-1 (3 par defaut) mis bout a bout en cellules MFM
// (cellule = mediane des intervalles de 3 000 a 5 000 ns du tour 0, divisee par 2, 1 000 intervalles au moins ; double
// densite seulement, 1 700 a 2 300 ns). Intervalles de 2 a 4 cellules, sinon rupture. Synchro : 0x4489 0x4489.
// Zone vide : au moins 64 cellules de periode 16 (octet repete), zones de 128 cellules au moins reunies si 160 cellules
// au plus les separent, jamais par-dessus une synchro. Etat a l index du tour 1 : VIDE si une zone vide le couvre a
// +/- 200 cellules ET si la structure le prouve (sinon VIDE_NON_PROUVE, traite comme des donnees) ; SANS_SYNCHRO(_RICHE)
// sans synchro au tour 1 ; DONNEES(_SYNCHRO) sinon. Point (DONNEES et VIDE_NON_PROUVE seulement) : zone vide qui finit
// 128 cellules au plus avant une synchro S du tour 1 (ou du tour 2), 664 cellules au moins, meme zone au tour suivant si
// on peut le verifier ; debut admis prouve par la structure : 3 synchros par tour ou plus, exces du pas entre synchros
// (span - pas median, 600 cellules au moins) ; 1 ou 2 synchros, longueur de bloc de reference (90e centile, sur les
// pistes du fichier au meme nombre de synchros, 8 au moins, de la distance d une synchro au debut de la zone qui la suit).
// Point au milieu de [debut admis + 300 ; S - 300], marge la plus grande. Sinon, valeur 0 (ecriture jusqu a l index).
// Fichier sans drapeau INDEXED (tours non cales sur l index) : etat NON_INDEXE, aucun point.
// Valeur WRSP : somme des intervalles du tour 0 et du tour 1 jusqu a la transition du point, moins le temps d index du
// tour 0 (gw : remain = index + splice), strictement entre 0 et le temps d index du tour 1.
public static class ScpSplice {
    public const int IdxCells = 200, EdgeCells = 300, MinRun = 2 * EdgeCells + 64, Period = 16;
    const string SyncBits = "01000100100010010100010010001001";
    class ZoneC { public int S; public int[] Z; public int Sp = -1; public int Lb = -1; public int Span = -1; }
    class TrackA {
        public SplicePlan P; public List<int> Sy; public List<int[]> Rm; public List<int> S1; public List<ZoneC> Zl;
        public int I1, I2; public int[] Pos1; public int[] Rev1; public long Rev0Ns, Idx0, Idx1; public int Res;
    }
    public static SplicePlan[] Plan(byte[] d) { return Plan(d, 3); }
    public static SplicePlan[] Plan(byte[] d, int nrev) {
        if (d == null || d.Length < 16 + 4 * 168 || d[0] != (byte)'S' || d[1] != (byte)'C' || d[2] != (byte)'P') return new SplicePlan[0];
        if (nrev < 2) nrev = 2;
        int revs = d[5]; int res = (d[11] + 1) * 25;
        var slots = new List<int>();
        for (int t = 0; t < 168; t++) { if (BitConverter.ToUInt32(d, 16 + 4 * t) != 0) slots.Add(t); }
        var ta = new TrackA[slots.Count];
        System.Threading.Tasks.Parallel.For(0, slots.Count, i => {
            long o = BitConverter.ToUInt32(d, 16 + 4 * slots[i]);
            try { ta[i] = Analyse(d, o, revs, res, nrev); }
            catch (Exception) {
                var a = new TrackA(); a.P = new SplicePlan(); a.P.Tn = (o + 3 < d.Length) ? d[o + 3] : slots[i]; a.P.State = "ILLISIBLE"; ta[i] = a;
            }
        });
        var lref = new Dictionary<int, int>();
        for (int ns = 1; ns <= 2; ns++) {
            var ls = new List<int>();
            foreach (TrackA a in ta) { if (a.Zl == null || a.P.NSync != ns) continue; foreach (ZoneC z in a.Zl) if (z.Lb > 0) ls.Add(z.Lb); }
            if (ls.Count >= 8) { ls.Sort(); lref[ns] = ls[(int)(0.9 * (ls.Count - 1))]; }
        }
        var outp = new SplicePlan[ta.Length];
        for (int i = 0; i < ta.Length; i++) { Decide(ta[i], lref); outp[i] = ta[i].P; }
        return outp;
    }
    static TrackA Analyse(byte[] d, long o, int revs, int res, int nrev) {
        var t = new TrackA(); var p = new SplicePlan(); t.P = p; p.Tn = d[o + 3];
        if (revs < 2) { p.State = "UN_TOUR"; return t; }
        // drapeau INDEXED (bit 0 de l octet 8) absent : gw retirerait le premier tour et compterait le raccord depuis le
        // tour suivant ; aucun point
        if ((d[8] & 1) == 0) { p.State = "NON_INDEXE"; return t; }
        int nr = Math.Min(nrev, revs);
        var fl = new List<int[]>(nr);
        for (int r = 0; r < nr; r++) {
            uint ln = BitConverter.ToUInt32(d, checked((int)(o + 8 + 12 * r)));
            uint doff = BitConverter.ToUInt32(d, checked((int)(o + 12 + 12 * r)));
            fl.Add(ScpStats.Decode(d, checked((int)(o + doff)), checked((int)ln), res));
        }
        t.Idx0 = BitConverter.ToUInt32(d, checked((int)(o + 4)));
        t.Idx1 = BitConverter.ToUInt32(d, checked((int)(o + 16)));
        double cell = MedianCell(fl[0], 1000);
        if (double.IsNaN(cell) || cell < 1700 || cell > 2300) { p.State = "HORS_DD_OU_VIDE"; return t; }
        p.Cell = cell;
        var bounds = new List<int>(); var pos = new List<int>();
        string b = Bits(fl, nr, cell, bounds, pos);
        var sy = Syncs(b); var rm = Merge(Periodic(b, 64), 128, 160, sy);
        int I1 = bounds[1], I2 = nr >= 3 ? bounds[2] : b.Length;
        var s1 = new List<int>(); foreach (int x in sy) if (x >= I1 && x < I2) s1.Add(x);
        p.NSync = s1.Count;
        int w0 = Math.Max(0, I1 - 2000), w1 = Math.Min(b.Length, I1 + 2000), nbr = 0;
        for (int i = w0; i < w1; i++) if (b[i] == '2') nbr++;
        p.RuptIdx = (double)nbr / Math.Max(1, w1 - w0);
        if (RunAt(rm, I1 - IdxCells, I1 + IdxCells) != null) p.State = "VIDE";
        else if (s1.Count == 0) p.State = p.RuptIdx < 0.002 ? "SANS_SYNCHRO_RICHE" : "SANS_SYNCHRO";
        else {
            bool near = false; foreach (int x in sy) if (x >= I1 - IdxCells - 32 && x <= I1 + IdxCells) near = true;
            p.State = near ? "DONNEES_SYNCHRO" : "DONNEES";
        }
        int prev = -1; foreach (int x in sy) if (x <= I1) prev = x;
        p.IdxAfterSync = prev >= 0 ? I1 - prev : -1;
        var zl = new List<ZoneC>();
        for (int j = 1; j < sy.Count; j++) {
            int S = sy[j]; if (S < I1 || S >= I2 + (I2 - I1)) continue;
            var z = new ZoneC(); z.S = S; z.Z = ZoneBefore(rm, S); z.Sp = sy[j - 1]; z.Span = S - z.Sp;
            if (z.Z != null && z.Z[0] > z.Sp) z.Lb = z.Z[0] - z.Sp;
            zl.Add(z);
        }
        t.Sy = sy; t.Rm = rm; t.S1 = s1; t.Zl = zl; t.I1 = I1; t.I2 = I2; t.Res = res;
        int n0 = fl[0].Length; t.Rev1 = fl[1]; t.Pos1 = pos.GetRange(n0, fl[1].Length).ToArray();
        long s0 = 0; foreach (int f in fl[0]) s0 += f; t.Rev0Ns = s0;
        return t;
    }
    static void Decide(TrackA t, Dictionary<int, int> lref) {
        SplicePlan p = t.P; if (t.Sy == null) return;
        var s1 = t.S1; bool multi = s1.Count >= 3; double pitch = double.NaN;
        if (multi) {
            var spans = new List<int>(); for (int j = 1; j < s1.Count; j++) spans.Add(s1[j] - s1[j - 1]);
            spans.Sort(); int c = spans.Count;
            pitch = (c % 2 == 1) ? spans[c / 2] : (spans[c / 2 - 1] + (double)spans[c / 2]) / 2.0;
        }
        int lr; bool hasL = lref.TryGetValue(s1.Count, out lr) && lr != 0;
        if (p.State == "VIDE" && s1.Count > 0) {
            // index dans du vide (critere A) : le prouver aussi par la structure (critere B), sinon fin de secteur remplie de
            // zeros possible
            bool ok = false; int S = -1, j0 = -1;
            for (int j = 0; j < t.Sy.Count; j++) if (t.Sy[j] > t.I1) { S = t.Sy[j]; j0 = j; break; }
            if (S >= 0 && j0 > 0) {
                int Sp = t.Sy[j0 - 1]; double adm = double.NaN;
                if (multi) adm = S - ((S - Sp) - pitch);
                else if (hasL) adm = Sp + lr;
                ok = !double.IsNaN(adm) && adm <= t.I1 - IdxCells && t.I1 + IdxCells <= S;
            }
            if (!ok) p.State = "VIDE_NON_PROUVE";
        }
        if (!(p.State.StartsWith("DONNEES", StringComparison.Ordinal) || p.State == "VIDE_NON_PROUVE")) return;
        bool found = false; double bPt = 0, bAdm = 0, bMarge = 0, bExc = double.NaN; int bS = 0, bA = 0, bStab = -1; string bCrit = "";
        int rl = t.I2 - t.I1;
        foreach (ZoneC z in t.Zl) {
            if (z.Z == null) continue;
            int a = z.Z[0], S = z.S;
            if (S - a < MinRun) continue;
            // meme zone un tour plus tard et un tour plus tot (meme synchro a 2 % du tour pres ; longueur a 2 % ou 64
            // cellules pres) : refusee si elle differe ou manque, sauf zone coupee par le debut de la capture ; 1 : verifiee,
            // -1 : aucun autre tour pour le verifier (les criteres A et B suffisent)
            int stab = -1;
            foreach (int S2 in t.Sy) {
                int dS = S2 - S;
                if (Math.Abs(dS - rl) >= 0.02 * rl && Math.Abs(-dS - rl) >= 0.02 * rl) continue;
                if (S2 - (S - a) < 0) continue;
                int[] z2 = ZoneBefore(t.Rm, S2);
                bool same = z2 != null && Math.Abs((S2 - z2[0]) - (S - a)) <= Math.Max(64, 0.02 * (S - a));
                if (!same && z2 != null && z2[0] == 0) continue;
                if (!same) stab = 0; else if (stab < 0) stab = 1;
            }
            if (stab == 0) continue;
            double adm, exc = double.NaN; string crit;
            if (multi) {
                if (z.Span <= 0 || double.IsNaN(pitch)) continue;
                exc = z.Span - pitch;
                if (exc < 2 * EdgeCells) continue;
                adm = Math.Max(a, S - exc); crit = "EXCES_PAS";
            } else {
                if (!hasL || z.Sp < 0) continue;
                adm = Math.Max(a, z.Sp + lr); crit = "LONGUEUR_BLOC";
            }
            double lo = adm + EdgeCells, hi = S - EdgeCells;
            if (hi < lo) continue;
            double pt = Math.Floor((lo + hi) / 2);
            double marge = Math.Min(pt - adm, S - pt);
            if (!found || marge > bMarge) {
                found = true; bPt = pt; bAdm = adm; bMarge = marge; bExc = exc; bS = S; bA = a; bStab = stab; bCrit = crit;
            }
        }
        if (!found) { p.Choice = "AUCUNE_ZONE_PROUVEE"; return; }
        p.Choice = bCrit; p.Point = bPt; p.Sync = bS; p.BeforeSync = bS - bPt; p.ZoneLen = bS - bA; p.AdmLen = bS - bAdm;
        p.Margin = bMarge; p.Stable = bStab; p.Excess = bExc;
        double m = (bPt - t.I1) % rl; if (m < 0) m += rl;
        p.PtMs = m * p.Cell / 1e6;
        // point ramene au tour 1 (meme position par rapport a l index : synchro juste apres l index, point au tour 0 ;
        // synchro du tour 2, point au tour 2), puis transition la plus proche (la premiere a egalite)
        double q = bPt; if (q >= t.I2) q -= rl; else if (q < t.I1) q += rl;
        if (q < t.I1 || q >= t.I2) { p.Why = "HORS_TOUR"; return; }
        int jt = -1; double bd = double.MaxValue;
        for (int i = 0; i < t.Rev1.Length; i++) {
            int k = (int)(t.Rev1[i] / p.Cell + 0.5);
            if (k < 2 || k > 4) continue;
            double dd = Math.Abs(t.Pos1[i] + k - 1 - q);
            if (dd < bd) { bd = dd; jt = i; }
        }
        if (jt < 0) { p.Why = "SANS_TRANSITION"; return; }
        long ns1 = 0; for (int i = 0; i <= jt; i++) ns1 += t.Rev1[i];
        long ticks = (t.Rev0Ns + ns1) / t.Res - t.Idx0;
        if (ticks <= 0 || ticks >= t.Idx1) { p.Why = "HORS_TOUR"; return; }
        p.Trans = jt; p.PointNs = ns1; p.Splice = ticks;
    }
    // Mediane des intervalles de 3 000 a 5 000 ns (bornes comprises) divisee par 2 ; NaN sous minCount intervalles
    internal static double MedianCell(int[] fl, int minCount) {
        if (fl == null) return double.NaN;
        var two = new List<int>();
        foreach (int f in fl) if (f >= 3000 && f <= 5000) two.Add(f);
        if (two.Count == 0 || two.Count < minCount) return double.NaN;
        two.Sort(); int n = two.Count;
        double med = (n % 2 == 1) ? two[n / 2] : (two[n / 2 - 1] + (double)two[n / 2]) / 2.0;
        return med / 2.0;
    }
    // Suite des cellules des nrev premiers tours : '0' et '1' (transition), '2' = rupture (intervalle hors de 2 a 4
    // cellules, sur sa longueur arrondie, 1 a 40 cellules). bounds : debut de chaque tour puis fin ; pos : debut de
    // chaque intervalle
    internal static string Bits(List<int[]> revs, int nrev, double cell, List<int> bounds, List<int> pos) {
        var sb = new System.Text.StringBuilder();
        bounds.Add(0);
        for (int r = 0; r < nrev && r < revs.Count; r++) {
            int[] fl = revs[r];
            for (int i = 0; i < fl.Length; i++) {
                if (pos != null) pos.Add(sb.Length);
                int k = (int)(fl[i] / cell + 0.5);
                if (k >= 2 && k <= 4) { sb.Append('0', k - 1); sb.Append('1'); }
                else { if (k < 1) k = 1; if (k > 40) k = 40; sb.Append('2', k); }
            }
            bounds.Add(sb.Length);
        }
        return sb.ToString();
    }
    internal static List<int> Syncs(string b) {
        var o = new List<int>(); int p = b.IndexOf(SyncBits, StringComparison.Ordinal);
        while (p >= 0) {
            if (o.Count == 0 || p - o[o.Count - 1] > 64) o.Add(p);
            p = (p + 1 < b.Length) ? b.IndexOf(SyncBits, p + 1, StringComparison.Ordinal) : -1;
        }
        return o;
    }
    // Zones ou chaque cellule egale celle d une periode plus tot, sans rupture : [debut, fin) en cellules
    internal static List<int[]> Periodic(string b, int minlen) {
        var runs = new List<int[]>(); int n = b.Length, start = -1;
        for (int i = Period; i < n; i++) {
            bool ok = b[i] == b[i - Period] && b[i] != '2';
            if (ok) { if (start < 0) start = i - Period; }
            else { if (start >= 0 && i - start >= minlen) runs.Add(new int[] { start, i }); start = -1; }
        }
        if (start >= 0 && n - start >= minlen) runs.Add(new int[] { start, n });
        return runs;
    }
    internal static List<int[]> Merge(List<int[]> runs, int minlen, int maxsep, List<int> sy) {
        var o = new List<int[]>();
        foreach (int[] r in runs) {
            int s = r[0], e = r[1];
            if (e - s < minlen) continue;
            if (o.Count > 0 && s - o[o.Count - 1][1] <= maxsep && !SyncIn(sy, o[o.Count - 1][1] - 32, s)) o[o.Count - 1] = new int[] { o[o.Count - 1][0], e };
            else o.Add(new int[] { s, e });
        }
        return o;
    }
    static bool SyncIn(List<int> sy, int lo, int hi) { foreach (int x in sy) if (x >= lo && x < hi) return true; return false; }
    static int[] RunAt(List<int[]> rm, int a, int z) { foreach (int[] r in rm) if (r[0] <= a && z <= r[1]) return r; return null; }
    // Zone vide qui finit 128 cellules au plus avant la synchro S (la plus tardive)
    static int[] ZoneBefore(List<int[]> rm, int S) {
        int[] best = null;
        foreach (int[] r in rm) if (r[1] <= S + 16 && S - r[1] <= 128 && (best == null || r[1] > best[1])) best = r;
        return best;
    }
}
// --- 12.15 rc3 (table par motif) : flux prepare d une piste d IPF pour un lecteur cible, et sommes de son apprentissage ----
// Classe d une transition : longueurs (cellules, 2 a 4) des deux intervalles qui la precedent et de celui qui la suit,
// x = Cls27(a, b, c) ; reponse du lecteur par couple b|c, j = x % 9. Deplacements en ns, + = plus tard, portes par la
// transition qui TERMINE l intervalle i ; indices cycliques sur le tour. tab : 27 valeurs, NaN = classe non deplacee, null =
// aucune table ; r, a, b : effet, sur une transition, de son deplacement, du precedent et du suivant (b null : zeros).
// Memes operations, dans le meme ordre et en doubles, que les outils de l essai materiel du 22/12/2026 : fichiers egaux octet
// pour octet. Why vide : resultat valable ; sinon la raison (et aucun flux dans PatBuilt).
public class PatTrack { public int[] K; public int P0; public double Splice; public double DevNs; public string Why = ""; }
public class PatBuilt { public int[] T0; public int[] T1; public long Wrsp; public double MaxTabNs; public double MinNs; public string Why = ""; }
public class PatSums { public long[] N; public double[] S; public double[] Ob; public double[] W; public long[] C; public int Turns; public int Min34; public string Why = ""; }
public static class ScpPattern {
    public const int Speed = 4;                // durees du fichier x 4 (gw les ramene au tour du lecteur) : pas reel de 6,25 ns
    public const int Sweeps = 6;               // balayages du tour avec le terme b
    const int EndCells = 64;                   // raccord a l index : cellules ecrites apres l index
    const long IdxTics = 8000000L * Speed;     // tour de 200 ms en tics de 25 ns, x 4
    public static int Cls27(int a, int b, int c) { return (a - 2) * 9 + (b - 2) * 3 + c - 2; }
    // Un tour de la reference (gw convert) : K, longueurs en cellules (K[0] traverse l index) ; P0, cellules de l index a la
    // premiere transition ; Splice, raccord en cellules. Un seul tour : K[0] = bits moins la somme des autres (non mesure,
    // donc hors de DevNs ; plus court que P0 : 'sum'). Why : empty, sum, dev, p0, k
    public static PatTrack Reference(List<int[]> revsNs, long wrspTics, int bits, double devMaxNs) {
        var t = new PatTrack();
        if (revsNs == null || revsNs.Count == 0 || bits <= 0) { t.Why = "empty"; return t; }
        int[] f0 = revsNs[0]; bool one = revsNs.Count < 2; int[] f = one ? f0 : revsNs[1];
        if (f0 == null || f == null || f0.Length < 2 || f.Length < 2) { t.Why = "empty"; return t; }
        double cell = 2e8 / bits; int n = f.Length; var k = new int[n]; long sum = 0; double dev = 0;
        for (int i = one ? 1 : 0; i < n; i++) {
            k[i] = (int)(f[i] / cell + 0.5); sum += k[i];
            double x = Math.Abs(f[i] - k[i] * cell); if (x > dev) dev = x;
        }
        t.P0 = (int)(f0[0] / cell + 0.5);
        if (one) { k[0] = (int)(bits - sum); sum = bits; }
        t.K = k; t.Splice = wrspTics * 25 / cell; t.DevNs = dev;
        int mink = k[0]; foreach (int v in k) if (v < mink) mink = v;
        if (sum != bits || (one && k[0] < t.P0)) t.Why = "sum";
        else if (!(dev <= devMaxNs)) t.Why = "dev";
        else if (t.P0 < 1) t.Why = "p0";
        else if (mink < 2) t.Why = "k";
        return t;
    }
    // Part de la table seule. b nul partout : une passe, amorcee sur les 8 derniers intervalles ; sinon Sweeps balayages
    static double[] TabShift(int[] k, double[] tab, double[] r, double[] a, double[] b, double q) {
        int n = k.Length; var w = new double[n];
        if (tab == null || q == 0 || n == 0) return w;
        var cl = new int[n];
        for (int i = 0; i < n; i++) {
            int u = k[i == 0 ? n - 1 : i - 1], v = k[i], s = k[i == n - 1 ? 0 : i + 1];
            int x = (u >= 2 && u <= 4 && v >= 2 && v <= 4 && s >= 2 && s <= 4) ? Cls27(u, v, s) : -1;
            cl[i] = (x >= 0 && !double.IsNaN(tab[x])) ? x : -1;
        }
        bool next = false; if (b != null) foreach (double v in b) if (v != 0) next = true;
        if (next) {
            for (int z = 0; z < Sweeps; z++)
                for (int i = 0; i < n; i++) {
                    int x = cl[i]; if (x < 0) continue;
                    int j = x % 9;
                    w[i] = (-q * tab[x] - a[j] * w[i == 0 ? n - 1 : i - 1] - b[j] * w[i == n - 1 ? 0 : i + 1]) / r[j];
                }
        } else {
            double prev = 0;
            for (int i = Math.Max(0, n - 8) - n; i < n; i++) {
                int p = i < 0 ? i + n : i, x = cl[p];
                prev = x >= 0 ? (-q * tab[x] - a[x % 9] * prev) / r[x % 9] : 0.0;
                w[p] = prev;
            }
        }
        return w;
    }
    // Regle de gw (--precomp), etendue aux intervalles de plus de 4 cellules
    static void AddDose(int[] k, double dose, double[] w) {
        int n = k.Length; if (dose == 0) return;
        for (int i = 0; i < n; i++) {
            int v = k[i], s = k[i == n - 1 ? 0 : i + 1];
            if (v == 2 && s > 2) w[i] -= dose; else if (v > 2 && s == 2) w[i] += dose;
        }
    }
    static double MaxAbs(double[] w) {
        double m = 0;
        foreach (double v in w) { double x = Math.Abs(v); if (double.IsNaN(x)) return x; if (x > m) m = x; }
        return m;
    }
    public static double[] Shift(int[] k, double dose, double[] tab, double[] r, double[] a, double[] b, double q) {
        double[] w = TabShift(k, tab, r, a, b, q); AddDose(k, dose, w); return w;
    }
    // Plus grand deplacement (ns) de la table seule, dose exclue
    public static double MaxTab(int[] k, double[] tab, double[] r, double[] a, double[] b, double q) { return MaxAbs(TabShift(k, tab, r, a, b, q)); }
    // Deux tours d une piste, en tics de 25 ns x Speed, et sa fin d ecriture (WRSP). Why : celui de la piste, ou max, min, self
    public static PatBuilt Build(PatTrack t, double dose, double[] tab, double[] r, double[] a, double[] b, double q, double maxNs, double minNs) {
        var o = new PatBuilt();
        if (t == null || t.K == null || t.K.Length == 0) { o.Why = "empty"; if (t != null && t.Why != "") o.Why = t.Why; return o; }
        if (t.Why != "") { o.Why = t.Why; return o; }
        int[] k = t.K; int n = k.Length; long nb = 0; foreach (int v in k) nb += v;
        double[] w = TabShift(k, tab, r, a, b, q); o.MaxTabNs = MaxAbs(w); AddDose(k, dose, w);
        double u = Speed / 25.0, cell = 5000000 * 40.0 / nb;
        var pos = new long[n]; pos[0] = t.P0; for (int i = 1; i < n; i++) pos[i] = pos[i - 1] + k[i];
        int j = -1;
        if (t.Splice > 0) { double best = double.MaxValue; for (int i = 0; i < n; i++) { double x = Math.Abs(pos[i] - t.Splice); if (x < best) { best = x; j = i; } } }
        else for (int i = 0; i < n && j < 0; i++) if (pos[i] >= EndCells) j = i;
        var ed = new long[2 * n]; double court = double.MaxValue, pv = 0;
        for (int z = 0; z < 2; z++)
            for (int i = 0; i < n; i++) {
                double e = pos[i] * cell + z * 2e8 + w[i]; ed[z * n + i] = (long)(e * u + 0.5);
                if ((z > 0 || i > 0) && !(e - pv >= court)) court = e - pv;
                pv = e;
            }
        o.MinNs = court;
        if (!(o.MaxTabNs <= maxNs)) { o.Why = "max"; return o; }
        if (!(court >= minNs)) { o.Why = "min"; return o; }
        // Auto-controle : mots ecrivables, fin d ecriture dans le tour, duree du tour, suite des classes inchangee
        double u25 = 25.0 / Speed; var t0 = new int[n]; var t1 = new int[n];
        long wrsp = j < 0 ? 0 : ed[n + j] - IdxTics; bool ok = wrsp > 0 && wrsp < IdxTics && Math.Abs(ed[2 * n - 1] - ed[n - 1] - IdxTics) <= 1;
        for (int i = 0; i < 2 * n && ok; i++) {
            long m = i == 0 ? ed[0] : ed[i] - ed[i - 1];
            if (m < 1 || m > 65535 || (int)(m * u25 / cell + 0.5) != (i == 0 ? t.P0 : k[i % n])) { ok = false; break; }
            if (i < n) t0[i] = (int)m; else t1[i - n] = (int)m;
        }
        if (!ok) { o.Why = "self"; return o; }
        o.T0 = t0; o.T1 = t1; o.Wrsp = wrsp; return o;
    }
    // Une piste par tache, sans etat partage ; resultats dans l ordre recu
    public static PatBuilt[] BuildAll(PatTrack[] t, double[] dose, double[][] tab, double[][] r, double[][] a, double[][] b, double q, double maxNs, double minNs) {
        var o = new PatBuilt[t.Length];
        try {
            System.Threading.Tasks.Parallel.For(0, t.Length, i => { o[i] = Build(t[i], dose[i], tab[i], r[i], a[i], b[i], q, maxNs, minNs); });
        } catch (AggregateException ae) { throw ae.Flatten().InnerExceptions[0]; }
        return o;
    }
    static void Put32(byte[] d, int p, uint v) { d[p] = (byte)(v & 0xFF); d[p + 1] = (byte)((v >> 8) & 0xFF); d[p + 2] = (byte)((v >> 16) & 0xFF); d[p + 3] = (byte)(v >> 24); }
    static void PutTag(byte[] d, int p, string s) { for (int i = 0; i < s.Length; i++) d[p + i] = (byte)s[i]; }
    // Octets du SCP : deux tours par piste, bloc EXTS / WRSP de 692 octets a 0x2b0 (forme de gw 1.23 et de New-FluxWriteImage,
    // 192). Piste refusee (Why) : absente du fichier. Aucune piste : null
    public static byte[] File(int[] tn, PatBuilt[] tracks) {
        const int Ext = 0x2b0, Base = 0x2b0 + 692;
        var at = new PatBuilt[168]; int lo = 168, hi = -1; long len = Base;
        for (int i = 0; i < tn.Length; i++) {
            PatBuilt b = tracks[i]; if (b == null || b.Why != "" || b.T0 == null || b.T1 == null) continue;
            if (tn[i] < 0 || tn[i] > 167 || at[tn[i]] != null) throw new ArgumentException("piste " + tn[i] + " hors limites ou en double");
            at[tn[i]] = b; lo = Math.Min(lo, tn[i]); hi = Math.Max(hi, tn[i]); len += 28 + 2L * (b.T0.Length + b.T1.Length);
        }
        if (hi < 0) return null;
        var d = new byte[checked((int)len)];
        PutTag(d, 0, "SCP"); d[4] = 0x80; d[5] = 2; d[6] = (byte)lo; d[7] = (byte)hi; d[8] = 3;
        PutTag(d, Ext, "EXTS"); Put32(d, Ext + 4, 684); PutTag(d, Ext + 8, "WRSP"); Put32(d, Ext + 12, 676);
        int p = Base;
        for (int t = lo; t <= hi; t++) {
            PatBuilt b = at[t]; if (b == null) continue;
            Put32(d, 16 + 4 * t, (uint)p); Put32(d, Ext + 20 + 4 * t, (uint)b.Wrsp);
            PutTag(d, p, "TRK"); d[p + 3] = (byte)t;
            int q = 28;
            for (int z = 0; z < 2; z++) {
                int[] f = z == 0 ? b.T0 : b.T1;
                Put32(d, p + 4 + 12 * z, (uint)IdxTics); Put32(d, p + 8 + 12 * z, (uint)f.Length); Put32(d, p + 12 + 12 * z, (uint)q);
                foreach (int v in f) { d[p + q] = (byte)(v >> 8); d[p + q + 1] = (byte)(v & 0xFF); q += 2; }
            }
            p += q;
        }
        long s = 0; for (int i = 16; i < d.Length; i++) s += d[i];
        Put32(d, 12, (uint)(s & 0xFFFFFFFFL));
        return d;
    }
    // Sommes d une piste relue (3 tours au plus). N, S : effectif et somme des ecarts (ns) a k x cellule locale (+/- 50
    // intervalles, bornes au tour), par suite de 5 intervalles de 2 a 4 cellules, l ecart etant celui du troisieme. Ob, W, C :
    // par classe de la transition qui le termine, sommes du deplacement obtenu (r, a, b), du deplacement ecrit et effectif,
    // d apres les classes LUES et la table ecrite (tab, q) plus extraDose ; classe 0 (hors classe) ou 5 : aucun deplacement.
    // r et a obligatoires des qu une table (tab, q) ou une dose (extraDose) est donnee, meme sans table.
    // Min34 : plus petit nombre d intervalles de 3 ou de 4 cellules d un tour. Why : empty ; cell (moins de 50 intervalles de 3 000 a 5 000 ns)
    public static PatSums Sums(List<int[]> revsNs, double[] tab, double[] r, double[] a, double[] b, double q, double extraDose) {
        const int W50 = 50;
        var o = new PatSums(); o.N = new long[243]; o.S = new double[243]; o.Ob = new double[27]; o.W = new double[27]; o.C = new long[27];
        if (revsNs == null || revsNs.Count == 0) { o.Why = "empty"; return o; }
        int turns = Math.Min(3, revsNs.Count), min34 = int.MaxValue; bool moved = extraDose != 0 || (tab != null && q != 0);
        for (int z = 0; z < turns; z++) {
            int[] f = revsNs[z]; if (f == null || f.Length == 0) { o.Why = "empty"; return o; }
            var c2 = new List<int>(); foreach (int v in f) if (v > 3000 && v < 5000) c2.Add(v);
            if (c2.Count < 50) { o.Why = "cell"; return o; }
            c2.Sort(); double cell = c2[c2.Count / 2] / 2.0;
            int n = f.Length, n3 = 0, n4 = 0; var ks = new int[n]; var kd = new int[n]; var T = new double[n + 1]; var C = new double[n + 1];
            for (int i = 0; i < n; i++) {
                double g = f[i] / cell; int k = (int)(g + 0.5);
                if (k < 2 || k > 5 || Math.Abs(g - k) > 0.35) k = 0;
                ks[i] = k; kd[i] = k == 5 ? 0 : k; if (k == 3) n3++; else if (k == 4) n4++;
                T[i + 1] = T[i] + f[i]; C[i + 1] = C[i] + (k != 0 ? k : g);
            }
            min34 = Math.Min(min34, Math.Min(n3, n4));
            double[] w = moved ? Shift(kd, extraDose, tab, r, a, b, q) : null;
            for (int i = 2; i < n - 2; i++) {
                int k0 = ks[i - 2], k1 = ks[i - 1], k2 = ks[i], k3 = ks[i + 1], k4 = ks[i + 2];
                if (k0 < 2 || k0 > 4 || k1 < 2 || k1 > 4 || k2 < 2 || k2 > 4 || k3 < 2 || k3 > 4 || k4 < 2 || k4 > 4) continue;
                int lo = i > W50 ? i - W50 : 0, hi = i + W50 < n ? i + W50 : n, x = Cls27(k1, k2, k3), y = ((k0 - 2) * 27 + x) * 3 + k4 - 2;
                o.N[y]++; o.S[y] += f[i] - k2 * (T[hi] - T[lo]) / (C[hi] - C[lo]); o.C[x]++;
                if (!moved) continue;
                int j = x % 9; o.W[x] += w[i]; o.Ob[x] += r[j] * w[i] + a[j] * w[i - 1] + (b == null ? 0.0 : b[j] * w[i + 1]);
            }
        }
        o.Turns = turns; o.Min34 = min34; return o;
    }
    // Deplacement (ns) de chaque classe d apres les ecarts des intervalles : moindres carres de d[fin] - d[debut], rappel de poids
    // 1 vers 0, moyenne ponderee retiree ; 0 pour une classe jamais vue
    public static double[] Fit(long[] n243, double[] s243) {
        const int M = 27; var A = new double[M][]; var y = new double[M]; var n = new long[M];
        for (int i = 0; i < M; i++) A[i] = new double[M];
        for (int x = 0; x < 243; x++) {
            if (n243[x] == 0) continue;
            int e = x / 3 % 27, s = x / 9; n[e] += n243[x]; if (e == s) continue;   // e : transition de fin de l intervalle, s : de debut
            A[e][e] += n243[x]; A[s][s] += n243[x]; A[e][s] -= n243[x]; A[s][e] -= n243[x]; y[e] += s243[x]; y[s] -= s243[x];
        }
        for (int i = 0; i < M; i++) A[i][i] += 1.0;
        for (int i = 0; i < M; i++) {
            int p = i; for (int j = i + 1; j < M; j++) if (Math.Abs(A[j][i]) > Math.Abs(A[p][i])) p = j;
            double[] ta = A[i]; A[i] = A[p]; A[p] = ta; double ty = y[i]; y[i] = y[p]; y[p] = ty;
            for (int j = i + 1; j < M; j++) {
                double m = A[j][i] / A[i][i]; if (m == 0) continue;
                for (int k = i; k < M; k++) A[j][k] -= m * A[i][k];
                y[j] -= m * y[i];
            }
        }
        var d = new double[M];
        for (int i = M - 1; i >= 0; i--) { double v = 0; for (int k = i + 1; k < M; k++) v += A[i][k] * d[k]; d[i] = (y[i] - v) / A[i][i]; }
        double sw = 0; long sn = 0; for (int i = 0; i < M; i++) { sw += n[i] * d[i]; sn += n[i]; }
        double mean = sw / Math.Max(1L, sn);
        for (int i = 0; i < M; i++) d[i] = n[i] != 0 ? d[i] - mean : 0.0;
        return d;
    }
    // Moyenne par classe de tables de pistes, poids = effectifs, le niveau de chaque piste etant d abord aligne sur la moyenne
    // (3 passes) ; moyenne ponderee nulle. Une classe sans effectif n a pas de valeur utile : a ecarter d apres n. Une valeur
    // d effectif nul (0/0 : NaN) est ignoree
    public static double[] Merge(double[][] d, long[][] n) {
        int P = d.Length; var nt = new double[27]; double all = 0; var off = new double[P]; var m = new double[27];
        for (int p = 0; p < P; p++) for (int k = 0; k < 27; k++) { nt[k] += n[p][k]; all += n[p][k]; }
        for (int z = 0; z < 4; z++) {
            for (int p = 0; p < P && z > 0; p++) {
                double s = 0, c = 0; for (int k = 0; k < 27; k++) { if (n[p][k] == 0) continue; s += n[p][k] * (d[p][k] - m[k]); c += n[p][k]; }
                off[p] = c > 0 ? s / c : 0.0;
            }
            var v = new double[27];
            for (int k = 0; k < 27; k++) { double s = 0; for (int p = 0; p < P; p++) if (n[p][k] != 0) s += n[p][k] * (d[p][k] - off[p]); v[k] = s / Math.Max(1.0, nt[k]); }
            m = v;
        }
        double g = 0; for (int k = 0; k < 27; k++) g += nt[k] * m[k];
        g = all > 0 ? g / all : 0.0;
        for (int k = 0; k < 27; k++) m[k] -= g;
        return m;
    }
    // Constat (sans effet) : part du deplacement ecrit retrouvee a la relecture, par couple b|c. dd : table relue moins table de
    // base, w : deplacement ecrit moyen, n : effectifs, une ligne par zone. dd est a moyenne ponderee nulle dans sa zone : w y
    // est ramene aussi, puis pente ponderee de dd sur w. NaN : moins de 500 intervalles, |w| moyen sous 5 ns. Une valeur
    // d effectif nul (0/0 : NaN) est ignoree
    public static double[] Response(double[][] dd, double[][] w, long[][] n) {
        var sxy = new double[9]; var sxx = new double[9]; var sa = new double[9]; var c = new double[9]; var o = new double[9];
        for (int z = 0; z < dd.Length; z++) {
            double mw = 0, md = 0, t = 0; for (int k = 0; k < 27; k++) { if (n[z][k] == 0) continue; mw += n[z][k] * w[z][k]; md += n[z][k] * dd[z][k]; t += n[z][k]; }
            if (t <= 0) continue;
            mw /= t; md /= t;
            for (int k = 0; k < 27; k++) {
                if (n[z][k] == 0) continue;
                int j = k % 9; double x = w[z][k] - mw, v = n[z][k];
                sxy[j] += v * x * (dd[z][k] - md); sxx[j] += v * x * x; sa[j] += v * Math.Abs(w[z][k]); c[j] += v;
            }
        }
        for (int j = 0; j < 9; j++) o[j] = (c[j] >= 500 && sa[j] / c[j] >= 5 && sxx[j] > 0) ? sxy[j] / sxx[j] : double.NaN;
        return o;
    }
}
public static class CalibPattern {
    // Motif de test de la calibration precomp : image HFE v1 telle que gw la lit (image/hfe.py). En-tete de 512 octets
    // (debit en kbit/s a l offset 12), table des pistes au bloc 1 (decalage en blocs de 512 octets, longueur des deux
    // faces en octets), donnees des le bloc 2 en blocs de 256 octets alternes face 0 / face 1, premiere cellule dans le
    // bit de poids faible. Chaque piste : un tour a 300 tr/min (2000 x debit cellules par seconde) de donnees
    // pseudo-aleatoires codees MFM, sans structure de secteur : meme statistique de motifs sur toutes les pistes.
    public static void WriteHfe(string path, int nCyl, int nBits, int rate, int seed) {
        // nBits : cellules par piste (multiple de 16). gw cale chaque piste ecrite sur un tour du lecteur : c est ce nombre,
        // et non le debit de l en-tete, qui fixe la densite ecrite. Longueur des deux faces sur 16 bits dans la table.
        if (nCyl < 1 || nCyl > 255 || nBits < 16 || nBits % 16 != 0 || nBits / 4 > 0xFFFF || rate < 1 || rate > 0xFFFF)
            throw new ArgumentOutOfRangeException("nBits", "HFE : " + nCyl + " cylindres, " + nBits + " cellules par piste hors limites");
        int nBytes = nBits / 8, nBlocks = (nBytes + 255) / 256;
        byte[] head = new byte[512]; for (int i = 0; i < 512; i++) head[i] = 0xFF;
        Array.Copy(System.Text.Encoding.ASCII.GetBytes("HXCPICFE"), head, 8);
        head[8] = 0; head[9] = (byte)nCyl; head[10] = 2; head[11] = 0xFF;   // revision, cylindres, faces, codage inconnu
        head[12] = (byte)(rate & 0xFF); head[13] = (byte)(rate >> 8);       // debit (kbit/s)
        head[14] = 0; head[15] = 0; head[16] = 0xFF; head[17] = 1;          // tr/min inutilise, interface inconnue, reserve
        head[18] = 1; head[19] = 0; head[20] = 0xFF; head[21] = 0xFF;       // table au bloc 1, ecriture permise, pas simple
        byte[] tlut = new byte[512]; for (int i = 0; i < 512; i++) tlut[i] = 0xFF;
        for (int c = 0; c < nCyl; c++) {
            int off = 2 + c * nBlocks, len = 2 * nBytes;
            tlut[c * 4] = (byte)(off & 0xFF); tlut[c * 4 + 1] = (byte)(off >> 8);
            tlut[c * 4 + 2] = (byte)(len & 0xFF); tlut[c * 4 + 3] = (byte)(len >> 8);
        }
        var rnd = new Random(seed);
        using (var fs = new System.IO.FileStream(path, System.IO.FileMode.Create, System.IO.FileAccess.Write)) {
            fs.Write(head, 0, 512); fs.Write(tlut, 0, 512);
            byte[] blk = new byte[256];
            for (int c = 0; c < nCyl; c++) {
                byte[][] side = new byte[][] { Track(rnd, nBits), Track(rnd, nBits) };
                for (int b = 0; b < nBlocks; b++)
                    for (int s = 0; s < 2; s++) {
                        for (int i = 0; i < 256; i++) { int k = b * 256 + i; blk[i] = k < nBytes ? side[s][k] : (byte)0x88; }
                        fs.Write(blk, 0, 256);
                    }
            }
        }
    }
    static byte[] Track(Random rnd, int nBits) {
        // MFM : une cellule d horloge puis une de donnee par bit ; horloge a 1 seulement entre deux bits de donnee a 0
        byte[] t = new byte[nBits / 8]; int prev = 0;
        for (int i = 0; i < nBits; i += 2) {
            int d = rnd.Next(2), clk = (prev == 0 && d == 0) ? 1 : 0;
            if (clk == 1) t[i >> 3] |= (byte)(1 << (i & 7));
            if (d == 1) t[(i + 1) >> 3] |= (byte)(1 << ((i + 1) & 7));
            prev = d;
        }
        return t;
    }
}
'@ -ErrorAction Stop
    $script:ScpStatsOk = $true
} catch { }

# Ajustement de la courbe de calibration monotone par segments : bloc separe (un echec de compilation garde
# l ajustement croissant d origine sans toucher a l analyse de flux)
$script:CurveFitOk = $false
try {
    Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
public static class CurveFit {
    // PAVA pondere sur y[from..to), croissant (inc) ou decroissant
    static double[] Pava(double[] y, double[] w, int from, int to, bool inc) {
        var v = new List<double>(); var wt = new List<double>(); var cnt = new List<int>();
        for (int i = from; i < to; i++) {
            v.Add(inc ? y[i] : -y[i]); wt.Add(w[i]); cnt.Add(1);
            while (v.Count >= 2 && v[v.Count - 2] > v[v.Count - 1]) {
                int a = v.Count - 2, b = v.Count - 1;
                double ww = wt[a] + wt[b];
                v[a] = ww > 0 ? (v[a] * wt[a] + v[b] * wt[b]) / ww : (v[a] + v[b]) / 2; wt[a] = ww; cnt[a] += cnt[b];
                v.RemoveAt(b); wt.RemoveAt(b); cnt.RemoveAt(b);
            }
        }
        var o = new double[to - from]; int k = 0;
        for (int j = 0; j < v.Count; j++) for (int c = 0; c < cnt[j]; c++) o[k++] = inc ? v[j] : -v[j];
        return o;
    }
    static double Cost(double[] y, double[] w, double[] f, int from) {
        double s = 0; for (int i = 0; i < f.Length; i++) { double e = y[from + i] - f[i]; s += w[from + i] * e * e; } return s;
    }
    static double[] Join(double[] a, double[] b, double[] d) {
        int n = a.Length + b.Length + (d == null ? 0 : d.Length); var o = new double[n]; int k = 0;
        foreach (double x in a) o[k++] = x; foreach (double x in b) o[k++] = x;
        if (d != null) foreach (double x in d) o[k++] = x;
        return o;
    }
    // Monotone par segments : K = 0 (croissant), 1 (croissant puis decroissant) ou 2 (croissant, decroissant, croissant).
    // Cout = somme ponderee des ecarts au carre + K x pen ; un changement de sens n est admis que sur une chute nette
    // (sommet - creux > minDrop) entre deux points fiables (encadres). Renvoie { K, t1, t2, cout, f0 ... fn-1 } :
    // segments [0, t1), [t1, t2), [t2, n).
    public static double[] SegFit(double[] y, double[] w, bool[] reliable, double pen, double minDrop) {
        int n = y.Length;
        double[] best = Pava(y, w, 0, n, true);
        double bestCost = Cost(y, w, best, 0); int bk = 0, bt1 = n, bt2 = n;
        for (int t1 = 1; t1 < n; t1++) {
            double[] a = Pava(y, w, 0, t1, true), b = Pava(y, w, t1, n, false);
            // la montee finit sur le sommet (a[t1-1] >= b[0]) : segments sans montee cachee dans la descente
            if (b[0] > a[t1 - 1] || a[t1 - 1] - b[b.Length - 1] <= minDrop || !reliable[t1 - 1] || !reliable[n - 1]) continue;
            double c = Cost(y, w, a, 0) + Cost(y, w, b, t1) + pen;
            if (c < bestCost) { bestCost = c; bk = 1; bt1 = t1; bt2 = n; best = Join(a, b, null); }
        }
        for (int t1 = 1; t1 < n - 1; t1++) {
            double[] a = Pava(y, w, 0, t1, true);
            if (!reliable[t1 - 1]) continue;
            double ca = Cost(y, w, a, 0);
            for (int t2 = t1 + 1; t2 < n; t2++) {
                double[] b = Pava(y, w, t1, t2, false);
                if (b[0] > a[t1 - 1] || a[t1 - 1] - b[b.Length - 1] <= minDrop || !reliable[t2 - 1]) continue;
                double[] d = Pava(y, w, t2, n, true);
                if (d[0] < b[b.Length - 1]) continue;            // la descente finit sur le creux
                double c = ca + Cost(y, w, b, t1) + Cost(y, w, d, t2) + 2 * pen;
                if (c < bestCost) { bestCost = c; bk = 2; bt1 = t1; bt2 = t2; best = Join(a, b, d); }
            }
        }
        var res = new double[4 + n]; res[0] = bk; res[1] = bt1; res[2] = bt2; res[3] = bestCost;
        for (int i = 0; i < n; i++) res[4 + i] = best[i];
        return res;
    }
}
'@ -ErrorAction Stop
    $script:CurveFitOk = $true
} catch { }

# Index de bibliotheque : parcours rapide dans un thread .NET (pas de PowerShell en arriere-plan),
# recherche en memoire instantanee, persistance dans un fichier TSV local.
$script:FastIndexOk = $false
try {
    Add-Type -TypeDefinition @'
using System;
using System.IO;
using System.Text;
using System.Threading;
using System.Collections.Generic;
public class IdxEntry { public string Rel; public long Size; public string Kind; }
// 12.13 (memoire de la Bibliotheque) : fiche compacte. Table a cles fixes (schema partage par toutes les fiches d un
// meme genre) qui se lit et s ecrit depuis PowerShell comme une Hashtable ($f.Cle, $f['Cle'], ContainsKey, Keys, Count,
// Remove, Clone) : les valeurs sont rangees dans un tableau, au rang de leur cle, sans les compartiments d une
// Hashtable (888 octets pour 13 cles, 2 136 pour 29). Nom de cle : casse indifferente. Cle hors du schema : table
// d appoint, creee au besoin. 32 cles au plus par schema (masque des cles presentes).
public sealed class GwSchema {
    public readonly string[] Names;
    readonly Dictionary<string, int> idx;
    public GwSchema(string[] names) {
        if (names == null || names.Length == 0 || names.Length > 32) throw new ArgumentException("names");
        Names = (string[])names.Clone();
        idx = new Dictionary<string, int>(StringComparer.OrdinalIgnoreCase);
        for (int i = 0; i < Names.Length; i++) idx.Add(Names[i], i);
    }
    public int Find(object key) { string s = key as string; int i; return (s != null && idx.TryGetValue(s, out i)) ? i : -1; }
}
public sealed class GwRec : System.Collections.IDictionary, ICloneable {
    readonly GwSchema sc; readonly object[] v; uint mask; System.Collections.Hashtable extra;
    public GwRec(GwSchema schema) {
        if (schema == null) throw new ArgumentNullException("schema");
        sc = schema; v = new object[schema.Names.Length];
    }
    // Fiche tiree d une table : cles du schema dans le tableau, les autres dans la table d appoint
    public static GwRec From(GwSchema schema, System.Collections.IDictionary h) { return From(schema, h, null, null); }
    // La meme, les textes non vides des cles poolKeys (cles du schema) gardes en un seul exemplaire dans pool, par
    // valeur : texte deja connu, la fiche prend l exemplaire de la table ; sinon la table prend le sien
    public static GwRec From(GwSchema schema, System.Collections.IDictionary h, System.Collections.Hashtable pool, string[] poolKeys) {
        var r = new GwRec(schema);
        if (h != null) foreach (System.Collections.DictionaryEntry e in h) r[e.Key] = e.Value;
        if (pool != null && poolKeys != null) {
            foreach (string k in poolKeys) {
                int i = schema.Find(k);
                if (i < 0 || (r.mask & (1u << i)) == 0) continue;
                string s = r.v[i] as string;
                if (s == null || s.Length == 0) continue;
                object t = pool[s];
                if (t == null) pool[s] = s; else r.v[i] = t;
            }
        }
        return r;
    }
    public object this[object key] {
        get {
            int i = sc.Find(key);
            if (i >= 0) return (mask & (1u << i)) != 0 ? v[i] : null;
            return (extra == null || key == null) ? null : extra[key];
        }
        set {
            int i = sc.Find(key);
            if (i >= 0) { v[i] = value; mask |= 1u << i; return; }
            if (key == null) throw new ArgumentNullException("key");
            if (extra == null) extra = new System.Collections.Hashtable(StringComparer.CurrentCultureIgnoreCase);
            extra[key] = value;
        }
    }
    public bool Contains(object key) {
        int i = sc.Find(key);
        if (i >= 0) return (mask & (1u << i)) != 0;
        return extra != null && key != null && extra.ContainsKey(key);
    }
    public bool ContainsKey(object key) { return Contains(key); }
    public void Add(object key, object value) { if (Contains(key)) throw new ArgumentException("key"); this[key] = value; }
    public void Remove(object key) {
        int i = sc.Find(key);
        if (i >= 0) { v[i] = null; mask &= ~(1u << i); return; }
        if (extra != null && key != null) extra.Remove(key);
    }
    public void Clear() { Array.Clear(v, 0, v.Length); mask = 0; extra = null; }
    public int Count { get { int n = 0; for (uint m = mask; m != 0; m &= m - 1) n++; return n + (extra == null ? 0 : extra.Count); } }
    public bool IsFixedSize { get { return false; } }
    public bool IsReadOnly { get { return false; } }
    public bool IsSynchronized { get { return false; } }
    public object SyncRoot { get { return this; } }
    List<System.Collections.DictionaryEntry> Entries() {
        var l = new List<System.Collections.DictionaryEntry>();
        for (int i = 0; i < v.Length; i++) if ((mask & (1u << i)) != 0) l.Add(new System.Collections.DictionaryEntry(sc.Names[i], v[i]));
        if (extra != null) foreach (System.Collections.DictionaryEntry e in extra) l.Add(e);
        return l;
    }
    public System.Collections.ICollection Keys { get { var l = Entries(); var a = new object[l.Count]; for (int i = 0; i < a.Length; i++) a[i] = l[i].Key; return a; } }
    public System.Collections.ICollection Values { get { var l = Entries(); var a = new object[l.Count]; for (int i = 0; i < a.Length; i++) a[i] = l[i].Value; return a; } }
    public void CopyTo(Array array, int index) { foreach (System.Collections.DictionaryEntry e in Entries()) array.SetValue(e, index++); }
    sealed class Walk : System.Collections.IDictionaryEnumerator {
        readonly List<System.Collections.DictionaryEntry> l; int p = -1;
        public Walk(List<System.Collections.DictionaryEntry> list) { l = list; }
        public bool MoveNext() { return ++p < l.Count; }
        public void Reset() { p = -1; }
        public object Current { get { return l[p]; } }
        public System.Collections.DictionaryEntry Entry { get { return l[p]; } }
        public object Key { get { return l[p].Key; } }
        public object Value { get { return l[p].Value; } }
    }
    public System.Collections.IDictionaryEnumerator GetEnumerator() { return new Walk(Entries()); }
    System.Collections.IEnumerator System.Collections.IEnumerable.GetEnumerator() { return new Walk(Entries()); }
    public object Clone() {
        var r = new GwRec(sc);
        Array.Copy(v, r.v, v.Length); r.mask = mask;
        if (extra != null) r.extra = (System.Collections.Hashtable)extra.Clone();
        return r;
    }
}
public static class FastIndex {
    static readonly object sync = new object();
    static List<IdxEntry> entries = new List<IdxEntry>();
    static HashSet<string> imgExt = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
    static HashSet<string> docExt = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
    public static volatile bool Busy;
    public static volatile int Scanned;
    public static string Error;
    public static string Root = "";
    public static DateTime Built = DateTime.MinValue;
    public static double LastBuildSeconds;
    public static int LastTotal;
    public static void SetExt(string[] img, string[] doc) {
        imgExt = new HashSet<string>(img, StringComparer.OrdinalIgnoreCase);
        docExt = new HashSet<string>(doc, StringComparer.OrdinalIgnoreCase);
    }
    public static string KindOf(string name) {
        string e = Path.GetExtension(name);
        if (string.Equals(e, ".zip", StringComparison.OrdinalIgnoreCase)) return "zip";
        if (imgExt.Contains(e)) return "image";
        if (docExt.Contains(e)) return "doc";
        return "other";
    }
    public static int Count { get { lock (sync) { return entries.Count; } } }
    public static void StartBuild(string root, string outFile) {
        if (Busy) return;
        Busy = true; Scanned = 0; Error = null;
        Thread t = new Thread(delegate() {
            DateTime t0 = DateTime.Now;
            List<IdxEntry> list = new List<IdxEntry>();
            try {
                string r = root.TrimEnd('\\');
                int rootLen = r.Length + 1;
                Stack<DirectoryInfo> stack = new Stack<DirectoryInfo>();
                stack.Push(new DirectoryInfo(r));
                while (stack.Count > 0) {
                    DirectoryInfo d = stack.Pop();
                    try {
                        foreach (FileSystemInfo fsi in d.EnumerateFileSystemInfos()) {
                            if ((fsi.Attributes & FileAttributes.Directory) != 0) {
                                if ((fsi.Attributes & FileAttributes.ReparsePoint) == 0) stack.Push((DirectoryInfo)fsi);
                            } else {
                                FileInfo fi = (FileInfo)fsi;
                                string full = fi.FullName;
                                IdxEntry en = new IdxEntry();
                                en.Rel = full.Length > rootLen ? full.Substring(rootLen) : fi.Name;
                                en.Size = fi.Length; en.Kind = KindOf(fi.Name);
                                list.Add(en);
                                Scanned = list.Count;
                            }
                        }
                    } catch (Exception) { }
                }
                list.Sort(delegate(IdxEntry a, IdxEntry b) { return string.Compare(a.Rel, b.Rel, StringComparison.OrdinalIgnoreCase); });
                lock (sync) { entries = list; Root = r; Built = DateTime.Now; }
                LastBuildSeconds = (DateTime.Now - t0).TotalSeconds;
                Save(outFile);
            } catch (Exception ex) { Error = ex.Message; }
            finally { Busy = false; }
        });
        t.IsBackground = true;
        t.Start();
    }
    public static void Save(string file) {
        string dir = Path.GetDirectoryName(file);
        if (!Directory.Exists(dir)) Directory.CreateDirectory(dir);
        using (StreamWriter w = new StreamWriter(file, false, new UTF8Encoding(false))) {
            lock (sync) {
                w.WriteLine("#GWIDX1\t" + Root + "\t" + Built.Ticks.ToString());
                foreach (IdxEntry e in entries) w.WriteLine(e.Rel + "\t" + e.Size.ToString() + "\t" + e.Kind);
            }
        }
    }
    public static bool Load(string file, string root) {
        if (!File.Exists(file)) return false;
        List<IdxEntry> list = new List<IdxEntry>();
        string r = root.TrimEnd('\\'); DateTime built = File.GetLastWriteTime(file);
        using (StreamReader rd = new StreamReader(file, Encoding.UTF8)) {
            string line = rd.ReadLine();
            if (line == null || !line.StartsWith("#GWIDX1")) return false;
            string[] h = line.Split('\t');
            if (h.Length >= 3) { long ticks; if (long.TryParse(h[2], out ticks)) built = new DateTime(ticks); }
            while ((line = rd.ReadLine()) != null) {
                string[] p = line.Split('\t');
                if (p.Length < 3) continue;
                IdxEntry e = new IdxEntry(); e.Rel = p[0]; long sz; long.TryParse(p[1], out sz); e.Size = sz; e.Kind = p[2];
                list.Add(e);
            }
        }
        lock (sync) { entries = list; Root = r; Built = built; }
        return true;
    }
    public static IdxEntry[] Search(string query, bool imgOnly, int max) {
        string[] words = query.Split(new char[] { ' ' }, StringSplitOptions.RemoveEmptyEntries);
        List<IdxEntry> res = new List<IdxEntry>(); int total = 0;
        lock (sync) {
            foreach (IdxEntry e in entries) {
                if (imgOnly && e.Kind != "image" && e.Kind != "zip") continue;
                bool ok = true;
                foreach (string w in words) { if (e.Rel.IndexOf(w, StringComparison.OrdinalIgnoreCase) < 0) { ok = false; break; } }
                if (!ok) continue;
                total++;
                if (res.Count < max) res.Add(e);
            }
        }
        LastTotal = total;
        return res.ToArray();
    }
}
'@ -ErrorAction Stop
    [FastIndex]::SetExt([string[]]$script:ImgExt, [string[]]$script:DocExt)
    $script:FastIndexOk = $true
} catch { }
