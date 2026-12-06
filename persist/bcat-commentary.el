;;; bcat-commentary.el --- Commentary documents for verses (Buddhist CAT) -*- lexical-binding: t -*-

;; This file is not part of GNU Emacs.

;;; Commentary:
;; §5.74, Carsten 30.10.: the MSA reading — Sanskrit and Tibetan verse
;; read together (the bilingual pair, bcat-sentence.el, verse mode), and
;; Sthiramati's commentary (Tibetan only) as a document of its own per
;; verse, linked both ways; C-c u G analyses both and puts both on the
;; reMarkable.
;;
;; Sthiramati comments pāda by pāda: he quotes a verse line as a lemma
;; („ji ltar chu yi snod chag na/ /“), then explains it („… zhes bya ba
;; smos te/ …“), now and then with his own reading of the verse
;; („mi snang bzhin“ for „mi snang ba“).  `bcat-commentary-lemma'
;; recognises the lemmata by their syllables — no AI.

;;; Code:

(require 'cl-lib)
(require 'subr-x)
(require 'bcat-sentence)
(require 'bcat-template)
(require 'bcat-analysis)

(require 'bcat-status)
(require 'bcat-parallel)

(declare-function tibetan-analysis-make-short-name "tibetan-analysis-persist" (source-file))
(declare-function tibetan-analysis--read-source-metadata "tibetan-analysis-claude" (source-file))
(declare-function tibetan-discussion--submit "tibetan-translation-discussion" (kind file prompts land &optional fail))
(defvar tibetan-dharmamitra-sentence-request-delay)
(declare-function bcat-dossier-landed "bcat-dossier" (doc))
(declare-function tibetan-dharmamitra-api-limit-reached-p "tibetan-dharmamitra-api" ())
(declare-function tibetan-sentence--filepath "tibetan-sentence-persist" (sent-num &optional folder source-file))
(declare-function tibetan-sentence--source-file-from-analysis "tibetan-sentence-persist" (analysis-file))
(declare-function bcat-zettel-link-document "bcat-zettel" (text &optional source-file))
(declare-function tibetan-handout--quote-function-p "tibetan-handout" (syl))
(declare-function bcat-verbs-forms "bcat-verbs" (form))

;; ----------------------------------------------------------------------------
;; Lemmata
;; ----------------------------------------------------------------------------

(defconst bcat-commentary--quote-markers '("zhes" "ces" "shes")
  "Syllables that close a quotation („… zhes bya ba“).")

(defun bcat-commentary--syllables (wylie)
  "The syllables of WYLIE, shad and spaces dropped."
  (split-string (replace-regexp-in-string "/" " " (or wylie "")) "[ \t\n]+" t))

(defun bcat-commentary--strip-quote (syllables)
  "SYLLABLES without a closing quote marker and what follows it — the
lemma before „zhes bya ba“."
  (let ((pos (cl-position-if (lambda (s) (member s bcat-commentary--quote-markers))
                             syllables)))
    (if (and pos (> pos 0)) (cl-subseq syllables 0 pos) syllables)))

(defun bcat-commentary--lcs (a b)
  "The matched index pairs ((I . J) …) of a longest common subsequence
of the lists A and B, in order."
  (let* ((n (length a)) (m (length b))
         (av (vconcat a)) (bv (vconcat b))
         (d (make-vector (* (1+ n) (1+ m)) 0)))
    (cl-flet ((at (i j) (aref d (+ (* i (1+ m)) j))))
      (cl-loop for i from (1- n) downto 0 do
               (cl-loop for j from (1- m) downto 0 do
                        (aset d (+ (* i (1+ m)) j)
                              (if (equal (aref av i) (aref bv j))
                                  (1+ (at (1+ i) (1+ j)))
                                (max (at (1+ i) j) (at i (1+ j)))))))
      (let ((i 0) (j 0) (out '()))
        (while (and (< i n) (< j m))
          (cond ((equal (aref av i) (aref bv j))
                 (push (cons i j) out)
                 (setq i (1+ i) j (1+ j)))
                ((>= (at (1+ i) j) (at i (1+ j))) (setq i (1+ i)))
                (t (setq j (1+ j)))))
        (nreverse out)))))

(defconst bcat-commentary--nominal-particles '("pa" "po" "ba" "bo" "ma" "mo")
  "The nominal particles a word quoted without the sentence-final
particle shows in its place: chen no → chen po, snang ngo → snang ba
\(`bcat-commentary--citation-form-p').")

(defun bcat-commentary--final-particle-p (syllable before)
  "Non-nil when SYLLABLE is the sentence-final particle (slar bsdu) after
the syllable BEFORE: it repeats BEFORE's final consonant (chen no, snang
ngo, thob bo, lags so), „to“ where the da drag stood (gyur to).  „mo“
after chen is none.  After a vowel the particle is no syllable of its
own (pa'o)."
  (and (stringp syllable) (stringp before)
       (let ((case-fold-search nil))
         (cond ((equal syllable "to") (string-match-p "[nrl]\\'" before))
               ((string-match "\\`\\(ng\\|[gdnbmrls]\\)o\\'" syllable)
                (let ((c (match-string 1 syllable)))
                  (and (string-suffix-p c before)
                       ;; snang go: -ng is not -g
                       (not (and (equal c "g") (string-suffix-p "ng" before))))))))))

(defun bcat-commentary--citation-form-p (ls vs before)
  "Non-nil when the syllables LS a lemma closes with are the pāda's
closing syllables VS without its sentence-final particle — BEFORE: the
syllable of the pāda before VS.  6.12. (Prüfung MSA IX.64, ⟦1886⟧:
„D4034 reads /po/ for /no/“): a pāda that closes its sentence ends in
the particle (thabs chen no); quoted before „zhes bya ba“ the particle
falls away and the word stands whole (thabs chen po, snang ba for snang
ngo, yin pa for yin pa'o) — how a line is quoted, no reading."
  (and ls (null (cdr ls)) vs (null (cdr vs))
       (let ((l (car ls)) (v (car vs)))
         (or (and (member l bcat-commentary--nominal-particles)
                  (bcat-commentary--final-particle-p v before))
             (equal v (concat l (if (string-suffix-p "'" l) "o" "'o")))))))

(defun bcat-commentary--readings (lemma verse pairs)
  "Where the LEMMA syllables differ from the VERSE syllables between the
matches PAIRS: ((LEMMA-WORDS . VERSE-WORDS) …), each side joined, \"\"
when empty.  The verse's words before the first and after the last
match count only when the lemma has words there too — a lemma may
quote part of a pāda.  The pāda's sentence-final particle a lemma
leaves off at its end is no reading (`bcat-commentary--citation-form-p')."
  (let ((out '()) (i0 0) (j0 0) (k 0) (last (length pairs)))
    (dolist (pr (append pairs (list (cons (length lemma) (length verse)))))
      (let ((ls (cl-subseq lemma i0 (car pr)))
            (vs (cl-subseq verse j0 (cdr pr))))
        (when (and (or ls (and vs (> k 0) (< k last)))
                   (not (and (= k last) (> j0 0)
                             (bcat-commentary--citation-form-p ls vs (nth (1- j0) verse)))))
          (push (cons (string-join ls " ") (string-join vs " ")) out)))
      (setq i0 (1+ (car pr)) j0 (1+ (cdr pr)) k (1+ k)))
    (nreverse out)))

(defun bcat-commentary-lemma (wylie padas)
  "(PADA-NUM . READINGS) when the commentary segment WYLIE is the lemma
of one of PADAS ((NUM . WYLIE) …, the verse lines), else nil.  A lemma
consists of the pāda's wording — a closing „zhes bya ba …“ aside — and
covers most of it: at least three quarters of its syllables stand in
the pāda (in order), and they make at least three fifths of the pāda.
An explanation that takes up the pāda's words among many others is no
lemma.  READINGS: `bcat-commentary--readings'."
  (let ((s (bcat-commentary--strip-quote (bcat-commentary--syllables wylie)))
        (best nil))
    (when (>= (length s) 2)
      (dolist (p padas)
        (let* ((v (bcat-commentary--syllables (cdr p)))
               (pairs (bcat-commentary--lcs s v))
               (l (length pairs)))
          (when (and (>= l (min 3 (length v)))
                     (>= l (* 0.75 (length s)))
                     (>= l (* 0.6 (length v)))
                     (or (null best) (> l (nth 1 best))))
            (setq best (list (car p) l v pairs))))))
    (when best
      (cons (nth 0 best) (bcat-commentary--readings s (nth 2 best) (nth 3 best))))))

(defun bcat-commentary--marked-quotation (syllables next)
  "The quoted words of a segment marked as a quotation: its SYLLABLES
before a quote marker, or all of them when the NEXT segment's syllables
begin with one (`… yin te/ /' `zhes bya ba la/'); nil when unmarked or
when the segment begins with the marker (the explanation after it)."
  (let ((pos (cl-position-if (lambda (s) (member s bcat-commentary--quote-markers))
                             syllables)))
    (cond ((and pos (> pos 0)) (cl-subseq syllables 0 pos))
          ((and (null pos) (member (car next) bcat-commentary--quote-markers)) syllables))))

(defun bcat-commentary-lemmata (segments padas &optional bhasya following)
  "The lemmata among the commentary SEGMENTS ((NUM . WYLIE) …, in
order): ((NUM PADA . READINGS) …).  A segment is a lemma when it
consists of a pāda's wording (`bcat-commentary-lemma', READINGS its
readings), or — MSA IX.60: Sthiramati quotes in his own wording and
word order, often part of a pāda — when it is marked as a quotation
\(`bcat-commentary--marked-quotation') and at least half of the quoted
words, two at least, stand in one pāda (in order), more of them than in
the BHASYA (Wylie strings: a quotation of the bhāṣya is no verse lemma);
READINGS is then `free'.  FOLLOWING: the pādas of the verse that
follows (5.12.) — a segment that consists of the wording of one is its
lemma; a free quotation of that verse is not looked for (its words
stand in many a sentence — Claude sees the verse in the request)."
  (let ((bseq (cl-mapcan #'bcat-commentary--syllables (copy-sequence bhasya)))
        (out '()))
    (cl-loop for (seg . rest) on segments
             for next = (and rest (bcat-commentary--syllables (cdar rest)))
             do (let ((hit (or (bcat-commentary-lemma (cdr seg) (append padas following))
                               (let ((q (bcat-commentary--marked-quotation
                                         (bcat-commentary--syllables (cdr seg)) next))
                                     (best nil))
                                 (when (>= (length q) 2)
                                   (dolist (p padas)
                                     (let ((l (length (bcat-commentary--lcs
                                                       q (bcat-commentary--syllables (cdr p))))))
                                       (when (or (null best) (> l (cdr best)))
                                         (setq best (cons (car p) l)))))
                                   (when (and best (>= (cdr best) 2)
                                              (>= (cdr best) (* 0.5 (length q)))
                                              (> (cdr best) (length (bcat-commentary--lcs q bseq))))
                                     (cons (car best) 'free)))))))
                  (when hit (push (cons (car seg) hit) out))))
    (nreverse out)))

(defun bcat-commentary--free-p (readings)
  "Non-nil when READINGS of a lemma say a free quotation: `free', or
\(free PADA) — a line of a half-verse quoted in lines of its own
\(`bcat-commentary-divided')."
  (or (eq readings 'free) (eq (car-safe readings) 'free)))

(defun bcat-commentary--same-word-p (a b)
  "Non-nil when the syllables A and B are one word: the same syllable,
or two stems of one verb in Hill's table (bsdu ba, bsdus pa)."
  (or (equal a b)
      (let ((verbs (and (fboundp 'bcat-verbs-forms)
                        (mapcar (lambda (e) (plist-get e :lemma)) (bcat-verbs-forms a)))))
        (and verbs
             (cl-intersection verbs
                              (mapcar (lambda (e) (plist-get e :lemma)) (bcat-verbs-forms b))
                              :test #'equal)
             t))))

(defun bcat-commentary--word-of-the-other-line-p (lemma own other)
  "Non-nil when the quoted line LEMMA holds a word of the pāda OTHER
that the pāda OWN — the line it is the lemma of — lacks (all three:
lists of syllables).  Only words that carry content count
\(`tibetan-handout--quote-function-p': no particle, no nominaliser, no
quote marker), each word once: what OWN has is taken away first."
  (require 'tibetan-handout)
  (let ((rest (cl-remove-if #'tibetan-handout--quote-function-p lemma)))
    (dolist (v own)
      (setq rest (cl-remove v rest :test #'bcat-commentary--same-word-p :count 1)))
    (and (cl-some (lambda (r) (cl-member r other :test #'bcat-commentary--same-word-p)) rest)
         t)))

(defun bcat-commentary--partner (pada groups)
  "The pāda that makes a half-verse with the pāda PADA (its number): in
PADA's verse — GROUPS, the pādas ((NUM . WYLIE) …) verse by verse — the
second line to the first, the fourth to the third, and back; (NUM .
WYLIE).  nil for a verse with an odd number of lines and for a pāda of
no group."
  (cl-loop for group in groups
           for i = (cl-position pada group :key #'car)
           when i return (and (cl-evenp (length group)) (nth (logxor i 1) group))))

(defun bcat-commentary-divided (lemmata wylies groups)
  "LEMMATA ((SEG PADA . READINGS) …) with the half-verses told that the
commentary quotes in lines of its own.  6.12.2026, second review of MSA
IX.65: D4034 carries a translation of the verse of its own — „sangs
rgyas sku yang bsdu ba ni / sku gsum du yang shes par bya“ for D4026's
„sku gsum dag gis sangs rgyas kyi / sku bsdus par ni shes bya ste“ —,
and the lemma lines set its first line against pāda 504 and its second
against 505, „not verbatim“ each: line against line, where the two
translations divide the words of the half-verse otherwise over its
lines.  Two free quotations in segments that follow each other (WYLIES:
the Section's segments ((NUM . WYLIE) …) in order) whose pādas make one
half-verse (`bcat-commentary--partner' in GROUPS), each about as long
as its pāda (half to one and a half times its syllables — a line of
verse, not a sentence of prose that takes up the verse's words: the
bhāṣya on XI.15), one of them with a word of the other's pāda that its
own lacks (`bcat-commentary--word-of-the-other-line-p'): each gets
READINGS (free PARTNER) — the lemma of both lines.  Every other lemma
stays as it is."
  (let* ((order (mapcar #'car wylies))
         (pada-syllables (lambda (pada)
                           (bcat-commentary--syllables
                            (cdr (cl-some (lambda (group) (assq pada group)) groups)))))
         (line-syllables (lambda (a)
                           (bcat-commentary--strip-quote
                            (bcat-commentary--syllables (cdr (assq (car a) wylies))))))
         (line-p
          ;; a free quotation about as long as its pāda: a line of verse,
          ;; no sentence of prose that takes up the verse's words
          (lambda (a)
            (and (eq (cddr a) 'free)
                 (let ((n (length (funcall line-syllables a)))
                       (m (length (funcall pada-syllables (cadr a)))))
                   (and (> m 0) (<= (* 2 m) (* 4 n)) (<= (* 2 n) (* 3 m)))))))
         (pair-of
          ;; the lemma that with A quotes a half-verse in two lines
          (lambda (a)
            (and (funcall line-p a)
                 (let ((partner (bcat-commentary--partner (cadr a) groups))
                       (pos (cl-position (car a) order)))
                   (and partner pos
                        (cl-find-if (lambda (b)
                                      (and (funcall line-p b)
                                           (eql (cadr b) (car partner))
                                           (let ((q (cl-position (car b) order)))
                                             (and q (= 1 (abs (- q pos)))))))
                                    lemmata))))))
         (crossing
          ;; A's line with a word of B's pāda
          (lambda (a b)
            (bcat-commentary--word-of-the-other-line-p
             (funcall line-syllables a)
             (funcall pada-syllables (cadr a))
             (funcall pada-syllables (cadr b))))))
    (mapcar (lambda (a)
              (let ((b (funcall pair-of a)))
                (if (and b (or (funcall crossing a b) (funcall crossing b a)))
                    (list (car a) (cadr a) 'free (cadr b))
                  a)))
            lemmata)))

(defconst bcat-commentary--free-readings '("in his own wording" "not verbatim")
  "A free quotation as the *Lemma:* lines say it — of a commentator, of
a witness (`bcat-commentary-reading-text').")

(defconst bcat-commentary--divided-reading "the two lines divided otherwise"
  "What the *Lemma:* line of a half-verse quoted in lines of its own adds
to the free reading (`bcat-commentary-divided').")

(defun bcat-commentary-reading-text (readings &optional reader)
  "READINGS of a lemma as text: „verbatim“ without any; for a free
quotation (`free') „in his own wording“, of a witness „not verbatim“ —
of a half-verse quoted in lines of its own ((free PADA),
`bcat-commentary-divided') with „, the two lines divided otherwise“;
else who reads what for the verse's wording.  READER (NAME . WITNESS,
`bcat-commentary--reader') is who: the commentator — or the witness the
commentary source names (5.12., review of MSA IX.64: „Sthiramati reads
/po/ for /no/“ and „in his own wording“ of quotations in D4034, a
commentary kept in Tibetan translation — the wording is its
translators')."
  (cond
   ((null readings) "verbatim")
   ((bcat-commentary--free-p readings)
    (concat (if (cdr reader) (nth 1 bcat-commentary--free-readings)
              (nth 0 bcat-commentary--free-readings))
            ;; (free PADA): a line of a half-verse quoted in lines of its own
            (if (consp readings) (concat ", " bcat-commentary--divided-reading) "")))
   (t
    (concat (if (car reader) (concat (car reader) " ") "")
            (mapconcat (lambda (r)
                         (cond ((string-empty-p (cdr r)) (format "adds /%s/" (car r)))
                               ((string-empty-p (car r)) (format "omits /%s/" (cdr r)))
                               (t (format "reads /%s/ for /%s/" (car r) (cdr r)))))
                       readings "; ")))))

(defun bcat-commentary-relabelled (text reader)
  "TEXT of a commentary document with its *Lemma:* lines in the wording
READER has (`bcat-commentary-reading-text'): a document written before
5.12. says „in his own wording“ and „Sthiramati reads …“ of every
commentary.  Only what follows the last „ — “ of a lemma line: a free
quotation as READER has it, the one who reads, adds or omits as READER's
name.  TEXT itself when nothing changes.  C-c u L."
  (let ((case-fold-search nil) (start 0) (out '()) (changed nil)
        (free (bcat-commentary-reading-text 'free reader)))
    (while (string-match "^\\*Lemma:\\* [^\n]* — \\([^\n]*\\)$" text start)
      (let* ((beg (match-beginning 1)) (end (match-end 1))
             (tail (match-string 1 text))
             (new (cond ((member tail bcat-commentary--free-readings) free)
                        ;; „in his own wording, the two lines divided otherwise“
                        ((cl-some (lambda (f)
                                    (and (string-prefix-p (concat f ", ") tail)
                                         (concat free (substring tail (length f)))))
                                  bcat-commentary--free-readings))
                        ((string-match "\\`\\(?:[^/]*? \\)?\\(\\(?:reads\\|adds\\|omits\\) /.*\\)\\'" tail)
                         (concat (if (car reader) (concat (car reader) " ") "") (match-string 1 tail)))
                        (t tail))))
        (push (substring text start beg) out)
        (push new out)
        (unless (equal new tail) (setq changed t))
        (setq start end)))
    (if (not changed)
        text
      (push (substring text start) out)
      (apply #'concat (nreverse out)))))

(defun bcat-commentary-reread (text reading-of reader)
  "TEXT of a commentary document with the readings its *Lemma:* lines
state as they are found today.  A line that says who reads, adds or
omits what is given what READING-OF finds — a function of the line's
segment and the pāda it names (`bcat-commentary--rereader'): (t .
READINGS), as text in READER's name (`bcat-commentary-reading-text',
„verbatim“ without a reading).  A line without a reading (verbatim, a
free quotation) is not asked about; a line READING-OF answers with nil
— the segment does not give that pāda's wording — stays.  TEXT itself
when nothing changes.  6.12. (Prüfung MSA IX.64, ⟦1886⟧): a document
written before says „D4034 reads /po/ for /no/“ of a pāda quoted without
its sentence-final particle (`bcat-commentary--citation-form-p'), and
a fetch was the only way to a line found anew.  C-c u L."
  (let ((case-fold-search nil) (pos 0) (from 0) (out '()) (changed nil))
    (while (string-match "^\\*\\*\\* Segment \\([0-9]+\\)\\(?:[ \t][^\n]*\\)?$" text pos)
      (let* ((seg (string-to-number (match-string 1 text)))
             (start (match-end 0))
             (end (if (string-match "^\\*\\{1,3\\} " text start) (match-beginning 0) (length text))))
        (when (and (string-match "^\\*Lemma:\\* [^\n]*?Tib\\. \\([0-9]+\\)[^\n]* — \\([^\n]*\\)$"
                                 text start)
                   (< (match-beginning 0) end))
          (let* ((pada (string-to-number (match-string 1 text)))
                 (beg (match-beginning 2)) (tail-end (match-end 2))
                 (tail (match-string 2 text))
                 (found (and (string-match-p "\\(?:\\`\\| \\)\\(?:reads\\|adds\\|omits\\) /" tail)
                             (funcall reading-of seg pada)))
                 (new (if found (bcat-commentary-reading-text (cdr found) reader) tail)))
            (unless (equal new tail)
              (push (substring text from beg) out)
              (push new out)
              (setq from tail-end changed t))))
        (setq pos end)))
    (if (not changed)
        text
      (push (substring text from) out)
      (apply #'concat (nreverse out)))))

(defun bcat-commentary--line-lemmata (text)
  "The lemmata the *Lemma:* lines of a commentary document's TEXT state,
as far as `bcat-commentary-divided' asks: ((SEG PADA . READINGS) …) —
READINGS `free' for a line that names one pāda and ends in a free
reading, else nil."
  (let ((case-fold-search nil) (pos 0) (out '()))
    (while (string-match "^\\*\\*\\* Segment \\([0-9]+\\)\\(?:[ \t][^\n]*\\)?$" text pos)
      (let* ((seg (string-to-number (match-string 1 text)))
             (start (match-end 0))
             (end (if (string-match "^\\*\\{1,3\\} " text start) (match-beginning 0) (length text))))
        (when (and (string-match "^\\*Lemma:\\* [^\n]*?Tib\\. \\([0-9]+\\)[^\n]* — \\([^\n]*\\)$" text start)
                   (< (match-beginning 0) end))
          (push (cons seg (cons (string-to-number (match-string 1 text))
                                (and (member (match-string 2 text) bcat-commentary--free-readings)
                                     'free)))
                out))
        (setq pos end)))
    (nreverse out)))

(defun bcat-commentary-redivided (text line-of)
  "TEXT of a commentary document with the half-verses told that it
quotes in lines of its own (`bcat-commentary-divided') — a document
written before 6.12. sets each of the two lines against one pāda, „not
verbatim“.  A *Lemma:* line that ends in a free reading is given what
LINE-OF has for its segment: the line of today (what follows „*Lemma:*
“, `bcat-commentary--lemma-line'), or nil — it stays.  A line that
states a reading, and one told already, is not asked about.  TEXT
itself when nothing changes.  C-c u L."
  (let ((case-fold-search nil) (pos 0) (from 0) (out '()) (changed nil))
    (while (string-match "^\\*\\*\\* Segment \\([0-9]+\\)\\(?:[ \t][^\n]*\\)?$" text pos)
      (let* ((seg (string-to-number (match-string 1 text)))
             (start (match-end 0))
             (end (if (string-match "^\\*\\{1,3\\} " text start) (match-beginning 0) (length text))))
        (when (and (string-match "^\\*Lemma:\\* \\([^\n]* — \\([^\n]*\\)\\)$" text start)
                   (< (match-beginning 0) end))
          (let* ((beg (match-beginning 1)) (line-end (match-end 1))
                 (old (match-string 1 text))
                 (new (and (member (match-string 2 text) bcat-commentary--free-readings)
                           (funcall line-of seg))))
            (when (and new (not (equal new old)))
              (push (substring text from beg) out)
              (push new out)
              (setq from line-end changed t))))
        (setq pos end)))
    (if (not changed)
        text
      (push (substring text from) out)
      (apply #'concat (nreverse out)))))

;; ----------------------------------------------------------------------------
;; Sources, Sections, files
;; ----------------------------------------------------------------------------

(defun bcat-commentary--header-path (file key)
  "FILE's #+KEY: path resolved relative to FILE, or nil."
  (let ((v (and file (bcat-sentence--header-value file key))))
    (and v (expand-file-name v (file-name-directory (expand-file-name file))))))

(defun bcat-commentary-sources (source-file)
  "The commentary sources of the verse SOURCE-FILE in the order named:
every #+CAT_COMMENTARY of the Sanskrit source (for the Tibetan one, of
its parallel).  22.11.: a verse may have several — the bhāṣya (the
Tibetan source of the pair itself, `bcat-commentary-bhasya-p') and a
commentator, Sthiramati or Phywa pa."
  (let ((lead (if (equal (bcat-sentence-template-name source-file) "bilingual-tibetan")
                  (bcat-sentence-parallel-source source-file)
                source-file)))
    (and lead
         (mapcar (lambda (v) (expand-file-name v (file-name-directory (expand-file-name lead))))
                 (bcat-sentence--header-values lead "CAT_COMMENTARY")))))

(defun bcat-commentary-bhasya-p (commentary-source)
  "Non-nil when COMMENTARY-SOURCE is the Tibetan source of a pair of
verse sources.  Named as a commentary (Carsten 22.11.: „das tibetische
Bhāṣya analysiert“), its commentary is the bhāṣya: the sentences
around its verses, of each verse Section for that verse alone."
  (equal (bcat-sentence-template-name commentary-source) "bilingual-tibetan"))

(defun bcat-commentary-source (source-file)
  "„The“ commentary source of the verse SOURCE-FILE — the first named
that is a commentator's, not the bhāṣya (`bcat-commentary-sources') —,
or nil: the one the verse files link their lemmata to."
  (cl-find-if-not #'bcat-commentary-bhasya-p (bcat-commentary-sources source-file)))

(defun bcat-commentary-lead (commentary-source)
  "The Sanskrit verse source COMMENTARY-SOURCE comments on
\(#+CAT_COMMENTS_ON; for the bhāṣya, `bcat-commentary-bhasya-p', the
parallel of its source), or nil."
  (or (bcat-commentary--header-path commentary-source "CAT_COMMENTS_ON")
      (and (bcat-commentary-bhasya-p commentary-source)
           (bcat-sentence-parallel-source commentary-source))))

(defun bcat-commentary--section-labels (file)
  "The Section labels of FILE's sentences, in order, each once."
  (delete-dups (delq nil (mapcar (lambda (s) (plist-get s :section-label))
                                 (bcat-sentence--sentences file)))))

(defun bcat-commentary--bare (label)
  "LABEL of a Section without its „Section “."
  (replace-regexp-in-string "\\`Section[ \t]+" "" (or label "")))

(defun bcat-commentary--range (label order)
  "The verse Sections (labels of ORDER, the lead's in order) that the
title of the commentary Section LABEL names at its beginning, or nil
when it is just a verse Section's name or begins with none: „XI.17 dpe
dang sbyar ba“ names XI.17, „XI.15–16 sgyu ma'i mtshan nyid“ XI.15 and
XI.16 — the end of a range in full or as its number alone (Phywa pa on
MSA XI, 22.11.: he comments on pairs of verses under titles of his
own)."
  (let* ((bare (bcat-commentary--bare label))
         (names (mapcar #'bcat-commentary--bare order))
         ;; the longest name the title begins with, at a boundary
         (from (car (sort (cl-remove-if-not
                           (lambda (n)
                             (and (string-prefix-p n bare)
                                  (< (length n) (length bare))
                                  (not (string-match-p "\\`[[:alnum:].]" (substring bare (length n))))))
                           names)
                          (lambda (x y) (> (length x) (length y)))))))
    (when from
      (let* ((rest (substring bare (length from)))
             (to (and (string-match "\\`[ \t]*[–-][ \t]*\\([[:alnum:].]+\\)" rest)
                      (let ((token (match-string 1 rest)))
                        (or (car (member token names))
                            (car (member (concat (replace-regexp-in-string "[0-9]+\\'" "" from) token)
                                         names))))))
             (first (cl-position from names :test #'equal))
             (last (if to (cl-position to names :test #'equal) first)))
        (and first last (<= first last) (cl-subseq order first (1+ last)))))))

(defun bcat-commentary--coverage (lead commentary-source)
  "((SECTION . VERSE-SECTIONS) …) for the Sections of COMMENTARY-SOURCE
in its order: the verse Sections of LEAD each covers — those its title
names (`bcat-commentary--range'); for a Section named like a verse
Section that one and the following ones at which no Section of the
commentary begins (Sthiramati's IX.2 covers IX.3); nil for one that
names none.  Only Sections that have commentary count (not one with a
root verse alone); the bhāṣya's (`bcat-commentary-bhasya-p') cover their
own verse Section and no other."
  (let* (;; its Sections that have commentary — not one with a root
         ;; verse alone
         (own (delete-dups
               (delq nil (mapcar (lambda (s) (and (not (plist-get s :verse)) (plist-get s :section-label)))
                                 (bcat-sentence--sentences commentary-source)))))
         (order (bcat-commentary--section-labels lead)))
    (if (bcat-commentary-bhasya-p commentary-source)
        ;; the bhāṣya of a verse Section is that verse's alone
        (mapcar (lambda (s) (cons s (and (member s order) (list s)))) own)
      (let* ((ranges (mapcar (lambda (s) (cons s (bcat-commentary--range s order))) own))
             (begins (delq nil (mapcar (lambda (r) (if (cdr r) (cadr r) (car (member (car r) order))))
                                       ranges))))
        (mapcar (lambda (r)
                  (cons (car r)
                        (or (cdr r)
                            (let ((pos (cl-position (car r) order :test #'equal)))
                              (and pos (cons (car r)
                                             (cl-loop for l in (nthcdr (1+ pos) order)
                                                      until (member l begins) collect l)))))))
                ranges)))))

(defun bcat-commentary-sections (label lead commentary-source)
  "The Sections of COMMENTARY-SOURCE that comment on the verse Section
LABEL of LEAD, in the commentary's order: every one that covers it
\(`bcat-commentary--coverage') — but a wider one, when a narrower one
covers the verse too, only introduces a group of verses and stands at
the first verse of its range alone (Phywa pa's „XI.15–20 Einleitung“
before „XI.15–16 …“: in the dossier of XI.15, not in all six).  nil
when none covers it (before the commentary's first Section)."
  (let* ((hits (cl-remove-if-not (lambda (c) (member label (cdr c)))
                                 (bcat-commentary--coverage lead commentary-source)))
         (narrow (and hits (apply #'min (mapcar (lambda (c) (length (cdr c))) hits)))))
    (mapcar #'car
            (cl-remove-if-not (lambda (c) (or (= (length (cdr c)) narrow)
                                              (equal label (cadr c))))
                              hits))))

(defun bcat-commentary-section (label lead commentary-source)
  "The Section of COMMENTARY-SOURCE that comments on the verse Section
LABEL of LEAD — of several (`bcat-commentary-sections') the narrowest:
the one of that name, or whose title names it; else the nearest earlier
one — Sthiramati's IX.2 covers IX.3 —, nil before his first."
  (let* ((cover (bcat-commentary--coverage lead commentary-source))
         (sections (bcat-commentary-sections label lead commentary-source))
         (size (lambda (s) (length (cdr (assoc s cover)))))
         (narrow (and sections (apply #'min (mapcar size sections)))))
    (car (last (cl-remove-if-not (lambda (s) (= (funcall size s) narrow)) sections)))))

(defun bcat-commentary--covered (section lead commentary-source)
  "The verse Sections of LEAD that the commentary SECTION covers
\(`bcat-commentary--coverage')."
  (cdr (assoc section (bcat-commentary--coverage lead commentary-source))))

(defun bcat-commentary--verses (section lead commentary-source)
  "The verse sentences (plists) of LEAD in the Sections the commentary
SECTION covers."
  (let ((covered (bcat-commentary--covered section lead commentary-source)))
    (cl-remove-if-not (lambda (s) (and (plist-get s :verse)
                                       (member (plist-get s :section-label) covered)))
                      (bcat-sentence--sentences lead))))

(defun bcat-commentary--following-verses (section lead commentary-source)
  "The verse sentences (plists) of LEAD in the verse Section after the
last one the commentary SECTION covers: the verse that follows.  5.12.,
review of MSA IX.64/65: a commentator goes on to the next verse within
a passage — Sthiramati's Section on IX.64–65 quotes and explains
IX.66ab —, and nothing knew that verse.  nil when none follows, and for
the bhāṣya (`bcat-commentary-bhasya-p'), whose Section is its verse's
alone."
  (unless (bcat-commentary-bhasya-p commentary-source)
    (let* ((covered (bcat-commentary--covered section lead commentary-source))
           (next (and covered
                      (cadr (member (car (last covered))
                                    (bcat-commentary--section-labels lead))))))
      (and next
           (cl-remove-if-not (lambda (s) (and (plist-get s :verse)
                                              (equal (plist-get s :section-label) next)))
                             (bcat-sentence--sentences lead))))))

(defun bcat-commentary--following (section lead commentary-source)
  "The verse that follows the commentary SECTION as its request names it:
\(NAME PADAS . SANSKRIT) — its name („MSA IX.66“), its Tibetan pādas
\((NUM . WYLIE) …) and its Sanskrit lines — or nil
\(`bcat-commentary--following-verses')."
  (let ((next (bcat-commentary--following-verses section lead commentary-source)))
    (and next
         (cons (mapconcat (lambda (v) (plist-get v :verse)) next ", ")
               (cons (bcat-commentary--padas next lead)
                     (cl-loop for v in next
                              append (mapcar (lambda (g) (string-trim (cdr g)))
                                             (plist-get v :segs))))))))

(defun bcat-commentary--sentences (section commentary-source)
  "The sentences of the commentary in SECTION of COMMENTARY-SOURCE — not
the root verses a source may have with it (:VERSE:, Phywa pa's: the
text commented on is the lead's)."
  (cl-remove-if-not (lambda (s) (and (equal section (plist-get s :section-label))
                                     (not (plist-get s :verse))))
                    (bcat-sentence--sentences commentary-source)))

(defun bcat-commentary--segment-wylies (section commentary-source)
  "The segments of the commentary in SECTION of COMMENTARY-SOURCE, in
order: ((NUM . WYLIE) …)."
  (cl-loop for s in (bcat-commentary--sentences section commentary-source)
           append (mapcar (lambda (g) (cons (car g) (bcat-sentence--wylie (cdr g))))
                          (plist-get s :segs))))

(defun bcat-commentary-file (section commentary-source)
  "The commentary document of SECTION: analysis/comm-IX.16-savbh.org
beside COMMENTARY-SOURCE."
  (expand-file-name
   (format "comm-%s-%s.org"
           (replace-regexp-in-string
            "[^A-Za-z0-9.-]+" "-"
            (replace-regexp-in-string "\\`Section[ \t]+" "" section))
           (tibetan-analysis-make-short-name commentary-source))
   (bcat-sentence--analysis-folder commentary-source)))

(defun bcat-commentary--rel (file from)
  "FILE relative to the folder of the file FROM."
  (file-relative-name file (file-name-directory (expand-file-name from))))

;; ----------------------------------------------------------------------------
;; The verse in the commentary, the lemmata
;; ----------------------------------------------------------------------------

(defun bcat-commentary--tibetan-verses (verses lead)
  "The Tibetan verse sentences (plists) that go with the Sanskrit VERSES
of LEAD."
  (delq nil (mapcar (lambda (v) (bcat-sentence--parallel-sentence (plist-get v :sent-num) lead))
                    verses)))

(defun bcat-commentary--pada-groups (verses lead)
  "The Tibetan pādas of the Sanskrit VERSES of LEAD, verse by verse:
\(((NUM . WYLIE) …) …)."
  (mapcar (lambda (tv)
            (mapcar (lambda (g) (cons (car g) (bcat-sentence--wylie (cdr g))))
                    (plist-get tv :segs)))
          (bcat-commentary--tibetan-verses verses lead)))

(defun bcat-commentary--padas (verses lead)
  "The Tibetan pādas ((NUM . WYLIE) …) of the Sanskrit VERSES of LEAD."
  (apply #'append (bcat-commentary--pada-groups verses lead)))

(defun bcat-commentary--tibetan-bhasya (verses lead)
  "The Tibetan bhāṣya of the Sanskrit VERSES of LEAD, Wylie strings."
  (let ((parallel (bcat-sentence-parallel-source lead)))
    (cl-loop for tv in (bcat-commentary--tibetan-verses verses lead)
             append (mapcar (lambda (g) (bcat-sentence--wylie (cdr g)))
                            (bcat-sentence--bhasya-segs tv parallel)))))

(defun bcat-commentary--layer-name (commentary-source)
  "COMMENTARY-SOURCE as the name of a layer: the commentator in short
and the witness the source names — „Sthiramati (D4034)“."
  (let ((siglum (bcat-sentence--header-value commentary-source "TIBETAN_SIGLUM")))
    (concat (bcat-commentary--short-author commentary-source)
            (if (and siglum (not (string-blank-p siglum)))
                (format " (%s)" (string-trim siglum))
              ""))))

(defun bcat-commentary-layers (verses lead &optional skip)
  "The layers on VERSES (sentence plists) of the Sanskrit verse source
LEAD as transmitted text, read from the sources — nothing is fetched,
no analysis is needed: ((KEY NAME . LINES) …).  `verse-sanskrit' and
`verse-tibetan', the verse by segment and by line under its number;
`bhasya-sanskrit' and `bhasya-tibetan', the bhāṣya around the verse
\(`bcat-sentence--bhasya-texts'); then, under the path of its source,
every commentator named for LEAD (`bcat-commentary-sources', not the
bhāṣya) with the segments of the Sections that cover the verses.  The
Tibetan in Wylie.  Each verse's lines under its name („MSA IX.64“), a
commentator's text once.  Without the layers whose KEY is in SKIP — what
a request gives itself — and without those that have no text.
Carsten 6.12.: „Ja, einbauen“ — every request about a verse checks its
analysis against the other layers (`bcat-analysis--layers-rule')."
  (let* ((bhasya (mapcar (lambda (v)
                           (cons v (bcat-sentence--bhasya-texts (plist-get v :sent-num) lead)))
                         verses))
         (per-verse (lambda (lines-of)
                      (cl-loop for v in verses
                               for lines = (funcall lines-of v)
                               when lines append (cons (plist-get v :verse) lines))))
         (numbered (lambda (pairs)
                     (mapcar (lambda (g) (format "[%d] %s" (car g) (string-trim (cdr g)))) pairs))))
    (cl-remove-if
     (lambda (layer)
       (or (null (cddr layer))
           (cl-some (lambda (key)
                      (if (and (stringp key) (stringp (car layer)))
                          ;; a source by its file, however its path is written
                          (file-equal-p key (car layer))
                        (eq key (car layer))))
                    skip)))
     (append
      (list
       (cons 'verse-sanskrit
             (cons "The verse — Sanskrit"
                   (funcall per-verse (lambda (v) (funcall numbered (plist-get v :segs))))))
       (cons 'verse-tibetan
             (cons "The verse — Tibetan"
                   (funcall per-verse
                            (lambda (v) (funcall numbered (bcat-commentary--padas (list v) lead))))))
       (cons 'bhasya-sanskrit
             (cons "The bhāṣya — Sanskrit"
                   (funcall per-verse (lambda (v) (cadr (assq v bhasya))))))
       (cons 'bhasya-tibetan
             (cons "The bhāṣya — Tibetan"
                   (funcall per-verse (lambda (v) (cddr (assq v bhasya)))))))
      (cl-loop for source in (bcat-commentary-sources lead)
               unless (or (bcat-commentary-bhasya-p source) (not (file-readable-p source)))
               collect
               (cons source
                     (cons (bcat-commentary--layer-name source)
                           (cl-loop for section in
                                    (delete-dups
                                     (cl-loop for v in verses
                                              append (copy-sequence
                                                      (bcat-commentary-sections
                                                       (plist-get v :section-label) lead source))))
                                    append (funcall numbered
                                                    (bcat-commentary--segment-wylies section source))))))))))

(defun bcat-commentary--own-lemmata (section commentary-source)
  "The lemmata the tool finds in the commentary SECTION, segment by
segment: ((SEG PADA . READINGS) …), see `bcat-commentary-lemmata'."
  (let* ((lead (bcat-commentary-lead commentary-source))
         (verses (bcat-commentary--verses section lead commentary-source)))
    (bcat-commentary-lemmata
     (bcat-commentary--segment-wylies section commentary-source)
     (bcat-commentary--padas verses lead)
     (bcat-commentary--tibetan-bhasya verses lead)
     (bcat-commentary--padas
      (bcat-commentary--following-verses section lead commentary-source) lead))))

(defun bcat-commentary--divided-in (section commentary-source lemmata)
  "LEMMATA of the commentary SECTION through `bcat-commentary-divided':
with its segments and the pādas, verse by verse, of the verses it covers
and of the verse that follows."
  (let ((lead (bcat-commentary-lead commentary-source)))
    (bcat-commentary-divided
     lemmata
     (bcat-commentary--segment-wylies section commentary-source)
     (append (bcat-commentary--pada-groups
              (bcat-commentary--verses section lead commentary-source) lead)
             (bcat-commentary--pada-groups
              (bcat-commentary--following-verses section lead commentary-source) lead)))))

(defun bcat-commentary-lemmata-for (section commentary-source)
  "The lemmata the tool finds in the commentary SECTION:
\((SEG PADA . READINGS) …) — `bcat-commentary-lemmata', and the
half-verses quoted in lines of their own told
\(`bcat-commentary-divided')."
  (bcat-commentary--divided-in section commentary-source
                               (bcat-commentary--own-lemmata section commentary-source)))

(defun bcat-commentary--pada-file (pada verses lead)
  "The Tibetan verse file that holds the pāda PADA of the Sanskrit
VERSES of LEAD, and the Sanskrit segment it goes with when that file
already says so („Segment 140 · Skt. 92“): (FILE . SKT-SEG), or nil."
  (cl-loop for v in verses
           for tv = (bcat-sentence--parallel-sentence (plist-get v :sent-num) lead)
           when (assq pada (plist-get tv :segs))
           return (let ((file (bcat-sentence-partner-file (plist-get v :sent-num) lead)))
                    (cons file
                          (let ((text (bcat-sentence--text file)))
                            (and (string-match (format "^\\*\\* Segment %d · Skt\\. \\([0-9]+\\)" pada)
                                               text)
                                 (string-to-number (match-string 1 text))))))))

(defun bcat-commentary--reader (commentary-source)
  "Whose wording a lemma of the commentary COMMENTARY-SOURCE is said to
be: (NAME . WITNESS).  The witness the source names with
#+TIBETAN_SIGLUM („D4034“; WITNESS t) — what stands in it is the
wording of that print, of a commentary kept in translation its
translators', not the commentator's.  The bhāṣya of a pair's Tibetan
source (`bcat-commentary-bhasya-p') is a translation by what it is:
without a siglum „the Bhāṣya“.  Else the commentator in short
\(`bcat-commentary--short-author': „Phywa pa“, who writes in the
language of the verse; WITNESS nil)."
  (let ((siglum (let ((v (bcat-sentence--header-value commentary-source "TIBETAN_SIGLUM")))
                  (and v (not (string-blank-p v)) (string-trim v)))))
    (cond (siglum (cons siglum t))
          ((bcat-commentary-bhasya-p commentary-source) (cons "the Bhāṣya" t))
          (t (list (bcat-commentary--short-author commentary-source))))))

(defun bcat-commentary--lemma-line (hit verses lead doc &optional reader following)
  "The *Lemma:* text of a segment of the commentary document DOC from
HIT (PADA . READINGS): the pāda with a link into its Tibetan verse file
\(and the Sanskrit segment, once known), how it is read there — by
READER (`bcat-commentary--reader').  For a line of a half-verse quoted
in lines of its own (READINGS (free PADA), `bcat-commentary-divided')
both pādas, „Tib. 504–505“.  FOLLOWING: the verses that follow
VERSES (`bcat-commentary--following-verses') — a pāda of theirs is
named as the following verse's („following verse (MSA IX.66), …“), with
the link once that verse has its Tibetan file."
  (let* ((other (and (eq (car-safe (cdr hit)) 'free) (cadr (cdr hit))))
         ;; (free PADA): the two lines of a half-verse, the lower first
         (pada (if other (min (car hit) other) (car hit)))
         (of (lambda (vs)
               (cl-find-if (lambda (v)
                             (assq pada (plist-get (bcat-sentence--parallel-sentence
                                                    (plist-get v :sent-num) lead)
                                                   :segs)))
                           vs)))
         (own (funcall of verses))
         (next (and (not own) (funcall of following)))
         (v (or own next))
         (where (let ((w (and v (bcat-commentary--pada-file pada (list v) lead))))
                  ;; the following verse may not be analysed yet
                  (and w (or own (file-exists-p (car w))) w)))
         (skt-file (and v (tibetan-sentence--filepath (plist-get v :sent-num)
                                                      (bcat-sentence--analysis-folder lead)
                                                      lead))))
    (concat (if next (format "following verse (%s), " (plist-get next :verse)) "verse, ")
            (if (car where)
                (format "[[file:%s::Segment %d][Tib. %d]]" (bcat-commentary--rel (car where) doc) pada pada)
              (format "Tib. %d" pada))
            (cond ((null other) "")
                  ((car where)
                   (let ((second (max (car hit) other)))
                     (format "–[[file:%s::Segment %d][%d]]"
                             (bcat-commentary--rel (car where) doc) second second)))
                  (t (format "–%d" (max (car hit) other))))
            (if (and (cdr where) skt-file)
                (format " (Skt. [[file:%s::Segment %d][%d]])"
                        (bcat-commentary--rel skt-file doc) (cdr where) (cdr where))
              "")
            " — " (bcat-commentary-reading-text (cdr hit) reader))))

;; ----------------------------------------------------------------------------
;; The document without AI (C-c u A)
;; ----------------------------------------------------------------------------

(defun bcat-commentary--short-author (commentary-source)
  "The commentator in short, for the name of a document: #+CAT_SHORT of
COMMENTARY-SOURCE („Phywa pa“), else `bcat-commentary--author'."
  (or (and (not (bcat-commentary-bhasya-p commentary-source))
           (bcat-sentence--header-value commentary-source "CAT_SHORT"))
      (bcat-commentary--author commentary-source)))

(defun bcat-commentary--verse-range (verses)
  "The verse labels VERSES in order as one: „MSA XI.15“ for one, „MSA
XI.15–16“ for several that differ in their last number only, else the
first and the last with a dash; nil for none."
  (cond ((null verses) nil)
        ((null (cdr verses)) (car verses))
        (t (let* ((first (car verses)) (last (car (last verses)))
                  (stem (lambda (v) (replace-regexp-in-string "[0-9]+\\'" "" v))))
             (if (and (equal (funcall stem first) (funcall stem last))
                      (string-match "[0-9]+\\'" last))
                 (concat first "–" (match-string 0 last))
               (concat first " – " last))))))

(defun bcat-commentary-introduction-p (section lead commentary-source)
  "Non-nil when SECTION of COMMENTARY-SOURCE only introduces a group of
verses of LEAD: a narrower Section of the commentary covers one of its
verses too (Phywa pa's „XI.15–20 Einleitung“ before „XI.15–16 …“)."
  (let* ((cover (bcat-commentary--coverage lead commentary-source))
         (own (cdr (assoc section cover))))
    (cl-some (lambda (c) (and (not (equal (car c) section))
                              (cdr c)
                              (< (length (cdr c)) (length own))
                              (cl-subsetp (cdr c) own :test #'equal)))
             cover)))

(defun bcat-commentary-label (section commentary-source)
  "The name of the commentary document of SECTION of COMMENTARY-SOURCE
— on the reMarkable and of its PDF (Carsten 22.11.: beside its verse,
„Name mit Zusatz“): the verses it covers, then the commentator in short
\(„MSA XI.15 Bhāṣya“, „MSA XI.15–16 Phywa pa“); a Section that
introduces a group of verses with its title after that („MSA XI.15–20
Phywa pa Einleitung“).  Without verses the commentator and the Section."
  (let* ((lead (bcat-commentary-lead commentary-source))
         (verses (and lead (mapcar (lambda (v) (plist-get v :verse))
                                   (bcat-commentary--verses section lead commentary-source))))
         (author (bcat-commentary--short-author commentary-source))
         (rest (and lead (bcat-commentary-introduction-p section lead commentary-source)
                    (let* ((bare (bcat-commentary--bare section))
                           (order (bcat-commentary--section-labels lead))
                           (names (mapcar #'bcat-commentary--bare order))
                           (from (car (sort (cl-remove-if-not (lambda (n) (string-prefix-p n bare)) names)
                                            (lambda (x y) (> (length x) (length y)))))))
                      ;; its title after the range it begins with
                      (string-trim
                       (replace-regexp-in-string
                        "\\`[ \t]*[–-][ \t]*[[:alnum:].]+" ""
                        (if from (substring bare (length from)) bare)))))))
    (if verses
        (string-join (delq nil (list (bcat-commentary--verse-range verses) author
                                     (and rest (not (string-empty-p rest)) rest)))
                     " ")
      (format "%s %s" author (bcat-commentary--bare section)))))

(defconst bcat-commentary--fold "\n:PROPERTIES:\n:VISIBILITY: folded\n:END:"
  "What follows the heading of a segment in a commentary document: it
opens folded, as in the sentence files (19.11.).")

(defun bcat-commentary--l1-sections (text)
  "TEXT (org) as (HEAD (TITLE . BODY) …): what stands before its first
heading of level 1, then each such heading's title and what follows its
line, up to the next."
  (let ((first (or (string-match "^\\* " text) (length text)))
        (pos 0) (out '()))
    (setq pos first)
    (while (string-match "^\\* \\(.*\\)\n?" text pos)
      (let* ((title (string-trim (match-string 1 text)))
             (start (match-end 0))
             (end (if (string-match "^\\* " text start) (match-beginning 0) (length text))))
        (push (cons title (substring text start end)) out)
        (setq pos end)))
    (cons (substring text 0 first) (nreverse out))))

(defun bcat-commentary-legacy-text (text)
  "TEXT of a commentary document in its three parts (22.11.: * Text /
* Philology / * Worum es geht, as the sentence files) — as it is when
it has them; for a document of 30.10.–22.11. („Worum es geht“ in front,
* Verse, a Section per sentence with its segments below, the whole
translation under * Commentary) the same content in the new order:
under * Text the verse, each sentence with its lines and translation,
the translation of the whole; under * Philology each sentence with its
glossed line, its grammar and its segments (folded); „Worum es geht“
after them; every other Section where it stood.  Nothing is added or
dropped.  A text that is no commentary document comes back as it is."
  (if (or (string-match-p "^\\* Text[ \t]*$" text)
          (not (string-match-p "^\\* Sentence [0-9]" text)))
      text
    (let* ((parts (bcat-commentary--l1-sections text))
           (head (car parts))
           (sections (cdr parts))
           (body-of (lambda (title) (cdr (assoc title sections))))
           (trim (lambda (s) (string-trim (or s ""))))
           (first '()) (second '()))
      (dolist (section sections)
        (when (string-match "\\`Sentence \\([0-9]+\\)\\'" (car section))
          (let* ((num (match-string 1 (car section)))
                 (body (cdr section))
                 (at (or (string-match "^\\*\\* Segment " body) (length body)))
                 (pre (substring body 0 at))
                 (post (substring body at))
                 (blocks (let ((p 0) (out '()))
                           (while (string-match "^#\\+begin_verse\n\\(?:.*\n\\)*?#\\+end_verse" pre p)
                             (push (match-string 0 pre) out)
                             (setq p (match-end 0)))
                           (nreverse out)))
                 (translation (and (string-match "^\\*Translation:\\*.*$" pre) (match-string 0 pre)))
                 ;; the grammar of the sentence stood after its last segment
                 (grammar (let ((p 0) (found nil))
                            (while (string-match "^\\*Grammar:\\*.*$" body p)
                              (setq found (cons (match-beginning 0) (match-end 0)) p (match-end 0)))
                            found))
                 (grammar-line (and grammar (substring body (car grammar) (cdr grammar))))
                 (segments (replace-regexp-in-string
                            "^\\*\\* \\(Segment [0-9]+[^\n]*\\)$"
                            (concat "*** \\1" bcat-commentary--fold)
                            (funcall trim (if (and grammar (>= (car grammar) at))
                                              (concat (substring body at (car grammar))
                                                      (substring body (cdr grammar)))
                                            post))
                            t)))
            (push (concat "** Sentence " num "\n"
                          (or (car blocks) "")
                          (if translation (concat "\n\n" translation) "")
                          "\n\n")
                  first)
            (push (concat "** Sentence " num "\n"
                          (if (cadr blocks) (concat (cadr blocks) "\n\n") "")
                          (if grammar-line (concat grammar-line "\n\n") "")
                          (if (string-empty-p segments) "" (concat segments "\n\n")))
                  second))))
      (concat
       head
       "* Text\n"
       "** Verse\n" (funcall trim (funcall body-of "Verse")) "\n\n"
       (apply #'concat (nreverse first))
       "** Translation\n"
       (let ((whole (funcall body-of "Commentary")))
         (funcall trim (if (and whole (string-match "^\\*\\* Translation[ \t]*\n" whole))
                           (substring whole (match-end 0))
                         "")))
       "\n\n"
       "* Philology\n"
       (apply #'concat (nreverse second))
       (let ((overview (assoc "Worum es geht" sections)))
         (if overview (concat "* Worum es geht\n" (cdr overview)) ""))
       (mapconcat (lambda (section)
                    (if (or (member (car section) '("Worum es geht" "Verse" "Commentary"))
                            (string-match-p "\\`Sentence [0-9]+\\'" (car section)))
                        ""
                      (concat "* " (car section) "\n" (cdr section))))
                  sections "")))))

(defconst bcat-commentary--verse-block "^#\\+begin_verse\n\\(\\(?:.*\n\\)*?\\)#\\+end_verse"
  "A verse block of a commentary document; group 1 its lines.")

(defun bcat-commentary--l1-span (text title)
  "(START . END) of the body of the level-1 section TITLE in TEXT, or nil."
  (when (string-match (format "^\\* %s[ \t]*\n" (regexp-quote title)) text)
    (let ((start (match-end 0)))
      (cons start (if (string-match "^\\* " text start) (match-beginning 0) (length text))))))

(defun bcat-commentary--sentence-spans (part)
  "The `** Sentence N' sections of PART (the body of * Text or
* Philology) as ((NUM START . END) …), positions in PART."
  (let ((pos 0) (out '()))
    (while (string-match "^\\*\\* Sentence \\([0-9]+\\)[ \t]*\n" part pos)
      (let* ((num (match-string 1 part))
             (start (match-beginning 0))
             (body (match-end 0))
             (end (if (string-match "^\\*\\*? " part body) (match-beginning 0) (length part))))
        (push (cons num (cons start end)) out)
        (setq pos end)))
    (nreverse out)))

(defun bcat-commentary--transmitted (text)
  "((NUM . LINES) …) for the sentences under * Text of the commentary
document TEXT: the Wylie lines of their segments as transmitted — every
second line of the sentence's verse block (Uchen above Wylie); nil for
a sentence whose block is not of that form."
  (let* ((span (bcat-commentary--l1-span text "Text"))
         (part (if span (substring text (car span) (cdr span)) "")))
    (mapcar (lambda (s)
              (let ((section (substring part (cadr s) (cddr s))))
                (cons (car s)
                      (and (string-match bcat-commentary--verse-block section)
                           (let ((lines (split-string (match-string 1 section) "\n" t)))
                             (and (cl-evenp (length lines))
                                  (cl-loop for (_uchen wylie) on lines by #'cddr collect wylie)))))))
            (bcat-commentary--sentence-spans part))))

(defun bcat-commentary--tables-line-p (line new)
  "Non-nil when LINE, a glossed line as the file has it, is NEW, the line
its segment's tables give — but for a gloss the table cut („…“): the
line then has it in full and stays."
  (string-match-p (concat "\\`" (replace-regexp-in-string "…]" "[^]]*]" (regexp-quote new) t t) "\\'")
                  line))

(defun bcat-commentary--sentence-reglossed (section wylies)
  "SECTION — a `** Sentence N' of * Philology with its segments — with
the shad off the words of its tables
\(`bcat-analysis-tables-without-shad'), the stems of their verbs set by
the table of verb stems (`bcat-analysis-tables-with-verb-stems'), and
each glossed line that of its segment's tables over the line as
transmitted (WYLIES, one per segment): `bcat-analysis-glossed-line'.
The lines stay as they are when their number is not that of the
segments and of WYLIES; a line stays when its segment has no table."
  (let* ((at (or (string-match "^\\*\\*\\* Segment " section) (length section)))
         (head (substring section 0 at))
         (rest (substring section at))
         (words '()) (segments '()) (pos 0))
    (while (string-match "^\\*\\*\\* Segment [^\n]*\n" rest pos)
      (let* ((start (match-beginning 0))
             (end (if (string-match "^\\*\\*\\* Segment " rest (match-end 0)) (match-beginning 0) (length rest)))
             (segment (substring rest start end)))
        (setq pos end)
        (if (not (string-match (concat "\\`\\*\\*\\* Segment [^\n]*\n"
                                       "\\(?:[ \t]*:PROPERTIES:[ \t]*\n\\(?:[ \t]*:[^\n]*\n\\)*?[ \t]*:END:[ \t]*\n\\)?"
                                       "\\(\\(?:|[^\n]*\n\\)+\\(?:\n\\(?:|[^\n]*\n\\)+\\)*\\)")
                               segment))
            (progn (push nil words) (push segment segments))
          (let* ((from (match-beginning 1)) (to (match-end 1))
                 (tables (string-trim-right (match-string 1 segment)))
                 ;; 5.12. abends: and a verb's stem by the table of verb stems
                 (clean (bcat-analysis-tables-with-verb-stems
                         (bcat-analysis-tables-without-shad tables))))
            (push (bcat-analysis-table-words clean) words)
            (push (if (eq clean tables)
                      segment
                    (concat (substring segment 0 from) clean "\n" (substring segment to)))
                  segments)))))
    (setq words (nreverse words) segments (nreverse segments))
    (concat
     (if (not (string-match bcat-commentary--verse-block head))
         head
       (let* ((from (match-beginning 1)) (to (match-end 1))
              (lines (split-string (match-string 1 head) "\n" t)))
         (if (not (= (length lines) (length segments) (length wylies)))
             head
           (concat (substring head 0 from)
                   (mapconcat #'identity
                              (cl-mapcar (lambda (line wylie ws)
                                           (let ((new (and ws (bcat-analysis-glossed-line wylie ws))))
                                             (if (or (null new) (bcat-commentary--tables-line-p line new))
                                                 line
                                               new)))
                                         lines wylies words)
                              "\n")
                   "\n" (substring head to)))))
     (apply #'concat segments))))

(defun bcat-commentary-reglossed (text)
  "TEXT of a commentary document in three parts with the glossed lines
and tables of * Philology as its segments' words give them — without a
request.  5.12., MSA IX.64–65 (review of the philology part): the
answer left the shad on the last word of a line („dang /“), such words
did not cover their line, and 31 of 54 lines of the Sthiramati document
kept the dictionaries' glosses over tables of the answer's words.  The
shad comes off the words of the tables; a line then shows the words of
its segment's tables, or — where they do not cover it — the line as
transmitted (under * Text).  A line that already is the tables' stays
as written; everything else word for word.  TEXT itself when nothing
changes."
  (let ((span (bcat-commentary--l1-span text "Philology")))
    (if (null span)
        text
      (let* ((part (substring text (car span) (cdr span)))
             (transmitted (bcat-commentary--transmitted text))
             (new part))
        ;; from the last sentence to the first: the positions before stay
        (dolist (s (reverse (bcat-commentary--sentence-spans part)))
          (let* ((section (substring part (cadr s) (cddr s)))
                 (set (bcat-commentary--sentence-reglossed section (cdr (assoc (car s) transmitted)))))
            (unless (equal set section)
              (setq new (concat (substring new 0 (cadr s)) set (substring new (cddr s)))))))
        (if (equal new part)
            text
          (concat (substring text 0 (car span)) new (substring text (cdr span))))))))

(defun bcat-commentary-doc-text (doc)
  "The text of the commentary document DOC in its three parts
\(`bcat-commentary-legacy-text') — what every reader of such a document
takes, whatever order the file still has."
  (bcat-commentary-legacy-text (bcat-sentence--text doc)))

(defun bcat-commentary--doc-section (doc commentary-source)
  "The Section of COMMENTARY-SOURCE whose commentary document DOC is
\(`bcat-commentary-file'), or nil."
  (let ((true (file-truename doc)))
    (cl-find-if (lambda (label)
                  (equal true (file-truename (bcat-commentary-file label commentary-source))))
                (bcat-commentary--section-labels commentary-source))))

(defun bcat-commentary--rereader (doc commentary-source)
  "A function of a segment and a pāda for `bcat-commentary-reread' on
the commentary document DOC of COMMENTARY-SOURCE: (t . READINGS) when
the segment gives that pāda's wording today (`bcat-commentary-lemma') —
a pāda of the verses DOC's Section comments on or of the verse that
follows —, else nil.  The sources are read at the first call: a
document whose lemma lines state no reading costs nothing."
  (let ((data 'unread))
    (lambda (seg pada)
      (when (eq data 'unread)
        (setq data
              (let* ((section (bcat-commentary--doc-section doc commentary-source))
                     (lead (and section (bcat-commentary-lead commentary-source))))
                (and lead
                     (cons (bcat-commentary--segment-wylies section commentary-source)
                           (append (bcat-commentary--padas
                                    (bcat-commentary--verses section lead commentary-source) lead)
                                   (bcat-commentary--padas
                                    (bcat-commentary--following-verses section lead commentary-source)
                                    lead)))))))
      (let* ((wylie (cdr (assq seg (car data))))
             (line (assq pada (cdr data)))
             (hit (and wylie line (bcat-commentary-lemma wylie (list line)))))
        (and hit (cons t (cdr hit)))))))

(defun bcat-commentary--redivider (text doc commentary-source)
  "A function of a segment for `bcat-commentary-redivided' on TEXT of
the commentary document DOC of COMMENTARY-SOURCE: the lemma line of
today (`bcat-commentary--lemma-line') when the segment, with the one
before or after it, quotes a half-verse in lines of its own
\(`bcat-commentary-divided' on what TEXT's lemma lines state,
`bcat-commentary--line-lemmata'), else nil.  The sources are read at
the first call: a document without a free lemma costs nothing."
  (let ((data 'unread))
    (lambda (seg)
      (when (eq data 'unread)
        (setq data
              (let* ((section (bcat-commentary--doc-section doc commentary-source))
                     (lead (and section (bcat-commentary-lead commentary-source))))
                (and lead
                     (list (bcat-commentary--divided-in section commentary-source
                                                        (bcat-commentary--line-lemmata text))
                           (bcat-commentary--verses section lead commentary-source)
                           lead
                           (bcat-commentary--following-verses section lead commentary-source))))))
      (let ((hit (cdr (assq seg (car data)))))
        (and (consp (cdr hit))          ; (PADA free PARTNER)
             (bcat-commentary--lemma-line hit (nth 1 data) (nth 2 data) doc
                                          (bcat-commentary--reader commentary-source)
                                          (nth 3 data)))))))

(defun bcat-commentary-relayout-file (doc)
  "Set the commentary document DOC anew in its three parts, without a
fetch (Carsten 22.11.: „Ohne neuen Abruf umsetzen“) — in place: what
`bcat-commentary-legacy-text' makes of its text; header, „Worum es
geht“ and the user's sections word for word.  5.12.2026: with the
concepts of its segments linked to their zettels
\(`bcat-zettel-link-document') — a fetch links them where it renders
the document, and every document written before had none.  5.12.
nachmittags: with the glossed lines and tables its segments' words give
\(`bcat-commentary-reglossed' — the shad off the words, no line of the
dictionaries over a table of the answer's) and its lemma lines in the
wording of today (`bcat-commentary-relabelled': the witness its source
names reads, not the commentator).  5.12. abends: no field of the JSON
named in the tool's part (`bcat-analysis-without-field-names').  6.12.:
the reading a lemma line states found again in its segment and pāda
\(`bcat-commentary-reread'), and the half-verses told that the
commentary quotes in lines of its own (`bcat-commentary-redivided').
6.12. abends: a document that holds Sections the source has set apart
since is divided first, one document per Section
\(`bcat-commentary-follow-sections'), and each of them set anew as DOC
is.  A document that has the parts,
its links and such lines is not written.  Returns DOC."
  (bcat-sentence--save-visit doc)
  ;; 6.12. abends: a Section head set after the analysis — one document
  ;; per Section first (`bcat-commentary-follow-sections')
  (let* ((source (tibetan-sentence--source-file-from-analysis doc))
         (section (and source (file-readable-p source)
                       (bcat-commentary--doc-section doc source))))
    (when section
      ;; … and each of the others is set anew as DOC is
      (dolist (file (bcat-commentary-follow-sections section source))
        (unless (equal (file-truename file) (file-truename doc))
          (bcat-commentary-relayout-file file)))))
  (let* ((text (bcat-sentence--text doc))
         (source (tibetan-sentence--source-file-from-analysis doc))
         (new (bcat-commentary-reglossed (bcat-commentary-legacy-text text)))
         (new (if (and source (file-readable-p source))
                  (let* ((reader (bcat-commentary--reader source))
                         ;; 6.12.: and the reading itself, found again
                         (read (bcat-commentary-reread (bcat-commentary-relabelled new reader)
                                                       (bcat-commentary--rereader doc source) reader)))
                    ;; 6.12. nachmittags: a half-verse quoted in lines of its own
                    (bcat-commentary-redivided read (bcat-commentary--redivider read doc source)))
                new))
         ;; 5.12. abends: no field of the JSON named in the tool's part
         (new (bcat-sentence--in-tool-sections new #'bcat-analysis-without-field-names))
         (new (if (fboundp 'bcat-zettel-link-document)
                  (bcat-zettel-link-document new source)
                new)))
    (unless (equal new text)
      (bcat-sentence--write doc new))
    doc))

(defun bcat-commentary-documents (sent-num source-file)
  "The commentary documents that go with sentence SENT-NUM of
SOURCE-FILE, those that exist: in a commentary source the document of
the sentence's Section; in a verse source — or the Tibetan source of
its pair — the documents of every commentary named for the verse
\(`bcat-commentary-sources': the bhāṣya, the commentators), each
Section that covers it."
  (cl-remove-if-not
   #'file-exists-p
   (if (equal (bcat-sentence-template-name source-file) "commentary")
       (let ((section (plist-get (bcat-sentence--sentence sent-num source-file) :section-label)))
         (and section (list (bcat-commentary-file section source-file))))
     (let* ((own (bcat-commentary-sources source-file))
            (lead (if own source-file (bcat-sentence-parallel-source source-file)))
            (verse (if own
                       (bcat-sentence-owner sent-num source-file)
                     (and lead (bcat-sentence--parallel-sentence
                                (or (plist-get (bcat-sentence-owner sent-num source-file) :sent-num) sent-num)
                                source-file))))
            (label (plist-get verse :section-label)))
       (and lead label
            (cl-loop for commentary in (if own own (bcat-commentary-sources lead))
                     append (mapcar (lambda (section) (bcat-commentary-file section commentary))
                                    (bcat-commentary-sections label lead commentary))))))))

(defun bcat-commentary--author (commentary-source)
  "The commentator: COMMENTARY-SOURCE's #+TITLE up to the first comma;
„Bhāṣya“ for the bhāṣya of a pair's Tibetan source
\(`bcat-commentary-bhasya-p')."
  (if (bcat-commentary-bhasya-p commentary-source)
      "Bhāṣya"
    (let ((title (bcat-sentence--header-value commentary-source "TITLE")))
      (string-trim (car (split-string (or title (file-name-base commentary-source)) "[,—]"))))))

(defun bcat-commentary-rump-context (section commentary-source &optional keep lemmata)
  "Template fields of the commentary document of SECTION, all without
AI: the verses it covers, Sthiramati sentence by sentence with the
dictionary tables, the lemmata (LEMMATA, default the tool's own,
`bcat-commentary-lemmata-for'); KEEP the fields carried over from an
existing document (user slots, `created')."
  (bcat-sentence--with-source commentary-source
    (let* ((lead (bcat-commentary-lead commentary-source))
           (doc (bcat-commentary-file section commentary-source))
           (reader (bcat-commentary--reader commentary-source))
           (verses (bcat-commentary--verses section lead commentary-source))
           (following (bcat-commentary--following-verses section lead commentary-source))
           (sentences (bcat-commentary--sentences section commentary-source))
           (lemmata (or lemmata (bcat-commentary-lemmata-for section commentary-source)))
           (date (format-time-string "%Y-%m-%d"))
           (name (file-name-nondirectory commentary-source))
           (verse-link
            (mapconcat (lambda (v)
                         (format "[[file:%s][%s]]"
                                 (bcat-commentary--rel
                                  (tibetan-sentence--filepath (plist-get v :sent-num)
                                                              (bcat-sentence--analysis-folder lead) lead)
                                  doc)
                                 (plist-get v :verse)))
                       verses " · ")))
      (append
       keep
       `((title . ,(format "%s zu %s" (bcat-commentary--author commentary-source)
                           (mapconcat (lambda (v) (plist-get v :verse)) verses ", ")))
         (source-link . ,(format "[[file:../%s::*%s][%s / %s]]" name section name section))
         (verse-links . ,verse-link)
         (verse-note . ,(and verses (concat "Verse: " verse-link)))
         (sentence-list . ,(mapconcat (lambda (s) (number-to-string (plist-get s :sent-num)))
                                      sentences ", "))
         (segment-list . ,(mapconcat (lambda (s) (mapconcat (lambda (g) (number-to-string (car g)))
                                                            (plist-get s :segs) ", "))
                                     sentences ", "))
         (created . ,date)
         (last-analyzed . ,date)
         (verse . ,(bcat-sentence--with-source (bcat-sentence-parallel-source lead)
                     (cl-loop for tv in (bcat-commentary--tibetan-verses verses lead)
                              append (mapcar (lambda (g) `((uchen . ,(string-trim (cdr g)))
                                                           (wylie . ,(bcat-sentence--wylie (cdr g)))))
                                             (plist-get tv :segs)))))
         (sentences
          . ,(mapcar
              (lambda (s)
                (let ((segs (mapcar (lambda (g)
                                      (let ((hit (cdr (assq (car g) lemmata))))
                                        (append (bcat-sentence--tibetan-segment g)
                                                `((lemma . ,(and hit (bcat-commentary--lemma-line
                                                                      hit verses lead doc reader
                                                                      following)))))))
                                    (plist-get s :segs))))
                  `((num . ,(plist-get s :sent-num))
                    (segments . ,segs)
                    (glosses . ,(bcat-analysis-glosses-p segs)))))
              sentences)))))))

(defun bcat-commentary-create (section commentary-source &optional keep)
  "Write the commentary document of SECTION (no AI) and return it; KEEP
as in `bcat-commentary-rump-context'."
  (let ((file (bcat-commentary-file section commentary-source)))
    (bcat-sentence--write
     file (bcat-sentence--render "commentary"
                                 (bcat-commentary-rump-context section commentary-source keep)
                                 commentary-source))
    file))

(defun bcat-commentary-ensure-file (sent-num commentary-source)
  "The commentary document that holds sentence SENT-NUM of
COMMENTARY-SOURCE, created (no AI) when missing, never overwritten."
  (let* ((sentence (bcat-sentence--sentence sent-num commentary-source))
         (section (plist-get sentence :section-label)))
    (when section
      (let ((file (bcat-commentary-file section commentary-source)))
        (unless (file-exists-p file)
          (bcat-commentary-create section commentary-source))
        file))))

;; ----------------------------------------------------------------------------
;; Links from the verse files
;; ----------------------------------------------------------------------------

(defun bcat-commentary--doc-lemmata (doc commentary-source)
  "The lemmata a commentary document DOC carries: ((SEG PADA) …) from
its *Lemma:* lines — after C-c u G Claude's, which also catch
quotations in the commentator's own wording."
  (let ((text (bcat-commentary-doc-text doc)) (pos 0) (out '()))
    (ignore commentary-source)
    (while (string-match "^\\*\\*\\* Segment \\([0-9]+\\)$" text pos)
      (let* ((seg (string-to-number (match-string 1 text)))
             (start (match-end 0))
             (end (if (string-match "^\\*\\{1,3\\} " text start) (match-beginning 0) (length text)))
             (block (substring text start end)))
        (when (string-match "^\\*Lemma:\\* verse, \\(?:\\[\\[[^]]*\\]\\[\\)?Tib\\. \\([0-9]+\\)" block)
          (push (list seg (string-to-number (match-string 1 block))) out))
        (setq pos end)))
    (nreverse out)))

(defun bcat-commentary-following-finding (doc)
  "What to say when the commentary document DOC quotes the verse that
follows its own (its *Lemma:* lines „following verse (MSA IX.66), …“):
„geht zum Folgevers MSA IX.66 über (⟦1920⟧ ⟦1921⟧) — Abschnittsgrenze
in savbh-9-cat.org prüfen“, or nil.  5.12., review of MSA IX.64/65: the
commentary on IX.66ab stood in the Section of IX.64–65 and so in the
documents of both verses — where a Section of the commentary begins is
set in its source, by hand."
  (let ((text (bcat-commentary-doc-text doc)) (pos 0) (name nil) (segs '()))
    (while (string-match "^\\*\\*\\* Segment \\([0-9]+\\)$" text pos)
      (let* ((seg (match-string 1 text))
             (start (match-end 0))
             (end (if (string-match "^\\*\\{1,3\\} " text start) (match-beginning 0) (length text)))
             (block (substring text start end)))
        (when (string-match "^\\*Lemma:\\* following verse (\\([^)\n]+\\))" block)
          (unless name (setq name (match-string 1 block)))
          (push (format "⟦%s⟧" seg) segs))
        (setq pos end)))
    (and segs
         (format "geht zum Folgevers %s über (%s) — Abschnittsgrenze in %s prüfen"
                 name (string-join (nreverse segs) " ")
                 (let ((src (bcat-sentence--header-value doc "SOURCE")))
                   (if (and src (string-match "\\]\\[\\([^]/]+?\\) / " src))
                       (match-string 1 src)
                     "der Quelle"))))))

(defun bcat-commentary-verse-links (sent-num source-file assignment)
  "The Sthiramati lines of the verse SENT-NUM of the verse SOURCE-FILE
\(either language): ((SEG . LINE) …) for its segments — per group of
pādas that one Sanskrit segment holds (ASSIGNMENT ((TIB . SKT) …)), the
commentary sentences with their lemmata, linked; and the header link
\(:link).  The lemmata come from the commentary document when it
exists (Claude's after C-c u G), else from the tool."
  (let* ((commentary (bcat-commentary-source source-file))
         (tibetan-side (equal (bcat-sentence-template-name source-file) "bilingual-tibetan"))
         (lead (if tibetan-side (bcat-sentence-parallel-source source-file) source-file))
         (skt-num (if tibetan-side
                      (plist-get (bcat-sentence--parallel-sentence sent-num source-file) :sent-num)
                    sent-num))
         (verse (bcat-sentence--sentence skt-num lead))
         (section (and commentary verse
                       (bcat-commentary-section (plist-get verse :section-label) lead commentary))))
    (when section
      (let* ((doc (bcat-commentary-file section commentary))
             (own (tibetan-sentence--filepath sent-num (bcat-sentence--analysis-folder source-file)
                                              source-file))
             (rel (bcat-commentary--rel doc own))
             (sent-of (lambda (seg)
                        (plist-get (cl-find-if (lambda (s) (assq seg (plist-get s :segs)))
                                               (bcat-commentary--sentences section commentary))
                                   :sent-num)))
             (lemmata (if (file-exists-p doc)
                          (bcat-commentary--doc-lemmata doc commentary)
                        (mapcar (lambda (l) (list (car l) (cadr l)))
                                (bcat-commentary-lemmata-for section commentary))))
             (line (lambda (skt)
                     (let ((sents (sort (delete-dups
                                         (delq nil (mapcar (lambda (l)
                                                             (and (eql skt (cdr (assq (cadr l) assignment)))
                                                                  (funcall sent-of (car l))))
                                                           lemmata)))
                                        #'<)))
                       (and sents
                            (concat "*" (bcat-commentary--author commentary) ":* lemmata in "
                                    (mapconcat (lambda (n) (format "[[file:%s::*Sentence %d][%d]]" rel n n))
                                               sents ", ")))))))
        (cons (cons :link (format "[[file:%s][%s]]" rel
                                  (or (bcat-sentence--header-value doc "TITLE")
                                      (format "%s zu %s" (bcat-commentary--author commentary)
                                              (mapconcat (lambda (v) (plist-get v :verse))
                                                         (bcat-commentary--verses section lead commentary)
                                                         ", ")))))
              (delq nil
                    (mapcar (lambda (seg)
                              (let* ((skt (if tibetan-side (cdr (assq seg assignment)) seg))
                                     (text (and skt (funcall line skt))))
                                (and text (cons seg text))))
                            (mapcar #'car (plist-get (bcat-sentence--sentence sent-num source-file)
                                                     :segs)))))))))

;; ----------------------------------------------------------------------------
;; C-c u G: the commentary analysed (Carsten 30.10.: „das volle Programm“)
;; ----------------------------------------------------------------------------

(defcustom bcat-commentary-chunk-segments 30
  "Most segments of the commentary in one Claude request.  A longer
commentary (MSA IX.8: 72 sentences) goes in parts, cut at sentence
boundaries — the whole Tibetan analysis of 30 prose segments stays well
within `tibetan-claude-max-tokens'."
  :type 'integer
  :group 'buddhist-cat)

(defun bcat-commentary-system-prompt (target)
  "The system prompt of the commentary request for the target language
code TARGET — the segment rules of the Tibetan analysis, the lemma of
each segment, the grammar of each sentence.  Constant per document."
  (let ((lang (bcat-analysis--language target)))
    (format "You prepare a passage of a Tibetan commentary on a verse for a university reading class that reads the verse first, then the commentary, sentence by sentence. Work segment by segment. Answer with ONE JSON object and nothing else (no prose, no code fence):

{\"segments\": [{\"num\": <segment number>, \"lemma\": <verse line number or 0>, \"words\": [{\"wylie\": \"…\", \"gloss\": \"…\", \"function\": \"…\"}], \"translation\": \"…\", \"references\": [{\"name\": \"…\", \"text\": \"…\"}], \"shift\": \"…\", \"structure\": \"…\", \"note\": \"…\", \"concepts\": \"…\"}], \"sentences\": [{\"num\": <sentence number>, \"grammar\": \"…\"}], %s}

Rules:
- segments: one entry per given segment, same numbers, same order.
- lemma: when the segment quotes the verse — the commentator's lemma, also in his own wording or word order or only in part — the number in square brackets of the verse line it quotes (e.g. 459 for [459]); 0 when it quotes none.  A quotation of the prose commentary (bhāṣya) is no lemma.  When the request lists the verse that follows and the segment quotes a line of that verse, give that line's number — never a line of the verse commented on before; a verse quoted from elsewhere (a sūtra) is no lemma.
%s
- In translations, give a quoted verse line in quotation marks — never a verse line's number (that belongs in lemma).
- sentences: one entry per given sentence; grammar: its syntax in one or two sentences — clauses and their linkage, the quotation markers (zhes bya ba …).
- A long commentary comes in parts. When the request shows what stands before or after the part, read it with the part — a sentence of the part may take up or prepare what stands there; point to a segment of it by its number where that helps. What stands there belongs to the commentary like the part itself: a gloss, an explanation or the rest of a sentence that the request shows there is at hand, and you write about it as about any other sentence. Analyse and return only the segments of the part itself.
%s
- JSON escaping: only \\\" and \\\\ — never a backslash before an apostrophe.
%s- Write glosses, notes and explanations in %s; the overview in German. Never mention yourself."
            bcat-analysis--overview-schema
            (bcat-analysis--tibetan-segment-rules lang)
            ;; 16.11.: „Worum es geht“ — what the commentator does
            (bcat-analysis--overview-rule)
            ;; 6.12.: the other layers on the verse; 5.12.: what stands in print
            (concat bcat-analysis--layers-rule (bcat-analysis--print-rules)) lang)))

(defun bcat-commentary--context-block (head sentences)
  "HEAD and SENTENCES ((NUM (SEG TIBETAN WYLIE) …) …) as lines to read
with a part of a commentary request — Wylie under the segment numbers,
no more; \"\" without sentences."
  (if (null sentences)
      ""
    (concat head
            (mapconcat (lambda (s)
                         (concat (format "Sentence %d\n" (car s))
                                 (mapconcat (lambda (g) (format "[%d] %s" (nth 0 g) (nth 2 g)))
                                            (cdr s) "\n")))
                       sentences "\n"))))

(defun bcat-commentary--request-layers (section lead commentary-source)
  "The other layers on the verses SECTION of COMMENTARY-SOURCE comments
on, for its request: ((NAME . LINES) …) of `bcat-commentary-layers'
without what the request gives itself — the Tibetan verse (its lines
head the request), the commentary's own text, and for the bhāṣya
\(`bcat-commentary-bhasya-p') the bhāṣya in both languages: the Tibetan
is the passage, the Sanskrit goes with it.  A commentator is given the
verses in Sanskrit and their bhāṣya — he explains both, and a
commentary kept in Tibetan renders their terms (6.12., Prüfung MSA
IX.64/65: /gnas bcas pa/ is /sāśraya/, /bsdu ba/ is /saṃgraha/)."
  (mapcar #'cdr
          (bcat-commentary-layers
           (bcat-commentary--verses section lead commentary-source) lead
           (append (list 'verse-tibetan commentary-source)
                   (and (bcat-commentary-bhasya-p commentary-source)
                        '(bhasya-sanskrit bhasya-tibetan))))))

(defun bcat-commentary-user-prompt (verse sentences refs &optional context sanskrit following around layers)
  "The user prompt of a commentary request: VERSE ((NUM . WYLIE) …) the
Tibetan verse lines, SENTENCES ((NUM (SEG TIBETAN WYLIE) …) …) the
commentary, REFS ((NAME . TEXT) …), CONTEXT the source's
#+TIBETAN_CLAUDE_CONTEXT lines.  SANSKRIT: the lines of the Sanskrit
the passage translates — for the bhāṣya (22.11.), not for a Tibetan
commentator.  FOLLOWING (NAME PADAS . SANSKRIT-LINES,
`bcat-commentary--following'): the verse that follows, on which a
commentator may go on within the passage (5.12.).  AROUND (BEFORE .
AFTER), sentences as SENTENCES: what stands before and after them when
the commentary goes in parts (`bcat-commentary--chunks') — 6.12.,
Prüfung MSA IX.64: the last sentence of the first part „opens the
subsequent prose gloss (not given here)“, and the gloss stood in the
second.  LAYERS ((NAME . LINES) …): the other layers on the verse, to
check against (`bcat-commentary--request-layers', 6.12.)."
  (concat
   (if context (concat (mapconcat #'identity context "\n") "\n\n") "")
   "The verse (Tibetan, by line):\n"
   (mapconcat (lambda (l) (format "[%d] %s" (car l) (cdr l))) verse "\n")
   (if sanskrit
       (concat "\n\nThe Sanskrit of this passage:\n"
               (mapconcat #'identity sanskrit "\n")
               "\n(The Tibetan below translates it; where the two differ, say so in the note of the segment.)")
     "")
   (if (and following (or (cadr following) (cddr following)))
       (concat (format "\n\nThe verse that follows (%s) — the passage may go on to it and quote it:\n"
                       (car following))
               (mapconcat #'identity
                          (append (mapcar (lambda (l) (format "[%d] %s" (car l) (cdr l)))
                                          (cadr following))
                                  (and (cddr following)
                                       (list (concat "Sanskrit: "
                                                     (mapconcat #'identity (cddr following) " ")))))
                          "\n"))
     "")
   (bcat-analysis--layers-block layers)
   (bcat-commentary--context-block
    "\n\nBefore this part of the commentary stands (to read with it — analyse none of it, return no segment of it):\n"
    (car around))
   "\n\nThe commentary — sentences and segments:\n"
   (mapconcat (lambda (s)
                (concat (format "Sentence %d\n" (car s))
                        (mapconcat (lambda (g) (bcat-analysis--segment-entry (nth 0 g) (nth 1 g) (nth 2 g)))
                                   (cdr s) "\n")))
              sentences "\n")
   (bcat-commentary--context-block
    "\n\nAfter this part the commentary goes on (to read with it — analyse none of it, return no segment of it):\n"
    (cdr around))
   ;; 5.12.: the stems of its verbs from the table of verb stems
   (bcat-analysis--verb-stems-block
    (cl-loop for s in sentences append (mapcar (lambda (g) (nth 2 g)) (cdr s))))
   (bcat-analysis--references-block refs)
   "\n\nReturn the JSON object now."))

(defun bcat-commentary--chunks (sentences)
  "SENTENCES (plists) in parts of at most `bcat-commentary-chunk-segments'
segments, cut between sentences."
  (let ((chunks '()) (chunk '()) (n 0))
    (dolist (s sentences)
      (let ((k (length (plist-get s :segs))))
        (when (and chunk (> (+ n k) bcat-commentary-chunk-segments))
          (push (nreverse chunk) chunks)
          (setq chunk nil n 0))
        (push s chunk)
        (setq n (+ n k))))
    (when chunk (push (nreverse chunk) chunks))
    (nreverse chunks)))

(defun bcat-commentary--doc-division (doc)
  "The sentences the commentary document DOC is written in, with their
segments: ((SENTENCE SEGMENT …) …) as its * Philology has them — a
document of the old order read as the new (`bcat-commentary-doc-text').
nil for a text without that part."
  (let ((part (cdr (assoc "Philology" (cdr (bcat-commentary--l1-sections (bcat-commentary-doc-text doc))))))
        (out '()))
    (dolist (line (and part (split-string part "\n")))
      (cond ((string-match "\\`\\*\\* Sentence \\([0-9]+\\)\\_>" line)
             (push (list (string-to-number (match-string 1 line))) out))
            ((and out (string-match "\\`\\*\\*\\* Segment \\([0-9]+\\)\\_>" line))
             (push (string-to-number (match-string 1 line)) (car out)))))
    (nreverse (mapcar #'nreverse out))))

(defun bcat-commentary--source-division (section commentary-source)
  "The sentences of SECTION of COMMENTARY-SOURCE with their segments, as
`bcat-commentary--doc-division' gives a document's."
  (mapcar (lambda (s) (cons (plist-get s :sent-num) (mapcar #'car (plist-get s :segs))))
          (bcat-commentary--sentences section commentary-source)))

(defun bcat-commentary-stale-p (section commentary-source)
  "Non-nil when the commentary document of SECTION is analysed in other
sentences than SECTION of COMMENTARY-SOURCE has now — the source was
divided anew after the analysis (3.12.2026, Sthiramati IX after M-x
bcat-quotation-resentence; a sentence boundary moved by hand does the
same).  Every segment may still have its translation: the document
looked complete, and kept its old sentences for ever.  Told sentence by
sentence, each with its segments — the same numbers divided otherwise
count.  nil without a document, and for one without analysis (it is
simply written anew, `open' in `bcat-commentary-state')."
  (let ((doc (bcat-commentary-file section commentary-source)))
    (and (file-exists-p doc)
         (string-match-p "^⟦[0-9]+⟧ " (bcat-sentence--text doc))
         (not (equal (bcat-commentary--doc-division doc)
                     (bcat-commentary--source-division section commentary-source))))))

;; ----------------------------------------------------------------------------
;; A Section head set in the source after the analysis: the document
;; follows it without a fetch (6.12.2026, MSA IX.64/65: Sthiramati's
;; Section IX.64 went on over IX.65 — Carsten on „Sthiramati-Block je
;; Vers trennen“: „Ja“)
;; ----------------------------------------------------------------------------

(defun bcat-commentary--named-segments (text segments)
  "The numbers of SEGMENTS that TEXT names, in its order: singly, or in a
range („1888–1891“) with all of SEGMENTS it spans.  A number that stands
in a word or after a point is none („IX.16“, „D137b4“)."
  (let ((pos 0) (out '()))
    (while (string-match "[0-9]+" text pos)
      (let* ((start (match-beginning 0))
             (end (match-end 0))
             (a (string-to-number (match-string 0 text)))
             (own (or (= start 0)
                      (not (string-match-p "[[:alnum:].]" (char-to-string (aref text (1- start)))))))
             (b (and own
                     (eq end (string-match "[–-]\\([0-9]+\\)" text end))
                     (prog1 (string-to-number (match-string 1 text))
                       (setq end (match-end 0))))))
        (setq pos end)
        (when own
          (if (and b (memq a segments) (memq b segments) (< a b))
              (dolist (n segments) (when (<= a n b) (push n out)))
            (when (memq a segments) (push a out))
            (when (and b (memq b segments)) (push b out))))))
    (delete-dups (nreverse out))))

(defconst bcat-commentary--item-start "\\`\\(?:- \\|[0-9]+\\. \\)"
  "How an item of a list in „Worum es geht“ begins: a point of the
train of thought („1. “) or an item („- “).")

(defun bcat-commentary--overview-items (block)
  "BLOCK, a paragraph of „Worum es geht“, as (LABEL . ITEMS) when it is a
list: LABEL its first line where that is no item („*Der Gedankengang:*“,
else nil), ITEMS its items, each with the lines that continue it.  nil
for prose."
  (let* ((lines (split-string block "\n"))
         (label (and (not (string-match-p bcat-commentary--item-start (car lines))) (pop lines)))
         (items '()))
    (when (and lines (string-match-p bcat-commentary--item-start (car lines)))
      (dolist (line lines)
        (if (string-match-p bcat-commentary--item-start line)
            (push line items)
          (setcar items (concat (car items) "\n" line))))
      (cons label (nreverse items)))))

(defun bcat-commentary-overview-divided (overview parts)
  "OVERVIEW, the text of a „Worum es geht“ written for a whole document,
for each of PARTS — the segments of the documents it is divided into —
as a list of texts in their order.  The items of its lists go by the
segments they name (`bcat-commentary--named-segments'): to the part
that has one of them; an item that names segments of several parts, or
none of the document's, to each.  Points counted („1. “) are counted
anew; a list without items left goes with its label.  Prose stays whole
in every part — it was written for the whole, and no rule says which
sentence of it belongs where."
  (let ((all (apply #'append parts))
        (blocks (split-string (string-trim overview) "\n[ \t]*\n+" t)))
    (mapcar
     (lambda (own)
       (let ((out '()))
         (dolist (block blocks)
           (let ((list (bcat-commentary--overview-items block)))
             (if (not list)
                 (push block out)
               (let* ((n 0)
                      (items
                       (delq nil
                             (mapcar
                              (lambda (item)
                                (let* ((counted (string-match "\\`[0-9]+\\. " item))
                                       (rest (if counted (substring item (match-end 0)) item))
                                       (named (bcat-commentary--named-segments rest all)))
                                  (and (or (null named) (cl-intersection named own))
                                       (if counted (format "%d. %s" (cl-incf n) rest) item))))
                              (cdr list)))))
                 (when items
                   (push (string-join (delq nil (cons (car list) items)) "\n") out))))))
         (string-join (nreverse out) "\n\n")))
     parts)))

(defun bcat-commentary--division-of (section commentary-source)
  "The Sections of COMMENTARY-SOURCE that ONE commentary document holds
though each is a Section of its own now, SECTION among them — in order,
the first the one whose document it is —, or nil.  That is the case
when a Section head was set after the analysis: the document is written
in the very sentences the source has (`bcat-commentary--doc-division'
against `bcat-commentary--source-division', each sentence with its
segments), only that they stand under several heads, and the later
Sections have no document.  nil where the sentences themselves were
divided anew (`stale': that takes a fetch), where the later Section has
a document of its own, and for a document without analysis."
  (let* ((labels (bcat-commentary--section-labels commentary-source))
         (at (cl-position section labels :test #'equal))
         (doc-p (lambda (label) (file-exists-p (bcat-commentary-file label commentary-source))))
         (from (and at (cl-loop for i downfrom at to 0
                                when (funcall doc-p (nth i labels)) return i))))
    (when from
      (let* ((doc (bcat-commentary-file (nth from labels) commentary-source))
             (written (and (string-match-p "^⟦[0-9]+⟧ " (bcat-sentence--text doc))
                           (bcat-commentary--doc-division doc)))
             (have (bcat-commentary--source-division (nth from labels) commentary-source))
             (to from))
        (while (and written
                    (< (length have) (length written))
                    (equal have (cl-subseq written 0 (length have)))
                    (nth (1+ to) labels)
                    (not (funcall doc-p (nth (1+ to) labels))))
          (setq to (1+ to)
                have (append have (bcat-commentary--source-division (nth to labels) commentary-source))))
        (and written (> to from) (<= at to) (equal have written)
             (cl-subseq labels from (1+ to)))))))

(defconst bcat-commentary--divided-note
  "/Für %s zusammen geschrieben; mit der Teilung der Section sind die Punkte nach ihren Segmenten verteilt./"
  "The first paragraph of a „Worum es geht“ divided along a Section head
\(`bcat-commentary-follow-sections'); %s the verses it was written for.")

(defun bcat-commentary--archived (doc)
  "Copy the document DOC into archiv/ beside it, under its name with day
and time, and return the copy — what a division replaces stays to be
read.  A copy of the same minute is not overwritten."
  (let* ((folder (expand-file-name "archiv" (file-name-directory doc)))
         (name (lambda (time) (expand-file-name
                               (format "%s %s.org" (file-name-base doc) (format-time-string time))
                               folder)))
         (copy (cl-find-if-not #'file-exists-p
                               (list (funcall name "%Y-%m-%d %H%M") (funcall name "%Y-%m-%d %H%M%S")))))
    (make-directory folder t)
    (copy-file doc (or copy (funcall name "%Y-%m-%d %H%M%S-%N")))
    (or copy (funcall name "%Y-%m-%d %H%M%S-%N"))))

(defun bcat-commentary--sentence-parts (text title)
  "The `** Sentence N' parts under the level-1 section TITLE of TEXT as
\((NUM . PART) …), NUM a string, PART from its heading to the next."
  (let* ((span (bcat-commentary--l1-span text title))
         (part (if span (substring text (car span) (cdr span)) "")))
    (mapcar (lambda (s) (cons (car s) (substring part (cadr s) (cddr s))))
            (bcat-commentary--sentence-spans part))))

(defun bcat-commentary--with-sentence-parts (text title parts)
  "TEXT with each `** Sentence N' part under its level-1 section TITLE
replaced by the one PARTS has under that number
\(`bcat-commentary--sentence-parts'), word for word."
  (let ((span (bcat-commentary--l1-span text title)))
    (if (not span)
        text
      (let ((part (substring text (car span) (cdr span))))
        (dolist (s (reverse (bcat-commentary--sentence-spans part)))
          (let ((old (cdr (assoc (car s) parts))))
            (when old
              (setq part (concat (substring part 0 (cadr s)) old (substring part (cddr s)))))))
        (concat (substring text 0 (car span)) part (substring text (cdr span)))))))

(defun bcat-commentary--part-translation (part)
  "The translation of the sentence whose part under * Text is PART (its
*Translation:* paragraph), or nil."
  (and (string-match "^\\*Translation:\\*[ \t]*\\(\\(?:.+\n?\\)*\\)" part)
       (let ((translation (string-trim (match-string 1 part))))
         (and (not (string-empty-p translation)) translation))))

(defun bcat-commentary--link-verses (section commentary-source)
  "The verse files of the verses SECTION of COMMENTARY-SOURCE comments
on get their lines on the commentary (`bcat-commentary--patch-links') —
of „the“ commentary of the verse source (`bcat-commentary-source'), not
the bhāṣya's."
  (let* ((lead (bcat-commentary-lead commentary-source))
         (parallel (bcat-sentence-parallel-source lead)))
    (dolist (v (and (equal (expand-file-name commentary-source)
                           (and (bcat-commentary-source lead)
                                (expand-file-name (bcat-commentary-source lead))))
                    (bcat-commentary--verses section lead commentary-source)))
      (let* ((n (plist-get v :sent-num))
             (assignment (bcat-commentary--verse-assignment n lead))
             (other (bcat-sentence--parallel-sentence n lead)))
        (bcat-commentary--patch-links
         (tibetan-sentence--filepath n (bcat-sentence--analysis-folder lead) lead) n lead assignment)
        (when other
          (bcat-commentary--patch-links (bcat-sentence-partner-file n lead)
                                        (plist-get other :sent-num) parallel assignment))))))

(defun bcat-commentary-follow-sections (section commentary-source)
  "Divide the commentary document that holds SECTION of
COMMENTARY-SOURCE together with other Sections
\(`bcat-commentary--division-of') into one document per Section — without
a fetch — and return the documents; nil where there is nothing to
divide.  6.12.2026 (Sthiramati on MSA IX.64/65): until then a Section
head set after the analysis left the document `stale' and the new
Section `missing', and C-c u G fetched both anew — an analysis read and
corrected went for a head that moves no sentence.
Each document: header, verse and lemma-independent frame as the tool
writes them today (`bcat-commentary-rump-context'); every sentence under
* Text and * Philology word for word from the undivided document; the
translation of the whole from its sentences'; the day of the analysis
\(#+LAST_ANALYZED) stays.  The user's sections and the file's own stay
in the first.  „Worum es geht“: a generated one nobody touched goes by
its segments (`bcat-commentary-overview-divided'), says so in its first
paragraph (`bcat-commentary--divided-note') and keeps a mark — the next
fetch writes one for the verse; one written or changed by hand stays
whole in the first document (Carsten 16.11.: „Am Inhalt meiner
Handtexte bitte nichts ändern“).  The undivided document is kept
\(`bcat-commentary--archived'); the verse files get their lines on the
commentary."
  (let ((sections (bcat-commentary--division-of section commentary-source)))
    (when sections
      (let* ((doc (bcat-commentary-file (car sections) commentary-source))
             (old (progn (bcat-sentence--save-visit doc) (bcat-commentary-doc-text doc)))
             (lead (bcat-commentary-lead commentary-source))
             (texts (bcat-commentary--sentence-parts old "Text"))
             (philology (bcat-commentary--sentence-parts old "Philology"))
             (keep (bcat-commentary--keep doc))
             (analysed (bcat-sentence--text-header old "LAST_ANALYZED"))
             (divisions (mapcar (lambda (s) (bcat-commentary--source-division s commentary-source))
                                sections))
             (overview (bcat-sentence--overview old))
             (generated (and (cdr overview)
                             (equal (cdr overview) (bcat-analysis-overview-hash (car overview)))))
             (divided (and generated
                           (bcat-commentary-overview-divided
                            (car overview)
                            (mapcar (lambda (d) (apply #'append (mapcar #'cdr d))) divisions))))
             (note (and generated
                        (format bcat-commentary--divided-note
                                (mapconcat (lambda (v) (plist-get v :verse))
                                           (cl-loop for s in sections
                                                    append (bcat-commentary--verses s lead commentary-source))
                                           ", "))))
             (files '()))
        (bcat-commentary--archived doc)
        (cl-loop
         for s in sections
         for division in divisions
         for i from 0
         do (let* ((file (bcat-commentary-file s commentary-source))
                   (nums (mapcar (lambda (d) (number-to-string (car d))) division))
                   (own (and generated
                             (let ((body (nth i divided)))
                               (and (not (string-empty-p body)) (concat note "\n\n" body)))))
                   (kept (append
                          (and analysed (list (cons 'last-analyzed analysed)))
                          (and own (list (cons 'overview own)
                                         (cons 'overview-hash (bcat-analysis-overview-hash own))))
                          ;; the user's sections, the file's own, a „Worum
                          ;; es geht“ by hand: the first document
                          (and (= i 0)
                               (if generated
                                   (cl-remove-if (lambda (f) (memq (car f) '(overview overview-hash))) keep)
                                 keep))))
                   (whole (string-join
                           (delq nil (mapcar (lambda (n)
                                               (bcat-commentary--part-translation
                                                (or (cdr (assoc n texts)) "")))
                                             nums))
                           " "))
                   (text (bcat-sentence--render
                          "commentary"
                          (cons (cons 'translation-all whole)
                                (bcat-commentary-rump-context s commentary-source kept))
                          commentary-source))
                   (text (bcat-commentary--with-sentence-parts text "Text" texts))
                   (text (bcat-commentary--with-sentence-parts text "Philology" philology)))
              ;; the lines that say whether the analysis is reviewed go
              ;; with it: `bcat-sentence--write' reads them from the
              ;; file that is there
              (unless (file-exists-p file)
                (copy-file doc file))
              (bcat-sentence--write file text)
              (push file files)))
        (dolist (s sections)
          (bcat-commentary--link-verses s commentary-source))
        (message "Kommentar: %s nach den Sections der Quelle geteilt, ohne Abruf — %s"
                 (file-name-nondirectory doc)
                 (mapconcat (lambda (s) (bcat-commentary-label s commentary-source)) sections " · "))
        (nreverse files)))))

(defun bcat-commentary-state (section commentary-source)
  "What C-c u G has to do for the commentary document of SECTION of
COMMENTARY-SOURCE: `missing' — there is none; `stale' — it is analysed
in other sentences than the source has now (`bcat-commentary-stale-p');
`open' — not fully analysed; nil when it is complete."
  (let ((doc (bcat-commentary-file section commentary-source)))
    (cond
     ((not (file-exists-p doc)) 'missing)
     ((bcat-commentary-stale-p section commentary-source) 'stale)
     ;; Only a missing analysis counts — not a missing DharmaMitra (30.10.:
     ;; its daily limit; that would cost the whole commentary again).
     ((eq 'full (bcat-sentence-fetch-state
                 doc (cl-loop for s in (bcat-commentary--sentences section commentary-source)
                              append (mapcar #'car (plist-get s :segs)))))
      'open))))

(defun bcat-commentary-incomplete-p (section commentary-source)
  "Non-nil while the commentary document of SECTION is missing, not
fully analysed, or analysed in sentences the source no longer has
\(`bcat-commentary-state')."
  (and (bcat-commentary-state section commentary-source) t))

(defvar bcat-commentary--runs (make-hash-table :test #'equal)
  "Commentary document → the plist of its running C-c u G.")

(defun bcat-commentary--status (run text)
  "Show TEXT for the commentary RUN on its own status line (below its
verse, `bcat-commentary-fetch'), where its PDF and upload write too."
  (bcat-status-step (plist-get run :doc) :commentary text))

(defun bcat-commentary--merged-overview (answers)
  "The `overview' of ANSWERS (the parts in order) as one, or nil when
none has one: a single one as it is; of several the first subject, the
steps and the questions of all in order, the moves joined (16.11.; MSA
IX.8 goes in parts); 19.11. (the overview in seven parts): the first
context, the terms of all (one named twice once) and the places to
watch of all."
  (let ((all (delq nil (mapcar (lambda (a)
                                 (let ((o (alist-get 'overview a)))
                                   (cond ((consp o) o)
                                         ((and (stringp o) (not (string-blank-p o))) `((steps ,o))))))
                               answers))))
    (cond
     ((null all) nil)
     ((null (cdr all)) (car all))
     (t (let ((first (lambda (key)
                       (or (cl-some (lambda (o) (let ((s (bcat-analysis--field o key)))
                                                  (and (not (string-empty-p s)) s)))
                                    all)
                           ""))))
          `((context . ,(funcall first 'context))
            (subject . ,(funcall first 'subject))
            (steps . ,(cl-mapcan (lambda (o) (bcat-analysis--overview-list (alist-get 'steps o))) all))
            (terms . ,(delete-dups
                       (cl-mapcan (lambda (o) (bcat-analysis--overview-list (alist-get 'terms o))) all)))
            (move . ,(string-join (delete "" (mapcar (lambda (o) (bcat-analysis--field o 'move)) all)) " "))
            (reading . ,(cl-mapcan (lambda (o)
                                     (let ((value (alist-get 'reading o)))
                                       (copy-sequence (if (stringp value) (list value) value))))
                                   all))
            (questions . ,(cl-mapcan (lambda (o) (bcat-analysis--overview-list (alist-get 'questions o)))
                                     all))))))))

(defun bcat-commentary--merged (run)
  "The answers of RUN that have landed as one: their segments and
sentences in the order of the parts, their overviews as one
\(`bcat-commentary--merged-overview')."
  (let* ((answers (mapcar #'cdr (sort (copy-sequence (plist-get run :answers))
                                      (lambda (a b) (< (car a) (car b))))))
         (overview (bcat-commentary--merged-overview answers)))
    `((segments . ,(cl-mapcan (lambda (a) (copy-sequence (alist-get 'segments a))) answers))
      (sentences . ,(cl-mapcan (lambda (a) (copy-sequence (alist-get 'sentences a))) answers))
      ,@(and overview `((overview . ,overview))))))

(defun bcat-commentary--lemma-pada (value padas &optional following)
  "The pāda of PADAS ((NUM . WYLIE) …) that Claude's `lemma' VALUE names:
its number (459), its place in the verse (2 → the second pāda) or a
text naming either („[460]“, „line 2“); nil for 0 or nothing.  30.10.,
IX.60: Claude named every quotation in the translations („verse line 2
[460]“), and none of them came through the field.  FOLLOWING: the pādas
of the verse that follows (5.12.) — one of them by its number alone."
  (let ((n (cond ((integerp value) value)
                 ((and (stringp value) (string-match "[0-9]+" value))
                  (string-to-number (match-string 0 value))))))
    (cond ((null n) nil)
          ((assq n padas) n)
          ((assq n following) n)
          ((<= 1 n (length padas)) (car (nth (1- n) padas))))))

(defun bcat-commentary--lemmata (section commentary-source parsed)
  "The lemmata of SECTION: Claude's from PARSED where it names a verse
line, else the tool's — with the readings where the segment gives the
line's wording (else `free').  A line of the verse that follows counts
too (5.12., `bcat-commentary--following-verses'): the request lists it."
  (let* ((own (bcat-commentary--own-lemmata section commentary-source))
         (lead (bcat-commentary-lead commentary-source))
         (padas (bcat-commentary--padas (bcat-commentary--verses section lead commentary-source) lead))
         (following (bcat-commentary--padas
                     (bcat-commentary--following-verses section lead commentary-source) lead))
         (wylie (bcat-commentary--segment-wylies section commentary-source))
         (claude (delq nil (mapcar (lambda (c)
                                     (let ((pada (bcat-commentary--lemma-pada (alist-get 'lemma c) padas
                                                                              following)))
                                       (and pada (cons (bcat-analysis--num c) pada))))
                                   (alist-get 'segments parsed)))))
    ;; 6.12.: and the half-verses quoted in lines of their own told
    (bcat-commentary--divided-in
     section commentary-source
     (append
      (mapcar (lambda (c)
                (let* ((seg (car c)) (pada (cdr c))
                       (mine (cdr (assq seg own))))
                  (cons seg
                        (cond ((eql pada (car mine)) mine)
                              (t (let ((strict (bcat-commentary-lemma
                                                (cdr (assq seg wylie))
                                                (list (or (assq pada padas) (assq pada following))))))
                                   (if strict strict (cons pada 'free))))))))
              claude)
      (cl-remove-if (lambda (l) (assq (car l) claude)) own)))))

(defun bcat-commentary--context (base parsed refs)
  "BASE (`bcat-commentary-rump-context') completed from PARSED: per
sentence its segments as in the Tibetan analysis, its translation (the
segment parts) and grammar; the whole translation."
  (let* ((by-num (mapcar (lambda (s) (cons (bcat-analysis--num s) s)) (alist-get 'sentences parsed)))
         (part (lambda (seg) (let ((c (cl-find (alist-get 'num seg) (alist-get 'segments parsed)
                                               :key #'bcat-analysis--num)))
                               (and c (bcat-analysis--field c 'translation)))))
         (sentences
          (mapcar (lambda (sent)
                    (let* ((segs (alist-get 'segments
                                            (bcat-analysis-context `((segments . ,(alist-get 'segments sent)))
                                                                   parsed refs)))
                           (parts (delq nil (mapcar (lambda (g) (let ((p (funcall part g)))
                                                                  (and p (not (string-empty-p p)) p)))
                                                    segs))))
                      (append `((segments . ,segs)
                                (glosses . ,(bcat-analysis-glosses-p segs))
                                (translation . ,(string-join parts " "))
                                (grammar . ,(bcat-analysis--field
                                             (cdr (assoc (alist-get 'num sent) by-num)) 'grammar)))
                              sent)))
                  (alist-get 'sentences base))))
    (append (bcat-analysis-overview-fields base parsed)
            `((sentences . ,sentences)
              (translation-all . ,(mapconcat (lambda (s) (alist-get 'translation s))
                                             (cl-remove-if (lambda (s) (string-empty-p (alist-get 'translation s)))
                                                           sentences)
                                             " ")))
            base)))

(defun bcat-commentary--keep (doc)
  "What a new analysis of the commentary document DOC carries over
\(`bcat-sentence--keep') — without the Sections of the old order
\(* Verse, * Sentence 791): they are the analysis it replaces, not
someone's own.  23.11., MSA IX.63 (seen 3.12.): fetched from the old
order, the document in three parts still had them after * Footnotes —
since 22.11. the template writes no Section per sentence, so
`bcat-sentence--render' no longer knew them as its own."
  (mapcar (lambda (field)
            (if (eq (car field) 'own-sections)
                (cons 'own-sections
                      (cl-remove-if (lambda (s) (string-match-p "\\`\\(?:Verse\\|Sentence [0-9]+\\)\\'" (car s)))
                                    (cdr field)))
              field))
          (bcat-sentence--keep doc)))

(defun bcat-commentary--write (run)
  "Write the commentary document of RUN from the answers landed so far.
What is written is a new analysis (`bcat-sentence--fresh'): a document
corrected by hand is kept in analysis/.reviewed/ before
\(`bcat-sentence--keep-reviewed', 22.11. — as the sentence files since
20.11.), and the new one names it."
  (let* ((doc (plist-get run :doc))
         (section (plist-get run :section))
         (source (plist-get run :source))
         (parsed (bcat-commentary--merged run)))
    (bcat-sentence--save-visit doc)
    (let ((base (bcat-commentary-rump-context
                 section source
                 (cons (cons 'last-analyzed (format-time-string "%Y-%m-%d")) (bcat-commentary--keep doc))
                 (bcat-commentary--lemmata section source parsed)))
          (bcat-sentence--fresh (or (bcat-sentence--keep-reviewed doc) t)))
      (bcat-sentence--write doc (bcat-sentence--render "commentary"
                                                       (bcat-commentary--context base parsed (plist-get run :refs))
                                                       source)))))

(defun bcat-commentary--verse-assignment (verse-num lead)
  "The Tibetan pādas' Sanskrit segments of the verse VERSE-NUM of LEAD,
((TIB . SKT) …), as its Tibetan file says („Segment 140 · Skt. 92“)."
  (let ((text (bcat-sentence--text (bcat-sentence-partner-file verse-num lead))) (pos 0) (out '()))
    (while (string-match "^\\*\\* Segment \\([0-9]+\\) · Skt\\. \\([0-9]+\\)" text pos)
      (push (cons (string-to-number (match-string 1 text)) (string-to-number (match-string 2 text))) out)
      (setq pos (match-end 0)))
    (nreverse out)))

(defun bcat-commentary--patch-links (file sent-num source-file assignment)
  "Bring what the verse FILE (sentence SENT-NUM of SOURCE-FILE) says of
its commentary up to date, as the template writes it.
The header (#+CAT_COMMENTARY: the document and its name — C-c u K
follows it), in a file analysed and in a rump alike: 6.12.2026, after a
division (`bcat-commentary-follow-sections') the files of the later
verse still named the undivided document, and the jump from MSA IX.65
led to Sthiramati on IX.64.
In an analysed file the lines under * Commentary, before the bhāṣya,
„⟦N⟧ *Sthiramati:* lemmata in …“ per segment (31.10. abends: the
commentary at the end, „Kommentare, wie Sthiramati im MSA, die unbedingt
mit rein müssen“; before, ahead of each ⟦N⟧ translation, a place an old
file may still have).  The body of a file not yet analysed is left
alone."
  (let* ((text (bcat-sentence--text file))
         (analysed (string-match-p "^⟦[0-9]+⟧ " (bcat-sentence--segments-part text)))
         (links (and (not (string-empty-p text))
                     (bcat-commentary-verse-links sent-num source-file assignment)))
         (link (cdr (assq :link links))))
    (when (or analysed link)
      (let* ((name (regexp-quote (bcat-commentary--author (bcat-commentary-source source-file))))
             (lines (mapconcat (lambda (l) (format "⟦%d⟧ %s\n\n" (car l) (cdr l)))
                               (sort (cl-remove-if-not (lambda (l) (integerp (car l))) links)
                                     (lambda (a b) (< (car a) (car b))))
                               "")))
        (with-temp-buffer
          (insert text)
          (goto-char (point-min))
          ;; the header: in the head of the file, where the template has it
          (when (and link
                     (re-search-forward "^#\\+CAT_COMMENTARY:[ \t]*\\(.*\\)$"
                                        (save-excursion (and (re-search-forward "^\\* " nil t) (point)))
                                        t))
            (replace-match link t t nil 1))
          (goto-char (point-min))
          (while (and analysed
                      (re-search-forward (format "^\\(?:⟦[0-9]+⟧ \\)?\\*%s:\\* lemmata in .*\n\n?" name) nil t))
            (replace-match ""))
          (goto-char (point-min))
          (cond
           ((not analysed))
           ;; 18.11.: in a file of three parts ** Commentary, the last
           ;; heading of * Philology
           ((re-search-forward "^\\*\\*? Commentary\n" nil t)
            (insert lines))
           ((string-empty-p lines))
           ((progn (goto-char (point-min)) (re-search-forward "^\\* Philology$" nil t))
            (if (re-search-forward "^\\* " nil t)
                (beginning-of-line)
              (goto-char (point-max)))
            (insert "** Commentary\n" lines))
           (t
            (goto-char (point-min))
            (if (re-search-forward "^\\* \\(?:Further Reading\\|Working Translation\\)$" nil t)
                (beginning-of-line)
              (goto-char (point-max)))
            (insert "* Commentary\n" lines)))
          (unless (equal (buffer-string) text)
            (bcat-sentence--save-visit file)
            (bcat-sentence--write file (buffer-string))))))))

(defun bcat-commentary--open-segments (run &optional k)
  "The segments of RUN's Section — of its part K alone, when given —
that its document has no translation for, now that the answers are
written: their numbers in the order of the text
\(`bcat-sentence--segments-without-translation', what
`bcat-commentary-state' counts as `open')."
  (bcat-sentence--segments-without-translation
   (plist-get run :doc)
   (cl-loop for chunk in (if k
                             (list (nth (1- k) (plist-get run :chunk-list)))
                           (plist-get run :chunk-list))
            append (cl-loop for s in chunk append (mapcar #'car (plist-get s :segs))))))

(defun bcat-commentary--report-open (run k parsed response)
  "Part K of RUN has landed and is written: when segments of the part
have no analysis all the same, keep its RESPONSE
\(`bcat-analysis-keep-response') and say so — the part, the segments,
the numbers PARSED gives instead, the file.  6.12. (Sthiramati 812–814):
the answer was gone, and how it had numbered its segments could only be
guessed from its notes."
  (let ((open (bcat-commentary--open-segments run k)))
    (when open
      (let ((doc (plist-get run :doc))
            (given (sort (delq nil (mapcar #'bcat-analysis--num (alist-get 'segments parsed))) #'<)))
        (message "C-c u G: Kommentar %s, Teil %d: Segment%s %s ohne Analyse (die Antwort %s) — Antwort: %s"
                 (file-name-nondirectory doc) k (if (cdr open) "e" "")
                 (bcat-analysis--num-ranges open)
                 (if given
                     (format "nennt die Segmente %s" (bcat-analysis--num-ranges given))
                   "hat keine Segmente")
                 (bcat-analysis-keep-response doc response))))))

(defun bcat-commentary--finish (run)
  "All parts of RUN landed: status; when none failed and every segment
has its analysis, the verse files get their links and the document goes
to the reMarkable (C-c u H).  6.12. (MSA IX.64/65, Sthiramati 812–814):
a part answered, readable, but with its segments under numbers of its
own — ⟦1909⟧–⟦1916⟧ stayed without analysis, the status said „✓“ and
the PDFs were set.  Segments left open end the run like a part without
answer: said by number, no PDF, the next C-c u G asks again."
  (let* ((failed (plist-get run :failed))
         (open (and (not failed) (bcat-commentary--open-segments run))))
    (if (or failed open)
        (progn
          (bcat-commentary--status
           run (if failed
                   (format "%d von %d Teil(en) ohne Antwort oder nicht lesbar — erneut C-c u G"
                           (length failed) (plist-get run :chunks))
                 (format "%d Segment%s ohne Analyse (%s) — erneut C-c u G"
                         (length open) (if (cdr open) "e" "") (bcat-analysis--num-ranges open))))
          ;; 11.11.: the verse no longer waits for this commentary (its
          ;; PDF comes with the commentary of the next C-c u G).
          (when (fboundp 'bcat-dossier-landed)
            (bcat-dossier-landed (plist-get run :doc))))
      (bcat-commentary--status run "✓")
      ;; how far the new analysis departs from a corrected version it
      ;; replaced (C-c u d) — nothing is overwritten in silence
      (bcat-sentence--report-departures (plist-get run :doc))
      ;; 5.12.: the Section goes on to the next verse — said, not decided
      (let ((found (bcat-commentary-following-finding (plist-get run :doc))))
        (when found
          (message "C-c u G: Kommentar %s %s"
                   (file-name-nondirectory (plist-get run :doc)) found)
          (bcat-status-step (plist-get run :doc) :outline found)))
      ;; the verse files link the lemmata of „the“ commentary
      (bcat-commentary--link-verses (plist-get run :section) (plist-get run :source))
      (run-hook-with-args 'bcat-sentence-after-fetch-functions (plist-get run :doc)))))

(defun bcat-commentary--settle (doc run)
  "Keep RUN of DOC after one of its parts answered or failed: progress,
or — all parts in — the run ends (`bcat-commentary--finish')."
  (puthash doc run bcat-commentary--runs)
  (let ((done (+ (length (plist-get run :answers)) (length (plist-get run :failed)))))
    (if (< done (plist-get run :chunks))
        (bcat-commentary--status run (format "%d/%d Teile" done (plist-get run :chunks)))
      (remhash doc bcat-commentary--runs)
      (bcat-commentary--finish run))))

(defun bcat-commentary--land (doc k response)
  "Part K of the commentary of DOC answered with RESPONSE."
  (let ((run (gethash doc bcat-commentary--runs)))
    (when run
      (let* ((read (bcat-analysis-read response)))
        (if (car read)
            (progn
              (setq run (plist-put run :answers (cons (cons k (car read)) (plist-get run :answers))))
              ;; 5.12.: what to look at in the part's own texts
              (bcat-sentence--report-wording
               doc (format "Kommentar %s, Teil %d" (file-name-nondirectory doc) k) (car read)))
          (let ((path (bcat-analysis-keep-response doc response)))
            (message "C-c u G: Kommentar %s, Teil %d nicht lesbar (%s) — Antwort: %s"
                     (file-name-nondirectory doc) k (cdr read) path))
          (setq run (plist-put run :failed (cons k (plist-get run :failed)))))
        (puthash doc run bcat-commentary--runs)
        (when (car read)
          (bcat-commentary--write run)
          (bcat-commentary--report-open run k (car read) response))
        (bcat-commentary--settle doc run)))))

(defun bcat-commentary--fail (doc k reason)
  "Part K of the commentary of DOC ended without an answer (REASON) —
11.11., MSA IX.62 without network: counted like an unreadable part, so
the run ends and the next C-c u G asks again."
  (let ((run (gethash doc bcat-commentary--runs)))
    (when run
      (message "C-c u G: Kommentar %s, Teil %d ohne Antwort (%s)"
               (file-name-nondirectory doc) k reason)
      (bcat-commentary--settle doc (plist-put run :failed (cons k (plist-get run :failed)))))))

(defun bcat-commentary--submit (run chunks)
  "Send the commentary of RUN in CHUNKS, one Claude request each."
  (require 'tibetan-translation-discussion)
  (let* ((source (plist-get run :source))
         (doc (plist-get run :doc))
         (meta (ignore-errors (tibetan-analysis--read-source-metadata source)))
         (lead (bcat-commentary-lead source))
         (verses (bcat-commentary--verses (plist-get run :section) lead source))
         (verse (bcat-commentary--padas verses lead))
         ;; the bhāṣya translates a Sanskrit text: that goes with it
         (sanskrit (and (bcat-commentary-bhasya-p source)
                        (cl-loop for v in verses
                                 append (mapcar (lambda (g) (string-trim (cdr g)))
                                                (bcat-sentence--bhasya-segs v lead)))))
         ;; 5.12.: the verse that follows — a commentator goes on to it
         (following (bcat-commentary--following (plist-get run :section) lead source))
         ;; 6.12.: the other layers on the verses, to check against
         (layers (bcat-commentary--request-layers (plist-get run :section) lead source))
         (dm (plist-get run :dm))
         (entries (lambda (part)
                    (mapcar (lambda (s)
                              (cons (plist-get s :sent-num)
                                    (mapcar (lambda (g) (list (car g) (cdr g) (bcat-sentence--wylie (cdr g))))
                                            (plist-get s :segs))))
                            part)))
         (k 0))
    (bcat-commentary--status run (format "angefragt (%d Teil%s)" (length chunks)
                                         (if (= 1 (length chunks)) "" "e")))
    (dolist (chunk chunks)
      (let* ((k (cl-incf k))
             (sentences (funcall entries chunk))
             ;; 6.12.: a part reads what stands before and after it
             (around (cons (funcall entries (apply #'append (cl-subseq chunks 0 (1- k))))
                           (funcall entries (apply #'append (nthcdr k chunks)))))
             (tr (cdr (assq k dm)))
             (refs (and tr (list (cons "DharmaMitra" tr)))))
        (tibetan-discussion--submit
         (format "bcat-commentary-%d" k) doc
         (lambda ()
           (cons (bcat-commentary-system-prompt (or (plist-get meta :target-lang) "en"))
                 (bcat-commentary-user-prompt verse sentences refs (plist-get meta :claude-context)
                                              sanskrit following around layers)))
         (lambda (_f response) (bcat-commentary--land doc k response))
         (lambda (_f reason) (bcat-commentary--fail doc k reason)))))))

(defun bcat-commentary--dharmamitra (run chunks k)
  "DharmaMitra once on each of CHUNKS (the parts of RUN, the K-th first)
— the whole part's Tibetan, one request (Carsten 30.10.: „Dharma Mitra
nur 1x abholen und dann entsprechend auf die Segmente aufteilen“; per
sentence one run of IX.60 took 14 of the 100 a day) — one after the
other with the usual pause; then the Claude requests, which split it
onto the segments."
  (if (or (null chunks)
          ;; The daily limit reached: no more waiting for answers that
          ;; cannot come (30.10.).
          (and (fboundp 'tibetan-dharmamitra-api-limit-reached-p)
               (tibetan-dharmamitra-api-limit-reached-p)
               (progn (bcat-commentary--status run "DharmaMitra: Tageslimit erreicht") t)))
      (bcat-commentary--submit run (plist-get run :chunk-list))
    (let* ((chunk (car chunks))
           (part (list :sent-num (plist-get (car chunk) :sent-num)
                       :segs (cl-mapcan (lambda (s) (copy-sequence (plist-get s :segs))) chunk)))
           (tr (bcat-sentence--dharmamitra (plist-get run :doc) part)))
      (when tr
        (setq run (plist-put run :dm (cons (cons k tr) (plist-get run :dm))))
        (puthash (plist-get run :doc) run bcat-commentary--runs))
      (bcat-commentary--status run (format "DharmaMitra %d/%d" k (plist-get run :chunks)))
      (run-at-time (if (boundp 'tibetan-dharmamitra-sentence-request-delay)
                       tibetan-dharmamitra-sentence-request-delay 6.5)
                   nil #'bcat-commentary--dharmamitra run (cdr chunks) (1+ k)))))

(defun bcat-commentary-fetch (section commentary-source &optional status-file)
  "C-c u G for the commentary of SECTION of COMMENTARY-SOURCE: the
document (created when missing), DharmaMitra once per part, then Claude
— the whole commentary at once, in parts when long; each part lands as
it comes, and when all have, the verse files get their links and the
document goes to the reMarkable.  STATUS-FILE: the verse file below
whose status line the commentary gets its own (progress, PDF, upload).
Nothing while one runs already."
  (let ((doc (bcat-commentary-file section commentary-source)))
    (unless (gethash doc bcat-commentary--runs)
      (unless (file-exists-p doc)
        (bcat-commentary-create section commentary-source))
      (let* ((stale (bcat-commentary-stale-p section commentary-source))
             (sentences (bcat-commentary--sentences section commentary-source))
             (run (list :doc doc :section section :source commentary-source
                        :status-file status-file
                        :chunk-list (bcat-commentary--chunks sentences)
                        :chunks (length (bcat-commentary--chunks sentences))
                        :answers nil :failed nil :dm nil :refs nil)))
        (puthash doc run bcat-commentary--runs)
        (when status-file
          (bcat-status-add doc (or (bcat-sentence--header-value doc "TITLE")
                                   (file-name-base doc))
                           status-file)
          ;; 3.12.: why a document that had its analysis is fetched again
          (when stale
            (bcat-status-step doc :state "Sätze der Quelle neu geteilt — neu analysiert")))
        (bcat-commentary--status run "DharmaMitra …")
        (run-at-time 0 nil #'bcat-commentary--dharmamitra run (plist-get run :chunk-list) 1)
        doc))))

;; ----------------------------------------------------------------------------
;; C-c u K: between verse and commentary (Carsten 30.10.: „Links in den
;; Versen und Kommentaren zu den entsprechenden Stellen“)
;; ----------------------------------------------------------------------------

(defun bcat-commentary--link-target (link from)
  "The file and search option of the org LINK „[[file:PATH::OPT][…]]“,
PATH relative to FROM's folder: (FILE . OPT), OPT nil when absent."
  (when (and link (string-match "\\[\\[file:\\([^]:]+\\)\\(?:::\\([^]]+\\)\\)?\\]" link))
    (cons (expand-file-name (match-string 1 link) (file-name-directory from))
          (match-string 2 link))))

(defun bcat-commentary--block-at-point ()
  "The block of the segment point is in as (N . TEXT), or nil: `**
Segment N' in a verse file, `*** Segment N' (under its sentence, 22.11.)
in a commentary document."
  (save-excursion
    (end-of-line)
    (when (and (re-search-backward "^\\*\\{1,3\\} " nil t)
               (looking-at "^\\*\\*\\*? Segment \\([0-9]+\\)\\b"))
      (let ((n (string-to-number (match-string 1)))
            (start (point)))
        (forward-line 1)
        (cons n (buffer-substring-no-properties
                 start (if (re-search-forward "^\\*\\{1,3\\} " nil t) (match-beginning 0) (point-max))))))))

(defun bcat-commentary--visit-lemma (doc seg tibetan)
  "Show the commentary document DOC at the first segment whose lemma is
the verse segment SEG (TIBETAN: a Tibetan pāda, else a Sanskrit
segment), or at its top."
  (bcat-parallel--visit doc nil)
  (when (and seg
             (re-search-forward
              (if tibetan
                  (format "^\\*Lemma:\\* verse, .*\\]\\[Tib\\. %d\\]\\]" seg)
                (format "^\\*Lemma:\\* verse, .*(Skt\\. \\[\\[[^]]*\\]\\[%d\\]\\])" seg))
              nil t)
             (re-search-backward "^\\*+ Segment " nil t))
    (beginning-of-line)
    (when (fboundp 'org-reveal) (ignore-errors (org-reveal)))))

(defun bcat-commentary--source-jump (file)
  "C-c u K in the source FILE: verse ↔ the commentary's Section."
  (let* ((place (or (bcat-parallel--source-place) (user-error "Kein Satz an Punkt")))
         (label (plist-get (bcat-sentence--sentence (car place) file) :section-label)))
    (if (equal (bcat-sentence-template-name file) "commentary")
        (let* ((lead (bcat-commentary-lead file))
               (verse (car (and label (bcat-commentary--verses label lead file)))))
          (unless verse (user-error "Kein Vers zu %s" (or label "dieser Stelle")))
          (bcat-parallel--visit lead (format "^\\*+ Sentence %d\\b" (plist-get verse :sent-num))))
      (let* ((lead (if (equal (bcat-sentence-template-name file) "bilingual-tibetan")
                       (bcat-sentence-parallel-source file)
                     file))
             (csrc (and lead (bcat-commentary-source lead)))
             (section (and csrc label (bcat-commentary-section label lead csrc))))
        (unless csrc
          (user-error "%s nennt keinen Kommentar (#+CAT_COMMENTARY)" (file-name-nondirectory file)))
        (unless section (user-error "Kein Kommentar zu %s" (or label "dieser Stelle")))
        (bcat-parallel--visit csrc (format "^\\*+ %s$" (regexp-quote section)))))))

;;;###autoload
(defun bcat-commentary-jump ()
  "C-c u K: between a verse and its commentary — the counterpart of
C-c u J (Carsten 30.10.).  In a verse file: the commentary document, at
the first segment that quotes the segment at point.  In the commentary
document: from a segment with a lemma to the Tibetan pāda it quotes,
else to the first verse.  In a source: the other source — from a verse
to the commentary's Section, from the commentary to its verse."
  (interactive)
  (let* ((file (or (buffer-file-name) (user-error "Buffer besucht keine Datei")))
         (template (bcat-sentence-file-p file)))
    (cond
     ((equal template "commentary")
      (let* ((block (bcat-commentary--block-at-point))
             (lemma (and block (string-match "^\\*Lemma:\\* verse, \\(\\[\\[[^]]+\\]\\[Tib\\. [0-9]+\\]\\]\\)"
                                             (cdr block))
                         (bcat-commentary--link-target (match-string 1 (cdr block)) file)))
             (verse (bcat-commentary--link-target (bcat-sentence--header-value file "CAT_VERSE") file))
             (target (or lemma verse (user-error "%s nennt keinen Vers" (file-name-nondirectory file)))))
        (unless (file-exists-p (car target))
          (user-error "%s fehlt noch — C-c u G" (file-name-nondirectory (car target))))
        (bcat-parallel--visit (car target)
                              (and lemma (cdr lemma) (string-match "Segment \\([0-9]+\\)" (cdr lemma))
                                   (format "^\\*\\* Segment %s\\b" (match-string 1 (cdr lemma)))))))
     ((assoc template bcat-sentence--pair-templates)
      (let* ((doc (car (bcat-commentary--link-target
                        (bcat-sentence--header-value file "CAT_COMMENTARY") file))))
        (unless doc
          (user-error "%s hat keinen Kommentar (#+CAT_COMMENTARY)" (file-name-nondirectory file)))
        (unless (file-exists-p doc)
          (user-error "%s fehlt noch — C-c u A oder C-c u G" (file-name-nondirectory doc)))
        (bcat-commentary--visit-lemma doc (car (bcat-commentary--block-at-point))
                                      (equal template "bilingual-tibetan"))))
     ((bcat-sentence-template-name file)
      (bcat-commentary--source-jump file))
     (t (user-error "%s ist weder Vers noch Kommentar" (file-name-nondirectory file))))))

(provide 'bcat-commentary)
;;; bcat-commentary.el ends here
