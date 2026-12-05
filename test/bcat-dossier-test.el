;;; bcat-dossier-test.el --- Tests for the reading dossier of a verse  -*- lexical-binding: t; -*-

;;; Commentary:
;; Carsten 5.11.2026: per verse the layers one under the other — text,
;; bhāṣya, commentary — as an org file (his first screen in class),
;; written from the files that exist; the notes stay.

;;; Code:

(require 'ert)
(require 'cl-lib)

(let ((root (expand-file-name ".." (file-name-directory
                                    (or load-file-name buffer-file-name)))))
  (dolist (d '("persist" "core" "analysis" "philology" "data" "config" "doc-prep" "test"))
    (add-to-list 'load-path (expand-file-name d root))))

(require 'org)
(require 'bcat-dossier)
(require 'bcat-export)
(require 'bcat-sentence-test)
(require 'bcat-commentary-test)

(defconst bcat-dossier-test--context
  '((segments . (((num . 286) (devanagari . "स्वाभाविको ऽथ") (samhita . "svābhāviko 'tha"))))
    (tibetan-lines . (((line . "རང་བཞིན།") (wylie . ""))))
    (proposal . "*Proposed translation:*\n#+begin_quote\nThe nature body …\n#+end_quote\n\n*Decisions:* Unit 1.")
    (bhasya-p . t)
    (bhasya-sanskrit . (((devanagari . "त्रिविधः कायो") (samhita . "trividhaḥ kāyo"))))
    (bhasya-tibetan . (((uchen . "སྐུ་ནི་རྣམ་པ་གསུམ།") (wylie . "sku ni rnam pa gsum/"))))
    (bhasya-hint . "The bhāṣya names the svābhāvika kāya dharmakāya."))
  "The fields of a verse file as the dossier reads them.")

(ert-deftest bcat-dossier-text-layer ()
  "01: the Sanskrit lines (Devanāgarī over IAST), the Tibetan (Uchen
over Wylie — a missing Wylie made from the Uchen), the translation as
read first — the proposal without its decisions."
  (let ((layer (bcat-dossier-text-layer bcat-dossier-test--context)))
    (should (equal "स्वाभाविको ऽथ\nsvābhāviko 'tha"
                   (alist-get 'text (nth 0 (alist-get 'verses layer)))))
    (should (string-match-p "\\`རང་བཞིན།\nrang bzhin" (alist-get 'text (nth 1 (alist-get 'verses layer)))))
    (should (equal "*Proposed translation:*\n#+begin_quote\nThe nature body …\n#+end_quote"
                   (alist-get 'translation layer)))))

(ert-deftest bcat-dossier-bhasya-layer ()
  "02: the bhāṣya in Sanskrit and Tibetan, the hint; its translation —
until it is fetched, the note that it comes with the next C-c u G."
  (let ((layer (bcat-dossier-bhasya-layer bcat-dossier-test--context)))
    (should (equal "त्रिविधः कायो\ntrividhaḥ kāyo" (alist-get 'text (nth 0 (alist-get 'verses layer)))))
    (should (equal "སྐུ་ནི་རྣམ་པ་གསུམ།\nsku ni rnam pa gsum/" (alist-get 'text (nth 1 (alist-get 'verses layer)))))
    (should (string-match-p "nächsten C-c u G" (alist-get 'translation layer)))
    (should (string-match-p "dharmakāya" (alist-get 'note layer))))
  (let ((layer (bcat-dossier-bhasya-layer
                (cons '(bhasya-translation . "The body of the Buddhas is threefold.")
                      bcat-dossier-test--context))))
    (should (equal "*Translation:* The body of the Buddhas is threefold." (alist-get 'translation layer))))
  (should-not (bcat-dossier-bhasya-layer '((segments)))))

(ert-deftest bcat-dossier-commentary-items ()
  "03: per sentence of the commentary „N · folio“, Uchen over Wylie —
the line of a segment that takes up the verse (*Lemma:*) in bold —, the
translation, the lemma with its links seen from the dossier."
  (let* ((dir (make-temp-file "bcat-dossier-" t))
         (doc (expand-file-name "Sthiramati-9/analysis/comm-IX.60-savbh.org" dir))
         (to (expand-file-name "dossier/" dir))
         (folios (make-hash-table)))
    (unwind-protect
        (progn
          (make-directory (file-name-directory doc) t)
          (with-temp-file doc
            (insert "* Verse\nV\n\n"
                    "* Sentence 755\n#+begin_verse\nརང་བཞིན་དང་ནི་ཞེས་བྱ་ནི།\nrang bzhin dang ni zhes bya ni/\n"
                    "རང་བཞིན་ནི་ཆོས་ཀྱི་སྐུ།\nrang bzhin ni chos kyi sku/\n#+end_verse\n\n"
                    "*Translation:* Regarding „and the nature“: the dharmakāya.\n\n"
                    "** Segment 1783\n| x |\n\n*Lemma:* verse, [[file:../../Tibetisch-9/analysis/sent-183-mdo.org::Segment 460][Tib. 460]]\n\n"
                    "** Segment 1784\n| y |\n\n"))
          (puthash 1783 "D135b6" folios)
          (puthash 1784 "D135b7" folios)
          (let ((item (car (bcat-dossier-commentary-items doc folios to))))
            (should (equal "755 · D135b6" (alist-get 'head item)))
            ;; 3.12. (the handout sets a commentary as running text): the
            ;; sentence segment by segment too — each with the place of
            ;; ITS folio line —, and the document it stands in
            (should (equal '(((uchen . "རང་བཞིན་དང་ནི་ཞེས་བྱ་ནི།") (wylie . "rang bzhin dang ni zhes bya ni/")
                              (folio . "D135b6") (lemma-p . t))
                             ((uchen . "རང་བཞིན་ནི་ཆོས་ཀྱི་སྐུ།") (wylie . "rang bzhin ni chos kyi sku/")
                              (folio . "D135b7") (lemma-p . nil)))
                           (alist-get 'parts item)))
            (should (equal doc (alist-get 'doc item)))
            (should (equal (concat "*རང་བཞིན་དང་ནི་ཞེས་བྱ་ནི།*\nrang bzhin dang ni zhes bya ni/\n"
                                   "རང་བཞིན་ནི་ཆོས་ཀྱི་སྐུ།\nrang bzhin ni chos kyi sku/")
                           (alist-get 'lines item)))
            (should (equal "Regarding „and the nature“: the dharmakāya." (alist-get 'item-translation item)))
            (should (string-match-p (regexp-quote "[[file:../Tibetisch-9/analysis/sent-183-mdo.org::Segment 460][Tib. 460]]")
                                    (alist-get 'lemma item)))))
      (delete-directory dir t))))

(ert-deftest bcat-dossier-template ()
  "The page as Carsten approved it (Lesedossier-IX.60-MUSTER.org): the
links to the analyses, the layers as level-1 headings, the commentary's
sentences as level-2 headings, „* Meine Notizen“ at the end."
  (let ((text (bcat-template-render-named
               "dossier"
               `((label . "MSA IX.60")
                 (analysis . "[[file:x.org][Text]]")
                 (my-notes . "alte Notiz")
                 (layers . (((heading . "01 Vers (L · D4026)")
                             (verses . (((text . "स्वाभाविको\nsvābhāviko"))))
                             (translation . "*Translation:* The nature body."))
                            ((heading . "02 Sthiramati (D4034)")
                             (items . (((head . "755 · D135b6") (lines . "*རང་བཞིན།*\nrang bzhin/")
                                        (item-translation . "Regarding the nature.")
                                        (lemma . "verse, Tib. 460")))))))))))
    (should (string-match-p "^#\\+TITLE: MSA IX\\.60 — Lesedossier$" text))
    (should (string-match-p "^MSA IX\\.60 · Analyse: \\[\\[file:x\\.org\\]\\[Text\\]\\]$" text))
    (should (string-match-p "^\\* 01 Vers (L · D4026)\n#\\+begin_verse\nस्वाभाविको\nsvābhāviko\n#\\+end_verse\n\n\\*Translation:\\* The nature body\\.$" text))
    (should (string-match-p "^\\*\\* 755 · D135b6\n#\\+begin_verse\n\\*རང་བཞིན།\\*\nrang bzhin/\n#\\+end_verse\n\n→ Regarding the nature\\.\n/Lemma:/ verse, Tib\\. 460$" text))
    (should (string-match-p "^\\* Meine Notizen\nalte Notiz" text))))

(ert-deftest bcat-dossier-write-keeps-notes ()
  "Written anew, the dossier keeps what Carsten wrote under „* Meine
Notizen“."
  (let* ((dir (make-temp-file "bcat-dossier-" t))
         (path (expand-file-name "dossier/msa-IX.60.org" dir)))
    (unwind-protect
        (cl-letf (((symbol-function 'bcat-dossier-context)
                   (lambda (_f) `((label . "MSA IX.60") (path . ,path) (analysis . "") (layers . nil))))
                  ((symbol-function 'tibetan-sentence--source-file-from-analysis) #'ignore))
          (should (equal path (bcat-dossier-write "/x/sent-128-msa.org")))
          (with-temp-file path
            (insert (replace-regexp-in-string "^\\* Meine Notizen\n" "* Meine Notizen\nIm Unterricht: kāya!\n"
                                              (with-temp-buffer (insert-file-contents path) (buffer-string)))))
          (bcat-dossier-write "/x/sent-128-msa.org")
          (should (string-match-p "^\\* Meine Notizen\nIm Unterricht: kāya!"
                                  (with-temp-buffer (insert-file-contents path) (buffer-string)))))
      (delete-directory dir t))))

(ert-deftest bcat-dossier-asbh ()
  "The Abhidharmasamuccaya: a bhāṣya sentence (tag :asbh:) belongs to
the dossier of the root sentence before it."
  (let* ((dir (make-temp-file "bcat-dossier-" t))
         (src (expand-file-name "asam-cat.org" dir)))
    (unwind-protect
        (progn
          (with-temp-file src
            (insert "#+TIBETAN_LAYOUT: cascade\n#+SOURCE_LANG: sa\n\n* Text\n** Section 1\n"
                    "*** Sentence 2\n**** Segment 17\nkati skandhāḥ\n\n"
                    "*** Sentence 1002                     :asbh:\n**** Segment 40\nkatīti\n\n"
                    "*** Sentence 3\n**** Segment 22\nkasmāt\n"))
          (should (bcat-dossier--asbh-p 1002 src))
          (should-not (bcat-dossier--asbh-p 2 src))
          (should-not (bcat-dossier--asbh-p 3 src)))
      (delete-directory dir t))))

(defun bcat-dossier-test--parts (text)
  "The level-1 headings of TEXT."
  (let ((out '()) (start 0))
    (while (string-match "^\\* \\(.+\\)$" text start)
      (push (match-string 1 text) out)
      (setq start (match-end 0)))
    (nreverse out)))

(defun bcat-dossier-test--links-resolve (text)
  "Non-nil when every [[#ID] link of TEXT has its :CUSTOM_ID: ID."
  (let ((start 0) (ok t))
    (while (string-match "\\[\\[#\\([^]]+\\)\\]" text start)
      (setq start (match-end 0))
      (unless (string-match-p (concat "^:CUSTOM_ID: " (regexp-quote (match-string 1 text)) "$") text)
        (setq ok nil)))
    ok))

(ert-deftest bcat-dossier-pdf-msa ()
  "The PDF of the dossier (Carsten 5.11., step 3): the reading page (the
layers, as in the org file) first, then the analysis of the verse
\(Segments, Grammar …), the concepts and the discussion; no part twice
\(the verse file's own Commentary and Reading out), every jump with its
target.  22.11. („bhasya, Phya Pa und Sthiramati eigene Dateien“; the
verse's document keeps the reading page with every layer and analyses
the verse alone): the commentary's sentences stand on the reading page
with their translation, its analysis is in its own document — the
layer names it, there is no part of the commentator and no jump into
one.  From each file of the verse: the verse files and the commentary
document."
  (bcat-commentary-test--with-msa
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-sentence-test--fetch-n src 36))
    (let* ((file (tibetan-sentence--filepath 36 folder src))
           (doc (expand-file-name "comm-IX.16-savbh.org" cfolder))
           (pdf (bcat-dossier-pdf-text file))
           (text (plist-get pdf :text))
           (parts (bcat-dossier-test--parts text)))
      (should (equal file (plist-get pdf :lead)))
      (should-not (plist-get pdf :overview))
      (should (equal '("Reading" "Segments" "Grammar") (cl-subseq parts 0 3)))
      (should-not (cl-intersection '("Sthiramati" "Commentary" "Meine Notizen") parts :test #'equal))
      (should (string-match-p "^\\*\\* 01 Vers" text))
      (should (string-match-p "^\\*\\* 03 Sthiramati\nAnalyse: MSA IX\\.16–17 Sthiramati$" text))
      (should (string-match-p "^\\*\\*\\* 258$" text))
      (should (string-match-p "^→ To show the example: „Just as, when a vessel of water is broken,$" text))
      (should-not (string-match-p "comm-258\\|:CUSTOM_ID: commentary" text))
      (should (bcat-dossier-test--links-resolve text))
      (should (equal file (plist-get (bcat-dossier-pdf-text doc) :lead)))
      (should (equal file (plist-get (bcat-dossier-pdf-text (tibetan-sentence--filepath 64 tfolder tsrc)) :lead))))))

(ert-deftest bcat-dossier-commentary-of-several-sections ()
  "The dossier of a verse has every Section of the commentary that
covers it (22.11., Phywa pa): IX.15 the introduction to the group and
the Section on its pair — one layer „Phywa pa“ on the reading page with
the sentences of both, naming both documents (their analysis is theirs,
22.11.); IX.16 the Section on the pair alone."
  (bcat-commentary-test--with-phywa
    (bcat-commentary-test--with-phywa-stubs
      (tibetan-cascade-fetch (list :source src :sent-nums '(34 36) :label "IX.15–16")))
    (let* ((first (bcat-dossier-context (tibetan-sentence--filepath 34 folder src) t))
           (second (bcat-dossier-context (tibetan-sentence--filepath 36 folder src) t))
           (items (lambda (ctx) (mapcar (lambda (i) (alist-get 'head i))
                                        (alist-get 'items (car (last (alist-get 'layers ctx)))))))
           (pdf (bcat-dossier-pdf-text (tibetan-sentence--filepath 34 folder src)))
           (text (plist-get pdf :text)))
      (should (equal '("comm-IX.15-17-Einleitung-phywa.org" "comm-IX.15-16-sgyu-ma-i-mtshan-nyid-phywa.org")
                     (mapcar #'file-name-nondirectory (alist-get 'commentary-docs first))))
      (should (equal '("comm-IX.15-16-sgyu-ma-i-mtshan-nyid-phywa.org")
                     (mapcar #'file-name-nondirectory (alist-get 'commentary-docs second))))
      (should (equal '("2001" "2003" "2004") (funcall items first)))
      (should (equal '("2003" "2004") (funcall items second)))
      ;; the layer after the ones the verse has: IX.15 has no bhāṣya
      ;; in this fixture, IX.16 has
      (should (string-match-p "^02 Phywa pa chos kyi seng ge"
                              (alist-get 'heading (car (last (alist-get 'layers first))))))
      (should (string-match-p "^03 Phywa pa chos kyi seng ge"
                              (alist-get 'heading (car (last (alist-get 'layers second))))))
      ;; the PDF: the layer names both documents; their analysis is
      ;; not in the verse's document
      (should-not (member "Phywa pa chos kyi seng ge" (bcat-dossier-test--parts text)))
      (should (string-match-p
               "^\\*\\* 02 Phywa pa chos kyi seng ge\nAnalyse: MSA IX\\.15–17 Phywa pa Einleitung · MSA IX\\.15–16 Phywa pa$"
               text))
      (dolist (n '(2001 2003 2004))
        (should (string-match-p (format "^\\*\\*\\* %d$" n) text)))
      (should-not (string-match-p "comm-2001" text))
      (should (bcat-dossier-test--links-resolve text)))))

(ert-deftest bcat-dossier-pdf-tibetan-analysis ()
  "Carsten 22.11. (MSA XI on the reMarkable: „Das Tibetische … fehlen
mir da“ — asked what of it: the full analysis of the Tibetan verse).
The dossier is led by the Sanskrit file; of the Tibetan verse it had
the tables (under Segments) and the differences, not what the Tibetan
file itself says: the note on each segment, its concepts, its
discussion.  Now the PDF has the part „Tibetan“ after the Sanskrit
Grammar — the Tibetan file's Grammar, Concepts and Discussion one level
down, their jump targets apart („tibetan-…“) —, and the table of a
Tibetan segment jumps to its note.  Reading and tables are not there
twice."
  (bcat-commentary-test--with-msa
    (bcat-sentence-test--with-stubs
        (lambda (kind)
          (if (equal kind "bcat-tibetan")
              (replace-regexp-in-string
               (regexp-quote "\"translation\": \"Just as, when\"")
               "\"translation\": \"Just as, when\", \"structure\": \"/ji ltar/ [comparative ADV] → protasis\""
               bcat-commentary-test--verse-answer-bo t t)
            (bcat-commentary-test--answers kind)))
      (bcat-sentence-test--fetch-n src 36))
    (let* ((text (plist-get (bcat-dossier-pdf-text (tibetan-sentence--filepath 36 folder src)) :text))
           (parts (bcat-dossier-test--parts text))
           (at (cl-position "Tibetan" parts :test #'equal)))
      (should at)
      (should (equal "Grammar" (nth (1- at) parts)))
      (should (string-match-p
               (regexp-quote (concat "* Tibetan\n:PROPERTIES:\n:CUSTOM_ID: tibetan\n:END:\n"
                                     "** Grammar\n:PROPERTIES:\n:CUSTOM_ID: tibetan-grammar\n:END:\n"))
               text))
      (should (string-match-p "^\\*\\*\\* ⟦139⟧\n:PROPERTIES:\n:CUSTOM_ID: tibetan-grammar-139\n:END:$" text))
      (should (string-match-p (regexp-quote "*Structure:* /ji ltar/ [comparative ADV] → protasis") text))
      ;; from the table of the segment to its note
      (should (string-match-p (regexp-quote "⟦139⟧ · [[skt-92][Skt. 92]] · [[#tibetan-grammar-139][Grammar]]") text))
      ;; a segment without a note: no jump into nothing
      (should-not (string-match-p (regexp-quote "[[#tibetan-grammar-141]") text))
      ;; nothing twice
      (should-not (string-match-p ":CUSTOM_ID: tibetan-\\(?:reading\\|segments\\|commentary\\)$" text))
      (should (= 1 (cl-count "Reading" parts :test #'equal)))
      (should (bcat-dossier-test--links-resolve text)))))

(ert-deftest bcat-dossier-bhasya-analysed ()
  "Carsten 22.11.: „das tibetische Bhāṣya analysiert“ — and, the same
day: bhāṣya, Phywa pa and Sthiramati as files of their own.  With the
bhāṣya named as a commentary and fetched, the dossier's layer „02
Bhāṣya“ — the Sanskrit and Tibetan text with translation and hint, as
before — names the document with its analysis („MSA IX.16 Bhāṣya“; in
the org dossier a link to it); the verse's PDF has no part of the
bhāṣya or of the commentator."
  (bcat-commentary-test--with-bhasya
    (bcat-commentary-test--with-file-stubs #'bcat-commentary-test--bhasya-answer
      (bcat-sentence-test--fetch-n src 36))
    (let* ((file (tibetan-sentence--filepath 36 folder src))
           (ctx (bcat-dossier-context file t))
           (layers (alist-get 'layers ctx))
           (text (plist-get (bcat-dossier-pdf-text file) :text))
           (parts (bcat-dossier-test--parts text)))
      (should (equal '("01 Vers" "02 Bhāṣya" "03 Sthiramati")
                     (mapcar (lambda (l) (car (split-string (alist-get 'heading l) " (")))
                             layers)))
      (should (equal "Analyse: MSA IX.16 Bhāṣya" (alist-get 'link (nth 1 layers))))
      (should (equal "Analyse: MSA IX.16–17 Sthiramati" (alist-get 'link (nth 2 layers))))
      (should (equal '("comm-IX.16-mdo.org" "comm-IX.16-savbh.org")
                     (mapcar #'file-name-nondirectory (alist-get 'commentary-docs ctx))))
      ;; the verse's own Tibetan stays; no part of the bhāṣya's or the
      ;; commentator's document
      (should (equal '("Tibetan")
                     (cl-remove-if-not (lambda (p) (member p '("Tibetan" "Bhāṣya" "Sthiramati"))) parts)))
      (should-not (string-match-p ":CUSTOM_ID: \\(?:bhasya\\|bh-65\\|comm-258\\)$" text))
      (should (string-match-p "^\\*\\* 02 Bhāṣya.*\nAnalyse: MSA IX\\.16 Bhāṣya$" text))
      (should (bcat-dossier-test--links-resolve text)))
    ;; in the org dossier the layer links the document
    (let ((layer (nth 1 (alist-get 'layers (bcat-dossier-context (tibetan-sentence--filepath 36 folder src))))))
      (should (string-match-p "comm-IX\\.16-mdo\\.org\\]\\[Analyse\\]\\]" (alist-get 'link layer))))))

(ert-deftest bcat-dossier-bhasya-sentence-by-sentence ()
  "Carsten 22.11. („Bhasya bitte machen“): on the reading page the
bhāṣya stands sentence by sentence with its translation, as the
commentator — no longer as one block of Sanskrit, one of Tibetan and one
translation.  The sentences are those of the analysed bhāṣya (its
document): each with the Sanskrit that belongs to it above its Tibetan,
and the translation from its analysis.  The hint of the verse's
analysis stays.  A bhāṣya not analysed (no document) reads as before."
  (bcat-commentary-test--with-bhasya
    (bcat-commentary-test--with-file-stubs #'bcat-commentary-test--bhasya-answer
      (bcat-sentence-test--fetch-n src 36))
    (let* ((file (tibetan-sentence--filepath 36 folder src))
           (layer (nth 1 (alist-get 'layers (bcat-dossier-context file t))))
           (items (alist-get 'items layer))
           (text (plist-get (bcat-dossier-pdf-text file) :text)))
      (should (string-prefix-p "02 Bhāṣya" (alist-get 'heading layer)))
      ;; one sentence in the Tibetan bhāṣya of IX.16 — the two Sanskrit
      ;; units (the line before the verse, the bhāṣya after it) with it
      (should (equal '("65") (mapcar (lambda (i) (alist-get 'head i)) items)))
      (let ((lines (split-string (alist-get 'lines (car items)) "\n")))
        (should (equal "atha pañcamaḥ ślokaḥ /" (nth 1 lines)))
        (should (string-prefix-p "anena pañcamena sarvagatatve" (nth 3 lines)))
        (should (string-prefix-p "ལྔ་པ་འདིས་ནི་" (nth 4 lines)))
        (should (string-prefix-p "lnga pa 'dis ni " (nth 5 lines)))
        (should (= 6 (length lines))))
      (should (equal "By this fifth verse he proves by an example …"
                     (alist-get 'item-translation (car items))))
      ;; not the blocks and the one translation any more
      (should-not (alist-get 'verses layer))
      (should-not (alist-get 'translation layer))
      ;; on the page: the layer, where its analysis is, the sentence
      (should (string-match-p
               "^\\*\\* 02 Bhāṣya.*\nAnalyse: MSA IX\\.16 Bhāṣya\n\\(?:.*\n\\)*?\\*\\*\\* 65\n#\\+begin_verse\n"
               text))
      (should (string-match-p "^→ By this fifth verse he proves by an example …$" text))
      (should (bcat-dossier-test--links-resolve text))))
  ;; not analysed: the layer as it was
  (bcat-commentary-test--with-msa
    (bcat-commentary-test--bhasya-with-verse src)
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-sentence-test--fetch-n src 36))
    (let ((layer (nth 1 (alist-get 'layers (bcat-dossier-context (tibetan-sentence--filepath 36 folder src) t)))))
      (should (string-prefix-p "02 Bhāṣya" (alist-get 'heading layer)))
      (should (alist-get 'verses layer))
      (should (alist-get 'translation layer))
      (should-not (alist-get 'items layer)))))

(ert-deftest bcat-dossier-spread-by-length ()
  "Which Sanskrit units go with which sentence of the Tibetan bhāṣya
when their numbers differ (MSA XI.20: five daṇḍa units, four Tibetan
sentences — the last renders two): consecutive groups, cut where the
running length of the one text is nearest to that of the other.  The
same number: one each."
  ;; XI.20, the lengths as in the sources
  (should (equal '(1 1 1 2) (bcat-dossier--spread '(57 61 50 55 46) '(73 82 70 120))))
  (should (equal '(1 1 1) (bcat-dossier--spread '(40 150 200) '(70 140 210))))
  (should (equal '(2) (bcat-dossier--spread '(22 100) '(90))))
  (should (equal '(2 1) (bcat-dossier--spread '(30 30 60) '(50 50))))
  ;; every group has at least one member
  (should (equal '(1 1 1) (bcat-dossier--spread '(100 1 1) '(1 1 100))))
  ;; fewer units than sentences: nothing to spread
  (should-not (bcat-dossier--spread '(50) '(20 30)))
  (should-not (bcat-dossier--spread '() '(20 30))))

(ert-deftest bcat-dossier-folio-of-a-manuscript ()
  "22.11., Phywa pa: his folios are given as „Ms 82b4“ (a manuscript,
counted after the scan), not as one word like „D105b4“ — the reading
page said „2001 · Ms“.  The whole value of :FOLIO: is the folio."
  (let ((file (make-temp-file "bcat-folio-" nil ".org")))
    (unwind-protect
        (progn
          (with-temp-file file
            (insert "* Text\n** Section XI.15\n*** Sentence 2001\n"
                    "**** Segment 1\n:PROPERTIES:\n:FOLIO: Ms 82b4\n:END:\nདོན་བཅུ་ལས།\n"
                    "**** Segment 2\n:PROPERTIES:\n:NOTE: unsicher\n:FOLIO:    D105b4  \n:END:\nཞེས་སོ། །\n"))
          (let ((folios (bcat-dossier--folios file)))
            (should (equal "Ms 82b4" (gethash 1 folios)))
            (should (equal "D105b4" (gethash 2 folios)))))
      (delete-file file))))

(ert-deftest bcat-dossier-split-parts-in-any-buffer ()
  "18.11.: the CUSTOM_ID of a part is read the same whatever buffer is
current — in a Lisp buffer (*scratch*: batch runs, emacsclient) a line
end is no whitespace for the regexp class \\S-, the ID ran on into the
lines after it."
  (let ((view "* Reading\n:PROPERTIES:\n:CUSTOM_ID: reading\n:END:\nText.\n* Notes\nMore.\n"))
    (dolist (mode '(fundamental-mode emacs-lisp-mode))
      (with-temp-buffer
        (funcall mode)
        (should (equal '(("reading" "Reading") (nil "Notes"))
                       (mapcar (lambda (p) (seq-take p 2)) (bcat-dossier--split-parts view))))))))

(ert-deftest bcat-dossier-pdf-overview ()
  "Carsten 22.11., after the analysis of MSA XI: „Da kommt aber auf dem
Remarkable noch nicht die neue Struktur an“ — the Tantrāloka's
sentences arrive as two documents since 19.11. („ein PDF mit dem
Philologie Part und eines mit Worum es geht“), a verse with layers
still as one with the section in front.  The dossier's PDF starts with
the reading page; the verse's „Worum es geht“ is a document of its own
\(:overview), as a sentence file's.  The commentary document's own is
in neither: it belongs to the commentary's documents (22.11.).  Without
the section there is no such document (bcat-dossier-pdf-msa)."
  (bcat-commentary-test--with-msa
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-sentence-test--fetch-n src 36))
    (let ((file (tibetan-sentence--filepath 36 folder src))
          (doc (expand-file-name "comm-IX.16-savbh.org" cfolder)))
      (bcat-sentence-test--put-overview file "* Text")
      (bcat-sentence-test--put-overview doc "* Text" "*Erklärt wird:* Vers IX.16, Pāda für Pāda.")
      (let* ((pdf (bcat-dossier-pdf-text file))
             (text (plist-get pdf :text))
             (overview (plist-get pdf :overview))
             (parts (bcat-dossier-test--parts text)))
        (should (equal '("Reading" "Segments") (cl-subseq parts 0 2)))
        (should-not (member "Worum es geht" parts))
        (should-not (string-match-p (regexp-quote "/anuttarāmṛtakulam/") text))
        ;; its own document
        (should (equal '("Worum es geht") (bcat-dossier-test--parts overview)))
        (should (string-match-p "\\`#\\+TITLE: Sentence 36 — Worum es geht\n" overview))
        (should (string-match-p
                 (regexp-quote (concat "* Worum es geht\n:PROPERTIES:\n:CUSTOM_ID: overview\n:END:\n"
                                       bcat-sentence-test--overview "\n"))
                 overview))
        ;; the commentary document's own: in ITS documents (22.11.)
        (should-not (string-match-p "Pāda für Pāda" text))
        (should-not (string-match-p "Pāda für Pāda" overview))
        (should (bcat-dossier-test--links-resolve text))
        ;; from the commentary document the same two
        (should (equal overview (plist-get (bcat-dossier-pdf-text doc) :overview)))))))

(ert-deftest bcat-dossier-overview-of-two-sentences ()
  "The AS: the dossier of a root sentence with its bhāṣya sentence is two
sentence files, and each may have its „Worum es geht“.  Both go into
the one document: the root's first, the bhāṣya's as a part of its own
\(„Bhāṣya — Worum es geht“, its jump target apart).  One alone is the
document; none, no document."
  (let ((root (concat "#+TITLE: Sentence 2 — Worum es geht\n#+OPTIONS: toc:nil\n\n"
                      "* Worum es geht\n:PROPERTIES:\n:CUSTOM_ID: overview\n:END:\nWurzel.\n\n"))
        (bhasya (concat "#+TITLE: Sentence 1002 — Worum es geht\n#+OPTIONS: toc:nil\n\n"
                        "* Worum es geht\n:PROPERTIES:\n:CUSTOM_ID: overview\n:END:\nBhāṣya.\n\n")))
    (should (equal (concat root "* Bhāṣya — Worum es geht\n:PROPERTIES:\n:CUSTOM_ID: bhasya-overview\n:END:\nBhāṣya.\n\n")
                   (bcat-dossier--overview-text root bhasya)))
    (should (equal root (bcat-dossier--overview-text root nil)))
    (should (equal (concat "#+TITLE: Sentence 1002 — Worum es geht\n#+OPTIONS: toc:nil\n\n"
                           "* Bhāṣya — Worum es geht\n:PROPERTIES:\n:CUSTOM_ID: bhasya-overview\n:END:\nBhāṣya.\n\n")
                   (bcat-dossier--overview-text nil bhasya)))
    (should-not (bcat-dossier--overview-text nil nil))))

(ert-deftest bcat-dossier-pdf-page-breaks ()
  "Carsten 9.11.: im PDF des Lesedossiers beginnt jede Schicht der
Reading-Seite (01 Vers, 02 Bhāṣya, 03 Kommentar) auf einer neuen Seite,
die erste nicht; in einer Schicht die zweite Sprache (der zweite
Versblock) ebenso; die Sätze des Kommentars untereinander nicht."
  (bcat-commentary-test--with-msa
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-sentence-test--fetch-n src 36))
    (let* ((text (plist-get (bcat-dossier-pdf-text (tibetan-sentence--filepath 36 folder src)) :text))
           (reading (substring text (string-match "^\\* Reading$" text)
                               (string-match "^\\* Segments$" text)))
           (layers (with-temp-buffer (insert reading)
                     (how-many "^\\*\\* 0[0-9] " (point-min) (point-max))))
           (breaks (with-temp-buffer (insert reading)
                     (how-many "^#\\+LATEX: \\\\clearpage$" (point-min) (point-max)))))
      (should (>= layers 2))
      (should-not (string-match-p "#\\+LATEX: \\\\clearpage\n\\*\\* 01 " reading))
      (should (string-match-p "^#\\+LATEX: \\\\clearpage\n\\*\\* 02 " reading))
      (should (string-match-p "^#\\+LATEX: \\\\clearpage\n\\*\\* 03 " reading))
      (should (string-match-p "^#\\+end_verse\n\n#\\+LATEX: \\\\clearpage\n#\\+begin_verse" reading))
      (should-not (string-match-p "^#\\+LATEX: \\\\clearpage\n\\*\\*\\* " reading))
      ;; die Segments des Verses aus seiner Ansicht: Tibetisch neu
      (should (string-match-p "^#\\+LATEX: \\\\clearpage\n\\*\\* Tibetan$" text))
      (should (> breaks (1- layers))))))

(ert-deftest bcat-dossier-pdf-none ()
  "A sentence with one layer (no bhāṣya, no commentary) has no dossier
PDF — C-c u H keeps its own view."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (bcat-sentence-test--with-stubs bcat-sentence-test--answer
      (bcat-sentence-test--fetch src))
    (should-not (bcat-dossier-pdf-text (tibetan-sentence--filepath 9 folder src)))))

(ert-deftest bcat-dossier-nest-view ()
  "A second sentence file in the dossier (AS: the bhāṣya sentence):
its view's parts one level down under a part of its own, its jump
targets and links renamed so that they cannot meet the first file's."
  (should (equal (concat "* Bhāṣya\n:PROPERTIES:\n:CUSTOM_ID: bhasya\n:END:\n"
                         "** Segments\n:PROPERTIES:\n:CUSTOM_ID: bhasya-segments\n:END:\n"
                         "⟦40⟧ · [[#bhasya-grammar-40][Grammar]]\n| x |\n\n"
                         "** Grammar\n:PROPERTIES:\n:CUSTOM_ID: bhasya-grammar\n:END:\n"
                         "*** ⟦40⟧\n:PROPERTIES:\n:CUSTOM_ID: bhasya-grammar-40\n:END:\n*Note:* n\n")
                 (bcat-dossier--nest-view
                  (concat "* Reading\n:PROPERTIES:\n:CUSTOM_ID: reading\n:END:\nR\n"
                          "* Segments\n:PROPERTIES:\n:CUSTOM_ID: segments\n:END:\n"
                          "⟦40⟧ · [[#grammar-40][Grammar]]\n| x |\n\n"
                          "* Grammar\n:PROPERTIES:\n:CUSTOM_ID: grammar\n:END:\n"
                          "** ⟦40⟧\n:PROPERTIES:\n:CUSTOM_ID: grammar-40\n:END:\n*Note:* n\n")
                  "Bhāṣya" "bhasya" '("segments" "grammar")))))

(ert-deftest bcat-dossier-export ()
  "C-c u H on the file of a verse with commentary exports the dossier:
the PDF under the verse's name (msa-IX.16.pdf), uploaded once as the
verse.  (5.–22.11. the commentary document exported the dossier too;
since 22.11. it has PDFs of its own — bcat-commentary-export-own-pdfs.)"
  (bcat-commentary-test--with-msa
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-sentence-test--fetch-n src 36))
    (let ((doc (tibetan-sentence--filepath 36 folder src))
          (exported nil) (uploaded '()))
      (cl-letf (((symbol-function 'bcat-export-pdf)
                 (lambda (f &rest _)
                   (setq exported (with-temp-buffer (insert-file-contents f) (buffer-string)))
                   (let ((pdf (concat (file-name-sans-extension f) ".pdf")))
                     (with-temp-file pdf (insert "PDF")) pdf)))
                ((symbol-function 'tibetan-discussion-paper--upload)
                 (lambda (pdf _title label &optional done &rest _)
                   (push (cons (file-name-nondirectory pdf) label) uploaded)
                   (when done (funcall done t label)) t)))
        (let ((bcat-export-upload t))
          (bcat-export-file doc)
          (should (string-match-p "^\\* Reading$" exported))
          (should (string-match-p "^\\*\\* 03 Sthiramati" exported))
          (should-not (string-match-p "^\\* Sthiramati$" exported))
          (should (equal '(("msa-IX.16.pdf" . "MSA IX.16")) uploaded)))))))

(ert-deftest bcat-dossier-export-two-pdfs ()
  "Carsten 22.11. (MSA XI.15–20 analysed; on the reMarkable one document
„MSA XI.15“ each, beginning with „Worum es geht“): C-c u H of a verse
with layers puts two documents there, as for a sentence file — the
dossier from the reading page on under the verse's name, and the
section „Worum es geht“ as a document of its own; since the same day
named „<Vers> condensed“ (msa-IX.16-condensed.pdf beside msa-IX.16.pdf),
for a verse with commentary documents with their sections in it."
  (bcat-commentary-test--with-msa
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-sentence-test--fetch-n src 36))
    (let ((file (tibetan-sentence--filepath 36 folder src))
          (exported '()) (uploaded '()))
      (bcat-sentence-test--put-overview file "* Text")
      (cl-letf (((symbol-function 'bcat-export-pdf)
                 (lambda (f &rest _)
                   (push (cons (file-name-nondirectory f)
                               (with-temp-buffer (insert-file-contents f) (buffer-string)))
                         exported)
                   (let ((pdf (concat (file-name-sans-extension f) ".pdf")))
                     (with-temp-file pdf (insert "PDF")) pdf)))
                ((symbol-function 'tibetan-discussion-paper--upload)
                 (lambda (pdf _title label &optional done &rest _)
                   (push (cons (file-name-nondirectory pdf) label) uploaded)
                   (when done (funcall done t label)) t)))
        (let ((bcat-export-upload t))
          (bcat-export-file file)
          (should (equal '(("msa-IX.16.pdf" . "MSA IX.16")
                           ("msa-IX.16-condensed.pdf" . "MSA IX.16 condensed"))
                         (reverse uploaded)))
          (let ((dossier (cdr (cl-find-if-not (lambda (e) (string-match-p "condensed" (car e))) exported)))
                (overview (cdr (cl-find-if (lambda (e) (string-match-p "condensed" (car e))) exported))))
            (should (= 2 (length exported)))
            (should (string-match-p "^\\* Reading$" dossier))
            (should (string-match-p "^\\*\\* 03 Sthiramati" dossier))
            (should-not (string-match-p "^\\* Sthiramati$" dossier))
            (should-not (string-match-p "^\\* Worum es geht$" dossier))
            ;; the verse's section, as the part „Vers“
            (should (string-match-p "^\\* Vers\n:PROPERTIES:\n:CUSTOM_ID: condensed-verse\n:END:\n" overview))
            (should-not (string-match-p "^\\* Reading$" overview))))))))

(ert-deftest bcat-dossier-one-upload ()
  "Carsten 5.11.: „doppelten Upload weg“.  One C-c u G on a verse with
commentary lands twice — the verse pair, then the commentary (or the
other way round); each ended with C-c u H, and both exported the same
dossier.  Now the first to land waits for the other: one export of the
verse, when both are in.  (22.11.: the commentary document is exported
itself when it lands — once.)"
  (bcat-commentary-test--with-msa
    (let ((exports '()))
      (cl-letf (((symbol-function 'bcat-export-file) (lambda (f) (push f exports) nil))
                ((symbol-function 'tibetan-discussion-paper--temp-source-p) #'ignore))
        (let ((bcat-export-auto t))
          (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
            (add-hook 'bcat-sentence-after-fetch-functions #'bcat-export-after-fetch)
            (bcat-sentence-test--fetch-n src 36))))
      (should (equal (sort (list (tibetan-sentence--filepath 36 folder src)
                                 (expand-file-name "comm-IX.16-savbh.org" cfolder))
                           #'string<)
                     (sort (mapcar #'expand-file-name exports) #'string<))))))

(ert-deftest bcat-dossier-commentary-waits-only-for-a-running-verse ()
  "11.11., MSA IX.62: the commentary landed alone (its earlier request
had failed), the verse had its analysis but a reference under
Translations compared in no segment (fetch state `align') — the
commentary waited for the verse („PDF folgt mit dem Rest des Verses“)
although nothing of the verse was on the way, and no PDF came.  The
commentary waits only while a request of the verse is in flight; then
the verse's landing exports.  (22.11.: this is about the verse's
dossier; the commentary document itself is exported whenever it lands.)"
  (bcat-commentary-test--with-msa
    (bcat-commentary-test--bhasya-with-verse src)
    (let ((exports '())
          (verse (tibetan-sentence--filepath 36 folder src))
          (doc (expand-file-name "comm-IX.16-savbh.org" cfolder))
          (orig (symbol-function 'bcat-sentence-fetch-state)))
      (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
        (bcat-sentence-test--fetch-n src 36))
      (cl-letf (((symbol-function 'bcat-export-file) (lambda (f) (push f exports) nil))
                ((symbol-function 'tibetan-discussion-paper--temp-source-p) #'ignore)
                ((symbol-function 'bcat-sentence-fetch-state)
                 (lambda (f segs) (if (equal f verse) 'align (funcall orig f segs)))))
        (let ((bcat-export-auto t))
          ;; nothing of the verse on the way: the commentary exports
          (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
            (add-hook 'bcat-sentence-after-fetch-functions #'bcat-export-after-fetch)
            (bcat-commentary-fetch "Section IX.16" csrc verse))
          (should (equal (list verse) (cl-remove doc (mapcar #'expand-file-name exports) :test #'equal)))
          (should (= 1 (cl-count doc (mapcar #'expand-file-name exports) :test #'equal)))
          ;; a verse request in flight: the commentary waits for it
          (let ((key (concat "bcat-analysis:" (file-truename verse))))
            (unwind-protect
                (progn
                  (puthash key t tibetan-discussion--inflight)
                  (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
                    (add-hook 'bcat-sentence-after-fetch-functions #'bcat-export-after-fetch)
                    (bcat-commentary-fetch "Section IX.16" csrc verse))
                  ;; the verse's dossier not again — the document itself, yes
                  (should (= 1 (cl-count verse (mapcar #'expand-file-name exports) :test #'equal)))
                  (should (= 2 (cl-count doc (mapcar #'expand-file-name exports) :test #'equal))))
              (remhash key tibetan-discussion--inflight))))))))

(ert-deftest bcat-dossier-key ()
  "C-c u V writes and shows the dossier of the verse at point."
  (require 'tibetan-keybindings)
  (should (eq (key-binding (kbd "C-c u V")) 'bcat-dossier)))

(provide 'bcat-dossier-test)
;;; bcat-dossier-test.el ends here
