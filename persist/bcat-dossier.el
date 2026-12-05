;;; bcat-dossier.el --- The reading dossier of a verse -*- lexical-binding: t -*-

;; This file is not part of GNU Emacs.

;;; Commentary:
;; Carsten 5.11.2026: „Im Mahāyānasūtrālaṃkāra Reading sind wir ziemlich
;; schnell zwischen Vers, Vasubandhu und Sthiramati hin und her
;; gesprungen.  Da fiel es mir schwer mitzukommen.“  His model, a study
;; edition of MSA IX.60–66: per verse the layers one under the other,
;; each with its siglum.  Decisions: always per verse; the org file
;; first — „das .org, das ja mein 1st Screen beim Reading ist“; the
;; Abhidharmasamuccaya too (root sentence + its bhāṣya sentence).
;;
;; The dossier of a verse (or of an AS root sentence) is written from
;; the files that exist — no request:
;;   01 the text: Sanskrit and Tibetan lines, the translation
;;   02 the bhāṣya: Sanskrit and Tibetan, its translation (or a note
;;      that it comes with the next C-c u G), the hint
;;   03 the commentary (MSA: Sthiramati): per sentence „N · folio“,
;;      Uchen over Wylie — the lines that take up the verse in bold —,
;;      → its translation, the lemma
;; and „* Meine Notizen“, kept across every rebuild.  Template
;; dossier.org (cascade); file <text>/dossier/<name>.org beside
;; handouts/.  C-c u V; C-c u G ends with it.

;;; Code:

(require 'cl-lib)
(require 'subr-x)
(require 'bcat-sentence)
(require 'bcat-template)

(declare-function bcat-relayout-file-context "bcat-relayout" (file))
(declare-function bcat-export-info "bcat-export" (file))
(declare-function bcat-export-views "bcat-export" (file))
(declare-function bcat-commentary-sources "bcat-commentary" (source-file))
(declare-function bcat-commentary-bhasya-p "bcat-commentary" (commentary-source))
(declare-function bcat-commentary-sections "bcat-commentary" (label lead commentary-source))
(declare-function bcat-commentary-file "bcat-commentary" (section commentary-source))
(declare-function bcat-commentary--author "bcat-commentary" (commentary-source))
(declare-function bcat-commentary-doc-text "bcat-commentary" (doc))
(declare-function tibetan-sentence--source-file-from-analysis "tibetan-sentence-persist" (analysis-file))
(declare-function tibetan-sentence--sent-id-from-filename "tibetan-sentence-persist" (filename))
(declare-function tibetan-sentence--filepath "tibetan-sentence-persist" (sent-num &optional folder source-file))
(declare-function tibetan-cascade--scope-at-point "tibetan-cascade" ())
(declare-function tibetan-discussion-paper--temp-source-p "tibetan-discussion-paper" (file))

(defcustom bcat-dossier-auto t
  "When non-nil, C-c u G ends with the dossier of the verse."
  :type 'boolean
  :group 'buddhist-cat)

(defconst bcat-dossier--notes "Meine Notizen"
  "The heading of the user's notes in a dossier — kept across rebuilds.")

(defconst bcat-dossier--missing-translation
  "[noch nicht übersetzt — kommt mit dem nächsten C-c u G]"
  "What stands for a layer's translation not fetched yet.")

(defun bcat-dossier--filled (v)
  "V when it is a string not blank, else nil."
  (and (stringp v) (not (string-blank-p v)) v))

;; ----------------------------------------------------------------------------
;; Layers
;; ----------------------------------------------------------------------------

(defun bcat-dossier--block (pairs)
  "The verse block of PAIRS ((LINE . TRANSCRIPTION) …), the empty parts
left out — or nil."
  (let ((lines (delq nil (apply #'append (mapcar (lambda (p) (list (bcat-dossier--filled (car p))
                                                                   (bcat-dossier--filled (cdr p))))
                                                 pairs)))))
    (and lines (string-join lines "\n"))))

(defun bcat-dossier--tibetan-pairs (items line-key)
  "(UCHEN . WYLIE) of ITEMS (alists with LINE-KEY and `wylie'); a missing
Wylie made from the Uchen."
  (mapcar (lambda (s)
            (let ((u (alist-get line-key s)))
              (cons u (or (bcat-dossier--filled (alist-get 'wylie s))
                          (and (bcat-dossier--filled u) (bcat-sentence--wylie u))))))
          items))

(defun bcat-dossier--translation (context)
  "The translation of the text of CONTEXT as it is read first: the
proposal without its decisions, else „*Translation:* …“; nil without."
  (let* ((proposal (car (bcat-analysis-split-proposal (alist-get 'proposal context)))))
    (or (bcat-dossier--filled proposal)
        (let ((tr (bcat-dossier--filled (alist-get 'translation context))))
          (and tr (concat "*Translation:* " tr))))))

(defun bcat-dossier-text-layer (context)
  "The text layer of a sentence file's CONTEXT: (verses . (BLOCK …))
— the Sanskrit lines (Devanāgarī, IAST), the Tibetan (Uchen, Wylie; of
the file itself or of its partner) — and (translation . TEXT)."
  (let* ((segs (alist-get 'segments context))
         (skt (bcat-dossier--block
               (append (mapcar (lambda (s) (cons (alist-get 'devanagari s) (alist-get 'samhita s))) segs)
                       (mapcar (lambda (s) (cons (alist-get 'devanagari s) (alist-get 'samhita s)))
                               (alist-get 'sanskrit context)))))
         (tib (bcat-dossier--block
               (append (bcat-dossier--tibetan-pairs (alist-get 'tibetan-lines context) 'line)
                       (bcat-dossier--tibetan-pairs
                        (cl-remove-if-not (lambda (s) (bcat-dossier--filled (alist-get 'uchen s))) segs)
                        'uchen)))))
    `((verses . ,(mapcar (lambda (b) `((text . ,b))) (delq nil (list skt tib))))
      (translation . ,(bcat-dossier--translation context)))))

(defun bcat-dossier-bhasya-layer (context)
  "The bhāṣya layer of a verse file's CONTEXT, or nil without bhāṣya:
its Sanskrit and Tibetan lines, its translation (`bhasya-translation',
else the note that it comes with the next fetch), the hint."
  (when (alist-get 'bhasya-p context)
    (let ((skt (bcat-dossier--block (mapcar (lambda (s) (cons (alist-get 'devanagari s) (alist-get 'samhita s)))
                                            (alist-get 'bhasya-sanskrit context))))
          (tib (bcat-dossier--block (bcat-dossier--tibetan-pairs (alist-get 'bhasya-tibetan context) 'uchen))))
      `((verses . ,(mapcar (lambda (b) `((text . ,b))) (delq nil (list skt tib))))
        (translation . ,(concat "*Translation:* "
                                (or (bcat-dossier--filled (alist-get 'bhasya-translation context))
                                    bcat-dossier--missing-translation)))
        (note . ,(bcat-dossier--filled (alist-get 'bhasya-hint context)))))))

(defun bcat-dossier--spread (units sentences)
  "How many of UNITS go with each of SENTENCES — both lists of lengths,
of two texts that say the same in the same order (the daṇḍa units of
the Sanskrit bhāṣya, the sentences of its Tibetan): consecutive groups,
as many as there are sentences, each with at least one unit, cut where
the running share of the units' length is nearest to that of the
sentences'.  With as many units as sentences: one each.  nil when there
are fewer units than sentences, or none — nothing to spread."
  (let ((n (length units)) (k (length sentences)))
    (when (and (> n 0) (>= n k) (> k 0))
      (let* ((total-u (float (max 1 (apply #'+ units))))
             (total-s (float (max 1 (apply #'+ sentences))))
             (cum-u (let ((sum 0)) (mapcar (lambda (l) (/ (setq sum (+ sum l)) total-u)) units)))
             (cum-s (let ((sum 0)) (mapcar (lambda (l) (/ (setq sum (+ sum l)) total-s)) sentences)))
             (prev 0) (groups '()))
        (cl-loop for j from 1 below k
                 for target = (nth (1- j) cum-s)
                 do (let ((best nil) (best-d nil))
                      (cl-loop for c from (1+ prev) to (- n (- k j))
                               for d = (abs (- (nth (1- c) cum-u) target))
                               when (or (null best-d) (< d best-d))
                               do (setq best c best-d d))
                      (push (- best prev) groups)
                      (setq prev best)))
        (push (- n prev) groups)
        (nreverse groups)))))

(defun bcat-dossier-bhasya-sentences (context docs folios to &optional pdf)
  "The bhāṣya layer of a verse sentence by sentence (Carsten 22.11.:
„Bhasya bitte machen“ — as the commentator's), or nil when its
documents DOCS have no sentences: (items . …) — the sentences of the
analysed bhāṣya (`bcat-dossier-commentary-items' with FOLIOS, TO, PDF),
each with the Sanskrit that belongs to it above its Tibetan
\(`bhasya-sanskrit' of the verse file's CONTEXT, spread over the
sentences by `bcat-dossier--spread') and the translation from its
analysis — and (note . the hint of the verse's analysis).  With fewer
Sanskrit units than sentences the Sanskrit stands as a block before
them (verses)."
  (let* ((items (cl-loop for doc in docs append (bcat-dossier-commentary-items doc folios to pdf)))
         (skt (cl-remove-if-not
               (lambda (p) (or (bcat-dossier--filled (car p)) (bcat-dossier--filled (cdr p))))
               (mapcar (lambda (s) (cons (alist-get 'devanagari s) (alist-get 'samhita s)))
                       (alist-get 'bhasya-sanskrit context))))
         (groups (bcat-dossier--spread
                  (mapcar (lambda (p) (length (or (bcat-dossier--filled (cdr p)) (car p)))) skt)
                  (mapcar (lambda (i) (length (or (alist-get 'lines i) ""))) items)))
         (rest skt))
    (when items
      `(,@(and skt (not groups)
               `((verses . (((text . ,(bcat-dossier--block skt)))))))
        (note . ,(bcat-dossier--filled (alist-get 'bhasya-hint context)))
        (items . ,(if (not groups)
                      items
                    (cl-mapcar
                     (lambda (item n)
                       (let ((mine (seq-take rest n)))
                         (setq rest (nthcdr n rest))
                         (cons (cons 'lines
                                     (string-join (delq nil (list (bcat-dossier--block mine)
                                                                  (bcat-dossier--filled (alist-get 'lines item))))
                                                  "\n"))
                               (assq-delete-all 'lines (copy-alist item)))))
                     items groups)))))))

(defun bcat-dossier--folios (commentary-source)
  "Hash: segment number → :FOLIO: of COMMENTARY-SOURCE — the whole
value („D105b4“; „Ms 82b4“ for a manuscript)."
  (let ((table (make-hash-table)))
    (when (and commentary-source (file-readable-p commentary-source))
      (with-temp-buffer
        (insert-file-contents commentary-source)
        (goto-char (point-min))
        (while (re-search-forward "^\\*+ Segment \\([0-9]+\\)[ \t]*\n[ \t]*:PROPERTIES:[ \t]*\n\\(?:[ \t]*:[^\n]*\n\\)*?[ \t]*:FOLIO:[ \t]*\\([^\n]*[^ \t\n]\\)" nil t)
          (puthash (string-to-number (match-string 1)) (match-string 2) table))))
    table))

(defun bcat-dossier--relink (text from to)
  "TEXT with its relative file links (written in a file of the folder
FROM) as seen from the folder TO."
  (replace-regexp-in-string
   "\\[\\[file:\\([^]:][^]:]*\\)"
   (lambda (m)
     (let ((path (match-string 1 m)))
       (concat "[[file:" (if (file-name-absolute-p path) path
                           (file-relative-name (expand-file-name path from) to)))))
   text t t))

(defun bcat-dossier-commentary-items (doc folios to &optional pdf)
  "The sentences of the commentary document DOC as items: (head . „N ·
folio“) with FOLIOS (`bcat-dossier--folios'), (lines . the Uchen and
Wylie lines, a line of a segment that takes up the verse — *Lemma:* or
„(lemma)“ in its analysis — in bold), (item-translation . …), (lemma .
the *Lemma:* line, its links seen from the folder TO), (item-link . into
the analysis of the sentence in the document — not with PDF: there the
analysis is in the commentary's own document, 22.11.).

For who sets the sentences as running text (3.12., the handout in two
parts): (parts . the same lines segment by segment — ((uchen . U) (wylie
. W) (folio . the place of THIS segment) (lemma-p . t when it takes up
the verse)) …) and (doc . DOC)."
  (let* ((whole (bcat-commentary-doc-text doc))
         (from (file-name-directory doc))
         (part (lambda (title)
                 (if (string-match (format "^\\* %s[ \t]*\n" title) whole)
                     (let ((b (match-end 0)))
                       (substring whole b (if (string-match "^\\* " whole b) (match-beginning 0) (length whole))))
                   "")))
         ;; 22.11.: the lines and the translation of a sentence stand under
         ;; * Text, its segments (lemma, analysis) under * Philology
         (text (funcall part "Text"))
         (philology (funcall part "Philology"))
         (sentence (lambda (in n)
                     (if (string-match (format "^\\*\\* Sentence %s[ \t]*\n" n) in)
                         (let ((b (match-end 0)))
                           (substring in b (if (string-match "^\\*\\* " in b) (match-beginning 0) (length in))))
                       "")))
         (items '()) (start 0))
    (while (string-match "^\\*\\* Sentence \\([0-9]+\\)[ \t]*\n" text start)
      (let* ((n (match-string 1 text))
             (beg (match-end 0))
             (end (if (string-match "^\\*\\* " text beg) (match-beginning 0) (length text)))
             (body (substring text beg end))
             (analysis (funcall sentence philology n))
             (verse (and (string-match "#\\+begin_verse\n\\(\\(?:.\\|\n\\)*?\\)\n#\\+end_verse" body)
                         (split-string (match-string 1 body) "\n")))
             (segs (let ((s 0) (out '()))
                     (while (string-match "^\\*\\*\\* Segment \\([0-9]+\\)[^\n]*\n" analysis s)
                       (let* ((num (string-to-number (match-string 1 analysis)))
                              (sb (match-end 0))
                              (se (if (string-match "^\\*\\*\\* " analysis sb) (match-beginning 0) (length analysis))))
                         (push (cons num (string-match-p "^\\*Lemma:\\*\\|(lemma)" (substring analysis sb se))) out)
                         (setq s se)))
                     (nreverse out)))
             (folio (and segs (gethash (car (car segs)) folios)))
             (lines '())
             (parts '()))
        (cl-loop for (u w) on verse by #'cddr
                 for i from 0
                 do (let ((lemma (and (cdr (nth i segs)) (bcat-dossier--filled u) t)))
                      (push (if lemma (format "*%s*" (string-trim u)) u) lines)
                      (when w (push w lines))
                      (push `((uchen . ,(string-trim u))
                              (wylie . ,(and w (string-trim w)))
                              (folio . ,(and (nth i segs) (gethash (car (nth i segs)) folios)))
                              (lemma-p . ,lemma))
                            parts)))
        (push `((head . ,(if folio (format "%s · %s" n folio) n))
                (item-link . ,(unless pdf
                                (format "[[file:%s::*Sentence %s][Analyse]]" (file-relative-name doc to) n)))
                (lines . ,(string-join (nreverse lines) "\n"))
                (parts . ,(nreverse parts))
                (doc . ,doc)
                (item-translation . ,(and (string-match "^\\*Translation:\\* \\(.+\\)$" body)
                                          (match-string 1 body)))
                (lemma . ,(and (string-match "^\\*Lemma:\\* \\(.+\\)$" analysis)
                               (bcat-dossier--relink (match-string 1 analysis) from to))))
              items)
        (setq start end)))
    (nreverse items)))

;; ----------------------------------------------------------------------------
;; The dossier of a sentence file
;; ----------------------------------------------------------------------------

(defun bcat-dossier--asbh-p (n source)
  "Non-nil when sentence N of SOURCE is a bhāṣya sentence (tag :asbh:)."
  (with-temp-buffer
    (insert-file-contents source)
    (goto-char (point-min))
    (re-search-forward (format "^\\*+ Sentence %d\\b[^\n]*:asbh:" n) nil t)))

(defun bcat-dossier--neighbour (n source direction)
  "The number of the sentence after (DIRECTION 1) or before (-1) N in
SOURCE, or nil."
  (let* ((nums (mapcar (lambda (s) (plist-get s :sent-num)) (bcat-sentence--sentences source)))
         (pos (cl-position n nums)))
    (and pos (nth (+ pos direction) nums))))

(defun bcat-dossier-files (file)
  "The files of the dossier the sentence FILE belongs to: (:lead FILE
:source S :sent-num N :bhasya FILE-or-nil) — the lead is the Sanskrit
file of a pair, the root sentence of an AS bhāṣya sentence and the verse
of a bhāṣya that is a sentence pair of its own (4.12., MSA:
`bcat-sentence-bhasya-pair-p'); :bhasya the sentence file of its
bhāṣya, when there is one — of such a pair once it is analysed: a file
only laid out has nothing to show, and what the verse file has of the
bhāṣya (its text, translation and hint) stays in its place till then."
  (let* ((source (tibetan-sentence--source-file-from-analysis file))
         (n (tibetan-sentence--sent-id-from-filename file)))
    (when (and source n)
      (when (equal (bcat-sentence-template-name source) "bilingual-tibetan")
        (let ((partner (bcat-sentence-partner-file n source)))
          (when partner
            (setq file partner
                  source (tibetan-sentence--source-file-from-analysis partner)
                  n (tibetan-sentence--sent-id-from-filename partner)))))
      (when (bcat-dossier--asbh-p n source)
        (let ((root (bcat-dossier--neighbour n source -1)))
          (when root
            (setq n root
                  file (tibetan-sentence--filepath root (bcat-sentence--analysis-folder source) source)))))
      ;; the bhāṣya of a verse as a whole: its verse leads
      (let* ((own (bcat-sentence--sentence n source))
             (verse (and (plist-get own :bhasya)
                         (cl-find-if (lambda (s) (plist-get s :verse))
                                     (bcat-sentence--section-sentences own source)))))
        (when verse
          (setq n (plist-get verse :sent-num)
                file (tibetan-sentence--filepath n (bcat-sentence--analysis-folder source) source))))
      (let* ((next (bcat-dossier--neighbour n source 1))
             (own (bcat-sentence--sentence n source))
             (whole (and (plist-get own :verse)
                         (cl-find-if (lambda (s) (plist-get s :bhasya))
                                     (bcat-sentence--section-sentences own source))))
             (bhasya (cond (whole
                            (let ((f (tibetan-sentence--filepath (plist-get whole :sent-num)
                                                                 (bcat-sentence--analysis-folder source)
                                                                 source)))
                              (and (file-exists-p f)
                                   (not (eq 'full (bcat-sentence-fetch-state
                                                   f (mapcar #'car (plist-get whole :segs)))))
                                   f)))
                           ((and next (bcat-dossier--asbh-p next source))
                            (tibetan-sentence--filepath next (bcat-sentence--analysis-folder source)
                                                        source)))))
        (list :lead file :source source :sent-num n
              :bhasya (and bhasya (file-exists-p bhasya) bhasya))))))

(defun bcat-dossier--siglum (source)
  "The #+TIBETAN_SIGLUM of SOURCE, or nil."
  (and source (bcat-dossier--filled (bcat-sentence--header-value source "TIBETAN_SIGLUM"))))

(defun bcat-dossier--heading (no title sigla)
  "„01 TITLE (SIGLA joined by ·)“."
  (let ((sigla (delq nil sigla)))
    (format "%02d %s%s" no title (if sigla (format " (%s)" (string-join sigla " · ")) ""))))

(defun bcat-dossier-path (lead)
  "The dossier file of the LEAD sentence file: <text>/dossier/<name>.org,
named like its PDF in handouts/."
  (let ((handout (plist-get (bcat-export-info lead) :handout)))
    (and handout
         (expand-file-name (concat (file-name-base handout) ".org")
                           (expand-file-name "dossier" (file-name-directory
                                                        (directory-file-name (file-name-directory handout))))))))

(defun bcat-dossier-context (file &optional pdf)
  "The fields of the dossier the sentence FILE belongs to, or nil:
label, path, links to the analyses, layers (text, bhāṣya, commentary),
each with its link into the analysis — the file, or with PDF the jump
target of the dossier's PDF (#segments, #bhasya, #commentary, #comm-N);
`bhasya-docs' (the documents of the analysed bhāṣya), `commentaries'
\((AUTHOR DOC …) … — a commentator and the documents of his Sections
that cover the verse) and `commentary-docs' (all of these documents).
With PDF a layer whose analysis is in documents of its own names them
\(„Analyse: MSA XI.15 Bhāṣya“) instead of jumping (22.11.)."
  (require 'bcat-relayout)
  (require 'bcat-export)
  (require 'bcat-commentary)
  (let* ((files (bcat-dossier-files file))
         (lead (plist-get files :lead))
         (read (and lead (file-exists-p lead) (bcat-relayout-file-context lead))))
    (when (and read (not (plist-get read :error)))
      (let* ((source (plist-get read :source))
             (ctx (plist-get read :context))
             (n (plist-get files :sent-num))
             (path (bcat-dossier-path lead))
             (to (file-name-directory path))
             (partner-source (bcat-sentence-parallel-source source))
             (verse-p (bcat-sentence--verse-mode-p source))
             (sigla (list (bcat-dossier--siglum source) (bcat-dossier--siglum partner-source)))
             (layers '())
             (bhasya-docs nil) (groups '())
             (links (list (cons "Text" lead)))
             (partner (bcat-sentence-partner-file n source)))
        (when (and partner (file-exists-p partner)) (push (cons "Tib." partner) links))
        (push `((heading . ,(bcat-dossier--heading 1 (if verse-p "Vers" "Text") sigla))
                (link . ,(if pdf "[[#segments][Analyse ↓]]"
                           (format "[[file:%s][Analyse]]" (file-relative-name lead to))))
                ,@(bcat-dossier-text-layer ctx))
              layers)
        ;; 22.11.: the commentaries named for the verse — the bhāṣya
        ;; (the Tibetan source of the pair, analysed) and the
        ;; commentators —, of each every Section that covers the verse
        ;; (Phywa pa: the introduction to a group of verses and the
        ;; Section on the pair), the documents that exist
        (let* ((sources (and verse-p (bcat-commentary-sources source)))
               (verse (and sources (bcat-sentence--sentence n source)))
               (docs-of (lambda (commentary)
                          (and verse
                               (cl-remove-if-not
                                #'file-exists-p
                                (mapcar (lambda (section) (bcat-commentary-file section commentary))
                                        (bcat-commentary-sections (plist-get verse :section-label)
                                                                  source commentary))))))
               ;; „Analyse: MSA XI.15 Bhāṣya“ — where the analysis of a
               ;; layer is to be found, by the names of its documents
               (names (lambda (docs)
                        (concat "Analyse: "
                                (mapconcat (lambda (doc) (plist-get (bcat-export-info doc) :label))
                                           docs " · ")))))
          (let ((bh (bcat-dossier-bhasya-layer ctx))
                (bh-file (plist-get files :bhasya)))
            ;; the documents of the analysed bhāṣya — unless it has a
            ;; sentence file of its own (4.12.: then that is its analysis)
            (setq bhasya-docs (and (not (and bh bh-file))
                                   (cl-loop for c in sources
                                            when (bcat-commentary-bhasya-p c) append (funcall docs-of c))))
            (cond
             ;; (4.12.: a sentence file of the bhāṣya goes before the
             ;; block below the verse — the bhāṣya as a sentence pair
             ;; of its own, `bcat-sentence-bhasya-pair-p')
             ((and bh (not bh-file))
              (dolist (doc bhasya-docs) (push (cons "Bhāṣya" doc) links))
              (push `((heading . ,(bcat-dossier--heading 2 "Bhāṣya" sigla))
                      ;; its Tibetan analysed: in the document of the
                      ;; bhāṣya (22.11.: a file of its own) — a link to
                      ;; it, in the PDF its name
                      ,@(and bhasya-docs
                             `((link . ,(if pdf (funcall names bhasya-docs)
                                          (format "[[file:%s][Analyse]]"
                                                  (file-relative-name (car bhasya-docs) to))))))
                      ;; … and then sentence by sentence, as the
                      ;; commentator; not analysed: the text as before
                      ,@(or (and bhasya-docs
                                 (bcat-dossier-bhasya-sentences
                                  ctx bhasya-docs
                                  (bcat-dossier--folios (cl-find-if #'bcat-commentary-bhasya-p sources))
                                  to pdf))
                            bh))
                    layers))
             (bh-file
              (let ((bread (bcat-relayout-file-context bh-file)))
                (unless (plist-get bread :error)
                  (push (cons "Bhāṣya" bh-file) links)
                  (push `((heading . ,(bcat-dossier--heading 2 "Bhāṣya" sigla))
                          (link . ,(if pdf "[[#bhasya][Analyse ↓]]"
                                     (format "[[file:%s][Analyse]]" (file-relative-name bh-file to))))
                          ,@(bcat-dossier-text-layer (plist-get bread :context)))
                        layers))))))
          (dolist (commentary (cl-remove-if #'bcat-commentary-bhasya-p sources))
            (let ((docs (funcall docs-of commentary)))
              (when docs
                (let ((author (bcat-commentary--author commentary))
                      (folios (bcat-dossier--folios commentary)))
                  (dolist (doc docs)
                    (push (cons (if (cdr docs)
                                    (format "%s (%s)" author
                                            (or (bcat-dossier--doc-section doc) (file-name-base doc)))
                                  author)
                                doc)
                          links))
                  (push `((heading . ,(bcat-dossier--heading (1+ (length layers)) author
                                                             (list (bcat-dossier--siglum commentary))))
                          ,@(and pdf `((link . ,(funcall names docs))))
                          (items . ,(cl-loop for doc in docs
                                             append (bcat-dossier-commentary-items doc folios to pdf))))
                        layers)
                  (push (cons author docs) groups))))))
        `((label . ,(plist-get (bcat-export-info lead) :label))
          (path . ,path)
          (analysis . ,(mapconcat (lambda (l) (format "[[file:%s][%s]]" (file-relative-name (cdr l) to) (car l)))
                                  (nreverse links) " · "))
          (layers . ,(nreverse layers))
          (bhasya-docs . ,bhasya-docs)
          (commentaries . ,(reverse groups))
          (commentary-docs . ,(append bhasya-docs
                                      (cl-loop for g in (reverse groups) append (cdr g)))))))))

(defun bcat-dossier--keep-notes (path)
  "The body of „* Meine Notizen“ in the dossier PATH, or nil."
  (when (file-readable-p path)
    (bcat-sentence--l1-body (with-temp-buffer (insert-file-contents path) (buffer-string))
                            bcat-dossier--notes)))

(defun bcat-dossier-write (file)
  "Write the dossier the sentence FILE belongs to (template dossier,
cascade of its source); the notes stay.  Returns its path, or nil."
  (let ((ctx (bcat-dossier-context file)))
    (when ctx
      (let* ((path (alist-get 'path ctx))
             (notes (bcat-dossier--keep-notes path))
             (source (tibetan-sentence--source-file-from-analysis file))
             (text (bcat-template-render-named "dossier" (cons (cons 'my-notes (or notes "")) ctx) source)))
        (make-directory (file-name-directory path) t)
        (let ((coding-system-for-write 'utf-8-unix))
          (write-region text nil path nil 'silent))
        (let ((buf (get-file-buffer path)))
          (when buf (with-current-buffer buf (revert-buffer t t t))))
        path))))

;; ----------------------------------------------------------------------------
;; The PDF of the dossier (step 3)
;; ----------------------------------------------------------------------------

(defun bcat-dossier--split-parts (view)
  "VIEW (org text) as ((ID TITLE TEXT) …) per heading of level 1 — ID
its CUSTOM_ID or nil, TEXT from the heading on; what stands before the
first heading is left out."
  (let ((parts '()) (start 0))
    (while (string-match "^\\* \\(.+\\)$" view start)
      (let* ((beg (match-beginning 0))
             (title (match-string 1 view))
             (end (if (string-match "^\\* " view (match-end 0)) (match-beginning 0) (length view)))
             (text (substring view beg end))
             (id (and (string-match "\\`[^\n]*\n:PROPERTIES:\n\\(?:[^\n]*\n\\)*?:CUSTOM_ID: \\([^ \t\n]+\\)" text)
                      (match-string 1 text))))
        (push (list id title text) parts)
        (setq start end)))
    (nreverse parts)))

(defun bcat-dossier--demote (text)
  "TEXT with every heading one level down."
  (replace-regexp-in-string "^\\(\\*+\\) " "*\\1 " text t))

(defconst bcat-dossier--page-break "#+LATEX: \\clearpage\n"
  "A new page in the PDF (as in the pdf-bilingual templates).")

(defun bcat-dossier--page-breaks (reading)
  "The reading page READING (the layers demoted to `** ') with a new page
before every layer but the first and before the second language of a
layer (a verse block right after another) — Carsten 9.11.: room for
notes on the reMarkable.  The commentary's sentences (`*** ') stay
together."
  (let ((first t))
    (replace-regexp-in-string
     "^#\\+end_verse\n\\(?:[ \t]*\n\\)*\\(#\\+begin_verse\\)"
     (lambda (m) (replace-regexp-in-string "#\\+begin_verse\\'"
                                           (concat bcat-dossier--page-break "#+begin_verse") m t t))
     (replace-regexp-in-string
      "^\\*\\* "
      (lambda (m) (if first (progn (setq first nil) m) (concat bcat-dossier--page-break m)))
      reading t t)
     t t)))

(defun bcat-dossier--nest-view (view title id parts)
  "The parts PARTS (CUSTOM_IDs, in VIEW's order) of the PDF view VIEW of
a second sentence file one level down under „* TITLE“ (CUSTOM_ID ID),
their CUSTOM_IDs and jumps prefixed „ID-“ so that they cannot meet the
first file's (AS: the bhāṣya sentence)."
  (let ((body (mapconcat (lambda (p) (nth 2 p))
                         (cl-remove-if-not (lambda (p) (member (car p) parts)) (bcat-dossier--split-parts view))
                         "")))
    (concat "* " title "\n:PROPERTIES:\n:CUSTOM_ID: " id "\n:END:\n"
            (replace-regexp-in-string
             "\\(:CUSTOM_ID: \\|\\[\\[#\\)\\([^]\n ]+\\)" (concat "\\1" id "-\\2")
             (bcat-dossier--demote body) t))))

(defun bcat-dossier--doc-section (doc)
  "The title of the Section the commentary document DOC is of, without
„Section “ — from its #+SOURCE link („…::*Section XI.15–16 sgyu ma'i
mtshan nyid“) —, or nil."
  (let ((source (bcat-sentence--header-value doc "SOURCE")))
    (and source (string-match "::\\*Section[ \t]+\\([^]]+\\)\\]" source)
         (string-trim (match-string 1 source)))))

(defun bcat-dossier--tibetan-jumps (segments tibetan)
  "SEGMENTS, the part of the verse's view with the tables — those of the
Tibetan segments under „⟦N⟧ · Skt. M“ —, each such line with a jump to
the note on that segment in TIBETAN, the dossier's part of the Tibetan
file (`tibetan-grammar-N'), when it has one.  Without TIBETAN as it
is."
  (if (not tibetan)
      segments
    (replace-regexp-in-string
     "^\\(<<tib-\\([0-9]+\\)>>⟦[0-9]+⟧ · \\[\\[skt-[0-9]+\\]\\[[^]\n]*\\]\\]\\)[ \t]*$"
     (lambda (m)
       (let ((n (match-string 2 m)) (line (match-string 1 m)))
         (if (string-match-p (format "^:CUSTOM_ID: tibetan-grammar-%s$" n) tibetan)
             (format "%s · [[#tibetan-grammar-%s][Grammar]]" line n)
           line)))
     segments t t)))

(defun bcat-dossier--overview-text (lead bhasya)
  "The document „Worum es geht“ of a dossier from those of its sentence
files (`bcat-export-views', :overview — org text or nil): LEAD, the
verse's or root sentence's, as it is; BHASYA, the bhāṣya sentence's
\(AS), as a part of its own after it — „Bhāṣya — Worum es geht“, its
jump target bhasya-overview —, or as the document when the lead has
none.  nil without both."
  (let ((part (and bhasya (string-match "^\\* " bhasya)
                   (replace-regexp-in-string
                    "\\`\\* [^\n]*\n\\(:PROPERTIES:\n\\(?:[^\n]*\n\\)*?\\):CUSTOM_ID: [^\n]*\n"
                    "* Bhāṣya — Worum es geht\n\\1:CUSTOM_ID: bhasya-overview\n"
                    (substring bhasya (match-beginning 0)) t))))
    (cond ((and lead part) (concat lead part))
          (lead)
          (part (concat (substring bhasya 0 (string-match "^\\* " bhasya)) part)))))

(defun bcat-dossier--lead-of (file)
  "The sentence file whose dossier FILE belongs to: for a commentary
document the first verse of its #+CAT_VERSE, else FILE."
  (if (equal (bcat-sentence-file-p file) "commentary")
      (let ((v (bcat-sentence--header-value file "CAT_VERSE")))
        (and v (string-match "\\[\\[file:\\([^]:]+\\)" v)
             (expand-file-name (match-string 1 v) (file-name-directory file))))
    file))

(defun bcat-dossier-pdf-text (file)
  "The PDFs of the dossier FILE belongs to (Carsten 5.11.): (:lead LEAD
:text ORG :overview ORG-or-nil).  :text — the reading page (the layers
as in the dossier, each with its jump into the analysis), then the
verse's Segments and Grammar, the Tibetan verse file's own analysis
\(22.11.: the part „Tibetan“ — its Grammar, Concepts and Discussion —,
the tables of the Tibetan segments jumping to their notes there), the
bhāṣya sentence's analysis (AS), the verse's Concepts, Discussion,
Further Reading, Notes; the dossier's notes at the end.  The analysed
bhāṣya of a verse and its commentators are NOT in it: files of their
own since 22.11. (Carsten: „bhasya, Phya Pa und Sthiramati eigene
Dateien“), named on the reading page.  :overview — „Worum es
geht“ as a document of its own, as a sentence file's (Carsten 19.11.:
„ein PDF mit dem Philologie Part und eines mit Worum es geht“; 22.11.,
MSA XI: „Da kommt aber auf dem Remarkable noch nicht die neue Struktur
an“ — the dossier had kept the section in front of its one PDF): the
verse's and, in the AS, the bhāṣya sentence's
\(`bcat-dossier--overview-text').  The commentary document's own stays
in the commentary's part.  nil for a sentence with one layer — it keeps
its own view (`bcat-export-views')."
  (require 'bcat-export)
  (let* ((file (bcat-dossier--lead-of file))
         (ctx (and file (file-exists-p file) (bcat-dossier-context file t))))
    (when (and ctx (> (length (alist-get 'layers ctx)) 1))
      (let* ((files (bcat-dossier-files file))
             (lead (plist-get files :lead))
             (source (tibetan-sentence--source-file-from-analysis lead))
             (reading (let ((text (bcat-template-render-named "dossier" (cons '(my-notes . "") ctx) source)))
                        (bcat-dossier--page-breaks
                         (bcat-dossier--demote
                          (substring text (string-match "^\\* " text)
                                     (string-match (concat "^\\* " bcat-dossier--notes) text))))))
             ;; 22.11.: „Worum es geht“ is a document of its own for a
             ;; dossier too — the view without it
             (views (bcat-export-views lead))
             (parts (bcat-dossier--split-parts (plist-get views :view)))
             (part (lambda (id) (or (nth 2 (assoc id parts)) "")))
             (bh-file (plist-get files :bhasya))
             (bh-views (and bh-file (bcat-export-views bh-file)))
             (bh (and (plist-get bh-views :view)
                      (bcat-dossier--nest-view (plist-get bh-views :view) "Bhāṣya" "bhasya"
                                               '("segments" "grammar" "concepts" "discussion"))))
             ;; 22.11. (Carsten: „Das Tibetische … fehlen mir da“ — the
             ;; full analysis of the Tibetan verse): what the Tibetan
             ;; file of the pair says itself, as a part of its own
             (partner (bcat-sentence-partner-file (plist-get files :sent-num) source))
             (tib-view (and partner (file-exists-p partner)
                            (plist-get (ignore-errors (bcat-export-views partner)) :view)))
             (tib (and tib-view
                       (bcat-dossier--nest-view tib-view "Tibetan" "tibetan"
                                                '("grammar" "concepts" "discussion"))))
             (tib (and tib (string-match-p "^\\*\\* " tib) tib))
             (notes (bcat-dossier--filled (bcat-dossier--keep-notes (alist-get 'path ctx)))))
        (list :lead lead
              :overview (bcat-dossier--overview-text (plist-get views :overview)
                                                     (plist-get bh-views :overview))
              :text (concat
                     (format "#+TITLE: %s — Lesedossier\n#+OPTIONS: toc:nil num:nil title:nil author:nil date:nil\n\n"
                             (alist-get 'label ctx))
                     "* Reading\n:PROPERTIES:\n:CUSTOM_ID: reading\n:END:\n" reading
                     (bcat-dossier--tibetan-jumps (funcall part "segments") tib)
                     (funcall part "grammar")
                     (or tib "")
                     ;; 22.11.: the analysed bhāṣya of a verse and its
                     ;; commentators are documents of their own — the
                     ;; reading page names them, nothing of them here
                     (or bh "")
                     (funcall part "concepts") (funcall part "discussion")
                     (funcall part "further-reading") (funcall part "notes")
                     (if notes (concat "* " bcat-dossier--notes "\n:PROPERTIES:\n:CUSTOM_ID: dossier-notes\n:END:\n" notes "\n") "")))))))

(defvar bcat-commentary--runs)
(declare-function bcat-sentence-fetch-state "bcat-sentence" (file seg-nums))

(defvar bcat-dossier--awaiting (make-hash-table :test #'equal)
  "Verse file → the commentary documents C-c u G fetches with it.  Set
before the verse is sent; a document is taken off when it lands
\(`bcat-dossier-landed'): until then the verse's own landing does not
export the dossier — whichever lands first (5.11.).")

(defun bcat-dossier-await (verse-file doc)
  "Note that C-c u G fetches the commentary document DOC with the verse
VERSE-FILE (see `bcat-dossier--awaiting') — one of several, when more
than one Section of the commentary covers the verse."
  (let ((key (expand-file-name verse-file)))
    (puthash key (cl-adjoin (expand-file-name doc) (gethash key bcat-dossier--awaiting) :test #'equal)
             bcat-dossier--awaiting)))

(defun bcat-dossier-landed (doc)
  "The commentary document DOC is in, or its fetch gave up: no verse
waits for it any more.  Returns the verse files that waited for it and
now wait for no other document — a Section may belong to several verses
\(22.11., Phywa pa's pairs; Sthiramati's IX.2 covers IX.3)."
  (let ((doc (expand-file-name doc)) (changed '()) (free '()))
    (maphash (lambda (k v) (when (member doc v) (push (cons k (remove doc v)) changed)))
             bcat-dossier--awaiting)
    (dolist (c changed)
      (if (cdr c)
          (puthash (car c) (cdr c) bcat-dossier--awaiting)
        (remhash (car c) bcat-dossier--awaiting)
        (push (car c) free)))
    (sort free #'string<)))

(declare-function tibetan-discussion--inflight-p "tibetan-translation-discussion" (kind file))
(declare-function bcat-second-opinion-pending-p "bcat-second-opinion" (file))

(defun bcat-dossier--verse-running-p (lead)
  "Non-nil while a Claude request of the verse file LEAD is in flight —
its analysis, its Tibetan, an alignment (the kinds of `bcat-sentence';
the Tibetan request goes out inside the Sanskrit landing, so there is
no gap between them) — or the second opinion on it is on its way
\(27.11.; its landing exports, `bcat-second-opinion--done'.  4.12.: a
commentary that landed meanwhile set the verse's PDF without the
opinion, and the opinion's landing set it again — two uploads)."
  (or (and (fboundp 'tibetan-discussion--inflight-p)
           (cl-some (lambda (kind) (tibetan-discussion--inflight-p kind lead))
                    '("bcat-analysis" "bcat-tibetan" "bcat-align")))
      (and (fboundp 'bcat-second-opinion-pending-p)
           (bcat-second-opinion-pending-p lead))))

(defun bcat-dossier--bhasya-lead (file)
  "The verse file whose dossier the sentence FILE belongs to when FILE
is the file of a verse's bhāṣya as a whole
\(`bcat-sentence--fold-bhasya'), else nil."
  (let ((source (tibetan-sentence--source-file-from-analysis file))
        (n (tibetan-sentence--sent-id-from-filename file)))
    (and source n
         (plist-get (bcat-sentence--sentence n source) :bhasya)
         (plist-get (bcat-dossier-files file) :lead))))

(defun bcat-dossier-export-files (file)
  "The files whose dossier C-c u H is to export now that FILE has
landed — Carsten 5.11.: „doppelten Upload weg“.  One C-c u G on a verse
with commentary lands several times; the PDF of a verse comes once,
when all of it is there:
- FILE a verse file: itself, unless it still waits for a commentary
  document (`bcat-dossier--awaiting') or one of its documents is being
  fetched (`bcat-commentary--runs').
- FILE a commentary document: the verses that waited for it and wait
  for nothing else now (`bcat-dossier-landed') — a Section may belong
  to several verses, each gets its PDF —, when none waited (the
  commentary fetched alone) its first verse; never a verse a request of
  which is still in flight (11.11., MSA IX.62: only that — its own
  landing exports then).
- FILE the sentence file of a verse's bhāṣya (4.12., the bhāṣya as a
  sentence pair of its own): as a commentary document — it has no PDF
  of its own, its verse's has it."
  (require 'bcat-commentary)
  (let* ((commentary (equal (bcat-sentence-file-p file) "commentary"))
         (verse (and (not commentary) (bcat-dossier--bhasya-lead file))))
    (if (or commentary verse)
        (let* ((lead (if commentary (bcat-dossier--lead-of file) verse))
               (waiting (gethash (and lead (expand-file-name lead)) bcat-dossier--awaiting))
               (free (bcat-dossier-landed file)))
          (cl-remove-if #'bcat-dossier--verse-running-p
                        (or free
                            ;; nobody waited for it, and its first verse
                            ;; waits for nothing else
                            (and lead (not waiting) (list lead)))))
      (unless (or (gethash (expand-file-name file) bcat-dossier--awaiting)
                  (let ((ctx (ignore-errors (bcat-dossier-context file))))
                    (cl-some (lambda (doc) (gethash doc bcat-commentary--runs))
                             (alist-get 'commentary-docs ctx))))
        (list file)))))

(defun bcat-dossier-export-pending-p (file)
  "Non-nil when nothing is to be exported yet for FILE
\(`bcat-dossier-export-files')."
  (null (bcat-dossier-export-files file)))

(defun bcat-dossier-after-fetch (file)
  "Hook for `bcat-sentence-after-fetch-functions': C-c u G ends with the
dossier (`bcat-dossier-auto'); never for a fixture in the temp folder;
never signals."
  (require 'tibetan-discussion-paper)
  (when (and bcat-dossier-auto (not (tibetan-discussion-paper--temp-source-p file)))
    (condition-case err
        (bcat-dossier-write file)
      (error (message "Lesedossier (%s): %s" (file-name-nondirectory file) (error-message-string err))))))

(add-hook 'bcat-sentence-after-fetch-functions #'bcat-dossier-after-fetch)

;;;###autoload
(defun bcat-dossier ()
  "C-c u V: the reading dossier of the verse — of the sentence file at
point, or in a source of the sentence at point — written anew from the
files and shown."
  (interactive)
  (let* ((file (buffer-file-name))
         (file (if (and file (bcat-sentence-file-p file))
                   file
                 (require 'tibetan-cascade)
                 (let* ((scope (tibetan-cascade--scope-at-point))
                        (source (plist-get scope :source)))
                   (tibetan-sentence--filepath (car (plist-get scope :sent-nums))
                                               (bcat-sentence--analysis-folder source) source))))
         (path (and file (file-exists-p file) (bcat-dossier-write file))))
    (if path (find-file path) (user-error "Kein Lesedossier für %s" (and file (file-name-nondirectory file))))))

(provide 'bcat-dossier)
;;; bcat-dossier.el ends here
