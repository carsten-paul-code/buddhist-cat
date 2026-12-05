;;; bcat-bhasya-pair-test.el --- Tests: the bhāṣya of a verse as a sentence pair  -*- lexical-binding: t; -*-

;;; Commentary:
;; Carsten 4.12.2026, on MSA IX.64 („warum hat bei IX.64 das Bhasya
;; keinen Sanskrit/Tibetisch Vergleich?“ — his choice: „Eigenes
;; Satzpaar“): the bhāṣya of a verse, until now a block below the verse
;; with a translation and a hint, becomes a bilingual sentence pair of
;; its own, as the bhāṣya sentences of the Abhidharmasamuccaya are — the
;; Sanskrit with its full analysis, the Tibetan beside it, the
;; differences at the segments.
;;
;; The default for the two sources of a pair (Carsten 4.12., as the first
;; pair was fetched: „der Schalter sollte an sich default an sein“).  A
;; source that keeps the bhāṣya with the verse says so in its head,
;; #+CAT_BHASYA: with-verse (it or its #+CAT_PARALLEL) — then everything
;; is as before 4.12.; the tests of bcat-commentary-test that read the
;; bhāṣya below the verse or as a commentary document guard that
;; (`bcat-commentary-test--bhasya-with-verse').
;;
;; The sources of the pair share Sections and verses, not the sentences
;; of the bhāṣya (MSA IX.64: one Sanskrit sentence, two Tibetan ones) —
;; so the pair is „the bhāṣya of the verse“ as a whole: the sentences of
;; a verse's Section that are not the verse, in their order, are ONE
;; sentence, under the number of the first.
;;
;; Fixture: `bcat-commentary-test--with-msa' — Section IX.16 has an
;; introduction before the verse (sentence 35, segment 91), the verse
;; (36) and the bhāṣya after it (37, segment 94); the Tibetan the verse
;; (64) and one bhāṣya sentence (65, segment 143).
;; Temp dirs only; no network; no AI call.

;;; Code:

(require 'ert)
(require 'cl-lib)

(let ((root (expand-file-name ".." (file-name-directory
                                    (or load-file-name buffer-file-name)))))
  (dolist (d '("persist" "core" "analysis" "philology" "data" "config" "doc-prep" "test"))
    (add-to-list 'load-path (expand-file-name d root))))

(require 'org)
(require 'bcat-handout)
(require 'bcat-second-opinion)
(require 'bcat-sentence-test)
(require 'bcat-commentary-test)

(defconst bcat-bhasya-pair-test--answer-sa
  (concat "{\"segments\": [{\"num\": 91, \"words\": [], \"translation\": \"Now the fifth verse.\"},"
          " {\"num\": 94, \"words\": [], \"translation\": \"By this fifth one he proves with an example\"}],"
          " \"grammar\": \"Two sentences: the announcement and the gloss.\","
          " \"translation\": \"Now the fifth verse. By this fifth one he proves it.\", \"comparison\": \"\"}")
  "The Sanskrit answer for the bhāṣya of IX.16 (segments 91 and 94).")

(defconst bcat-bhasya-pair-test--answer-bo
  (concat "{\"segments\": [{\"num\": 143, \"sanskrit\": 94, \"words\": [], \"translation\": \"With this fifth one\"}],"
          " \"differences\": [{\"sanskrit\": 94, \"text\": \"The Tibetan reads /sangs rgyas kyi sku/ for /buddhabimba/.\"}],"
          " \"substantive_difference\": \"The Tibetan reads /sku/ (body) where the Sanskrit has /bimba/ (image).\","
          " \"grammar\": \"g\", \"translation\": \"With this fifth one it is proved.\", \"comparison\": \"\","
          " \"rendering\": \"/dpes sgrub par byed/ renders /dṛṣṭāntena sādhayati/.\"}")
  "The Tibetan answer for the bhāṣya of IX.16 (segment 143).")

(defun bcat-bhasya-pair-test--answer (kind file)
  "The answer to a request of KIND for FILE: the bhāṣya pair's for the
file of sentence 35, else the fixture's (verse, commentary)."
  (if (eql 35 (tibetan-sentence--sent-id-from-filename file))
      (if (equal kind "bcat-tibetan") bcat-bhasya-pair-test--answer-bo bcat-bhasya-pair-test--answer-sa)
    (bcat-commentary-test--answers kind)))

(defun bcat-bhasya-pair-test--default (src)
  "Take #+CAT_BHASYA: with-verse out of the head of SRC again
\(`bcat-commentary-test--bhasya-with-verse'): a source that says nothing
— the bhāṣya of a verse is a sentence pair."
  (let ((text (bcat-sentence-test--text-of src)))
    (with-temp-file src
      (insert (replace-regexp-in-string "^#\\+CAT_BHASYA: with-verse\n" "" text t t)))))

(defmacro bcat-bhasya-pair-test--with-fetch (&rest body)
  "Run BODY in the MSA fixture — a pair that says nothing of its bhāṣya:
a sentence pair of its own — with every request
answered at once by the file it is for
\(`bcat-bhasya-pair-test--answer').  Binds, beside the fixture's and
those of `bcat-sentence-test--with-stubs', REQUESTS — ((KIND . FILE) …)
in the order sent — and EXPORTS, the files a C-c u H would have set
after each landing (`bcat-dossier-export-files'), in their order."
  (declare (indent 0))
  `(bcat-commentary-test--with-msa
     (bcat-sentence-test--with-stubs #'ignore
       (let ((requests '()) (exports '()))
         (add-hook 'bcat-sentence-after-fetch-functions
                   (lambda (f) (setq exports (append exports (bcat-dossier-export-files f)))))
         (cl-letf (((symbol-function 'tibetan-discussion--submit)
                    (lambda (kind file thunk land &optional _fail)
                      (cl-incf submits)
                      (push kind kinds)
                      (setq requests (append requests (list (cons kind file))))
                      (push (funcall thunk) prompts)
                      (funcall land file (bcat-bhasya-pair-test--answer kind file))
                      t)))
           (ignore requests exports)
           ,@body)))))

(defun bcat-bhasya-pair-test--nums (source)
  (mapcar (lambda (s) (plist-get s :sent-num)) (bcat-sentence--sentences source)))

;; ----------------------------------------------------------------------------
;; The sentences: the bhāṣya of a verse is one sentence, paired by Section
;; ----------------------------------------------------------------------------

(ert-deftest bcat-bhasya-pair-one-sentence-per-section ()
  "In the sources of a pair the sentences of a verse's Section that are
not the verse are ONE sentence — the introduction before the verse (35)
and the bhāṣya after it (37) under the number of the first, their
segments in their order.  It goes with the bhāṣya of the same Section in
the other language (65), as the verse goes with the verse; each of its
sentences is held by its file, the verse by its own.  That is the
default (4.12.: „der Schalter sollte an sich default an sein“) — no line
in the head asks for it.  With #+CAT_BHASYA: with-verse in the head of
the Sanskrit source — it counts for the Tibetan one of its pair —: every
sentence for itself, the bhāṣya in the file of the verse."
  (bcat-commentary-test--with-msa
    (should (equal '(34 35 36 38) (bcat-bhasya-pair-test--nums src)))
    (should (equal '(91 94) (mapcar #'car (plist-get (bcat-sentence--sentence 35 src) :segs))))
    (should-not (bcat-sentence--sentence 37 src))
    (should (eql 35 (plist-get (bcat-sentence-owner 37 src) :sent-num)))
    (should (eql 35 (plist-get (bcat-sentence-owner 35 src) :sent-num)))
    (should (eql 36 (plist-get (bcat-sentence-owner 36 src) :sent-num)))
    ;; the pair: bhāṣya ↔ bhāṣya of the Section, verse ↔ verse
    (should (eql 65 (plist-get (bcat-sentence--parallel-sentence 35 src) :sent-num)))
    (should (eql 35 (plist-get (bcat-sentence--parallel-sentence 65 tsrc) :sent-num)))
    (should (eql 64 (plist-get (bcat-sentence--parallel-sentence 36 src) :sent-num)))
    (should (eql 36 (plist-get (bcat-sentence--parallel-sentence 64 tsrc) :sent-num)))
    ;; a verse without bhāṣya: nothing beside it
    (should (equal '(62 64 65 66) (bcat-bhasya-pair-test--nums tsrc)))
    (should (plist-get (bcat-sentence--sentence 65 tsrc) :bhasya))
    ;; the source asks for the bhāṣya with the verse: as before 4.12.
    (bcat-commentary-test--bhasya-with-verse src)
    (should (equal '(34 35 36 37 38) (bcat-bhasya-pair-test--nums src)))
    (should (eql 36 (plist-get (bcat-sentence-owner 37 src) :sent-num)))
    (should-not (plist-get (bcat-sentence--parallel-sentence 35 src) :sent-num))
    (should-not (plist-get (bcat-sentence--sentence 65 tsrc) :bhasya))
    ;; … and no longer: the pair again
    (bcat-bhasya-pair-test--default src)
    (should (equal '(34 35 36 38) (bcat-bhasya-pair-test--nums src)))))

(ert-deftest bcat-bhasya-pair-file ()
  "The bhāṣya has a sentence file of its own, a bilingual one like the
verse's: C-c u A on any of its sentences (37) gives the file of sentence
35 with both Sanskrit segments (91, 94) and the Tibetan bhāṣya beside it
\(segment 143, the link to its file) — and no block „Bhāṣya“ below (it
is the bhāṣya).  The Tibetan file of the pair likewise.  The file of the
verse is as before, the bhāṣya below it."
  (bcat-commentary-test--with-msa
    (let* ((file (bcat-sentence-ensure-file 37 src))
           (own (tibetan-sentence--filepath 35 folder src))
           (partner (tibetan-sentence--filepath 65 tfolder tsrc)))
      (should (equal file own))
      (should (file-exists-p own))
      (let ((text (bcat-sentence-test--text-of own)))
        (should (string-match-p "atha pañcamaḥ ślokaḥ" text))
        (should (string-match-p "anena pañcamena" text))
        (should (string-match-p "^#\\+CAT_PARALLEL_SEGMENTS: 143$" text))
        (should (string-match-p (regexp-quote (format "#+CAT_PARALLEL: [[file:../../Tibetisch/analysis/%s]"
                                                      (file-name-nondirectory partner)))
                                text))
        (should (string-match-p (regexp-quote "lnga pa 'dis ni thams cad du song ba") text))
        (should-not (string-match-p "^\\*\\*\\* Bhāṣya$" text))
        (should-not (string-match-p "yathodabhājane" text)))
      ;; C-c u A on the first sentence of the bhāṣya: the same file, whole
      (delete-file own)
      (let ((text (bcat-sentence-test--create-n src 35)))
        (should (string-match-p "anena pañcamena" text)))
      ;; the Tibetan side
      (should (equal partner (bcat-sentence-ensure-file 65 tsrc)))
      (let ((text (bcat-sentence-test--text-of partner)))
        (should (string-match-p "^#\\+CAT_PARALLEL_SEGMENTS: 91, 94$" text))
        (should-not (string-match-p "^\\*\\*\\* Bhāṣya$" text)))
      ;; the verse: as before
      (let ((text (bcat-sentence-test--create-n src 36)))
        (should (string-match-p "^\\*\\*\\* Bhāṣya$" text))
        (should (string-match-p "^#\\+CAT_PARALLEL_SEGMENTS: 139, 140, 141, 142$" text))))))

;; ----------------------------------------------------------------------------
;; C-c u G: the verse and its bhāṣya, each a pair
;; ----------------------------------------------------------------------------

(ert-deftest bcat-bhasya-pair-fetch ()
  "One C-c u G on the verse fetches the verse pair, the bhāṣya pair and
the commentary: five requests.  The bhāṣya's Sanskrit request analyses
its two segments and asks for no hint on a bhāṣya (it is one); its
Tibetan request compares the two, as every Tibetan request of a pair.
Both files of the bhāṣya have their analysis, the difference stands in
the Tibetan one.  The verse's request is as before (the bhāṣya as
context), the commentary is fetched once, for the verse."
  (bcat-bhasya-pair-test--with-fetch
    (bcat-sentence-test--fetch-n src 36)
    (let ((verse (tibetan-sentence--filepath 36 folder src))
          (bhasya (tibetan-sentence--filepath 35 folder src))
          (tbhasya (tibetan-sentence--filepath 65 tfolder tsrc)))
      (should (equal (list (cons "bcat-analysis" verse) (cons "bcat-tibetan" verse)
                           (cons "bcat-analysis" bhasya) (cons "bcat-tibetan" bhasya))
                     (cl-remove-if (lambda (r) (string-prefix-p "bcat-commentary" (car r))) requests)))
      (should (= 1 (cl-count-if (lambda (r) (string-prefix-p "bcat-commentary" (car r))) requests)))
      (let* ((sent (reverse prompts))
             (verse-sa (nth 0 sent))
             (bhasya-sa (nth 2 sent))
             (bhasya-bo (nth 3 sent)))
        (should (string-match-p "\"bhasya_hint\"" (car verse-sa)))
        (should (string-match-p "Bhāṣya on this verse (context)" (cdr verse-sa)))
        (should-not (string-match-p "bhasya_hint" (car bhasya-sa)))
        (should-not (string-match-p "Bhāṣya on this verse" (cdr bhasya-sa)))
        (should (string-match-p "atha pañcamaḥ ślokaḥ" (cdr bhasya-sa)))
        (should (string-match-p "anena pañcamena" (cdr bhasya-sa)))
        (should (string-match-p "\"substantive_difference\"" (car bhasya-bo)))
        (should-not (string-match-p "bhasya_translation" (car bhasya-bo)))
        (should (string-match-p "lnga pa 'dis ni" (cdr bhasya-bo))))
      (let ((text (bcat-sentence-test--text-of bhasya)))
        (should (string-match-p "Now the fifth verse\\." text))
        (should (string-match-p "By this fifth one he proves with an example" text)))
      (let ((text (bcat-sentence-test--text-of tbhasya)))
        (should (string-match-p "With this fifth one" text))
        (should (string-match-p (regexp-quote "The Tibetan reads /sangs rgyas kyi sku/ for /buddhabimba/.") text))
        (should (string-match-p (regexp-quote "/dpes sgrub par byed/ renders /dṛṣṭāntena sādhayati/.") text)))
      ;; all there: a second C-c u G fetches nothing
      (setq requests '())
      (bcat-sentence-test--fetch-n src 36)
      (should-not requests))))

(ert-deftest bcat-bhasya-pair-fetch-from-any-sentence ()
  "C-c u G on a sentence of the bhāṣya — in the Sanskrit source (37) or
in the Tibetan one (65) — is C-c u G on its Section: the verse and the
bhāṣya, as on the verse."
  (dolist (at '((sanskrit . 37) (tibetan . 65)))
    (bcat-bhasya-pair-test--with-fetch
      (bcat-sentence-test--fetch-n (if (eq (car at) 'sanskrit) src tsrc) (cdr at))
      (let ((verse (tibetan-sentence--filepath 36 folder src))
            (bhasya (tibetan-sentence--filepath 35 folder src)))
        (should (equal (list verse bhasya)
                       (delete-dups
                        (mapcar #'cdr (cl-remove-if (lambda (r) (string-prefix-p "bcat-commentary" (car r)))
                                                    requests)))))))))

(ert-deftest bcat-bhasya-pair-references ()
  "The reference translations stand at the verse, verse and bhāṣya
marked („Verse:“, „Bhāṣya:“).  The request of the bhāṣya gets its part,
not the verse's."
  (bcat-bhasya-pair-test--with-fetch
    (with-temp-file (expand-file-name "Sanskrit/refs.org" dir)
      (insert "#+TITLE: Thurman\n\n** Sentence 36\n*** Thurman 2004\n"
              "Verse: Just as the reflection of the moon cannot be seen in a broken water pot.\n\n"
              "Bhāṣya: This fifth verse proves by an example that the buddha is not seen.\n"))
    (bcat-sentence-test--fetch-n src 36)
    (let ((bhasya-sa (cdr (nth 2 (reverse prompts)))))
      (should (string-match-p "This fifth verse proves by an example" bhasya-sa))
      (should-not (string-match-p "Just as the reflection of the moon" bhasya-sa))
      (should-not (string-match-p "Bhāṣya: This fifth" bhasya-sa)))))

(ert-deftest bcat-bhasya-pair-old-file ()
  "MSA IX has files of bhāṣya sentences from before the verse mode
\(14.10., old layout, never analysed): the references of the Section
materialized in them, the verse-only ones too, some under a name the
reference files have changed since („Padmakara 2018 (Vers)“ → „…
\(verse)“).  C-c u G builds such a file anew, as every file in the old
layout — what was typed into it stays (My Notes), and none of those
blocks counts as a reference added by hand: the request of the bhāṣya
gets the bhāṣya part of the verse's references and nothing else."
  (bcat-bhasya-pair-test--with-fetch
    (with-temp-file (expand-file-name "Sanskrit/refs.org" dir)
      (insert "#+TITLE: Refs\n\n** Sentence 36\n*** Thurman 2004\n"
              "Verse: Just as the reflection of the moon cannot be seen in a broken water pot.\n\n"
              "Bhāṣya: This fifth verse proves by an example that the buddha is not seen.\n"
              "*** Padmakara 2018 (verse)\nWhen a vessel is broken, the moon's reflection does not appear.\n"))
    (let ((old (tibetan-sentence--filepath 35 folder src)))
      (make-directory folder t)
      (with-temp-file old
        (insert "#+TITLE: Sentence 35 Analysis\n#+TIBETAN_LAYOUT: cascade\n#+SOURCE_LANG: sa\n"
                "#+SOURCE: [[file:../msa-cat.org::*Sentence 35][msa-cat.org / Sentence 35]]\n"
                "#+SEGMENTS: 91\n#+CREATED: 2026-10-14\n\n"
                "* Translation\n[Requesting translation...]\n\n"
                "* Provided Translations\n** DharmaMitra Translation\n[Awaiting DharmaMitra…]\n"
                "** Padmakara 2018 (Vers)\nWhen a vessel is broken, the moon's reflection does not appear.\n"
                "** Thurman 2004\nJust as the reflection of the moon cannot be seen in a broken water pot.\n\n"
                "* Working Translation\n\n* My Notes\nuddeśa: die Zählung der Verse beachten.\n\n* Footnotes\n"))
      (bcat-sentence-test--fetch-n src 36)
      (let ((bhasya-sa (cdr (nth 2 (reverse prompts))))
            (text (bcat-sentence-test--text-of old)))
        (should (string-match-p "This fifth verse proves by an example" bhasya-sa))
        (should-not (string-match-p "the moon's reflection does not appear" bhasya-sa))
        (should-not (string-match-p "Just as the reflection of the moon" bhasya-sa))
        (should (equal "bilingual" (bcat-sentence-file-p old)))
        (should (string-match-p "^#\\+CREATED: 2026-10-14$" text))
        (should (string-match-p "uddeśa: die Zählung der Verse beachten\\." text))
        (should (string-match-p "By this fifth one he proves with an example" text))
        (should-not (string-match-p "Padmakara" text))))))

;; ----------------------------------------------------------------------------
;; The dossier of the verse: its files, one export
;; ----------------------------------------------------------------------------

(ert-deftest bcat-bhasya-pair-dossier-files ()
  "The bhāṣya file belongs to the dossier of its verse: from the verse
file, from the bhāṣya file and from the Tibetan one of either the lead
is the Sanskrit verse file.  :bhasya is the Sanskrit bhāṣya file once it
is analysed — a file only laid out (C-c u A) has nothing to show yet:
the handout keeps what the verse file has."
  (bcat-bhasya-pair-test--with-fetch
    (let* ((verse (bcat-sentence-ensure-file 36 src))
           (bhasya (tibetan-sentence--filepath 35 folder src))
           (all (list verse bhasya
                      (tibetan-sentence--filepath 65 tfolder tsrc)
                      (tibetan-sentence--filepath 64 tfolder tsrc))))
      (should-not (plist-get (bcat-dossier-files verse) :bhasya))
      (bcat-sentence-ensure-file 35 src)
      (bcat-sentence-ensure-file 65 tsrc)
      (bcat-sentence-ensure-file 64 tsrc)
      (dolist (f all)
        (let ((files (bcat-dossier-files f)))
          (should (equal verse (plist-get files :lead)))
          (should (eql 36 (plist-get files :sent-num)))
          (should-not (plist-get files :bhasya))))
      (bcat-sentence-test--fetch-n src 36)
      (dolist (f all)
        (let ((files (bcat-dossier-files f)))
          (should (equal verse (plist-get files :lead)))
          (should (equal bhasya (plist-get files :bhasya))))))))

(ert-deftest bcat-bhasya-pair-one-export ()
  "Carsten 5.11.: „doppelten Upload weg“ — one C-c u G lands three times
\(verse, bhāṣya, commentary); the PDF of the verse comes once, when all
of it is there, and the bhāṣya has none of its own."
  (bcat-bhasya-pair-test--with-fetch
    (bcat-sentence-test--fetch-n src 36)
    (should (= 5 (length requests)))
    (should (equal (list (tibetan-sentence--filepath 36 folder src)) exports))))

(ert-deftest bcat-export-waits-for-the-verse-second-opinion ()
  "27.11.: the export of a file waits for the second opinion on it.
When the rest of the verse — its commentary, its bhāṣya — lands while
the opinion on the VERSE is still on its way, the verse's PDF is not set
yet either: it follows when the opinion is there, once.  (Before: set
at that landing and again after the opinion — two uploads.)  With the
bhāṣya as a sentence pair and without."
  (dolist (pair '(nil t))
    (bcat-commentary-test--with-msa
      (unless pair (bcat-commentary-test--bhasya-with-verse src))
      (let ((verse (tibetan-sentence--filepath 36 folder src))
            (exports '()))
        (bcat-sentence-test--with-stubs #'ignore
          ;; as `bcat-export-after-fetch': nothing for a file whose
          ;; second opinion is pending, else `bcat-dossier-export-files'
          (add-hook 'bcat-sentence-after-fetch-functions
                    (lambda (f)
                      (unless (bcat-second-opinion-pending-p f)
                        (setq exports (append exports (bcat-dossier-export-files f))))))
          (cl-letf (((symbol-function 'bcat-second-opinion-pending-p)
                     (lambda (f) (and f (equal (expand-file-name f) verse))))
                    ((symbol-function 'tibetan-discussion--submit)
                     (lambda (kind file _thunk land &optional _fail)
                       (funcall land file (bcat-bhasya-pair-test--answer kind file))
                       t)))
            (bcat-sentence-test--fetch-n src 36)
            (should-not exports)))
        ;; the opinion has landed: the export that waited follows
        (should (equal (list verse) (bcat-dossier-export-files verse)))))))

;; ----------------------------------------------------------------------------
;; The handout: the unit Bhāṣya from the pair
;; ----------------------------------------------------------------------------

(defun bcat-bhasya-pair-test--unit (text part title)
  "The unit TITLE of PART (a top heading) in the handout TEXT."
  (let ((part (bcat-handout-test--between text (format "^\\* %s$" (regexp-quote part)) "^\\* ")))
    (and part
         (bcat-handout-test--between part (format "^\\*\\* .*%s" (regexp-quote title)) "^\\*\\* "))))

(ert-deftest bcat-bhasya-pair-handout ()
  "The unit „Bhāṣya“ of the handout is read from the bhāṣya pair: Part 1
its Sanskrit with the translation of the Sanskrit, its Tibetan with the
translation of the Tibetan and where the two differ; Part 2 the Sanskrit
segments with their analysis, then the Tibetan ones with the differences
and how the Tibetan renders the Sanskrit — after the hint of the verse's
analysis, which stays."
  (bcat-bhasya-pair-test--with-fetch
    (bcat-sentence-test--fetch-n src 36)
    (let* ((text (plist-get (bcat-handout-text (tibetan-sentence--filepath 36 folder src)) :text))
           (reading (bcat-bhasya-pair-test--unit text "Reading" "Bhāṣya"))
           (analysis (bcat-bhasya-pair-test--unit text "Philological analysis" "Bhāṣya")))
      (should reading)
      (should (string-match-p "atha pañcamaḥ ślokaḥ" reading))
      (should (string-match-p (regexp-quote "Now the fifth verse. By this fifth one he proves it.") reading))
      (should (string-match-p (regexp-quote "With this fifth one it is proved.") reading))
      (should (string-match-p
               (regexp-quote "*Sanskrit and Tibetan differ:* The Tibetan reads /sku/ (body) where the Sanskrit has /bimba/ (image).")
               reading))
      (should analysis)
      (should (string-match-p "^\\*Hint:\\* The bhāṣya reads the broken pot" analysis))
      (should (string-match-p "^\\*\\*\\* Sanskrit$" analysis))
      (should (string-match-p "By this fifth one he proves with an example" analysis))
      (should (string-match-p "^\\*\\*\\* Tibetan$" analysis))
      (should (string-match-p (regexp-quote "The Tibetan reads /sangs rgyas kyi sku/ for /buddhabimba/.") analysis))
      (should (string-match-p (regexp-quote "*Tibetan rendering:* /dpes sgrub par byed/ renders") analysis))
      ;; the hint once, and the Sanskrit analysed before the Tibetan
      (should (< (string-match "^\\*Hint:\\*" analysis) (string-match "^\\*\\*\\* Sanskrit$" analysis)
                 (string-match "^\\*\\*\\* Tibetan$" analysis))))))

(ert-deftest bcat-bhasya-pair-handout-before-the-fetch ()
  "Until the bhāṣya pair is there the unit „Bhāṣya“ is what the verse
file has: the text with its translation and the hint."
  (bcat-commentary-test--with-msa
    (bcat-commentary-test--bhasya-with-verse src)
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-sentence-test--fetch-n src 36))
    (bcat-bhasya-pair-test--default src)
    (let* ((text (plist-get (bcat-handout-text (tibetan-sentence--filepath 36 folder src)) :text))
           (analysis (bcat-bhasya-pair-test--unit text "Philological analysis" "Bhāṣya")))
      (should (string-match-p "atha pañcamaḥ ślokaḥ"
                              (bcat-bhasya-pair-test--unit text "Reading" "Bhāṣya")))
      (should (string-match-p "^\\*Hint:\\* The bhāṣya reads the broken pot" analysis))
      (should-not (string-match-p "^\\*\\*\\* Sanskrit$" analysis)))))

(ert-deftest bcat-bhasya-pair-handout-with-a-rump ()
  "The same while the bhāṣya file is only laid out (C-c u A on a
sentence of the bhāṣya, or a fetch that failed): its empty analysis does
not take the place of what the verse file has."
  (bcat-commentary-test--with-msa
    (bcat-commentary-test--bhasya-with-verse src)
    (bcat-sentence-test--with-stubs
        (lambda (kind)
          (if (equal kind "bcat-analysis")
              (replace-regexp-in-string
               "\"bhasya_hint\": " "\"bhasya_translation\": \"Now the fifth verse: by this fifth one …\", \"bhasya_hint\": "
               bcat-commentary-test--verse-answer-sa t t)
            (bcat-commentary-test--answers kind)))
      (bcat-sentence-test--fetch-n src 36))
    (bcat-bhasya-pair-test--default src)
    (bcat-sentence-ensure-file 37 src)
    (bcat-sentence-ensure-file 65 tsrc)
    (should (file-exists-p (tibetan-sentence--filepath 35 folder src)))
    (let* ((text (plist-get (bcat-handout-text (tibetan-sentence--filepath 36 folder src)) :text))
           (reading (bcat-bhasya-pair-test--unit text "Reading" "Bhāṣya"))
           (analysis (bcat-bhasya-pair-test--unit text "Philological analysis" "Bhāṣya")))
      (should (string-match-p (regexp-quote "Now the fifth verse: by this fifth one …") reading))
      (should analysis)
      (should (string-match-p "^\\*Hint:\\* The bhāṣya reads the broken pot" analysis)))))

;; ----------------------------------------------------------------------------
;; The Tibetan source as a commentary: not beside the pair
;; ----------------------------------------------------------------------------

(defun bcat-bhasya-pair-test--name-bhasya (src)
  "Name the Tibetan source as a commentary of SRC, before Sthiramati."
  (let ((text (bcat-sentence-test--text-of src)))
    (with-temp-file src
      (insert (replace-regexp-in-string
               "^#\\+CAT_COMMENTARY: \\.\\./Sthiramati/savbh-cat\\.org\n"
               "#+CAT_COMMENTARY: ../Tibetisch/mdo-cat.org\n#+CAT_COMMENTARY: ../Sthiramati/savbh-cat.org\n"
               text t t)))))

(ert-deftest bcat-bhasya-pair-no-bhasya-commentary ()
  "Carsten 22.11.: the Tibetan source named as #+CAT_COMMENTARY gives the
Tibetan bhāṣya analysed as a commentary document.  As a sentence pair it
is analysed in its own files — C-c u G does not fetch the document too
\(the same text twice else); the commentator's is fetched as before."
  (bcat-bhasya-pair-test--with-fetch
    (bcat-bhasya-pair-test--name-bhasya src)
    (should (equal (list tsrc csrc) (bcat-commentary-sources src)))
    (bcat-sentence-test--fetch-n src 36)
    (should (= 5 (length requests)))
    (should (file-exists-p (expand-file-name "comm-IX.16-savbh.org" cfolder)))
    (should-not (file-exists-p (bcat-commentary-file "Section IX.16" tsrc)))))

(ert-deftest bcat-bhasya-pair-keeps-the-bhasya-document ()
  "A document of the Tibetan bhāṣya that is there (MSA IX.64, XI.15–20:
fetched while the bhāṣya was a commentary document) stays: nothing
deletes it, and it is the handout's bhāṣya
\(`bhasya-docs') until the pair is analysed — then the pair is."
  (bcat-bhasya-pair-test--with-fetch
    (bcat-bhasya-pair-test--name-bhasya src)
    (let ((doc (bcat-commentary-file "Section IX.16" tsrc))
          (verse (bcat-sentence-ensure-file 36 src)))
      (make-directory (file-name-directory doc) t)
      (bcat-commentary-ensure-file 65 tsrc)
      (should (file-exists-p doc))
      (should (equal (list doc) (alist-get 'bhasya-docs (bcat-dossier-context verse t))))
      (bcat-sentence-test--fetch-n src 36)
      (should (file-exists-p doc))
      (should-not (alist-get 'bhasya-docs (bcat-dossier-context verse t))))))

;; ----------------------------------------------------------------------------
;; The condensed of the verse: the bhāṣya speaks through its pair
;; ----------------------------------------------------------------------------

(defun bcat-bhasya-pair-test--all (regexp text)
  "What group 1 of REGEXP matches in TEXT, every time, in order."
  (let ((pos 0) (out '()))
    (while (string-match regexp text pos)
      (push (match-string 1 text) out)
      (setq pos (match-end 0)))
    (nreverse out)))

(defun bcat-bhasya-pair-test--parts (text)
  "The titles of the parts of the condensed TEXT, in their order."
  (bcat-bhasya-pair-test--all "^\\* \\(.*\\)$" text))

(ert-deftest bcat-bhasya-pair-condensed-takes-the-pair ()
  "5.12., MSA IX.64: the condensed of the verse had its part „Bhāṣya“
from the document of the Tibetan bhāṣya of 4.12. 09:38 — fetched while
the bhāṣya was a commentary document —, although the bhāṣya had been
analysed as a sentence pair at 12:07 and that pair is its analysis
everywhere else (fetch, dossier, handout).  The pair's own „Worum es
geht“ is the part „Bhāṣya“, right after the verse as in the dossier;
the document that is still in the folder no longer speaks for the
bhāṣya (the same text twice else, and the older reading).  While the
pair has no „Worum es geht“ the document's part stays as it was:
nothing that is there gets lost."
  (bcat-bhasya-pair-test--with-fetch
    (bcat-bhasya-pair-test--name-bhasya src)
    (let ((doc (bcat-commentary-file "Section IX.16" tsrc))
          (verse (tibetan-sentence--filepath 36 folder src))
          (pair (tibetan-sentence--filepath 35 folder src))
          (sthiramati (expand-file-name "comm-IX.16-savbh.org" cfolder)))
      (make-directory (file-name-directory doc) t)
      (bcat-commentary-ensure-file 65 tsrc)
      (bcat-sentence-test--fetch-n src 36)
      (bcat-sentence-test--put-overview verse "* Text" "*Erklärt wird:* der Vers.")
      (bcat-sentence-test--put-overview doc "* Text" "*Erklärt wird:* das alte Dokument.")
      (bcat-sentence-test--put-overview sthiramati "* Text" "*Erklärt wird:* Sthiramati.")
      ;; the pair says nothing yet: the document as before
      (let ((text (bcat-export--condensed-text verse)))
        (should (string-match-p "das alte Dokument" text))
        (should (= 3 (length (bcat-bhasya-pair-test--parts text)))))
      (bcat-sentence-test--put-overview pair "* Text" "*Erklärt wird:* das Satzpaar.")
      (let* ((text (bcat-export--condensed-text verse))
             (parts (bcat-bhasya-pair-test--parts text)))
        (should (string-match-p "das Satzpaar" text))
        (should-not (string-match-p "das alte Dokument" text))
        (should (equal '("Vers" "Bhāṣya") (seq-take parts 2)))
        (should (= 3 (length parts)))
        (should (string-prefix-p "Sthiramati" (nth 2 parts)))
        ;; each part its own jump target (the bar at the foot of the PDF)
        (should (= 3 (length (seq-uniq (bcat-bhasya-pair-test--all "^:CUSTOM_ID: \\(.*\\)$" text)))))
        ;; nothing deletes the document
        (should (file-exists-p doc))))))

(ert-deftest bcat-bhasya-pair-condensed-without-a-document ()
  "A verse whose bhāṣya never was a commentary document — the pair is the
default since 4.12. — has the part „Bhāṣya“ in its condensed all the
same: from the pair's „Worum es geht“.  The condensed read the
commentary documents only, so the bhāṣya would have been missing there."
  (bcat-bhasya-pair-test--with-fetch
    (let ((verse (tibetan-sentence--filepath 36 folder src))
          (pair (tibetan-sentence--filepath 35 folder src))
          (sthiramati (expand-file-name "comm-IX.16-savbh.org" cfolder)))
      (bcat-sentence-test--fetch-n src 36)
      (bcat-sentence-test--put-overview verse "* Text" "*Erklärt wird:* der Vers.")
      (bcat-sentence-test--put-overview pair "* Text" "*Erklärt wird:* das Satzpaar.")
      (bcat-sentence-test--put-overview sthiramati "* Text" "*Erklärt wird:* Sthiramati.")
      (let* ((text (bcat-export--condensed-text verse))
             (parts (bcat-bhasya-pair-test--parts text)))
        (should (equal '("Vers" "Bhāṣya") (seq-take parts 2)))
        (should (string-match-p "das Satzpaar" text))
        (should (= 3 (length parts)))))))

(provide 'bcat-bhasya-pair-test)
;;; bcat-bhasya-pair-test.el ends here
