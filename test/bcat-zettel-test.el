;;; bcat-zettel-test.el --- Tests for the concept notes and the zettels  -*- lexical-binding: t; -*-

;;; Commentary:
;; Carsten 5.11.2026: „concept Notes sollten doch eigentlich immer auch in
;; Zetteln repräsentiert werden“ — the terms of the concept notes link
;; to their zettels, and the passage goes into the zettel as a marked
;; Beleg (automatically: „ja, bitte“).  Index and zettels are fixtures
;; in a temp directory; the real Zettelkasten is never touched.

;;; Code:

(require 'ert)
(require 'cl-lib)

(let ((root (expand-file-name ".." (file-name-directory
                                    (or load-file-name buffer-file-name)))))
  (dolist (d '("persist" "core" "analysis" "philology" "data" "config" "doc-prep" "test"))
    (add-to-list 'load-path (expand-file-name d root))))

(require 'org)
(require 'bcat-zettel)
(require 'bcat-sentence-test)
(require 'bcat-commentary-test)

(defconst bcat-zettel-test--kala
  (concat ":PROPERTIES:\n:ID: 20261027T135714\n:SANSKRIT: kalā\n:END:\n"
          "#+title: kalā\n\n/kalā/ · Teil, Kraft\n\n"
          "* Konzept\nKraft.\n\n"
          "* Belegstellen in der Literatur\n"
          "- [cite:@Baeumer2008 p. 215] „kalā: die Energie …“\n"
          "- TĀ 1.78: /kalātattva…/ — von Hand\n\n"
          "* Abgrenzungen\n- kañcuka\n\n* Verweise\n"))

(defconst bcat-zettel-test--visarga
  (concat ":PROPERTIES:\n:ID: 20261016T140000\n:END:\n"
          "#+title: visarga\n\n* Konzept\nEmission.\n\n* Verweise\n# /term\n"))

(defmacro bcat-zettel-test--with-kasten (&rest body)
  "Run BODY with a fixture Zettelkasten (KASTEN, kalā, visarga, a stub
for niyantraṇa) and its index loaded."
  (declare (indent 0))
  `(let* ((kasten (make-temp-file "bcat-kasten-" t))
          (index (expand-file-name "index.json" kasten)))
     (unwind-protect
         (progn
           (with-temp-file (expand-file-name "20261027T135714--kala.org" kasten)
             (insert bcat-zettel-test--kala))
           (with-temp-file (expand-file-name "20261016T140000--visarga.org" kasten)
             (insert bcat-zettel-test--visarga))
           (with-temp-file (expand-file-name "20250101T000009--ullas.org" kasten)
             (insert "#+title: ullāsa\n#+description: Glossar-Rumpf ullāsa: nur Aliasse, nicht ausgearbeitet\n"))
           (with-temp-file (expand-file-name "20250522T150000--skandha.org" kasten)
             (insert "#+title: skandha\n#+description: Die fünf Gruppen, aus denen die Person besteht.\n"))
           (with-temp-file (expand-file-name "20261001T000000--niyantrana.org" kasten)
             (insert "#+title: niyantraṇa\n#+description: Lenkung, Zügelung; bei Jayaratha die Ordnung des Kommentars.\n"))
           (with-temp-file index
             (insert (json-encode
                      `((generated . "x") (zk_dir . ,kasten) (count . 3)
                        (entries . [((id . "20261027T135714") (file . "20261027T135714--kala.org")
                                     (title . "kalā") (kind . "concept") (stub . :json-false)
                                     (tags . ["type_concept" "tradition_saiva"])
                                     (keys . ["kala" "vimalakala"]))
                                    ((id . "20261016T140000") (file . "20261016T140000--visarga.org")
                                     (title . "visarga") (kind . "concept") (stub . :json-false)
                                     (tags . ["tradition_saiva"])
                                     (keys . ["visarga"]))
                                    ((id . "20250522T150000") (file . "20250522T150000--skandha.org")
                                     (title . "skandha") (kind . "concept") (stub . :json-false)
                                     (sanskrit . "skandha") (wylie . "phung po")
                                     (keys . ["skandha" "phungpo" "ཕུངཔོ"]))
                                    ((id . "20250101T000009") (file . "20250101T000009--ullas.org")
                                     (title . "ullāsa") (kind . "glossar") (stub . :json-false)
                                     (keys . ["ullaset"]))
                                    ((id . "20250822T092830") (file . "20250822T092830--jnana.org")
                                     (title . "jñāna") (kind . "concept") (stub . :json-false)
                                     (tags . ["type_concept" "domain_epistemology"])
                                     (keys . ["jnana"]))
                                    ((id . "20250101T000001") (file . "20250101T000001--kula.org")
                                     (title . "kula") (kind . "concept") (stub . :json-false)
                                     (tags . ["tradition_yogacara"])
                                     (keys . ["kula"]))
                                    ((id . "20261012T123039") (file . "20261012T123039--kula.org")
                                     (title . "kula") (kind . "concept") (stub . :json-false)
                                     (tags . ["tradition_saiva"])
                                     (keys . ["kula"]))
                                    ((id . "20250901T000001") (file . "20250901T000001--sunyata.org")
                                     (title . "śūnyatā") (kind . "concept") (stub . :json-false)
                                     (tags . ["tradition_madhyamaka"])
                                     (keys . ["sunyata"]))
                                    ((id . "20250901T000002") (file . "20250901T000002--prasanga.org")
                                     (title . "prasaṅga") (kind . "concept") (stub . :json-false)
                                     (tags . ["tradition_madhyamaka"])
                                     (keys . ["prasanga"]))
                                    ((id . "20250901T000003") (file . "20250901T000003--vyavahara.org")
                                     (title . "vyavahāra") (kind . "concept") (stub . :json-false)
                                     (tags . ["type_concept"])
                                     (keys . ["vyavahara"]))
                                    ((id . "20250901T000004") (file . "20250901T000004--vyavahara.org")
                                     (title . "vyavahāra") (kind . "concept") (stub . :json-false)
                                     (tags . ["tradition_madhyamaka"])
                                     (keys . ["vyavahara"]))
                                    ((id . "20261001T000000") (file . "20261001T000000--niyantrana.org")
                                     (title . "niyantraṇa") (kind . "concept") (stub . :json-false)
                                     (sanskrit . "niyantraṇa") (english . "restraint, control")
                                     (keys . ["niyantrana"]))])))))
           (let ((tibetan-zettel-highlight-index-file index)
                 (tibetan-zettel-highlight--index nil)
                 (tibetan-zettel-highlight--entries nil)
                 (tibetan-zettel-highlight--index-mtime nil)
                 (tibetan-zettel-highlight--zk-dir nil)
                 (bcat-zettel-link-concepts t)
                 (bcat-zettel-in-prompt t))
             ,@body))
       (delete-directory kasten t))))

(defun bcat-zettel-test--read (file)
  (with-temp-buffer (insert-file-contents file) (buffer-string)))

(ert-deftest bcat-zettel-link ()
  "A term of a concept note (in bold) with a zettel links to it —
denote:ID, the Kasten's own links, RET leads to the Research instance;
case and diacritics do not matter; a term without zettel stays as it
is; linking again changes nothing."
  (bcat-zettel-test--with-kasten
    (let* ((text "*kalā* — power; ideation (*vimarśa*); *Visarga* the emission.")
           (linked (bcat-zettel-link text)))
      (should (equal (concat "*[[denote:20261027T135714][kalā]]* — power; ideation (*vimarśa*); "
                             "*[[denote:20261016T140000][Visarga]]* the emission.")
                     linked))
      (should (equal linked (bcat-zettel-link linked)))
      (should (equal '("20261027T135714" "20261016T140000") (bcat-zettel-ids linked))))))

(ert-deftest bcat-zettel-link-tradition ()
  "Homonyms (Carsten 5.11.: „beides, bitte“): the tradition most of a
sentence's linked terms share decides — TĀ 1.1 linked jñāna to the
zettel of Kramer's glossary (epistemology), the only one of that name;
in a Śaiva sentence a term without a Śaiva zettel stays unlinked, of
two zettels the Śaiva one.  Without such a majority: as before (the
first that is no stub)."
  (bcat-zettel-test--with-kasten
    (let* ((ctx '((segments . (((num . 1) (concepts . "*kalā* — power; the five: *jñāna* …"))
                               ((num . 2) (concepts . "*visarga* — emission; *kula* — body."))))))
           (linked (bcat-zettel-link-context ctx))
           (c1 (alist-get 'concepts (car (alist-get 'segments linked))))
           (c2 (alist-get 'concepts (cadr (alist-get 'segments linked)))))
      (should (string-match-p (regexp-quote "*[[denote:20261027T135714][kalā]]*") c1))
      (should (string-match-p (regexp-quote "the five: *jñāna* …") c1))
      (should (string-match-p (regexp-quote "*[[denote:20261012T123039][kula]]*") c2)))
    (let* ((ctx '((segments . (((num . 1) (concepts . "*jñāna* — knowledge; *kula* — family."))))))
           (c (alist-get 'concepts (car (alist-get 'segments (bcat-zettel-link-context ctx))))))
      (should (string-match-p (regexp-quote "*[[denote:20250822T092830][jñāna]]*") c))
      (should (string-match-p (regexp-quote "*[[denote:20250101T000001][kula]]*") c)))))

(ert-deftest bcat-zettel-link-tradition-of-the-text ()
  "The tradition comes from the concept notes of every sentence of the
text, not of one sentence alone (5.11.: a Viveka sentence with only
*bhava* had no majority and went to the Buddhist zettel)."
  (bcat-zettel-test--with-kasten
    (let* ((dir (make-temp-file "bcat-text-" t))
           (src (expand-file-name "tantraloka-1.org" dir)))
      (unwind-protect
          (progn
            (make-directory (expand-file-name "analysis" dir))
            (with-temp-file (expand-file-name "analysis/sent-001-tantralo.org" dir)
              (insert "* Sentence\n** Concepts\n⟦1⟧ *kalā* — power; *visarga* — emission.\n\n** Translations compared\n"))
            (let* ((ctx '((segments . (((num . 5) (concepts . "*kula* — body."))))))
                   (c (alist-get 'concepts (car (alist-get 'segments (bcat-zettel-link-context ctx src))))))
              (should (string-match-p (regexp-quote "*[[denote:20261012T123039][kula]]*") c))))
        (delete-directory dir t)))))

(ert-deftest bcat-zettel-label ()
  "The place of a Beleg: the verse, else the work (its title up to the
first comma or bracket) and the sentence — „Satz 1003“ alone is in the
Abhidharmasamuccaya and in the Tantrāloka."
  (should (equal "SDA 9" (bcat-zettel--label '(:verse "SDA 9" :work "bDen" :sent-num 9))))
  (should (equal "Tantrāloka Satz 1003"
                 (bcat-zettel--label '(:work "Tantrāloka, Kapitel 1 (vijñānabhid)" :sent-num 1003))))
  (should (equal "Abhidharmasamuccaya Satz 2"
                 (bcat-zettel--label '(:work "Abhidharmasamuccaya" :sent-num 2)))))

(ert-deftest bcat-zettel-link-without-index ()
  "No index (or linking switched off): the notes stay as they are."
  (let ((tibetan-zettel-highlight-index-file "/nonexistent/bcat-zettel-index.json")
        (tibetan-zettel-highlight--index nil)
        (bcat-zettel-link-concepts t))
    (should (equal "*kalā* — power." (bcat-zettel-link "*kalā* — power."))))
  (bcat-zettel-test--with-kasten
    (let ((bcat-zettel-link-concepts nil))
      (should (equal "*kalā* — power." (bcat-zettel-link "*kalā* — power."))))))

(ert-deftest bcat-zettel-fetch-links-concepts ()
  "C-c u G: the concept notes land linked in the sentence file; the PDF
shows the term without the link (the reMarkable cannot open the Kasten)."
  (bcat-zettel-test--with-kasten
    (bcat-sentence-test--with-sa-source
      (bcat-sentence-test--create-n src 1007)
      (bcat-sentence-test--with-stubs (bcat-sentence-test--sa-answer)
        (bcat-sentence-test--fetch-n src 1007))
      (let ((file (tibetan-sentence--filepath 1007 folder src)))
        (should (string-match-p (regexp-quote "⟦685⟧ *[[denote:20261001T000000][niyantraṇa]]*")
                                (bcat-sentence-test--text-of file)))
        (with-temp-buffer
          (insert "⟦685⟧ *[[denote:20261001T000000][niyantraṇa]]* — control.\n")
          (bcat-export--plain-zettel-links)
          (should (equal "⟦685⟧ *niyantraṇa* — control.\n" (buffer-string))))))))

(defun bcat-zettel-test--sentence (dir)
  "A sentence file in DIR as the write-back reads it: TĀ 1.1 ⟦1⟧ with
kalā and visarga in its concept notes and the overview of its words."
  (let ((file (expand-file-name "sent-001-tantralo.org" dir)))
    (with-temp-file file (insert "* Text\n"))
    file))

(defconst bcat-zettel-test--context
  '((segments . (((num . 1)
                  (gloss-table . "| vimalā-kalā-āśrayā        | jananī |\n| whose ground is pure kalā | mother |\n| adj. f. nom. sg.          | f. nom. sg. |")
                  (concepts . "*[[denote:20261027T135714][kalā]]* — power. *[[denote:20261016T140000][visarga]]* — emission."))
                 ((num . 2)
                  (gloss-table . "| tad-ubhaya-visarga-mayam |\n| consisting of the emission of both |\n| adj. |")
                  (concepts . "*[[denote:20261016T140000][Visarga]]* — the emission.")))))
  "The fields of the fixture sentence the write-back reads.")

(ert-deftest bcat-zettel-belege ()
  "The passage goes into each linked zettel as a marked Beleg (Carsten
5.11.: automatically, „ja, bitte“): under * Belegstellen …, after the
last one — the place (verse or Satz N, ⟦N⟧), the word of the passage
and what it means there, (CAT: link to the sentence file) — only where
the term stands in the text of the segment.  No such section: one
before * Verweise.  Again: nothing doubled; a changed
passage replaces its line; a Beleg of the same verse by hand wins."
  (bcat-zettel-test--with-kasten
    (let* ((dir (make-temp-file "bcat-sent-" t))
           (file (bcat-zettel-test--sentence dir))
           (kala (expand-file-name "20261027T135714--kala.org" kasten))
           (visarga (expand-file-name "20261016T140000--visarga.org" kasten))
           (link (format "(CAT: [[file:%s::*Concepts][Satz 1]])" (abbreviate-file-name file))))
      (unwind-protect
          (progn
            (bcat-zettel-write-belege file bcat-zettel-test--context "TĀ 1.1" "Satz 1")
            (should (string-match-p
                     (regexp-quote (concat "- TĀ 1.78: /kalātattva…/ — von Hand\n"
                                           "- TĀ 1.1 ⟦1⟧: /vimalā-kalā-āśrayā/ — whose ground is pure kalā "
                                           link "\n\n* Abgrenzungen"))
                     (bcat-zettel-test--read kala)))
            ;; ⟦1⟧ only names visarga in its note — not in its text: no
            ;; Beleg (5.11., TĀ 1.1: prakāśa, cit, icchā … got lines
            ;; without a word, jñāna even in the wrong zettel).
            (should (string-match-p
                     (regexp-quote (concat "* Belegstellen in der Literatur\n"
                                           "- TĀ 1.1 ⟦2⟧: /tad-ubhaya-visarga-mayam/ — consisting of the emission of both "
                                           link "\n\n* Verweise"))
                     (bcat-zettel-test--read visarga)))
            (should-not (string-match-p "⟦1⟧" (bcat-zettel-test--read visarga)))
            ;; Again: nothing doubled.
            (let ((before (bcat-zettel-test--read kala)))
              (bcat-zettel-write-belege file bcat-zettel-test--context "TĀ 1.1" "Satz 1")
              (should (equal before (bcat-zettel-test--read kala))))
            ;; Another label for the same place and file: replaced, not added.
            (bcat-zettel-write-belege file bcat-zettel-test--context "Tantrāloka Satz 1" "Satz 1")
            (let ((text (bcat-zettel-test--read kala)))
              (should (string-match-p "^- Tantrāloka Satz 1 ⟦1⟧: " text))
              (should-not (string-match-p "^- TĀ 1\\.1 ⟦1⟧" text)))
            (bcat-zettel-write-belege file bcat-zettel-test--context "TĀ 1.1" "Satz 1")
            ;; A changed passage replaces its line.
            (bcat-zettel-write-belege
             file `((segments . (((num . 1)
                                  (gloss-table . "| vimalā-kalā-āśrayā |\n| grounded in pure ideation |")
                                  (concepts . "*[[denote:20261027T135714][kalā]]* — power.")))))
             "TĀ 1.1" "Satz 1")
            (let ((text (bcat-zettel-test--read kala)))
              (should (string-match-p "grounded in pure ideation" text))
              (should-not (string-match-p "whose ground is pure kalā" text)))
            ;; A Beleg of the same verse by hand: no line of the tool.
            (with-temp-file kala
              (insert (replace-regexp-in-string "^- TĀ 1\\.1 ⟦1⟧.*\n" "- TĀ 1.1: von Hand\n"
                                                (bcat-zettel-test--read kala))))
            (bcat-zettel-write-belege file bcat-zettel-test--context "TĀ 1.1" "Satz 1")
            (should-not (string-match-p "(CAT:" (bcat-zettel-test--read kala))))
        (delete-directory dir t)))))

(ert-deftest bcat-zettel-passage ()
  "The word of the passage and what it means there: the term in the word
\(Sanskrit: the first row; Tibetan: the Uchen or the transcription
under it), not in a gloss."
  (bcat-zettel-test--with-kasten
    (should (equal '("vimalā-kalā-āśrayā" . "whose ground is pure kalā")
                   (bcat-zettel--passage "| jananī | vimalā-kalā-āśrayā |\n| mother | whose ground is pure kalā |" "kalā")))
    (should-not (bcat-zettel--passage "| jananī |\n| mother of the visarga |" "visarga"))
    ;; The overview of a segment in several tables (TĀ 1.1 ⟦2⟧: anuttara
    ;; in the second one) — each table on its own, not as one column.
    (should (equal '("anuttarā-amṛta-kulam" . "embodying the nectar of the Absolute")
                   (bcat-zettel--passage
                    (concat "| tad-ubhaya-mayam | hṛdayam |\n| consisting of both | heart |\n| adj. | n. |\n\n"
                            "| anuttarā-amṛta-kulam | mama |\n| embodying the nectar of the Absolute | my |\n| adj. | pron. |")
                    "Anuttara")))
    (should (equal '("'dus ma byas" . "uncompounded")
                   (bcat-zettel--passage "| འདུས་མ་བྱས |\n| [[steinert:'dus ma byas]['dus ma byas]] |\n| uncompounded |"
                                         "'dus ma byas")))))

(ert-deftest bcat-zettel-belege-after-fetch ()
  "C-c u G ends with the Belege (when `bcat-zettel-belege-auto'); never
for a fixture under the temp directory — an ERT run in a live Emacs
must not write into the Kasten."
  (let ((calls '()))
    (cl-letf (((symbol-function 'bcat-zettel-belege-file) (lambda (f) (push f calls))))
      (let ((bcat-zettel-belege-auto t))
        (bcat-zettel-after-fetch (expand-file-name "x/sent-001-tantralo.org" temporary-file-directory))
        (should-not calls)
        (cl-letf (((symbol-function 'tibetan-discussion-paper--temp-source-p) #'ignore))
          (bcat-zettel-after-fetch "/k/sent-001-tantralo.org"))
        (should (equal '("/k/sent-001-tantralo.org") calls)))
      (setq calls nil)
      (let ((bcat-zettel-belege-auto nil))
        (cl-letf (((symbol-function 'tibetan-discussion-paper--temp-source-p) #'ignore))
          (bcat-zettel-after-fetch "/k/sent-001-tantralo.org")))
      (should-not calls))))

(ert-deftest bcat-zettel-prompt-block ()
  "Mitgeben (Carsten 5.11.: „beides, bitte“): the zettels of terms that
stand in the sentence go to Claude with their short description — the
concept note says what the term means HERE, the general sense is the
zettel's.  Nothing when no term of the sentence has a zettel."
  (bcat-zettel-test--with-kasten
    (let ((block (bcat-zettel-prompt-block '("atra madvāgaśaktāpi yanniyantraṇamullaset /") nil)))
      (should (string-match-p "Zettelkasten" block))
      (should (string-match-p "niyantraṇa (Skt\\. niyantraṇa; restraint, control): Lenkung, Zügelung" block))
      (should (string-match-p "what the term means in THIS passage" block))
      ;; A glossary rump („nicht ausgearbeitet“) tells Claude nothing (5.11.).
      (should-not (string-match-p "ullāsa" block)))
    (should-not (bcat-zettel-prompt-block '("tad ubhayam") nil))))

(ert-deftest bcat-zettel-fetch-sends-zettels ()
  "C-c u G sends the block with the sentence (in the user prompt)."
  (bcat-zettel-test--with-kasten
    (let ((bcat-zettel-in-prompt t))
      (bcat-sentence-test--with-sa-source
        (bcat-sentence-test--create-n src 1007)
        (bcat-sentence-test--with-stubs (bcat-sentence-test--sa-answer)
          (bcat-sentence-test--fetch-n src 1007)
          (should (string-match-p "niyantraṇa (Skt\\. niyantraṇa" (cdr (car (last prompts))))))))))

(ert-deftest bcat-zettel-pair-sends-zettels ()
  "A bilingual pair: the Tibetan request (Claude writes the Tibetan
concept notes too) gets the zettels of the terms in the Tibetan
segments — Uchen matched against the Tibetan keys of the index."
  (bcat-zettel-test--with-kasten
    (bcat-sentence-test--with-pair
      (bcat-sentence-test--create-n src 3)
      (bcat-sentence-test--with-stubs #'bcat-sentence-test--pair-answers
        (bcat-sentence-test--fetch-n src 3)
        (let ((tib (nth (cl-position "bcat-tibetan" kinds :test #'equal) prompts)))
          (should tib)
          (should (string-match-p "- skandha (Skt\\. skandha; Tib\\. phung po): Die fünf Gruppen" (cdr tib))))))))

;; ----------------------------------------------------------------------------
;; 5.12.2026: the term in italics, and the commentary documents
;; ----------------------------------------------------------------------------

(ert-deftest bcat-zettel-link-italic-head ()
  "Carsten 5.12.2026 („Ja, reparieren“): of the 21 key concepts of MSA
IX.64 eight had a zettel and no link.  The fetch is asked for the term
in *bold*; an answer sometimes writes it in italics („/darśana/: …“),
a commentary document nearly always („/phung po/ (skandha): …“).  The
term in italics a concept begins with — at the start, at the start of a
line or after the end of a sentence, before its colon: the head by
which the handout cuts its key concepts — links like one in bold:
/[[denote:ID][term]]/.  A word in italics inside a note is a quotation
and stays as it is; a term without zettel stays; linking again changes
nothing."
  (bcat-zettel-test--with-kasten
    (let* ((text (concat "/phung po/ (skandha): the five aggregates; /kalā/ is quoted here. "
                         "/Visarga/: the emission.\n/vimarśa/: ideation."))
           (linked (bcat-zettel-link text)))
      (should (equal (concat "/[[denote:20250522T150000][phung po]]/ (skandha): the five aggregates; "
                             "/kalā/ is quoted here. /[[denote:20261016T140000][Visarga]]/: the emission.\n"
                             "/vimarśa/: ideation.")
                     linked))
      (should (equal linked (bcat-zettel-link linked)))
      (should (equal '("20250522T150000" "20261016T140000") (bcat-zettel-ids linked))))
    ;; No head: in parentheses, or before a colon in the middle of a sentence.
    (should (equal "The showing (/kalā/) of birth." (bcat-zettel-link "The showing (/kalā/) of birth.")))
    (should (equal "What he calls /kalā/: a power." (bcat-zettel-link "What he calls /kalā/: a power.")))))

(ert-deftest bcat-zettel-link-italic-head-anew ()
  "The tool's link at a head in italics is decided anew like one in bold
\(another tradition: the other zettel; no zettel any more: the bare
term) — a link in italics inside a note is not the tool's and stays."
  (bcat-zettel-test--with-kasten
    (should (equal "/[[denote:20261012T123039][kula]]/: body."
                   (bcat-zettel-link "/[[denote:20250101T000001][kula]]/: body." "tradition_saiva")))
    (should (equal "/vimarśa/: ideation."
                   (bcat-zettel-link "/[[denote:20250101T000001][vimarśa]]/: ideation.")))
    (should (equal "/[[denote:20261027T135714][kalā]]/: power, as /[[denote:20250822T092830][jñāna]]/ there."
                   (bcat-zettel-link "/kalā/: power, as /[[denote:20250822T092830][jñāna]]/ there.")))))

(ert-deftest bcat-zettel-link-tradition-italic-heads ()
  "The terms in italics the concepts begin with count for the tradition
like those in bold — those of the sentence, and those of every sentence
file of the text (there after the mark ⟦N⟧)."
  (bcat-zettel-test--with-kasten
    (let* ((ctx '((segments . (((num . 1) (concepts . "/kalā/: power."))
                               ((num . 2) (concepts . "/visarga/: emission. /kula/: body."))))))
           (c2 (alist-get 'concepts (cadr (alist-get 'segments (bcat-zettel-link-context ctx))))))
      (should (equal "/[[denote:20261016T140000][visarga]]/: emission. /[[denote:20261012T123039][kula]]/: body."
                     c2)))
    (let* ((dir (make-temp-file "bcat-text-" t))
           (src (expand-file-name "tantraloka-1.org" dir)))
      (unwind-protect
          (progn
            (make-directory (expand-file-name "analysis" dir))
            (with-temp-file (expand-file-name "analysis/sent-001-tantralo.org" dir)
              (insert "* Sentence\n** Concepts\n⟦1⟧ /kalā/: power.\n\n⟦2⟧ /visarga/ (emission): the flow.\n\n"
                      "** Translations compared\n"))
            (let* ((ctx '((segments . (((num . 5) (concepts . "/kula/: body."))))))
                   (c (alist-get 'concepts (car (alist-get 'segments (bcat-zettel-link-context ctx src))))))
              (should (equal "/[[denote:20261012T123039][kula]]/: body." c))))
        (delete-directory dir t)))))

(ert-deftest bcat-zettel-link-commentary-document ()
  "5.12.2026: not one of the seventeen commentary documents of the
course folders had a link, the terms in bold neither — their segments
stand under the sentences of the document, and only the segments of a
sentence file were linked.  The concepts of a commentary document link
like those of a sentence file, the tradition from the terms of all its
sentences; what else the document carries stays as it is."
  (bcat-zettel-test--with-kasten
    (let* ((ctx '((title . "Sthiramati zu MSA IX.16")
                  (sentences . (((num . 806)
                                 (grammar . "one clause")
                                 (segments . (((num . 1893) (concepts . "*kalā*: power."))
                                              ((num . 1894) (concepts . "/visarga/ (emission): the flow.")))))
                                ((num . 807)
                                 (segments . (((num . 1895) (concepts . "/kula/: body."))
                                              ((num . 1896) (concepts . "")))))))))
           (linked (bcat-zettel-link-context ctx))
           (sentences (alist-get 'sentences linked)))
      (should (equal '("*[[denote:20261027T135714][kalā]]*: power."
                       "/[[denote:20261016T140000][visarga]]/ (emission): the flow."
                       "/[[denote:20261012T123039][kula]]/: body."
                       "")
                     (cl-loop for s in sentences
                              append (mapcar (lambda (g) (alist-get 'concepts g)) (alist-get 'segments s)))))
      (should (equal '(806 807) (mapcar (lambda (s) (alist-get 'num s)) sentences)))
      (should (equal '(1893 1894 1895 1896)
                     (cl-loop for s in sentences
                              append (mapcar (lambda (g) (alist-get 'num g)) (alist-get 'segments s)))))
      (should (equal "one clause" (alist-get 'grammar (car sentences))))
      (should (equal "Sthiramati zu MSA IX.16" (alist-get 'title linked))))))

(ert-deftest bcat-zettel-link-document ()
  "A commentary document is set anew from its text (C-c u L,
`bcat-commentary-relayout-file'), not from fields: its concepts link
there too — the paragraphs „*Concepts:* …“ under * Philology, as the
fetch links them (the tradition from all of them).  What stands
elsewhere — the user's sections, a note of a segment — stays word for
word; linking again changes nothing."
  (bcat-zettel-test--with-kasten
    (let* ((before (concat "#+TITLE: Sthiramati zu MSA IX.16\n\n* Text\n*Concepts:* /kalā/: not a segment's.\n\n"
                           "* Philology\n** Sentence 806\n*** Segment 1893\n| a |\n\n"
                           "*Note:* /kalā/: a note.\n\n"))
           (after (concat "*Lemma:* —\n\n* Worum es geht\nWhat it is about.\n\n"
                          "* My Notes\n*Concepts:* /kalā/: mine.\n"))
           (text (concat before
                         "*Concepts:* /kalā/ (power): the first line.\nIts second line; /visarga/: emission.\n\n"
                         "*Lemma:* —\n\n*** Segment 1894\n*Concepts:* *kula*: body.\n\n"
                         after))
           (linked (bcat-zettel-link-document text)))
      (should (equal (concat before
                             "*Concepts:* /[[denote:20261027T135714][kalā]]/ (power): the first line.\n"
                             "Its second line; /[[denote:20261016T140000][visarga]]/: emission.\n\n"
                             "*Lemma:* —\n\n*** Segment 1894\n*Concepts:* *[[denote:20261012T123039][kula]]*: body.\n\n"
                             after)
                     linked))
      (should (equal linked (bcat-zettel-link-document linked))))
    (let ((bcat-zettel-link-concepts nil))
      (should (equal "* Philology\n*Concepts:* /kalā/: power.\n"
                     (bcat-zettel-link-document "* Philology\n*Concepts:* /kalā/: power.\n"))))))

(defun bcat-zettel-test--commentary-answers (kind)
  "The answers of `bcat-commentary-test--answers', Sthiramati's with
concepts at two segments: one in italics, one in bold."
  (let ((answer (bcat-commentary-test--answers kind)))
    (if (not (string-prefix-p "bcat-commentary" kind))
        answer
      (dolist (pair '(("{\"num\": 627, " . "/phung po/ (skandha): the aggregates.")
                      ("{\"num\": 628, " . "*visarga*: the emission."))
                    answer)
        (let* ((beg (string-match (regexp-quote (car pair)) answer))
               (at (string-match (regexp-quote "\"concepts\": \"\"") answer beg)))
          (setq answer (concat (substring answer 0 at)
                               (format "\"concepts\": %S" (cdr pair))
                               (substring answer (match-end 0)))))))))

(ert-deftest bcat-zettel-fetch-links-commentary-concepts ()
  "C-c u G on a verse with a commentary: the concepts land linked in the
commentary document as in the sentence file.  C-c u L links those of a
document written before (5.12.2026: every one in the course folders) —
without a request, the document as the fetch would have written it;
again, it stays as it is.  No Beleg goes from a commentary document
into a zettel — as before; whether one should is Carsten's decision
\(5.12.2026, asked)."
  (bcat-zettel-test--with-kasten
    (bcat-commentary-test--with-msa
      (bcat-commentary-test--bhasya-with-verse src)
      (bcat-sentence-test--with-stubs #'bcat-zettel-test--commentary-answers
        (bcat-sentence-test--fetch-n src 36))
      (let* ((doc (expand-file-name "comm-IX.16-savbh.org" cfolder))
             (text (bcat-sentence-test--text-of doc))
             (skandha (bcat-zettel-test--read (expand-file-name "20250522T150000--skandha.org" kasten)))
             (visarga (bcat-zettel-test--read (expand-file-name "20261016T140000--visarga.org" kasten))))
        (should (string-match-p (regexp-quote "*Concepts:* /[[denote:20250522T150000][phung po]]/ (skandha): the aggregates.")
                                text))
        (should (string-match-p (regexp-quote "*Concepts:* *[[denote:20261016T140000][visarga]]*: the emission.")
                                text))
        ;; a document from before: no links
        (bcat-sentence--write doc (replace-regexp-in-string "\\[\\[denote:[^]\n]+\\]\\[\\([^]\n]+\\)\\]\\]" "\\1" text t))
        (should-not (string-match-p "denote:" (bcat-sentence-test--text-of doc)))
        (cl-letf (((symbol-function 'tibetan-discussion--submit) (lambda (&rest _) (error "a request"))))
          (should (equal doc (bcat-relayout-file doc)))
          (should (equal text (bcat-sentence-test--text-of doc)))
          (should (equal doc (bcat-relayout-file doc)))
          (should (equal text (bcat-sentence-test--text-of doc))))
        (should-not (bcat-zettel-belege-file doc))
        (should (equal skandha (bcat-zettel-test--read (expand-file-name "20250522T150000--skandha.org" kasten))))
        (should (equal visarga (bcat-zettel-test--read (expand-file-name "20261016T140000--visarga.org" kasten))))))))

;; ----------------------------------------------------------------------------
;; 5.12.2026: the equivalent in parentheses
;; ----------------------------------------------------------------------------

(ert-deftest bcat-zettel-link-head-by-equivalent ()
  "Carsten 5.12.2026 („Ja, einbauen“): the eighth of the key concepts of
MSA IX.64 that had a zettel and no link —
„/rdzogs par longs spyod pa'i sku/ (sāṃbhogikakāya): …“ — has it under
the name in the parentheses; in the course folders 33 heads stand so
\(MSA 23, Tibetisch V 6, AS 4).  A term at the head of a concept that
has no zettel of its own links to the zettel of its equivalent in
parentheses — the first that has one; what counts as an equivalent is
what the key concepts of the handout are merged by
\(`bcat-zettel-concept-equivalents': no gloss in quotation marks, no
remark).  The link stands at the term, in its emphasis, the parentheses
as they are; a term with a zettel of its own keeps it; a term in the
middle of a note links by its own name only."
  (bcat-zettel-test--with-kasten
    (let* ((text (concat "/'byin pa/ (visarga): the emission. *cha* (Skt. aṃśa / kalā): a part.\n"
                         "/kalā/ (visarga): its own. /'byin pa/ ('visarga'): a gloss. "
                         "/'byin pa/ (as in /visarga/): a remark."))
           (linked (bcat-zettel-link text)))
      (should (equal (concat "/[[denote:20261016T140000]['byin pa]]/ (visarga): the emission. "
                             "*[[denote:20261027T135714][cha]]* (Skt. aṃśa / kalā): a part.\n"
                             "/[[denote:20261027T135714][kalā]]/ (visarga): its own. "
                             "/'byin pa/ ('visarga'): a gloss. "
                             "/'byin pa/ (as in /visarga/): a remark.")
                     linked))
      (should (equal linked (bcat-zettel-link linked)))
      (should (equal '("20261016T140000" "20261027T135714") (bcat-zettel-ids linked))))
    ;; No head: the term stands in the note.
    (should (equal "He calls it /'byin pa/ (visarga): the flow."
                   (bcat-zettel-link "He calls it /'byin pa/ (visarga): the flow.")))
    (should (equal "The flow. Then *'byin pa* (visarga) sets in."
                   (bcat-zettel-link "The flow. Then *'byin pa* (visarga) sets in.")))
    ;; Of two zettels of the equivalent the tradition's, as for a term.
    (should (equal "/[[denote:20250101T000001][rigs]]/ (kula): family."
                   (bcat-zettel-link "/rigs/ (kula): family.")))
    (should (equal "*[[denote:20261012T123039][rigs]]* (kula): family."
                   (bcat-zettel-link "*rigs* (kula): family." "tradition_saiva")))))

(ert-deftest bcat-zettel-concept-head-of-several-terms ()
  "6.12.2026 (condensed of MSA IX.65; eight heads in the course folders):
the head of a concept may name several terms — „/gnas/ or /rten/
\(āśraya): …“, „/rten/ and /gnas/: …“, „*atīta*, *pratyutpanna*,
*anāgata* (past, present, future): …“, „*bheda* / *abheda*: …“.  The
whole of it is the head (the note begins after its colon); a start names
the first term, what stands in parentheses, the further terms, and
whether they are a group — anything but names of one concept, which
„or“ joins.  Each term links by its own name; the equivalent in
parentheses serves the names of one concept, not the members of a group."
  (let* ((text "/gnas/ or /rten/ (āśraya): basis.")
         (start (car (bcat-zettel-concept-starts text))))
    (should (equal "/gnas/ or /rten/ (āśraya):" (and start (substring text (nth 0 start) (nth 1 start)))))
    (should (equal '("/gnas/" "āśraya" ("/rten/") nil) (nthcdr 2 start))))
  (should (equal '("/rten/" nil ("/gnas/") t)
                 (nthcdr 2 (car (bcat-zettel-concept-starts "/rten/ and /gnas/: support and abode.")))))
  (should (equal '("*atīta*" "past, present, future" ("*pratyutpanna*" "*anāgata*") t)
                 (nthcdr 2 (car (bcat-zettel-concept-starts
                                 "*atīta*, *pratyutpanna*, *anāgata* (past, present, future): the three times.")))))
  (should (equal '("*bheda*" nil ("*abheda*") t)
                 (nthcdr 2 (car (bcat-zettel-concept-starts "*bheda* / *abheda*: difference and non-difference.")))))
  (should (equal '("*bimba*" "'image'" nil nil)
                 (nthcdr 2 (car (bcat-zettel-concept-starts "*bimba* ('image'): the image.")))))
  ;; no colon after the terms: no head
  (should-not (bcat-zettel-concept-starts "/thabs chen/ and /mahopāya/ are the same."))
  (bcat-zettel-test--with-kasten
    (let ((linked (bcat-zettel-link (concat "/kalā/ or /'byin pa/ (visarga): a part. "
                                            "/phung po/ and /'byin pa/ (visarga): both."))))
      (should (equal (concat "/[[denote:20261027T135714][kalā]]/ or /[[denote:20261016T140000]['byin pa]]/ (visarga): a part. "
                             "/[[denote:20250522T150000][phung po]]/ and /'byin pa/ (visarga): both.")
                     linked))
      (should (equal linked (bcat-zettel-link linked))))))

(ert-deftest bcat-zettel-link-equivalent-leaves-tradition ()
  "The equivalent a head links by does not decide the tradition — the
rule adds links and changes none (5.12.2026: counted, the two Śaiva
equivalents turned the Sthiramati document of IX.63 Yogācāra-like and
/dga' ldan/, whose zettel has no tradition, lost its link); the
tradition the terms decide by their own names holds for the equivalent."
  (bcat-zettel-test--with-kasten
    (let* ((ctx '((segments . (((num . 1) (concepts . "/phung po/: the aggregates."))
                               ((num . 2) (concepts . "/'byin pa/ (visarga): emission. /cha/ (kalā): a part."))))))
           (segments (alist-get 'segments (bcat-zettel-link-context ctx))))
      (should (equal "/[[denote:20250522T150000][phung po]]/: the aggregates."
                     (alist-get 'concepts (car segments))))
      (should (equal (concat "/[[denote:20261016T140000]['byin pa]]/ (visarga): emission. "
                             "/[[denote:20261027T135714][cha]]/ (kalā): a part.")
                     (alist-get 'concepts (cadr segments)))))
    (let* ((ctx '((segments . (((num . 1) (concepts . "*kalā*: a part. *visarga*: emission. /rigs/ (kula): family."))))))
           (c1 (alist-get 'concepts (car (alist-get 'segments (bcat-zettel-link-context ctx))))))
      (should (equal (concat "*[[denote:20261027T135714][kalā]]*: a part. *[[denote:20261016T140000][visarga]]*: emission. "
                             "/[[denote:20261012T123039][rigs]]/ (kula): family.")
                     c1)))))

(ert-deftest bcat-zettel-belege-by-equivalent ()
  "The Beleg of a term that links by its equivalent goes into that
zettel with the word of the passage — why the link stands at the term
and not in the parentheses."
  (bcat-zettel-test--with-kasten
    (let* ((dir (make-temp-file "bcat-sent-" t))
           (file (bcat-zettel-test--sentence dir))
           (visarga (expand-file-name "20261016T140000--visarga.org" kasten))
           (ctx (bcat-zettel-link-context
                 '((segments . (((num . 7)
                                 (gloss-table . "| byin-pa-chen-po | 'gyur |\n| the great emission | becomes |")
                                 (concepts . "/byin pa/ (visarga): the emission.")))))))
           (link (format "(CAT: [[file:%s::*Concepts][Satz 1]])" (abbreviate-file-name file))))
      (unwind-protect
          (progn
            (bcat-zettel-write-belege file ctx "TĀ 1.1" "Satz 1")
            (should (string-match-p
                     (regexp-quote (concat "- TĀ 1.1 ⟦7⟧: /byin-pa-chen-po/ — the great emission " link))
                     (bcat-zettel-test--read visarga))))
        (delete-directory dir t)))))

(ert-deftest bcat-zettel-link-untagged-zettel-in-buddhist-text ()
  "A zettel without a tradition is general Buddhist (Carsten 5.12.2026:
„Ja, einbauen“ — in bden gnyis, a Madhyamaka text, 18 heads stayed
unlinked though the Kasten has them: chos nyid, don dam bden pa, thabs
…): in a text of a Buddhist tradition it links — after a zettel of the
tradition itself, never one of another tradition.  A text outside
Buddhism (`bcat-zettel-traditions-outside': the Tantrāloka) keeps to
its own zettels, as since 5.11."
  (bcat-zettel-test--with-kasten
    ;; Through the context: two Madhyamaka terms decide; the third has a
    ;; zettel without a tradition.
    (let* ((ctx '((segments . (((num . 1) (concepts . "*śūnyatā*: emptiness. *prasaṅga*: consequence."))
                               ((num . 2) (concepts . "/phung po/ (skandha): the aggregates."))))))
           (c2 (alist-get 'concepts (cadr (alist-get 'segments (bcat-zettel-link-context ctx))))))
      (should (equal "/[[denote:20250522T150000][phung po]]/ (skandha): the aggregates." c2)))
    ;; Another tradition's zettel stays out; the tradition's own goes
    ;; before the general one.
    (should (equal "*kalā*: a part. *[[denote:20250822T092830][jñāna]]*: knowledge."
                   (bcat-zettel-link "*kalā*: a part. *jñāna*: knowledge." "tradition_madhyamaka")))
    (should (equal "*[[denote:20250901T000004][vyavahāra]]*: convention."
                   (bcat-zettel-link "*vyavahāra*: convention." "tradition_madhyamaka")))
    (should (equal "*[[denote:20250901T000003][vyavahāra]]*: convention."
                   (bcat-zettel-link "*vyavahāra*: convention." "tradition_yogacara")))
    ;; Outside Buddhism: as before.
    (should (equal "*jñāna*: knowledge." (bcat-zettel-link "*jñāna*: knowledge." "tradition_saiva")))
    (let ((bcat-zettel-traditions-outside '("tradition_madhyamaka")))
      (should (equal "*jñāna*: knowledge." (bcat-zettel-link "*jñāna*: knowledge." "tradition_madhyamaka"))))))

(ert-deftest bcat-zettel-prompt-block-untagged-zettel ()
  "What links goes to Claude: in a text of a Buddhist tradition the
zettel without a tradition stands in the block too; in a Śaiva text
not, as since 5.11."
  (bcat-zettel-test--with-kasten
    (let* ((dir (make-temp-file "bcat-text-" t))
           (src (expand-file-name "bden-gnyis-cat.org" dir))
           (sent (expand-file-name "analysis/sent-001-bden.org" dir))
           (texts '("atra madvāgaśaktāpi yanniyantraṇamullaset /")))
      (unwind-protect
          (progn
            (make-directory (expand-file-name "analysis" dir))
            (with-temp-file sent
              (insert "* Sentence\n** Concepts\n⟦1⟧ *śūnyatā* — emptiness; *prasaṅga* — consequence.\n\n** Translations compared\n"))
            (should (string-match-p "niyantraṇa (Skt\\. niyantraṇa; restraint, control)"
                                    (or (bcat-zettel-prompt-block texts src) "")))
            (with-temp-file sent
              (insert "* Sentence\n** Concepts\n⟦1⟧ *kalā* — power; *visarga* — emission.\n\n** Translations compared\n"))
            (should-not (string-match-p "niyantraṇa" (or (bcat-zettel-prompt-block texts src) ""))))
        (delete-directory dir t)))))

(ert-deftest bcat-zettel-key ()
  "C-c u z b writes the Belege of the sentence file at point (or of the
sentences under the heading at point in the source)."
  (require 'tibetan-keybindings)
  (should (eq (key-binding (kbd "C-c u z b")) 'bcat-zettel-belege)))

(provide 'bcat-zettel-test)
;;; bcat-zettel-test.el ends here
