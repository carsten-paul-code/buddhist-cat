;;; bcat-zettel.el --- Concept notes and the Zettelkasten -*- lexical-binding: t -*-

;; This file is not part of GNU Emacs.

;;; Commentary:
;; Carsten 5.11.2026: „concept Notes sollten doch eigentlich immer auch in
;; Zetteln repräsentiert werden, oder?“  Of the seven terms of TĀ 1.1's
;; concept notes five had a zettel in the Trika hub — and not one link;
;; the notes were a second, unchecked glossary beside the Kasten.
;;
;;   Linking   a term of a concept note (in bold) that has a zettel links
;;             to it: *[[denote:ID][kalā]]* — the Kasten's own links; RET
;;             leads to the Research instance.  Done where a sentence file
;;             is rendered (C-c u G, C-c u L), so every template has it.
;;             Since 5.12.2026 the term in italics a concept begins with
;;             links too („/phung po/ (skandha): …“ — what the commentary
;;             documents write): `bcat-zettel-concept-starts' says where
;;             a concept begins, for the linking and for the key concepts
;;             of the handout alike.  A term at the head that has no
;;             zettel of its own links to the zettel of its equivalent in
;;             parentheses („/rdzogs par longs spyod pa'i sku/
;;             (sāṃbhogikakāya): …“).
;;             Of several zettels of one name the tradition most terms
;;             of the text share decides (5.11.); a zettel without a
;;             tradition is general Buddhist and links in every text but
;;             one outside Buddhism (5.12., the Tantrāloka:
;;             `bcat-zettel-traditions-outside').
;;   Belege    the passage goes into each linked zettel as a marked line
;;             under * Belegstellen … (Carsten: automatically, „ja,
;;             bitte“): the place, the word of the passage and what it
;;             means there, „(CAT: link)“ — the mark of the tool.  A line
;;             by hand for the same verse wins; again, nothing is doubled.
;;             After C-c u G, on demand C-c u z b.
;;
;; The index is the one of the zettel highlighting (skos_index.py,
;; `tibetan-zettel-highlight-index-file'); without it nothing happens.

;;; Code:

(require 'cl-lib)
(require 'subr-x)
(require 'tibetan-zettel-highlight)

(declare-function bcat-relayout-file-context "bcat-relayout" (file))
(declare-function bcat-export-info "bcat-export" (file))
(declare-function bcat-analysis--table-columns "bcat-analysis" (table))
(declare-function bcat-analysis-band-columns "bcat-analysis" (tables))
(declare-function bcat-analysis-plain-cell "bcat-analysis" (cell))
(declare-function bcat-sentence-file-p "bcat-sentence" (file))
(declare-function bcat-sentence-owner "bcat-sentence" (n source))
(declare-function bcat-sentence-partner-file "bcat-sentence" (sent-num source))
(declare-function bcat-sentence--paired-p "bcat-sentence" (source))
(declare-function tibetan-cascade--scope-at-point "tibetan-cascade" ())
(declare-function tibetan-sentence--filepath "tibetan-sentence-persist" (sent-num &optional folder source-file))
(declare-function tibetan-discussion-paper--temp-source-p "tibetan-discussion-paper" (file))

(defcustom bcat-zettel-link-concepts t
  "When non-nil, the terms of the concept notes link to their zettels
\(`bcat-zettel-link') wherever a sentence file is rendered."
  :type 'boolean
  :group 'buddhist-cat)

(defcustom bcat-zettel-belege-auto t
  "When non-nil, C-c u G ends with the Belege: the passage of every
linked concept goes into its zettel (`bcat-zettel-belege-file')."
  :type 'boolean
  :group 'buddhist-cat)

(defcustom bcat-zettel-belege-heading "Belegstellen in der Literatur"
  "The heading (level 1) of the zettel the Belege go under — the one of
the Termzettel (/term); created before * Verweise when missing."
  :type 'string
  :group 'buddhist-cat)

;; ----------------------------------------------------------------------------
;; Linking
;; ----------------------------------------------------------------------------

(defun bcat-zettel--index-p ()
  "Non-nil when the zettel index exists and is loaded — never builds it
\(a test, or a machine without the Kasten, links nothing)."
  (and (file-exists-p tibetan-zettel-highlight-index-file)
       (tibetan-zettel-highlight--ensure-index)))

(defun bcat-zettel--candidates (term)
  "The zettel ids for TERM as written (index key of three letters or
more), or nil."
  (and (>= (length (tibetan-zettel-highlight--norm-key term)) 3)
       (tibetan-zettel-highlight--ids-for-term term)))

(defun bcat-zettel--traditions (id)
  "The traditions of zettel ID (its tags tradition_…)."
  (cl-remove-if-not (lambda (tag) (string-prefix-p "tradition_" tag))
                    (append (plist-get (tibetan-zettel-highlight-entry id) :tags) nil)))

(defun bcat-zettel--tradition (terms)
  "The tradition most of TERMS (with a zettel) share — more than half of
them —, or nil."
  (let ((counts (make-hash-table :test 'equal)) (n 0) (best nil) (top 0))
    (dolist (term (delete-dups (mapcar #'tibetan-zettel-highlight--norm-key terms)))
      (let ((ids (bcat-zettel--candidates term)))
        (when ids
          (cl-incf n)
          (dolist (tr (delete-dups (apply #'append (mapcar #'bcat-zettel--traditions ids))))
            (puthash tr (1+ (gethash tr counts 0)) counts)))))
    (maphash (lambda (k v) (when (> v top) (setq best k top v))) counts)
    (and best (> (* 2 top) n) best)))

(defcustom bcat-zettel-traditions-outside
  '("tradition_saiva" "tradition_mimamsa" "tradition_nyaya" "tradition_vedanta"
    "tradition_carvaka" "tradition_bon")
  "The traditions outside Buddhism (tags of the Kasten).  In a text of
one of them only its own zettels link (5.11., TĀ 1.1: jñāna, a Śaiva
power, went to Kramer's epistemology); in every other text with a
tradition a zettel WITHOUT a tradition links too — it is general
Buddhist (`bcat-zettel--fitting')."
  :type '(repeat string)
  :group 'buddhist-cat)

(defun bcat-zettel--fitting (ids tradition)
  "Those of the zettels IDS that belong in a text of TRADITION (the
text's, `bcat-zettel--tradition'): without one all of them; else the
zettels of that tradition — and where there is none of it, those
without any tradition, which are general Buddhist, unless TRADITION
stands outside Buddhism (`bcat-zettel-traditions-outside').  Never a
zettel of another tradition.  Carsten 5.12.2026 („Ja, einbauen“): in
bden gnyis, a Madhyamaka text, 18 heads stayed unlinked though the
Kasten has them (chos nyid, don dam bden pa, thabs …) — 566 of its 1504
zettels carry no tradition, the core terms of August 2025 among them."
  (if (null tradition)
      ids
    (or (cl-remove-if-not (lambda (id) (member tradition (bcat-zettel--traditions id))) ids)
        (and (not (member tradition bcat-zettel-traditions-outside))
             (cl-remove-if #'bcat-zettel--traditions ids)))))

(defun bcat-zettel--id-for (term &optional tradition)
  "The zettel id for TERM as written, or nil: of several the first that
is no stub.  With TRADITION those that belong in a text of it
\(`bcat-zettel--fitting')."
  (let ((ids (bcat-zettel--fitting (bcat-zettel--candidates term) tradition)))
    (or (cl-find-if-not (lambda (id) (plist-get (tibetan-zettel-highlight-entry id) :stub)) ids)
        (car ids))))

(defconst bcat-zettel--concept-term "\\(?:\\*[^*\n]+\\*\\|/[^/\n]+/\\)"
  "A term at the head of a concept: in bold or in italics.")

(defconst bcat-zettel--concept-names "\\(?:or\\|oder\\)"
  "What joins two terms at the head of a concept as names of ONE concept
\(„/gnas/ or /rten/ (āśraya): …“).")

(defconst bcat-zettel--concept-joint
  (concat "\\(?:[ \t]*[,/·][ \t]*\\(?:\\(?:and\\|und\\|" "or\\|oder" "\\)[ \t]+\\)?"
          "\\|[ \t]+\\(?:and\\|und\\|" "or\\|oder" "\\)[ \t]+\\)")
  "What joins two terms at the head of a concept: „and“, „or“, a comma, a
slash, „·“.")

(defconst bcat-zettel-concept-head
  (concat "\\(" bcat-zettel--concept-term "\\)"
          "\\(\\(?:" bcat-zettel--concept-joint bcat-zettel--concept-term "\\)*\\)"
          "\\(?:[ \t]*(\\([^()\n]*\\))\\)?[ \t]*:")
  "How a concept begins in the notes of the files: its term in bold or
italics (the fetch's: „the term in *bold*“; a commentary document's
/italic/) — or several, joined (`bcat-zettel--concept-joint'; 6.12.2026:
„/gnas/ or /rten/ (āśraya): …“ was no head, and its terms were gone from
the German key concepts of MSA IX.65) —, what stands in parentheses
after them — the equivalent in the other language, or a gloss —, a
colon.  Group 1 the first term, 2 the further ones with what joins them,
3 the parentheses.")

(defun bcat-zettel-concept-starts (text)
  "Where the concepts of TEXT — the concepts noted at one segment —
begin, in order, each (BEG END TERM PAREN MORE GROUP):
`bcat-zettel-concept-head' from BEG to END, TERM its term — the first of
several — with its markup (and its link), PAREN what stands in
parentheses, or nil, MORE the further terms of the head, GROUP non-nil
when its terms are a group („/rten/ and /gnas/“, a pair) and not names of
one concept („/gnas/ or /rten/“, `bcat-zettel--concept-names').  A
concept begins at the start of TEXT, at the start of a line or after the
end of a sentence — a word in bold or italics inside a note opens none.
One definition for the linking \(`bcat-zettel-link') and for the key
concepts of the handout \(`bcat-handout--concept-entries')."
  (let ((starts '()) (pos 0))
    (while (string-match bcat-zettel-concept-head text pos)
      (let ((beg (match-beginning 0)) (end (match-end 0))
            (term (match-string 1 text)) (paren (match-string 3 text))
            (rest (match-string 2 text)))
        (if (string-match-p "\\(?:\\`\\|[.!?…;]['\"’”)]*\\|\n\\)[ \t\n]*\\'" (substring text 0 beg))
            (let ((more '()) (joints '()) (at 0))
              (while (string-match bcat-zettel--concept-term rest at)
                (push (substring rest at (match-beginning 0)) joints)
                (push (match-string 0 rest) more)
                (setq at (match-end 0)))
              (push (list beg end term paren (nreverse more)
                          (and (cl-some (lambda (joint)
                                          (not (string-match-p
                                                (concat "\\`[ \t]*" bcat-zettel--concept-names "[ \t]*\\'")
                                                joint)))
                                        joints)
                               t))
                    starts)
              (setq pos end))
          (setq pos (1+ beg)))))
    (nreverse starts)))

(defun bcat-zettel-concept-plain (text)
  "TEXT, a term, as two terms are compared: a link as its label, no
markup, lower case, its blanks as one."
  (let* ((text (replace-regexp-in-string "\\[\\[[^]\n]*\\]\\[\\([^]\n]*\\)\\]\\]" "\\1" text t))
         (text (replace-regexp-in-string "\\`[*/]\\|[*/]\\'" "" (string-trim text) t t)))
    (downcase (string-join (split-string text) " "))))

(defun bcat-zettel-concept-equivalents (paren)
  "The names PAREN, what stands in parentheses after a term, gives its
concept: the equivalents in the other language („nirmāṇakāya“, „vimukti
/ mokṣa“), each as `bcat-zettel-concept-plain' — none for a gloss in
quotation marks ('emanation body'): two terms glossed alike are not one
concept; and none for a remark („as in /mahāmāya/“ — what still has
markup inside is no name): two concepts with the same turn of phrase are
not one either."
  (let ((paren (and paren (string-trim paren))))
    (unless (or (null paren) (string-empty-p paren)
                (and (string-match-p "\\`['\"‘’“”„«]" paren) (string-match-p "['\"‘’“”»]\\'" paren)))
      (cl-remove-if
       (lambda (name) (or (string-empty-p name) (string-match-p "[*/]" name)))
       (mapcar (lambda (name)
                 (bcat-zettel-concept-plain
                  (replace-regexp-in-string "\\`\\(?:Skt\\|Tib\\|Sanskrit\\|Tibetan\\)\\.?:?[ \t]+" "" name t t)))
               (split-string paren "[ \t]*[,;=][ \t]*\\|[ \t]+/[ \t]+\\|[ \t]+or[ \t]+" t))))))

(defun bcat-zettel--head-term (term)
  "(MARK . BARE) of TERM, the head of a concept as
`bcat-zettel-concept-starts' gives it: MARK its emphasis („*“ or „/“),
BARE its term without the tool's link — or nil when it holds another
link, someone's own."
  (when (string-match (concat "\\`\\([*/]\\)\\(?:\\[\\[denote:[^]\n]+\\]\\[\\([^]\n]+\\)\\]\\]"
                              "\\|\\([^[\n]+\\)\\)\\1\\'")
                      term)
    (cons (match-string 1 term) (or (match-string 2 term) (match-string 3 term)))))

(defun bcat-zettel--head-names (bare paren)
  "The names the head of a concept finds its zettel by, in order: BARE,
its term; then its equivalents in parentheses (PAREN,
`bcat-zettel-concept-equivalents') — Carsten 5.12.2026 („Ja,
einbauen“): „/rdzogs par longs spyod pa'i sku/ (sāṃbhogikakāya): …“,
the Kasten has the concept under its Sanskrit name; in the course
folders 28 heads stood so (MSA 22, AS 4, Tibetisch V 2)."
  (cons bare (bcat-zettel-concept-equivalents paren)))

(defun bcat-zettel--head-terms (text)
  "The bare terms the concepts of TEXT begin with, in order — their own
names: the equivalent a head links by (`bcat-zettel--head-names') does
not decide the tradition.  The rule adds links and changes none
\(5.12.2026: with the equivalents counted the Sthiramati document of
IX.63 turned Yogācāra, by sāṃbhogikakāya and svārtha, and /dga' ldan/,
whose zettel has no tradition, lost its link)."
  (delq nil (mapcar (lambda (term) (cdr (bcat-zettel--head-term term)))
                    (cl-loop for start in (bcat-zettel-concept-starts text)
                             append (cons (nth 2 start) (nth 4 start))))))

(defun bcat-zettel--link-heads (text &optional tradition)
  "TEXT with the term each of its concepts begins with linked to its
zettel, in its emphasis: /[[denote:ID][term]]/, *[[denote:ID][term]]* —
the zettel of the term, else that of its equivalent in parentheses
\(`bcat-zettel--head-names'); decided anew where the tool linked it
before, the bare term where neither has a zettel.  A word in italics
inside a note is a quotation, and a link there someone's own: both
stay."
  (let ((out '()) (pos 0))
    (pcase-dolist (`(,beg ,_end ,term ,paren ,more ,group) (bcat-zettel-concept-starts text))
      (let ((at beg))
        ;; each term of the head, where it stands
        (dolist (one (cons term more))
          (setq at (string-search one text at))
          (pcase-let ((`(,mark . ,bare) (bcat-zettel--head-term one)))
            (when bare
              (let ((id (cl-some (lambda (name) (bcat-zettel--id-for name tradition))
                                 ;; the equivalent names the one concept, not the members of a group
                                 (if group (list bare) (bcat-zettel--head-names bare paren)))))
                (push (substring text pos at) out)
                (push (if id (format "%s[[denote:%s][%s]]%s" mark id bare mark) (concat mark bare mark)) out)
                (setq pos (+ at (length one))))))
          (setq at (+ at (length one))))))
    (push (substring text pos) out)
    (apply #'concat (nreverse out))))

(defconst bcat-zettel--bold-re
  "\\(^\\|[[:space:](\"'„“‚/]\\)\\*\\([^*\n[]+?\\)\\*\\([[:space:].,;:!?)\"'“”‘’—–-]\\|$\\)"
  "A term in bold (org emphasis) not yet linked.")

(defun bcat-zettel--unlink (text)
  "TEXT with the tool's links in bold back to the bare term:
*[[denote:ID][term]]* → *term* (linking anew decides again)."
  (replace-regexp-in-string "\\*\\[\\[denote:[^]\n]+\\]\\[\\([^]\n]+\\)\\]\\]\\*" "*\\1*" text t))

(defun bcat-zettel--bold-terms (text)
  "The terms in bold of TEXT (not linked), in order."
  (let ((start 0) (out '()))
    (while (string-match bcat-zettel--bold-re text start)
      (push (match-string 2 text) out)
      (setq start (match-beginning 3)))
    (nreverse out)))

(defun bcat-zettel--note-terms (text)
  "The terms of TEXT, concepts as noted, that link by their own name:
those in bold wherever they stand and those a concept begins with
\(`bcat-zettel--head-terms') — what decides the tradition
\(`bcat-zettel--tradition')."
  (let ((text (bcat-zettel--unlink text)))
    (append (bcat-zettel--bold-terms text)
            (bcat-zettel--head-terms text))))

(defun bcat-zettel-link (text &optional tradition)
  "TEXT with every term in bold that has a zettel linked to it:
*[[denote:ID][term]]* — and the term a concept begins with, in italics
too and by its equivalent in parentheses when it has no zettel of its
own (`bcat-zettel--link-heads', 5.12.2026: /[[denote:ID][term]]/) —,
with TRADITION only to zettels of it (`bcat-zettel--id-for').  The tool's
links are decided anew (a term linked before is unlinked first), so
linking again changes nothing.  Unchanged without index or when
`bcat-zettel-link-concepts' is nil."
  (if (not (and bcat-zettel-link-concepts (stringp text) (bcat-zettel--index-p)))
      text
    (let ((text (bcat-zettel--link-heads (bcat-zettel--unlink text) tradition)) (start 0) (out '()))
      (while (string-match bcat-zettel--bold-re text start)
        ;; the positions first: the lookup matches strings of its own
        (let* ((lead (match-end 1))
               (next (match-beginning 3))
               (term (match-string 2 text))
               (id (bcat-zettel--id-for term tradition)))
          (push (substring text start lead) out)
          (push (if id (format "*[[denote:%s][%s]]*" id term) (concat "*" term "*")) out)
          (setq start next)))
      (push (substring text start) out)
      (apply #'concat (nreverse out)))))

(defun bcat-zettel-ids (text)
  "The zettel ids TEXT links to (denote:ID), in order, each once."
  (let ((start 0) (ids '()))
    (while (and text (string-match "\\[\\[denote:\\([0-9]\\{8\\}T[0-9]\\{6\\}\\)\\]" text start))
      (cl-pushnew (match-string 1 text) ids :test #'equal)
      (setq start (match-end 0)))
    (nreverse ids)))

(defun bcat-zettel--text-terms (source-file)
  "The terms (`bcat-zettel--note-terms') of the concept notes of every
sentence file of SOURCE-FILE's text (its analysis/ folder) — what
decides the text's tradition.  The mark ⟦N⟧ of a segment is none of its
note: a term in italics after it begins the concept."
  (let ((folder (and source-file (expand-file-name "analysis" (file-name-directory source-file)))))
    (when (and folder (file-directory-p folder))
      (apply #'append
             (mapcar (lambda (f)
                       (with-temp-buffer
                         (insert-file-contents f)
                         (goto-char (point-min))
                         (when (re-search-forward "^\\*\\* Concepts[ \t]*\n" nil t)
                           (let* ((beg (point))
                                  (end (if (re-search-forward "^\\*" nil t) (match-beginning 0) (point-max))))
                             (bcat-zettel--note-terms
                              (replace-regexp-in-string "^⟦[0-9]+⟧[ \t]*" ""
                                                        (buffer-substring-no-properties beg end)))))))
                     (directory-files folder t "\\`sent-[0-9].*\\.org\\'"))))))

(defun bcat-zettel--context-segments (context)
  "The segments of CONTEXT whose concepts link: its own (a sentence
file) and those of its sentences (a commentary document: its segments
stand under the sentences it is written in)."
  (append (alist-get 'segments context)
          (cl-loop for sent in (alist-get 'sentences context)
                   append (alist-get 'segments sent))))

(defun bcat-zettel--link-segments (holder tradition)
  "HOLDER — a context, or a sentence of a commentary document — with the
concepts of its segments linked (`bcat-zettel-link', TRADITION);
unchanged when it has no segments."
  (if (not (assq 'segments holder))
      holder
    (cons (cons 'segments
                (mapcar (lambda (s)
                          (let ((c (alist-get 'concepts s)))
                            (if (and (stringp c) (not (string-blank-p c)))
                                (cons (cons 'concepts (bcat-zettel-link c tradition)) s)
                              s)))
                        (alist-get 'segments holder)))
          holder)))

(defun bcat-zettel-link-context (context &optional source-file)
  "CONTEXT with the concept notes of its segments linked
\(`bcat-zettel-link') — the segments of a sentence file, and those under
the sentences of a commentary document (5.12.2026: not one of the
seventeen commentary documents had a link) —, homonyms decided by the
tradition most of the terms share (`bcat-zettel--tradition') — of this
sentence or document and, with SOURCE-FILE, of every sentence of the
text (5.11.: a Viveka sentence with only *bhava* had no majority of its
own)."
  (if (not (and bcat-zettel-link-concepts
                (or (assq 'segments context) (assq 'sentences context))
                (bcat-zettel--index-p)))
      context
    (let* ((notes (cl-remove-if-not (lambda (c) (and (stringp c) (not (string-blank-p c))))
                                    (mapcar (lambda (s) (alist-get 'concepts s))
                                            (bcat-zettel--context-segments context))))
           (tradition (bcat-zettel--tradition
                       (append (apply #'append (mapcar #'bcat-zettel--note-terms notes))
                               (bcat-zettel--text-terms source-file))))
           (context (bcat-zettel--link-segments context tradition)))
      (if (not (assq 'sentences context))
          context
        (cons (cons 'sentences
                    (mapcar (lambda (sent) (bcat-zettel--link-segments sent tradition))
                            (alist-get 'sentences context)))
              context)))))

(defconst bcat-zettel-document-concepts-regexp
  "^\\*Concepts:\\*[ \t]*\\(.*\\(?:\n.+\\)*\\)\n?\\(?:[ \t]*\n\\)*"
  "The paragraph of a commentary document that notes the concepts of a
segment („*Concepts:* /sku gsum/ (trikāya): …“; template commentary),
with the blank lines after it; group 1 the concepts.")

(defun bcat-zettel-link-document (text &optional source-file)
  "TEXT of a commentary document with the concepts of its segments
linked — its paragraphs `bcat-zettel-document-concepts-regexp' under
* Philology, as `bcat-zettel-link-context' links them at a fetch: the
tradition from all of them and, with SOURCE-FILE, from the sentences of
the text.  For C-c u L, which sets such a document anew from its text
\(`bcat-commentary-relayout-file'), not from fields — 5.12.2026: every
commentary document of the course folders was written before its
concepts linked.  What stands elsewhere — the user's sections — stays
word for word.  Unchanged without index or when
`bcat-zettel-link-concepts' is nil."
  (if (not (and bcat-zettel-link-concepts (stringp text) (bcat-zettel--index-p)
                (string-match "^\\* Philology[ \t]*\n" text)))
      text
    (let* ((beg (match-end 0))
           (end (or (string-match "^\\* " text beg) (length text)))
           (part (substring text beg end))
           (notes '()) (pos 0))
      (while (string-match bcat-zettel-document-concepts-regexp part pos)
        (push (match-string 1 part) notes)
        (setq pos (match-end 0)))
      (let ((tradition (bcat-zettel--tradition
                        (append (apply #'append (mapcar #'bcat-zettel--note-terms notes))
                                (bcat-zettel--text-terms source-file))))
            (out '()))
        (setq pos 0)
        (while (string-match bcat-zettel-document-concepts-regexp part pos)
          ;; the positions first: the lookup matches strings of its own
          (let ((from (match-beginning 1)) (to (match-end 1)) (next (match-end 0)))
            (push (substring part pos from) out)
            (push (bcat-zettel-link (substring part from to) tradition) out)
            (push (substring part to next) out)
            (setq pos next)))
        (push (substring part pos) out)
        (concat (substring text 0 beg) (apply #'concat (nreverse out)) (substring text end))))))

;; ----------------------------------------------------------------------------
;; Mitgeben: the zettels go with the sentence to Claude
;; ----------------------------------------------------------------------------

(defcustom bcat-zettel-in-prompt t
  "When non-nil, C-c u G sends the zettels of the terms that stand in the
sentence (`bcat-zettel-prompt-block'): the concept notes say what a term
means in this passage, its general sense is the zettel's."
  :type 'boolean
  :group 'buddhist-cat)

(defcustom bcat-zettel-prompt-max 12
  "At most this many zettels go with one sentence (the longest terms first)."
  :type 'integer
  :group 'buddhist-cat)

(defcustom bcat-zettel-prompt-skip-regexp "nicht ausgearbeitet"
  "A zettel whose #+description matches this does not go to Claude — a
glossary rump (5.11., AS 5: „Glossar-Rumpf … nur Aliasse, nicht
ausgearbeitet“) tells it nothing.  nil: every zettel with a description."
  :type '(choice regexp (const nil))
  :group 'buddhist-cat)

(defun bcat-zettel--filled (v)
  "Non-nil when V is a string not blank."
  (and (stringp v) (not (string-blank-p v))))

(defun bcat-zettel--description (id)
  "The #+description: of zettel ID, or nil."
  (let ((path (tibetan-zettel-highlight--entry-path id)))
    (when (and path (file-readable-p path))
      (with-temp-buffer
        (insert-file-contents path nil 0 4000)
        (goto-char (point-min))
        (when (re-search-forward "^#\\+description:[ \t]*\\(.+\\)$" nil t)
          (string-trim (match-string 1)))))))

(defun bcat-zettel-prompt-block (texts source-file)
  "The block of zettels for a sentence whose segments are TEXTS (as
transmitted, any script), or nil: every zettel (no stub, with a
description) whose index key of five letters or more stands in the text
— those that belong in a text of its tradition when it has one
\(SOURCE-FILE's sentences, `bcat-zettel--tradition'; what links,
`bcat-zettel--fitting') —, at most `bcat-zettel-prompt-max', each
with its labels and description; an instruction how the concept notes
use them."
  (when (and bcat-zettel-in-prompt (bcat-zettel--index-p))
    (let* ((norm (mapcar (lambda (txt) (concat (tibetan-zettel-highlight--norm-latin txt) " "
                                               (tibetan-zettel-highlight--norm-tibetan txt)))
                         texts))
           (tradition (bcat-zettel--tradition (bcat-zettel--text-terms source-file)))
           (hits '()))
      (maphash (lambda (key ids)
                 (when (and (>= (length key) 5)
                            (cl-some (lambda (n) (string-match-p (regexp-quote key) n)) norm))
                   (dolist (id (bcat-zettel--fitting ids tradition))
                     (let ((e (tibetan-zettel-highlight-entry id)))
                       (when (and e (not (plist-get e :stub))
                                  (not (assoc id hits)))
                         (push (cons id (length key)) hits))))))
               tibetan-zettel-highlight--index)
      (let* ((hits (sort hits (lambda (a b) (> (cdr a) (cdr b)))))
             ;; the cap after the rumps are out — they take no place
             (lines (seq-take
                     (delq nil
                          (mapcar (lambda (h)
                                    (let* ((e (tibetan-zettel-highlight-entry (car h)))
                                           (desc (bcat-zettel--description (car h)))
                                           (labels (delq nil (list (and (bcat-zettel--filled (plist-get e :sanskrit))
                                                                        (concat "Skt. " (plist-get e :sanskrit)))
                                                                   (and (bcat-zettel--filled (plist-get e :wylie))
                                                                        (concat "Tib. " (plist-get e :wylie)))
                                                                   (and (bcat-zettel--filled (plist-get e :english))
                                                                        (plist-get e :english))))))
                                      (and desc
                                           (not (and bcat-zettel-prompt-skip-regexp
                                                     (string-match-p bcat-zettel-prompt-skip-regexp desc)))
                                           (format "- %s%s: %s" (plist-get e :title)
                                                   (if labels (format " (%s)" (string-join labels "; ")) "")
                                                   desc))))
                                  hits))
                     bcat-zettel-prompt-max)))
        (when lines
          (concat "Entries of the reader's Zettelkasten for terms of this sentence (for the field concepts: "
                  "when a note treats one of these terms, take its general sense from the entry and say "
                  "what the term means in THIS passage — do not repeat the entry; do not mention the "
                  "Zettelkasten):\n"
                  (string-join (sort lines #'string<) "\n")))))))

;; ----------------------------------------------------------------------------
;; Belege
;; ----------------------------------------------------------------------------

(defun bcat-zettel--bands (table)
  "The tables of TABLE — the overview of a segment, often several tables
one under the other (blank line) or bands (rule) — each as its own
text, so that a column stays one word with its gloss (5.11., TĀ 1.1
⟦2⟧: read as one, the second table's words hung under the first's)."
  (let ((bands '()) (band '()))
    (dolist (line (append (split-string table "\n") '("")))
      (if (string-match-p "\\`[ \t]*\\(|-\\|\\'\\)" line)
          (when band (push (string-join (nreverse band) "\n") bands) (setq band nil))
        (push line band)))
    (nreverse bands)))

(defun bcat-zettel--passage (table term &optional sanskrit)
  "(WORD . GLOSS) of the column of TABLE (a segment's overview) whose word
holds TERM, or nil: the word is the first cell — under a cell in
Tibetan script the transcription below it —, the gloss the next cell.
Only the word is searched: a term that turns up in a gloss is no word
of the text.  SANSKRIT: the table of a Sanskrit segment — under its
rule stands what explains the words (18.11.,
`bcat-analysis-band-columns'), no words of the text."
  (let ((key (tibetan-zettel-highlight--norm-key term)))
    (when (and table (>= (length key) 3))
      (cl-loop for col in (if sanskrit
                              (mapcar #'car (bcat-analysis-band-columns table))
                            (cl-mapcan #'bcat-analysis--table-columns (bcat-zettel--bands table)))
               for cells = (mapcar #'bcat-analysis-plain-cell col)
               for w = (if (and (cdr cells) (string-match-p "[\u0F00-\u0FFF]" (car cells))) 1 0)
               for words = (cl-subseq cells 0 (1+ w))
               when (and (nth (1+ w) cells)
                         (cl-some (lambda (c) (string-match-p (regexp-quote key)
                                                              (tibetan-zettel-highlight--norm-key c)))
                                  words))
               return (cons (nth w cells) (nth (1+ w) cells))))))

(defun bcat-zettel--terms (text)
  "((ID . TERM) …) of the links in TEXT, in order."
  (let ((start 0) (out '()))
    (while (string-match "\\[\\[denote:\\([0-9]\\{8\\}T[0-9]\\{6\\}\\)\\]\\[\\([^]]+\\)\\]\\]" text start)
      (push (cons (match-string 1 text) (match-string 2 text)) out)
      (setq start (match-end 0)))
    (nreverse out)))

(defun bcat-zettel--write-line (zettel line label mark file-mark)
  "Put LINE into ZETTEL under `bcat-zettel-belege-heading': replace the
tool's line of the segment MARK (\"⟦1⟧\") from the same sentence
file (FILE-MARK, the start of its link) whatever its label, else —
unless a line by hand begins with LABEL, the same verse — add it after
the last line of the section (made before * Verweise when missing).
Non-nil when ZETTEL changed."
  (let ((before (with-temp-buffer (insert-file-contents zettel) (buffer-string)))
        (case-fold-search nil))
    (with-temp-buffer
      (insert before)
      (goto-char (point-min))
      (cond
       ;; the tool's line of this segment (MARK, „⟦N⟧“) from this file —
       ;; whatever its label was
       ((re-search-forward (concat "^- .* " (regexp-quote mark) "[: ].*"
                                   (regexp-quote file-mark) ".*$")
                           nil t)
        (replace-match line t t))
       ((progn (goto-char (point-min))
               (cl-loop while (re-search-forward (concat "^- " (regexp-quote label) "[: ].*$") nil t)
                        thereis (not (string-match-p "(CAT: " (match-string 0))))))
       (t (bcat-zettel--append line)))
      (let ((after (buffer-string)))
        (unless (equal before after)
          (let ((coding-system-for-write 'utf-8-unix))
            (write-region after nil zettel nil 'silent))
          t)))))

(defun bcat-zettel--append (line)
  "In the current buffer (a zettel): add LINE after the last item of the
Belege section, making the section when missing."
  (goto-char (point-min))
  (if (re-search-forward (concat "^\\* " (regexp-quote bcat-zettel-belege-heading) "[ \t]*$") nil t)
      (let ((end (save-excursion (if (re-search-forward "^\\* " nil t) (match-beginning 0) (point-max)))))
        (forward-line 1)
        (let ((last (point)))
          (while (re-search-forward "^- .*$" end t)
            (setq last (1+ (match-end 0))))
          (goto-char (min last (point-max)))
          (unless (bolp) (insert "\n"))
          (insert line "\n")))
    (goto-char (point-min))
    (if (re-search-forward "^\\* Verweise[ \t]*$" nil t)
        (goto-char (match-beginning 0))
      (goto-char (point-max))
      (unless (bolp) (insert "\n"))
      (insert "\n"))
    (insert "* " bcat-zettel-belege-heading "\n" line "\n\n")))

(defun bcat-zettel-write-belege (file context label link-label)
  "Write the Belege of the sentence FILE (fields CONTEXT, place LABEL —
the verse, else „Satz N“ —, LINK-LABEL the link's text) into the
zettels its concept notes link to: per segment and linked term that
stands in the segment's text the line „- LABEL ⟦N⟧: /word/ — what it
means there (CAT: link)“.  Returns the zettel files changed."
  (let* ((changed '())
         ;; 18.11.: the segments of a Sanskrit file — the parts of the
         ;; words stand under them in the table
         (sanskrit (and (fboundp 'bcat-sentence-file-p)
                        (member (bcat-sentence-file-p file) '("sanskrit" "bilingual"))
                        t))
         (file-mark (format "(CAT: [[file:%s::" (abbreviate-file-name file)))
         (target (format "[[file:%s::*Concepts][%s]]" (abbreviate-file-name file) link-label)))
    (dolist (s (and (bcat-zettel--index-p) (alist-get 'segments context)))
      (dolist (pair (bcat-zettel--terms (or (alist-get 'concepts s) "")))
        (let* ((path (tibetan-zettel-highlight--entry-path (car pair)))
               (passage (bcat-zettel--passage (alist-get 'gloss-table s) (cdr pair) sanskrit))
               (place (format "%s ⟦%s⟧" label (alist-get 'num s)))
               (line (and passage
                          (format "- %s: /%s/ — %s (CAT: %s)" place (car passage) (cdr passage) target))))
          ;; Only where the term stands in the text of the segment — a
          ;; term the note merely names is no Beleg (5.11., TĀ 1.1).
          (when (and line path (file-exists-p path) (file-writable-p path)
                     (bcat-zettel--write-line path line label (format "⟦%s⟧" (alist-get 'num s)) file-mark))
            (cl-pushnew path changed :test #'equal)))))
    (nreverse changed)))

(defun bcat-zettel--label (info)
  "The place of a Beleg from INFO (`bcat-export-info'): the verse, else
the work — its title up to the first comma or bracket — and „Satz N“
\(5.11.: „Satz 1003“ alone is in the Abhidharmasamuccaya and in the
Tantrāloka)."
  (or (plist-get info :verse)
      (format "%s Satz %s"
              (string-trim (car (split-string (or (plist-get info :work) "") "[,(]")))
              (plist-get info :sent-num))))

(defun bcat-zettel-belege-file (file)
  "Write the Belege of the sentence FILE (`bcat-zettel-write-belege'),
its fields read back like C-c u L does; returns the zettels changed."
  (require 'bcat-relayout)
  (require 'bcat-export)
  (when (bcat-zettel--index-p)
    (let ((read (bcat-relayout-file-context file)))
      (unless (plist-get read :error)
        (let ((info (bcat-export-info file)))
          (bcat-zettel-write-belege file (bcat-zettel-link-context (plist-get read :context)
                                                                   (plist-get read :source))
                                    (bcat-zettel--label info)
                                    (format "Satz %s" (plist-get info :sent-num))))))))

(defun bcat-zettel-after-fetch (file)
  "Hook for `bcat-sentence-after-fetch-functions': C-c u G ends with the
Belege (when `bcat-zettel-belege-auto').  Never for a FILE under
`temporary-file-directory' — a test fixture.  Never signals."
  (require 'tibetan-discussion-paper)
  (when (and bcat-zettel-belege-auto
             (not (tibetan-discussion-paper--temp-source-p file)))
    (condition-case err
        (bcat-zettel-belege-file file)
      (error (message "Belege in die Zettel (%s): %s"
                      (file-name-nondirectory file) (error-message-string err))))))

(add-hook 'bcat-sentence-after-fetch-functions #'bcat-zettel-after-fetch)

;;;###autoload
(defun bcat-zettel-belege ()
  "C-c u z b: the passages of the concept notes into their zettels — the
sentence file at point, or in a source the files of the sentence at
point or of the sentences under the heading at point."
  (interactive)
  (require 'tibetan-cascade)
  (let* ((file (buffer-file-name))
         (files (if (and file (bcat-sentence-file-p file))
                    (list file)
                  (let* ((scope (tibetan-cascade--scope-at-point))
                         (source (plist-get scope :source))
                         (folder (file-name-as-directory
                                  (expand-file-name "analysis" (file-name-directory source)))))
                    (cl-loop for n in (plist-get scope :sent-nums)
                             for s = (or (bcat-sentence-owner n source) (list :sent-num n))
                             for f = (tibetan-sentence--filepath (plist-get s :sent-num) folder source)
                             for p = (and (bcat-sentence--paired-p source)
                                          (bcat-sentence-partner-file (plist-get s :sent-num) source))
                             append (cl-remove-if-not (lambda (x) (and x (file-exists-p x) (bcat-sentence-file-p x)))
                                                      (list f p))))))
         (changed (delete-dups (apply #'append (mapcar #'bcat-zettel-belege-file files)))))
    (message "C-c u z b: %d Satzdatei(en), %d Zettel geändert%s" (length files) (length changed)
             (if changed (concat ": " (mapconcat #'file-name-base changed ", ")) ""))
    changed))

(provide 'bcat-zettel)
;;; bcat-zettel.el ends here
