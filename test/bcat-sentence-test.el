;;; bcat-sentence-test.el --- Tests for template-built sentence files  -*- lexical-binding: t; -*-

;;; Commentary:
;; §5.74 step 2 (Carsten 28.10.2026): "Wichtig ist, dass dann auch für
;; C-c u A schon das Template (ohne KI requests) verwendet wird."  A new
;; Tibetan cascade sentence file is rendered from the template:
;; * Text (Wylie), * Segments (dictionary tables), * Sentence (the
;; reference translations under "Translations compared"), user slots.
;; Old renderers never touch such a file — only C-c u G will (step 3).
;; Temp dirs only; no network; no AI call.

;;; Code:

(require 'ert)
(require 'cl-lib)

(let ((root (expand-file-name ".." (file-name-directory
                                    (or load-file-name buffer-file-name)))))
  (dolist (d '("persist" "core" "analysis" "philology" "data" "config" "doc-prep"))
    (add-to-list 'load-path (expand-file-name d root))))

(require 'org)
(require 'bcat-sentence)
(require 'tibetan-cascade)
(require 'tibetan-sentence-persist)

(defconst bcat-sentence-test--source
  (concat "#+TITLE: bDen pa gnyis la 'jug pa — CAT-Quelle\n"
          "#+TIBETAN_LAYOUT: cascade\n"
          "#+CAT_TEMPLATE: tibetan\n"
          "#+TIBETAN_TARGET_LANG: en\n"
          "#+TIBETAN_SENTENCE_REFS: refs.org\n\n"
          "* Tibetan Text\n** Section Verse 9\n"
          "*** Sentence 9\n:PROPERTIES:\n:VERSE: SDA 9\n:END:\n"
          "**** Segment 38\nབརྗོད་དུ་མེད་པ་བལྟར་མེད་པ། །\n\n"
          "**** Segment 39\nའགྱུར་བ་མེད་པ་འདུས་མ་བྱས། །\n\n")
  "A Tibetan cascade source with one verse (bDen 9, two pādas).")

(defconst bcat-sentence-test--refs
  (concat "#+TITLE: Lindtner 1981, versweise\n\n"
          "** Sentence 9\n*** Lindtner 1981\n"
          "[It is also] inexpressible (avācya) and invisible (adraṣṭavya).\n")
  "Sentence references for sentence 9.")

(defconst bcat-sentence-test--sa-source
  (concat "#+TITLE: Tantrāloka, Kapitel 1 — CAT-Quelle\n"
          "#+TIBETAN_LAYOUT: cascade\n"
          "#+SOURCE_LANG: sa\n"
          "#+CAT_TEMPLATE: sanskrit\n"
          "#+TIBETAN_TARGET_LANG: en\n"
          "#+TIBETAN_SENTENCE_REFS: refs.org\n\n"
          "* Einleitende Verse\n** Section Jayaratha: Einleitungsverse\n"
          "*** Sentence 1007\n:PROPERTIES:\n:VIVEKA: Einleitung\n:END:\n"
          "**** Segment 685\natra madvāgaśaktāpi yanniyantraṇamullaset /\n"
          "**** Segment 686\ntatpārameśvaraṃ śrīmanmahānandavijṛmbhitam // 7\n\n"
          "*** Sentence 1008\n:PROPERTIES:\n:VIVEKA: Uddeśa zu TĀ 1.1\n:END:\n"
          "**** Segment 687\niha khalu śāstrādāv alaukikāśīrvādamukhena parāmṛśati\n")
  "A Sanskrit cascade source: Jayaratha's seventh introductory verse
\(TĀ sentence 1007, a śloka) and a prose sentence of the Viveka.")

(defconst bcat-sentence-test--sa-refs
  (concat "#+TITLE: Dyczkowski 2023\n\n"
          "** Sentence 1007\n*** Dyczkowski 2023\n"
          "Although my speech is powerless here (in this task), whatever restriction may arise.\n")
  "Sentence references for TĀ sentence 1007.")

(defmacro bcat-sentence-test--with-sa-source (&rest body)
  "Like `bcat-sentence-test--with-source' with the Sanskrit source."
  (declare (indent 0))
  `(bcat-sentence-test--with-source
     (with-temp-file src (insert bcat-sentence-test--sa-source))
     (with-temp-file (expand-file-name "refs.org" dir) (insert bcat-sentence-test--sa-refs))
     ,@body))

(defun bcat-sentence-test--create-n (src n)
  "Create sentence N of SRC the way C-c u A does; return its text."
  (let ((file (tibetan-cascade--create-file
               n (tibetan-cascade--segs-for-sentence src n) src)))
    (with-temp-buffer (insert-file-contents file) (buffer-string))))

(defmacro bcat-sentence-test--with-source (&rest body)
  "Temp Tibetan cascade source SRC (+ refs.org) in DIR; FOLDER = its
analysis/.  Templates on, the tool templates from the repository."
  (declare (indent 0))
  `(let* ((dir (make-temp-file "bcat-sent-" t))
          (src (expand-file-name "bden-cat.org" dir))
          (folder (file-name-as-directory (expand-file-name "analysis" dir)))
          (bcat-sentence-templates t)
          (bcat-template-directory
           (expand-file-name "../Templates/analysis"
                             (file-name-directory (locate-library "bcat-sentence-test")))))
     (unwind-protect
         (progn
           (with-temp-file src (insert bcat-sentence-test--source))
           (with-temp-file (expand-file-name "refs.org" dir)
             (insert bcat-sentence-test--refs))
           ,@body)
       (dolist (b (buffer-list))
         (when (and (buffer-file-name b)
                    (string-prefix-p (file-truename dir)
                                     (file-truename (buffer-file-name b))))
           (with-current-buffer b (set-buffer-modified-p nil))
           (kill-buffer b)))
       (delete-directory dir t))))

(defun bcat-sentence-test--create (src)
  "Create sentence 9 of SRC the way C-c u A does; return its text."
  (let ((file (tibetan-cascade--create-file
               9 (tibetan-cascade--segs-for-sentence src 9) src)))
    (with-temp-buffer (insert-file-contents file) (buffer-string))))

(ert-deftest bcat-sentence-create-glossed-text ()
  "C-c u A (no AI): under * Text the original — Uchen over Wylie
\(18.11.: „Originaltext in Script und Wylie“; 31.10. to 18.11. no plain
Wylie once there was a table) —, under * Philology per segment ⟦N⟧ and
its table from the dictionaries (31.10. abends, TĀ 1006: „Ich lese und
übersetze dann aus den Segmenttabellen“ — no glossed Wylie line any
more)."
  (bcat-sentence-test--with-source
    (cl-letf (((symbol-function 'tibetan-gloss-table--unit-rows)
               (lambda (text &rest _)
                 (if (string-prefix-p "བརྗོད" text)
                     '(("[[steinert:brjod du med pa][brjod du med pa]]" "[[steinert:bltar med pa][bltar med pa]]")
                       ("inexpressible; ineffable" "invisible")
                       ("?" "?"))
                   '(("[[steinert:'gyur ba med pa]['gyur ba med pa]]" "[[steinert:'dus]['dus]]" "ma byas")
                     ("immutable" "collect; assemble…" "")
                     ("?" "?" "?"))))))
      ;; No translation line before C-c u G.
      (let ((text (bcat-sentence-test--create src)))
        (should (string-match-p
                 (regexp-quote (concat "* Text\n#+begin_verse\n"
                                       "བརྗོད་དུ་མེད་པ་བལྟར་མེད་པ། །\nbrjod du med pa bltar med pa/ /\n"
                                       "འགྱུར་བ་མེད་པ་འདུས་མ་བྱས། །\n'gyur ba med pa 'dus ma byas/ /\n"
                                       "#+end_verse\n\n* Philology\n⟦38⟧\n| བརྗོད་དུ་མེད་པ"))
                 text))
        ;; 31.10. abends, Tibetisch V: the Uchen above the Wylie.
        (should (string-match-p "^| བརྗོད་དུ་མེད་པ +| བལྟར་མེད་པ +|\n| \\[\\[steinert:brjod du med pa\\]" text))
        (should (string-match-p (regexp-quote "| inexpressible; ineffable | invisible") text))
        (should (string-match-p (regexp-quote "\n\n⟦39⟧\n| འགྱུར་བ་མེད་པ") text))
        (should-not (string-match-p "\\[inexpressible" text))
        (should (string-match-p "\n\n\\*\\* Concepts\n" text))))))

(ert-deftest bcat-sentence-create-text-without-glosses ()
  "No word known to the dictionaries: no table — * Text as always, the
Wylie under the Uchen; * Philology begins with the Concepts."
  (bcat-sentence-test--with-source
    (cl-letf (((symbol-function 'tibetan-gloss-table--unit-rows) #'ignore))
      (should (string-match-p
               (regexp-quote (concat "* Text\n#+begin_verse\n"
                                     "བརྗོད་དུ་མེད་པ་བལྟར་མེད་པ། །\nbrjod du med pa bltar med pa/ /\n"
                                     "འགྱུར་བ་མེད་པ་འདུས་མ་བྱས། །\n'gyur ba med pa 'dus ma byas/ /\n"
                                     "#+end_verse\n\n* Philology\n** Concepts"))
               (bcat-sentence-test--create src))))))

(ert-deftest bcat-sentence-create-sanskrit ()
  "C-c u A on a Sanskrit source with #+CAT_TEMPLATE: sanskrit (§5.74,
Carsten 29.10.): the recitation first — since 18.11. as * Text: the
verse with its pauses, the scansion without pāda letters; since 31.10.
abends without the description of the metre („Bei der Recitation kann
die Beschreibung weg“) —, * Philology without tables (they come with
C-c u G), the reference under Translations compared, the segments
empty.  No AI."
  (bcat-sentence-test--with-sa-source
    (let ((fired nil))
      (cl-letf (((symbol-function 'tibetan-sentence-claude--request)
                 (lambda (&rest _) (setq fired t))))
        (let ((text (bcat-sentence-test--create-n src 1007)))
          (should (string-match-p "^#\\+CAT_TEMPLATE: sanskrit$" text))
          (should (string-match-p "^#\\+SOURCE_LANG: sa$" text))
          (should (string-match-p
                   (regexp-quote
                    (concat "\n\n* Text\n"
                            "#+begin_verse\nअत्र मद्वागशक्तापि | यन्नियन्त्रणमुल्लसेत् ।\n"
                            "atra madvāgaśaktāpi | yanniyantraṇamullaset /\n"
                            "तत्पारमेश्वरं श्रीमन्|महानन्दविजृम्भितम् ॥ ७\n"
                            "tatpārameśvaraṃ śrīman|mahānandavijṛmbhitam // 7\n#+end_verse\n\n"
                            "| at  | ra | mad |"))
                   text))
          (should (string-match-p
                   (regexp-quote "\n\n* Philology\n** Concepts\n")
                   text))
          (should-not (string-match-p "Śloka (Anuṣṭubh)" text))
          (should (string-match-p
                   (regexp-quote "\n\n** Segment 685\n:PROPERTIES:\n:VISIBILITY: folded\n:END:\n\n** Segment 686\n:PROPERTIES:\n:VISIBILITY: folded\n:END:\n\n* Working Translation\n")
                   text))
          (should (string-match-p
                   (regexp-quote "** Translations compared\n*Dyczkowski 2023:* Although my speech")
                   text))
          (should-not (string-match-p "steinert:\\|Translation:\\|Sanskrit Analysis\\|Word Analysis" text))
          (should-not fired))))))

(ert-deftest bcat-sentence-create-sanskrit-prose ()
  "Viveka prose: * Text holds only the Devanāgarī original (no metre, no
scansion) over the IAST as transmitted; * Philology has no tables until
C-c u G brings them."
  (bcat-sentence-test--with-sa-source
    (let ((text (bcat-sentence-test--create-n src 1008)))
      (should (string-match-p
               (regexp-quote (concat "* Text\n#+begin_verse\n"
                                     "इह खलु शास्त्रादाव् अलौकिकाशीर्वादमुखेन परामृशति\n"
                                     "iha khalu śāstrādāv alaukikāśīrvādamukhena parāmṛśati\n#+end_verse\n\n"
                                     "* Philology\n** Concepts"))
               text)))))

(defconst bcat-sentence-test--sa-quote
  (concat "\n*** Sentence 1012\n:PROPERTIES:\n:VIVEKA: ad TĀ 1.1\n:END:\n"
          "**** Segment 695\nanuttaraṃ katipayakāladārḍhyakāryamṛtāntaravailakṣaṇyāt utkṛṣṭaṃ ca tat\n"
          "**** Segment 696\nyatrāsti na bhayaṃ kiṃcinna jarā vyādhayo'pi vā /\n"
          "**** Segment 697\nna vighnā na ca vai mṛtyurna kālaḥ kalayecca tam //\n"
          "**** Segment 698\nityakālakalitatvāt avidyamānaṃ mṛtaṃ yatra tat kulaṃ śarīraṃ yasya tat amākhyakalāsvarūpam ityarthaḥ /\n")
  "TĀ sentence 1012: Jayaratha's prose with a quoted śloka (696–697).")

(ert-deftest bcat-sentence-recitation-quoted-verse ()
  "16.11., TĀ 1012: „in der Rezitation der Teil mit den Silben verloren
gegangen“ — since the Viveka was grouped by syntax (33422a17) the
quoted śloka 696–697 stands inside a prose sentence; only a sentence
that is a verse as a whole was scanned.  A verse quoted in prose gets
its syllable table under the recitation and its lines with the pāda
marks; the prose stays as it is.  An old file without either gets both
from C-c u L."
  (bcat-sentence-test--with-sa-source
    (write-region bcat-sentence-test--sa-quote nil src t)
    (let* ((text (bcat-sentence-test--create-n src 1012))
           (recitation (substring text (string-match "^\\* Text$" text)
                                  (string-match "^\\* Philology$" text))))
      (should (string-match-p (regexp-quote "\nyatrāsti na bhayaṃ kiṃcin|na jarā vyādhayo'pi vā /\n") recitation))
      (should (string-match-p (regexp-quote "\nanuttaraṃ katipayakāladārḍhyakāryamṛtāntaravailakṣaṇyāt utkṛṣṭaṃ ca tat\n") recitation))
      (should (string-match-p "^| yat +| rās +|" recitation))
      (should (string-match-p "^| na +| kā +| laḥ +|" recitation))
      ;; an old file: no marks, no table — C-c u L brings both
      (let ((file (tibetan-sentence--filepath 1012 folder src)))
        (with-temp-file file
          (insert (replace-regexp-in-string
                   "^|.*\n" ""
                   (replace-regexp-in-string "\\(kiṃcin\\||mṛtyur\\)|na" "\\1na" text))))
        (bcat-relayout-file file)
        (let ((new (bcat-sentence-test--text-of file)))
          (should (string-match-p (regexp-quote "\nyatrāsti na bhayaṃ kiṃcin|na jarā vyādhayo'pi vā /\n") new))
          (should (string-match-p "^| yat +| rās +|" new)))))
    ;; the whole-verse sentence keeps its metre, and only it is a verse
    (should (alist-get 'verse (bcat-sentence--recitation
                               '("atra madvāgaśaktāpi yanniyantraṇamullaset /"
                                 "tatpārameśvaraṃ śrīmanmahānandavijṛmbhitam // 7"))))
    (should-not (alist-get 'verse (bcat-sentence--recitation
                                   '("yatrāsti na bhayaṃ kiṃcinna jarā vyādhayo'pi vā /"
                                     "na vighnā na ca vai mṛtyurna kālaḥ kalayecca tam //"
                                     "ityakālakalitatvāt amākhyakalāsvarūpam ityarthaḥ /"))))
    ;; prose without a quote: no table
    (should-not (alist-get 'scansion (bcat-sentence--recitation
                                      '("iha khalu śāstrādāv alaukikāśīrvādamukhena parāmṛśati"))))))

(ert-deftest bcat-sentence-quoted-verses-blocks ()
  "TĀ 1025: three ślokas quoted one after the other (six lines) are one
block, cut at the verse ends (`//') — not 3 + 3 lines; TĀ 1033: a
quote of a verse and a half (three lines, the last with `/') is one
piece."
  (let ((q (bcat-sentence--quoted-verses
            '("taduktam"
              "tatrāpi śaktyā sahitaḥ svātmamayyā maheśvaraḥ /"
              "yadā saṃghaṭṭamāsādya samāpattiṃ parāṃ vrajet //"
              "tadāsya paramaṃ vaktraṃ visargaprasarāspadam /"
              "anuttaravikāsodyajjagadānandasundaram //"
              "bhāvivaktrāvibhāgena bījaṃ sarvasya saṃsthitam /"
              "hṛtspandodyatparāsāranirnāmormyādi tanmatam //"
              "etatparaṃ trikaṃ sūkṣmaṃ sarvaśaktyavibhāgavat iti /"))))
    (should (= 1 (length q)))
    (should (= 6 (length (plist-get (car q) :lines))))
    (should (= 6 (length (plist-get (car q) :verse))))
    ;; two table rows (syllables, weights) per pāda, two pādas a line
    (should (= 24 (length (split-string (plist-get (car q) :table) "\n"))))
    ;; cut at the verse ends: a pāda mark in every line, the third
    ;; verse's lines last
    (should (string-match-p "\\`bhāvivaktrā" (nth 4 (plist-get (car q) :verse)))))
  (let ((q (bcat-sentence--quoted-verses
            '("yaduktam"
              "yasya nityoditā hyekābhāsā kālakṣayaṃkarī /"
              "rājate hṛdayāmbhojavikāsigaganodare //"
              "sṛṣṭisthityupasaṃhārarūpā tadbharaṇe ratā /"
              "iti /"))))
    (should (= 1 (length q)))
    (should (= 3 (length (plist-get (car q) :lines))))))

(ert-deftest bcat-sentence-create-from-template ()
  "C-c u A on a Tibetan cascade source writes the template form: marker
#+CAT_TEMPLATE: tibetan, * Text with the Uchen over the Wylie per
segment, * Philology with a dictionary table per segment (31.10.
abends: the tables first), the reference translation under Translations
compared and the segments, the three user slots — and none of the old
sections.  No AI request is made."
  (bcat-sentence-test--with-source
    (let ((fired nil))
      (cl-letf (((symbol-function 'tibetan-sentence-claude--request)
                 (lambda (&rest _) (setq fired t))))
        (let ((text (bcat-sentence-test--create src)))
          (should (string-match-p "^#\\+CAT_TEMPLATE: tibetan$" text))
          (should (string-match-p "^#\\+SEGMENTS: 38, 39$" text))
          ;; One Uchen line per pāda, then the tables (exact form:
          ;; create-glossed-text).
          (should (string-match-p
                   "#\\+begin_verse\nབརྗོད་དུ་མེད་པ་བལྟར་མེད་པ། །\nbrjod du med pa bltar med pa/ /\nའགྱུར་བ་མེད་པ་འདུས་མ་བྱས། །\n'gyur ba med pa 'dus ma byas/ /\n#\\+end_verse\n\n\\* Philology\n⟦38⟧\n| "
                   text))
          (should (string-match-p "^⟦39⟧\n| " text))
          (should (string-match-p (regexp-quote "\n\n** Segment 38\n:PROPERTIES:\n:VISIBILITY: folded\n:END:\n\n** Segment 39\n:PROPERTIES:\n:VISIBILITY: folded\n:END:\n") text))
          ;; 18.11.: three parts at the top level
          (should-not (string-match-p "^\\* \\(?:Sentence\\|Segments\\|Recitation\\)$" text))
          (should (string-match-p "steinert:" text))
          (should (string-match-p
                   (regexp-quote "** Translations compared\n*Lindtner 1981:* [It is also] inexpressible (avācya) and invisible (adraṣṭavya).")
                   text))
          (dolist (h '("* Working Translation" "* My Notes" "* Footnotes"))
            (should (string-match-p (concat "^" (regexp-quote h) "$") text)))
          ;; Nothing of the old layout, no AI-only lines yet.
          (dolist (old '("^\\* Reading" "^\\* Tibetan Analysis" "^\\* Provided Translations"
                         "Claude" "Partikelkarte" "\\[Requesting" "\\[Awaiting"
                         "^\\*Structure:\\*" "^\\*Note:\\*" "^⟦[0-9]+⟧ "))
            (should-not (string-match-p old text)))
          (should-not fired))))))

(ert-deftest bcat-sentence-old-layout-where-no-template ()
  "Carsten 28.10.: the template only where a source switches it on
\(#+CAT_TEMPLATE: tibetan — the reading classes; the Masterarbeit
sources keep the old layout).  A source without the line, a Sanskrit
source and a switched-off `bcat-sentence-templates' keep the old
layout."
  (bcat-sentence-test--with-source
    (let ((bcat-sentence-templates nil))
      (should-not (string-match-p "CAT_TEMPLATE" (bcat-sentence-test--create src)))))
  (bcat-sentence-test--with-source
    (with-temp-file src
      (insert (replace-regexp-in-string "#\\+CAT_TEMPLATE: tibetan\n" ""
                                        bcat-sentence-test--source)))
    (should-not (bcat-sentence-template-name src))
    (should-not (string-match-p "CAT_TEMPLATE" (bcat-sentence-test--create src))))
  (bcat-sentence-test--with-source
    (with-temp-file src
      ;; A Sanskrit source as the reading classes have them today: no
      ;; #+CAT_TEMPLATE line yet (its template comes later).
      (insert (replace-regexp-in-string
               "#\\+CAT_TEMPLATE: tibetan\n" "#+SOURCE_LANG: sa\n"
               bcat-sentence-test--source)))
    (should-not (bcat-sentence-template-name src))
    (should-not (string-match-p "CAT_TEMPLATE" (bcat-sentence-test--create src)))))

(ert-deftest bcat-sentence-old-renderers-leave-new-files-alone ()
  "Carsten: changes only through C-c u G.  The regenerator (C-c u R,
after-land re-render, migrations) and the old fire path leave a
template-built file byte-identical; the Provided-Translations
materializer skips it."
  (bcat-sentence-test--with-source
    (let* ((text (bcat-sentence-test--create src))
           (file (tibetan-sentence--filepath 9 folder src))
           (fired nil))
      (should (equal "tibetan" (bcat-sentence-file-p file)))
      ;; The source carries the same line — it is no sentence file.
      (should-not (bcat-sentence-file-p src))
      (tibetan-cascade--regenerate file 9 (tibetan-cascade--segs-for-sentence src 9) src)
      (tibetan-cascade--regenerate-after-land file)
      (should (plist-get (tibetan-cascade-materialize-provided-translations file) :skipped))
      (cl-letf (((symbol-function 'tibetan-sentence-claude--request)
                 (lambda (&rest _) (setq fired t)))
                ((symbol-function 'tibetan-sentence-claude--claim)
                 (lambda (&rest _) t)))
        (tibetan-cascade--fire-sentence-1
         (list :sent-num 9 :seg-nums '(38 39)) src folder nil))
      (should-not fired)
      (should (equal text (with-temp-buffer (insert-file-contents file)
                                            (buffer-string)))))))

(ert-deftest bcat-sentence-work-folder-template-wins ()
  "The cascade end to end: a tibetan.org in the work folder's
Templates/analysis/ shapes the new file instead of the tool's."
  (bcat-sentence-test--with-source
    (make-directory (expand-file-name "Templates/analysis" dir) t)
    (with-temp-file (expand-file-name "Templates/analysis/tibetan.org" dir)
      (insert "#+CAT_TEMPLATE: tibetan\n* Nur Wylie\n{{#segments}}\n{{wylie}}\n{{/segments}}\n"))
    ;; (20.11.: with the tool's stamp after #+CAT_TEMPLATE)
    (should (string-match-p
             (concat "\\`#\\+CAT_TEMPLATE: tibetan\n#\\+CAT_WRITTEN: [0-9a-f]\\{32\\}\n"
                     (regexp-quote "* Nur Wylie\nbrjod du med pa bltar med pa/ /\n'gyur ba med pa 'dus ma byas/ /\n")
                     "\\'")
             (bcat-sentence-test--create src)))))

;; ----------------------------------------------------------------------------
;; Step 3b — C-c u G on template files
;; ----------------------------------------------------------------------------

(defconst bcat-sentence-test--answer
  (concat
   "{\"segments\": ["
   "{\"num\": 38, \"words\": ["
   "{\"wylie\": \"brjod du med pa\", \"gloss\": \"indescribable\", \"function\": \"ADJ · predicate\"},"
   "{\"wylie\": \"bltar med pa\", \"gloss\": \"invisible\", \"function\": \"ADJ · predicate\"}],"
   " \"translation\": \"Indescribable and invisible,\","
   " \"references\": [{\"name\": \"Lindtner 1981\", \"text\": \"[It is also] inexpressible (avācya) and invisible (adraṣṭavya).\"},"
   "                  {\"name\": \"DharmaMitra\", \"text\": \"Inexpressible and invisible,\"}],"
   " \"shift\": \"\", \"structure\": \"no finite verb\", \"note\": \"\", \"concepts\": \"\"},"
   "{\"num\": 39, \"words\": ["
   "{\"wylie\": \"'gyur ba med pa\", \"gloss\": \"immutable\", \"function\": \"ADJ · predicate\"},"
   "{\"wylie\": \"'dus ma byas\", \"gloss\": \"uncompounded\", \"function\": \"ADJ · predicate\"}],"
   " \"translation\": \"immutable and uncompounded\","
   " \"references\": [{\"name\": \"DharmaMitra\", \"text\": \"Unchanging and unconditioned—\"}],"
   " \"shift\": \"\", \"structure\": \"continues the chain\", \"note\": \"\","
   " \"concepts\": \"*'dus ma byas* (asaṃskṛta)\"}],"
   " \"grammar\": \"Two predicate pādas.\","
   " \"translation\": \"Indescribable and invisible, immutable and uncompounded\","
   " \"comparison\": \"\"}")
  "A canned Claude answer for the two-pāda test verse.")

(defmacro bcat-sentence-test--with-stubs (answer &rest body)
  "Run BODY with DharmaMitra returning a fixed translation, every timer
run at once, and the Claude submit landing ANSWER immediately — a
string, or a function of the request's kind returning one.  Binds
PROMPTS (the (SYSTEM . USER) pairs sent, latest first), SUBMITS, KINDS
\(latest first), DONE (files the after-fetch hook saw) and COMPANIONS
\(old companion hook calls)."
  (declare (indent 1))
  `(let ((prompts '()) (submits 0) (done '()) (companions 0) (kinds '())
         (answer-of ,answer)
         (bcat-sentence-after-fetch-functions nil)
         (tibetan-cascade-after-fetch-functions nil)
         (tibetan-cascade-fetch-done-functions nil))
     (add-hook 'bcat-sentence-after-fetch-functions (lambda (f) (push f done)))
     (add-hook 'tibetan-cascade-after-fetch-functions
               (lambda (&rest _) (cl-incf companions) nil))
     (add-hook 'tibetan-cascade-fetch-done-functions
               (lambda (&rest _) (cl-incf companions)))
     (cl-letf (((symbol-function 'tibetan-dharmamitra-api-chat-translate)
                (lambda (&rest _) "Inexpressible and invisible, / Unchanging and unconditioned—"))
               ((symbol-function 'run-at-time)
                (lambda (_time _repeat fn &rest args) (apply fn args) nil))
               ((symbol-function 'tibetan-discussion--submit)
                (lambda (kind file thunk land &optional _fail)
                  (cl-incf submits)
                  (push kind kinds)
                  (push (funcall thunk) prompts)
                  (funcall land file (if (functionp answer-of) (funcall answer-of kind) answer-of))
                  t)))
       (ignore kinds)
       ,@body)))

(defun bcat-sentence-test--fetch (src)
  "C-c u G on sentence 9 of SRC."
  (tibetan-cascade-fetch (list :source src :sent-nums '(9) :label "Satz 9")))

(defun bcat-sentence-test--file-text (src)
  (with-temp-buffer
    (insert-file-contents (tibetan-sentence--filepath
                           9 (file-name-as-directory
                              (expand-file-name "analysis" (file-name-directory src)))
                           src))
    (buffer-string)))

(defun bcat-sentence-test--set-notes (file text)
  "Write TEXT as the body of * My Notes in FILE."
  (with-temp-buffer
    (insert-file-contents file)
    (goto-char (point-min))
    (re-search-forward "^\\* My Notes\n")
    (insert text "\n")
    (write-region (point-min) (point-max) file nil 0)))

(ert-deftest bcat-sentence-fetch-fills-template-file ()
  "C-c u G on a template-built rump: DharmaMitra first, then ONE Claude
request whose prompt carries the segments, Lindtner and DharmaMitra;
the answer fills the file in the template form — tables from Claude's
words (no \"?\"), translation blocks, structure, concepts, grammar,
Translations compared — while My Notes and #+CREATED stay.  The old
companion requests do not run; the after-fetch hook (C-c u H) sees the
file once."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (let ((file (tibetan-sentence--filepath 9 folder src)))
      (bcat-sentence-test--set-notes file "Meine Notiz zu Vers 9.")
      (with-temp-buffer             ; pretend it was created earlier
        (insert-file-contents file)
        (goto-char (point-min))
        (re-search-forward "^#\\+CREATED: .*$")
        (replace-match "#+CREATED: 2026-10-14")
        (write-region (point-min) (point-max) file nil 0))
      (bcat-sentence-test--with-stubs bcat-sentence-test--answer
        (bcat-sentence-test--fetch src)
        (should (= 1 submits))
        (let ((user (cdr (car prompts))))
          (should (string-match-p "\\[38\\] Tibetan: བརྗོད" user))
          (should (string-match-p "Wylie: brjod du med pa bltar med pa/ /" user))
          (should (string-match-p "=== Lindtner 1981 ===" user))
          (should (string-match-p "=== DharmaMitra ===\nInexpressible and invisible" user)))
        (should (string-match-p "in English" (car (car prompts))))
        (let ((text (bcat-sentence-test--file-text src)))
          (should (string-match-p "^#\\+CAT_TEMPLATE: tibetan$" text))
          (should (string-match-p "^#\\+CREATED: 2026-10-14$" text))
          (should (string-match-p (format "^#\\+LAST_ANALYZED: %s$"
                                          (format-time-string "%Y-%m-%d"))
                                  text))
          (should (string-match-p "| indescribable +| invisible" text))
          (should-not (string-match-p "^| \\?" text))
          (should (string-match-p (regexp-quote "⟦38⟧ *Translation:* Indescribable and invisible, \\\\\n*Lindtner 1981:*") text))
          (should (string-match-p (regexp-quote "*DharmaMitra:* Unchanging and unconditioned—") text))
          (should (string-match-p "^\\*Structure:\\* no finite verb$" text))
          (should (string-match-p "^\\*\\* Concepts\n⟦39⟧ \\*'dus ma byas\\* (asaṃskṛta)$" text))
          (should (string-match-p "^\\*Grammar:\\* Two predicate pādas\\.$" text))
          (should (string-match-p "^\\*Translation:\\* Indescribable and invisible, immutable" text))
          (should (string-match-p "^\\* My Notes\nMeine Notiz zu Vers 9\\.$" text)))
        (should (equal (list (tibetan-sentence--filepath 9 folder src)) done))
        (should (= 0 companions))))))

(ert-deftest bcat-sentence-second-language-option ()
  "Carsten 1.11.: the translation in the second language only as an
option — per sentence (`:CAT_SECOND_LANGUAGE: t' in its drawer) or for
the whole source (#+CAT_SECOND_LANGUAGE: t); without, the request does
not ask for it."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (bcat-sentence-test--with-stubs bcat-sentence-test--answer
      (bcat-sentence-test--fetch src)
      (should-not (string-match-p "translation_de" (cdr (car prompts)))))
    (with-temp-file src
      (insert (replace-regexp-in-string ":VERSE: SDA 9\n" ":VERSE: SDA 9\n:CAT_SECOND_LANGUAGE: t\n"
                                        bcat-sentence-test--source t t)))
    (clrhash bcat-sentence--sentence-cache)
    (bcat-sentence-test--with-stubs bcat-sentence-test--answer
      (cl-letf (((symbol-function 'y-or-n-p) (lambda (_q) t)))
        (tibetan-cascade-fetch (list :source src :sent-nums '(9) :label "Satz 9") t))
      (should (string-match-p "\"translation_de\": the sentence translation once more in German"
                              (cdr (car prompts)))))
    (with-temp-file src
      (insert (replace-regexp-in-string "#\\+TIBETAN_TARGET_LANG: en\n"
                                        "\\&#+CAT_SECOND_LANGUAGE: t\n"
                                        bcat-sentence-test--source)))
    (clrhash bcat-sentence--sentence-cache)
    (bcat-sentence-test--with-stubs bcat-sentence-test--answer
      (cl-letf (((symbol-function 'y-or-n-p) (lambda (_q) t)))
        (tibetan-cascade-fetch (list :source src :sent-nums '(9) :label "Satz 9") t))
      (should (string-match-p "translation_de" (cdr (car prompts)))))))

(ert-deftest bcat-sentence-fetch-complete-file-asks-nothing ()
  "A second C-c u G on a filled file sends nothing (only what is
missing is fetched) and leaves the file as it is."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (bcat-sentence-test--with-stubs bcat-sentence-test--answer
      (bcat-sentence-test--fetch src)
      (let ((before (bcat-sentence-test--file-text src)))
        (setq submits 0 done nil)
        (bcat-sentence-test--fetch src)
        (should (= 0 submits))
        (should-not done)
        (should (equal before (bcat-sentence-test--file-text src)))))))

(ert-deftest bcat-sentence-fetch-complete-says-how-to-refetch ()
  "29.10., TĀ 1007: C-c u G on a filled file did nothing, and the only
sign was „0 abgerufen … 1 vollständig“.  The message now says plainly
that nothing was fetched and how to fetch anew."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (bcat-sentence-test--with-stubs bcat-sentence-test--answer
      (bcat-sentence-test--fetch src)
      (let ((messages '()))
        (cl-letf (((symbol-function 'message)
                   (lambda (fmt &rest args) (push (apply #'format-message fmt args) messages))))
          (bcat-sentence-test--fetch src))
        (should (cl-some (lambda (m) (and (string-match-p "vollständig" m)
                                          (string-match-p "nichts abgerufen" m)
                                          (string-match-p "C-u C-c u G" m)))
                         messages))))))

(ert-deftest bcat-sentence-fetch-status ()
  "Carsten 29.10.: „So eine Statusanzeige nach C-c u G wäre eigentlich
auch ganz nett.“  The status buffer shows per sentence what happened:
the file built, DharmaMitra, Claude — and for a filled file that
nothing was fetched and how to fetch anew; an unreadable answer with
its reason."
  (bcat-sentence-test--with-source
    (let ((bcat-status-show nil)
          (bcat-status--entries (make-hash-table :test 'equal))
          (bcat-analysis-response-directory (expand-file-name "responses" dir)))
      (when (get-buffer bcat-status-buffer-name) (kill-buffer bcat-status-buffer-name))
      (bcat-sentence-test--with-stubs bcat-sentence-test--answer
        (bcat-sentence-test--fetch src)
        (bcat-sentence-test--fetch src))
      (let ((text (with-current-buffer bcat-status-buffer-name (buffer-string))))
        (should (string-match-p "^C-c u G · Satz 9 · [0-9:]+\n  Satz 9  angelegt · DharmaMitra ✓ · Claude ✓$" text))
        (should (string-match-p "^  Satz 9  vollständig — nichts abgerufen (neu abrufen: C-u C-c u G)$" text)))
      (kill-buffer bcat-status-buffer-name)
      (bcat-sentence-test--with-stubs "no json"
        (cl-letf (((symbol-function 'y-or-n-p) (lambda (_q) t)))
          (tibetan-cascade-fetch (list :source src :sent-nums '(9) :label "Satz 9") t)))
      (should (string-match-p "^  Satz 9  DharmaMitra ✓ · Claude: nicht lesbar (kein JSON-Objekt) — Antwort: .*sent-009-bden-"
                              (with-current-buffer bcat-status-buffer-name (buffer-string))))
      (kill-buffer bcat-status-buffer-name))))

(ert-deftest bcat-sentence-fetch-force-refetches ()
  "C-u C-c u G: a filled file is analysed anew (DharmaMitra + Claude)
after a question naming the count — the user slots stay; declined,
nothing is sent."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (let ((file (tibetan-sentence--filepath 9 folder src)))
      (bcat-sentence-test--with-stubs bcat-sentence-test--answer
        (bcat-sentence-test--fetch src))
      (with-temp-buffer
        (insert-file-contents file)
        (goto-char (point-min))
        (re-search-forward "^\\* My Notes\n")
        (insert "Meine Notiz.\n")
        (write-region (point-min) (point-max) file nil 0))
      (let ((asked nil) (dm 0))
        (bcat-sentence-test--with-stubs bcat-sentence-test--answer
          (cl-letf (((symbol-function 'y-or-n-p) (lambda (q) (setq asked q) nil)))
            (tibetan-cascade-fetch (list :source src :sent-nums '(9) :label "Satz 9") t))
          (should (string-match-p "1 Satz.*neu analysieren" asked))
          (should (= 0 submits))
          (cl-letf (((symbol-function 'y-or-n-p) (lambda (_q) t))
                    ((symbol-function 'tibetan-dharmamitra-api-chat-translate)
                     (lambda (&rest _) (cl-incf dm) "DM")))
            (tibetan-cascade-fetch (list :source src :sent-nums '(9) :label "Satz 9") t))
          (should (= 1 submits))
          (should (= 1 dm))
          (should (equal (list file) done)))
        (should (string-match-p "^\\* My Notes\nMeine Notiz\\.$" (bcat-sentence-test--file-text src)))))))

(ert-deftest bcat-sentence-fetch-rebuilds-old-layout ()
  "Carsten: „bei C-c u G komplett neu bauen, wenn noch im alten Layout“.
An old-layout file is rebuilt in the template form and analysed; My
Notes survives, and a translation pasted by hand into the old
Provided Translations becomes a reference (prompt + Translations
compared)."
  (bcat-sentence-test--with-source
    (let ((bcat-sentence-templates nil))
      (bcat-sentence-test--create src))
    (let ((file (tibetan-sentence--filepath 9 folder src)))
      (should-not (bcat-sentence-file-p file))
      (bcat-sentence-test--set-notes file "Alte Notiz.")
      (with-temp-buffer
        (insert-file-contents file)
        (goto-char (point-min))
        (re-search-forward "^\\* Working Translation")
        (beginning-of-line)
        (insert "** Eigene 2026\nMy own rendering of verse nine.\n\n")
        (write-region (point-min) (point-max) file nil 0))
      (bcat-sentence-test--with-stubs bcat-sentence-test--answer
        (bcat-sentence-test--fetch src)
        (should (= 1 submits))
        (should (string-match-p "=== Eigene 2026 ===\nMy own rendering" (cdr (car prompts))))
        (let ((text (bcat-sentence-test--file-text src)))
          (should (equal "tibetan" (bcat-sentence-file-p file)))
          (should-not (string-match-p "^\\* Provided Translations\\|^\\* Tibetan Analysis" text))
          (should (string-match-p "^\\* My Notes\nAlte Notiz\\.$" text))
          (should (string-match-p "^\\*Eigene 2026:\\* My own rendering of verse nine\\.$" text)))))))

(ert-deftest bcat-sentence-metre-name ()
  "The metre of a Sanskrit verse as the tool scans it — for the prompt
\(5.11., TĀ 1.1: Claude named Śālinī, the verse is a Nardaṭaka); nil
for prose and an unknown metre."
  (should (equal "Nardaṭaka"
                 (bcat-sentence--metre-name
                  '((1 . "vimalakalāśrayābhinavasṛṣṭimahā jananī bharitatanuśca pañcamukhaguptarucirjanakaḥ /")
                    (2 . "tadubhayayāmalasphuritabhāvavisargamayaṃ hṛdayamanuttarāmṛtakulaṃ mama saṃsphuratāt // 1")))))
  (should-not (bcat-sentence--metre-name
               '((1 . "iha khalu sakalasya jagataḥ sthitir anena kriyate tasya ca mūlam")))))

(ert-deftest bcat-sentence-lectures ()
  "Carsten 30.10.: Sanderson's lectures on TĀ 1.1–15 (transcripts with
time stamps) belong in the sentence file of their verse — „als
Vorbereitung das PDF auf dem Remarkable anschauen und mir
handschriftliche Notizen machen. Deshalb will ich Sanderson im PDF
haben.“  A source with #+CAT_LECTURES: names a file of `** Sentence N'
/ `*** <lecture>' passages; the sentence file gets them under
* Further Reading (31.10. abends: at the end, after the explanations —
„Sanderson u.ä. am Schluss“; in the PDF).  In the prompt since 2.11.,
for the comparison of the translations only („Ja, nur beim Vergleich“),
the YouTube links reduced to their time marks."
  (bcat-sentence-test--with-source
    (with-temp-file src
      (insert (replace-regexp-in-string "#\\+TIBETAN_SENTENCE_REFS: refs.org\n"
                                        "\\&#+CAT_LECTURES: lectures.org\n"
                                        bcat-sentence-test--source)))
    (with-temp-file (expand-file-name "lectures.org" dir)
      (insert "#+TITLE: Sanderson — Passagen je Vers\n\n* TĀ 1\n** Sentence 9\n"
              "*** Sanderson, Readings I (27.01.2022)\n"
              "[[https://www.youtube.com/watch?v=hxaz7FbtPFk&t=620s][0:10:20]] It's an immensely tricky verse.\n\n"
              "[[https://www.youtube.com/watch?v=hxaz7FbtPFk&t=688s][0:11:28]] And Jayaratha, our only surviving commentator.\n"))
    (let ((text (bcat-sentence-test--create-n src 9)))
      (should (string-match-p
               (regexp-quote (concat "* Further Reading\n** Sanderson, Readings I (27.01.2022)\n"
                                     "[[https://www.youtube.com/watch?v=hxaz7FbtPFk&t=620s][0:10:20]] It's an immensely tricky verse.\n\n"
                                     "[[https://www.youtube.com/watch?v=hxaz7FbtPFk&t=688s][0:11:28]] And Jayaratha"))
               text))
      (should (< (string-match "^\\* Philology$" text) (string-match "^\\*\\* Segment 38$" text)
                 (string-match "^\\* Further Reading$" text)
                 (string-match "^\\* Working Translation$" text))))
    (bcat-sentence-test--with-stubs bcat-sentence-test--answer
      (bcat-sentence-test--fetch src)
      (should (string-match-p
               (regexp-quote (concat "Lectures on this sentence — only for the comparison (the findings), cite with the time mark:\n"
                                     "=== Sanderson, Readings I (27.01.2022) ===\n"
                                     "[0:10:20] It's an immensely tricky verse.\n\n"
                                     "[0:11:28] And Jayaratha, our only surviving commentator."))
               (cdr (car prompts))))
      (should-not (string-match-p "youtube" (cdr (car prompts))))
      (should (string-match-p "^\\* Further Reading\n\\*\\* Sanderson"
                              (bcat-sentence-test--file-text src))))
    (with-temp-buffer
      (insert (bcat-sentence-test--file-text src))
      (org-mode)
      (bcat-export--drop-machine-sections)
      (should (string-match-p "^\\* Further Reading$" (buffer-string))))))

(ert-deftest bcat-sentence-rump-target-language ()
  "2.11.: the rump carries the source's target language (`target-lang')
— the comparison is rendered in it („im Handout auch immer alles in der
Zielsprache“)."
  (bcat-sentence-test--with-source
    (should (equal "en" (alist-get 'target-lang
                                   (bcat-sentence-rump-context
                                    9 (tibetan-cascade--segs-for-sentence src 9) src))))))

(ert-deftest bcat-sentence-no-lectures ()
  "Without #+CAT_LECTURES: no * Lectures."
  (bcat-sentence-test--with-source
    (should-not (string-match-p "Lectures" (bcat-sentence-test--create-n src 9)))))

(ert-deftest bcat-sentence-status-dharmamitra-limit ()
  "30.10., TĀ 1002–1007: „DharmaMitra –“ on every line, the reason
(DharmaMitra's daily limit) only in *Messages*.  The status line says
why."
  (bcat-sentence-test--with-source
    (let ((bcat-status-show nil)
          (bcat-status--entries (make-hash-table :test 'equal)))
      (bcat-sentence-test--with-stubs bcat-sentence-test--answer
        (cl-letf (((symbol-function 'tibetan-dharmamitra-api-chat-translate) (lambda (&rest _) nil))
                  ((symbol-function 'tibetan-dharmamitra-api-limit-reached-p) (lambda () t)))
          (bcat-sentence-test--fetch src)))
      (should (string-match-p "DharmaMitra: Tageslimit erreicht"
                              (with-current-buffer bcat-status-buffer-name (buffer-string))))
      (kill-buffer bcat-status-buffer-name))))

(ert-deftest bcat-sentence-fetch-keeps-own-sections ()
  "30.10.: AS and MSA sentence files carry a `* Handout' section (the
input of handout-synopse.py, corrected in class, with the SG 2015
reference — put there because C-c u G rebuilds * Provided
Translations).  The rebuild from the old layout dropped every L1
section it did not know.  A section the tool does not write is kept
verbatim at the end — through the rebuild and every later landing,
never twice; the old machine sections are not carried over."
  (bcat-sentence-test--with-source
    (let ((bcat-sentence-templates nil))
      (bcat-sentence-test--create src))
    (let ((file (tibetan-sentence--filepath 9 folder src))
          (handout (concat "* Handout\n# Eingabe für handout-synopse.py\n"
                           "** Segment 38\n:PROPERTIES:\n:BO: 38\n:END:\n*** Skt.\nInexpressible.\n"
                           "** SG 2015 (Japanese, English draft)\n[Q] Why?\n")))
      (with-temp-buffer
        (insert-file-contents file)
        (goto-char (point-max))
        (insert "\n" handout)
        (write-region (point-min) (point-max) file nil 0))
      (bcat-sentence-test--with-stubs bcat-sentence-test--answer
        (bcat-sentence-test--fetch src)
        (let ((text (bcat-sentence-test--file-text src)))
          (should (equal "tibetan" (bcat-sentence-file-p file)))
          (should (string-match-p (regexp-quote (concat "* Footnotes\n\n" handout)) text))
          (should-not (string-match-p "^\\* Provided Translations\\|^\\* Tibetan Analysis\\|^\\* Reading" text)))
        ;; A later landing (C-u C-c u G) keeps it once.
        (cl-letf (((symbol-function 'y-or-n-p) (lambda (&rest _) t)))
          (tibetan-cascade-fetch (list :source src :sent-nums '(9) :label "Satz 9") t))
        (let ((text (bcat-sentence-test--file-text src)))
          (should (= 1 (cl-count-if (lambda (l) (equal l "* Handout")) (split-string text "\n"))))
          (should (string-suffix-p handout text)))))))

;; „Worum es geht“ (16.11.2026): an orientation in German at the head
;; of the file — what the sentence explains, what the commentator does,
;; questions for the discussion.

(defconst bcat-sentence-test--overview
  (concat "*Erklärt wird:* das Kompositum /anuttarāmṛtakulam/ aus Vers 1.1.\n\n"
          "1. /anuttara/: das Höchste.\n2. /amṛta/: gelesen als /a-mṛta/.\n\n"
          "*Der Kniff:* „tot“ bereitet das Wortspiel /a-mṛta/ vor.\n\n"
          "*Fragen für die Diskussion:*\n- Warum „tot“ statt „vergänglich“?\n- Wessen Körper?")
  "A * Worum es geht written by hand (Tantrāloka 1012, 16.11.).")

(defun bcat-sentence-test--put-overview (file before &optional body)
  "Insert * Worum es geht with BODY (default: the hand text) into FILE
before the L1 heading BEFORE — where the Tantrāloka files have it."
  (with-temp-buffer
    (insert-file-contents file)
    (goto-char (point-min))
    (re-search-forward (concat "^" (regexp-quote before) "$"))
    (goto-char (match-beginning 0))
    (insert "* Worum es geht\n" (or body bcat-sentence-test--overview) "\n\n")
    (write-region (point-min) (point-max) file nil 0)))

(defun bcat-sentence-test--overview-count (text)
  (cl-count "* Worum es geht" (split-string text "\n") :test #'equal))

(defconst bcat-sentence-test--outline
  (concat "#+TITLE: bDen gnyis — Gliederung\n\n"
          "* bDen gnyis: Gliederung\n\n"
          "** I. Die letzte Wahrheit\nSätze 8–10 · D 72a1–72a3\n\n"
          "Was die letzte Wahrheit ist: nichts, was sich sagen oder sehen ließe.\n\n"
          "- *8*: Nennt das Thema.\n"
          "- *9*: Vier Bestimmungen der letzten Wahrheit, alle verneinend\n  (wohl nach Nāgārjuna; nicht geprüft).\n"
          "- *10*: Folgerung.\n\n"
          "* Anhang: Ort im Ganzen je Satz\n\n"
          "#+NAME: ort-im-ganzen\n"
          "- 9: I. Letzte Wahrheit › vier Bestimmungen\n")
  "An outline for the source of `bcat-sentence-test--with-source'.")

(ert-deftest bcat-sentence-place-in-the-whole ()
  "20.11. (Carsten über die Tantrāloka-Sitzung: „Aus dem Anhang soll
jede Satzdatei eine Zeile ‚Ort im Ganzen‘ bekommen“ — where, „das
entscheidest du“): a sentence file shows where its sentence stands in
the whole — „*Ort im Ganzen:* …“ as the first line under * Text, from
the outline of its source (`bcat-outline-place'), in the rump and after
a fetch.  The line is the tool's: C-c u L sets it anew from the
outline (a changed outline shows at once, the file does not count as
edited by hand), twice the same; without an outline there is none."
  (bcat-sentence-test--with-source
    (let ((line "^\\* Text\n\\*Ort im Ganzen:\\* I\\. Letzte Wahrheit › vier Bestimmungen\n\n")
          (outline (expand-file-name "Gliederung-bden-cat.org" dir)))
      ;; no outline: no line
      (should-not (string-match-p "Ort im Ganzen" (bcat-sentence-test--create src)))
      (with-temp-file outline (insert bcat-sentence-test--outline))
      (bcat-sentence-test--with-stubs bcat-sentence-test--answer
        (bcat-sentence-test--fetch src))
      (let* ((file (tibetan-sentence--filepath 9 folder src))
             (text (bcat-sentence-test--text-of file)))
        (should (string-match-p line text))
        (should (= 1 (with-temp-buffer (insert text) (how-many "Ort im Ganzen" (point-min) (point-max)))))
        ;; C-c u L: the same file
        (should (bcat-relayout-file file))
        (should (equal text (bcat-sentence-test--text-of file)))
        ;; the outline changed: the line follows, the file is not „edited by hand“
        (with-temp-file outline
          (insert (replace-regexp-in-string "› vier Bestimmungen" "› vier Verneinungen"
                                            bcat-sentence-test--outline t t)))
        (should (bcat-relayout-file file))
        (let ((new (bcat-sentence-test--text-of file)))
          (should (string-match-p "^\\* Text\n\\*Ort im Ganzen:\\* I\\. Letzte Wahrheit › vier Verneinungen\n\n" new))
          (should (= 1 (with-temp-buffer (insert new) (how-many "Ort im Ganzen" (point-min) (point-max)))))
          (should-not (bcat-sentence-reviewed file))
          (should-not (string-match-p "CAT_REVIEWED" new)))
        ;; the outline gone: the line goes
        (delete-file outline)
        (should (bcat-relayout-file file))
        (should-not (string-match-p "Ort im Ganzen" (bcat-sentence-test--text-of file))))))
  ;; the Sanskrit file: the line before the recitation, read back as it stands
  (bcat-sentence-test--with-sa-source
    (with-temp-file (expand-file-name (concat "Gliederung-" (file-name-base src) ".org") (file-name-directory src))
      (insert "* Gliederung\n** I. Einleitung\nSatz 1007 · KSTS S. 3\n\nJayarathas Schlussvers der Einleitung.\n"))
    (bcat-sentence-test--create-n src 1007)
    (bcat-sentence-test--with-stubs (bcat-sentence-test--sa-answer)
      (bcat-sentence-test--fetch-n src 1007))
    (let* ((file (tibetan-sentence--filepath 1007 folder src))
           (text (bcat-sentence-test--text-of file)))
      (should (string-match-p "^\\* Text\n\\*Ort im Ganzen:\\* I\\. Einleitung\n\n#\\+begin_verse\n" text))
      (should (bcat-relayout-file file))
      (should (equal text (bcat-sentence-test--text-of file))))))

(ert-deftest bcat-sentence-fetch-with-outline ()
  "20.11. (Tantrāloka-Sitzung, auf Carstens Frage, ob die Gliederung
nach einem Neuabruf angepasst werden muss: „Die Gliederung geht beim
Abruf als Kontext mit … Widerspricht die neue Analyse dem Satzeintrag
der Gliederung …, meldet es das. Die Gliederung ändert es nicht
still“): a fetch for a source with an outline tells Claude where the
sentence stands — place, node, the outline's lines for the sentence and
its neighbours in the source — and asks for `outline_note'; what comes
back there stands in the status („Gliederung prüfen: …“), as does a
line of the outline that is still marked „wohl“ or „nicht geprüft“ —
the first analysis is the moment to check it.  The outline itself
stays as it is.  Without an outline the request is as before."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (when (get-buffer bcat-status-buffer-name) (kill-buffer bcat-status-buffer-name))
    ;; no outline: nothing of it in the request or the status
    (bcat-sentence-test--with-stubs bcat-sentence-test--answer
      (bcat-sentence-test--fetch src)
      (should-not (string-match-p "Outline of the text\\|outline_note" (cdr (car prompts))))
      (should-not (string-match-p "Gliederung" (with-current-buffer bcat-status-buffer-name (buffer-string)))))
    (let ((outline (expand-file-name "Gliederung-bden-cat.org" dir)))
      (with-temp-file outline (insert bcat-sentence-test--outline))
      (bcat-sentence-test--with-stubs
          (replace-regexp-in-string
           "\\`{" "{\"outline_note\": \"Der Satz nennt drei Bestimmungen, nicht vier.\", "
           bcat-sentence-test--answer t t)
        (cl-letf (((symbol-function 'y-or-n-p) (lambda (_q) t)))
          (tibetan-cascade-fetch (list :source src :sent-nums '(9) :label "Satz 9") t))
        (let ((user (cdr (car prompts)))
              (status (with-current-buffer bcat-status-buffer-name
                        (goto-char (point-max))
                        (buffer-substring (line-beginning-position 0) (point-max)))))
          (should (string-match-p "^Outline of the text (Gliederung, sa bcad) — where this sentence stands:$" user))
          (should (string-match-p "^Place: I\\. Letzte Wahrheit › vier Bestimmungen$" user))
          (should (string-match-p "^Section: I\\. Die letzte Wahrheit — Was die letzte Wahrheit ist" user))
          (should (string-match-p "^This sentence (9): Vier Bestimmungen der letzten Wahrheit" user))
          ;; the source has this one sentence: no neighbours (the lines of 8
          ;; and 10 are the outline's own; bcat-outline-request-block)
          (should-not (string-match-p "^Before\\|^After" user))
          (should (string-match-p "\"outline_note\"" user))
          (should (< (string-match "^Outline of the text" user) (string-match "^Sentence 9" user)))
          (should (string-match-p "Gliederung prüfen: Der Satz nennt drei Bestimmungen, nicht vier\\." status))
          (should (string-match-p "Zeile der Gliederung noch vorläufig („wohl“)" status))
          ;; the outline is not touched
          (should (equal bcat-sentence-test--outline (bcat-sentence-test--text-of outline))))))))

(ert-deftest bcat-sentence-fetch-hints-at-the-outline ()
  "20.11. (Carsten: the outline is „Teil des Workflows“ — a new work
gets it with its preparation): C-c u G for a document that has no
outline yet says so in its message and names the command that drafts
one, C-c u S; with an outline it says nothing of it."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (let* ((said '())
           (fetch (lambda ()
                    (setq said '())
                    (cl-letf* ((orig (symbol-function 'message))
                               ((symbol-function 'message)
                                (lambda (fmt &rest args)
                                  (when fmt (push (apply #'format fmt args) said))
                                  (apply orig fmt args)))
                               ((symbol-function 'y-or-n-p) (lambda (_q) t)))
                      (bcat-sentence-test--with-stubs bcat-sentence-test--answer
                        (tibetan-cascade-fetch (list :source src :sent-nums '(9) :label "Satz 9") t)))
                    (cl-find-if (lambda (m) (string-match-p "abgerufen" m)) said))))
      (should (string-match-p "abgerufen.* — noch keine Gliederung des Dokuments: C-c u S entwirft sie\\'"
                              (funcall fetch)))
      (with-temp-file (expand-file-name "Gliederung-bden-cat.org" dir) (insert bcat-sentence-test--outline))
      (should-not (string-match-p "Gliederung" (funcall fetch))))))

(ert-deftest bcat-sentence-reviewed-by-stamp ()
  "20.11. (Carsten über die Tantrāloka-Sitzung: fetches reset its
corrections three times — „ja, beides so machen“): a sentence file
knows whether its analysis was checked by hand.  The tool stamps what
it writes (#+CAT_WRITTEN: the md5 of the generated part — * Text and
* Philology, not the notes, not „Worum es geht“); a file whose
generated part no longer has that stamp was edited by hand and counts
as reviewed, as does one that says so (#+CAT_REVIEWED: date — set by
hand or with `bcat-sentence-mark-reviewed').  C-c u L keeps what it
finds: an edited file is marked reviewed and stamped anew, twice the
same; a mark stays.  A file from before the stamp (no #+CAT_WRITTEN)
is reviewed only when it says so."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (bcat-sentence-test--with-stubs bcat-sentence-test--answer
      (bcat-sentence-test--fetch src))
    (let* ((file (tibetan-sentence--filepath 9 folder src))
           (edit (lambda (from to)
                   (let ((text (bcat-sentence-test--text-of file)))
                     (should (string-match-p (regexp-quote from) text))
                     (with-temp-file file
                       (insert (replace-regexp-in-string (regexp-quote from) to text t t))))))
           (today (format-time-string "%Y-%m-%d")))
      ;; written by the tool: stamped, not reviewed
      (should (string-match-p "^#\\+CAT_TEMPLATE: tibetan\n#\\+CAT_WRITTEN: [0-9a-f]\\{32\\}$"
                              (bcat-sentence-test--text-of file)))
      (should-not (string-match-p "^#\\+CAT_REVIEWED" (bcat-sentence-test--text-of file)))
      (should-not (bcat-sentence-reviewed file))
      ;; C-c u L of an untouched file: the same file
      (let ((before (bcat-sentence-test--text-of file)))
        (should (bcat-relayout-file file))
        (should (equal before (bcat-sentence-test--text-of file))))
      ;; a note typed: not reviewed
      (funcall edit "* My Notes\n" "* My Notes\nEine Notiz.\n")
      (should-not (bcat-sentence-reviewed file))
      ;; a correction in the analysis: reviewed
      (funcall edit "*Structure:* no finite verb" "*Structure:* nominal predicate, no finite verb")
      (should (bcat-sentence-reviewed file))
      ;; C-c u L keeps it: marked, stamped anew, the correction there
      (should (bcat-relayout-file file))
      (let ((new (bcat-sentence-test--text-of file)))
        (should (string-match-p (concat "^#\\+CAT_TEMPLATE: tibetan\n#\\+CAT_REVIEWED: " today
                                        " (von Hand geändert)\n#\\+CAT_WRITTEN: [0-9a-f]\\{32\\}$")
                                new))
        (should (string-match-p "nominal predicate, no finite verb" new))
        (should (bcat-sentence-reviewed file))
        (should (bcat-relayout-file file))
        (should (equal new (bcat-sentence-test--text-of file))))
      ;; the mark by hand, on a file from before the stamp
      (with-temp-file file
        (insert (replace-regexp-in-string "^#\\+CAT_\\(?:REVIEWED\\|WRITTEN\\):.*\n" ""
                                          (bcat-sentence-test--text-of file))))
      (should-not (bcat-sentence-reviewed file))
      (funcall edit "#+CAT_TEMPLATE: tibetan\n" "#+CAT_TEMPLATE: tibetan\n#+CAT_REVIEWED: 2026-11-16\n")
      (should (equal "2026-11-16" (bcat-sentence-reviewed file)))
      (should (bcat-relayout-file file))
      (should (string-match-p "^#\\+CAT_REVIEWED: 2026-11-16\n#\\+CAT_WRITTEN: [0-9a-f]\\{32\\}$"
                              (bcat-sentence-test--text-of file)))
      ;; the command: sets the mark (today), with a prefix argument takes it away
      (with-temp-file file
        (insert (replace-regexp-in-string "^#\\+CAT_REVIEWED:.*\n" "" (bcat-sentence-test--text-of file))))
      (should-not (bcat-sentence-reviewed file))
      (with-current-buffer (find-file-noselect file)
        (unwind-protect
            (progn
              (revert-buffer t t t)
              (bcat-sentence-mark-reviewed)
              (should (equal today (bcat-sentence-reviewed file)))
              (let ((current-prefix-arg '(4))) (bcat-sentence-mark-reviewed t))
              (should-not (bcat-sentence-reviewed file)))
          (set-buffer-modified-p nil)
          (kill-buffer))))))

(ert-deftest bcat-sentence-fetch-protects-reviewed ()
  "20.11. (Carsten über die Tantrāloka-Sitzung: „ja, beides so machen“):
a new fetch of a reviewed sentence file (C-u C-c u G) no longer resets
the corrections in silence.  It sends the reviewed analysis with the
request — „The decisions in this reviewed analysis stand. Depart from
one only if you state explicitly why it is wrong.“ —, keeps the
reviewed file (analysis/.reviewed/<date> <name>.org, word for word),
names it in the new file (#+CAT_REVIEWED_BEFORE:; the new analysis is
not reviewed) and says in the status how many lines of the reviewed
version no longer stand (C-c u d shows them).  Until the new file is
reviewed itself the kept version stays the reference: the next fetch
sends it again and keeps no second copy.  A file nobody reviewed is
fetched as before."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    ;; the status of this test alone
    (when (get-buffer bcat-status-buffer-name) (kill-buffer bcat-status-buffer-name))
    (bcat-sentence-test--with-stubs bcat-sentence-test--answer
      (bcat-sentence-test--fetch src)
      (let* ((file (tibetan-sentence--filepath 9 folder src))
             (kept-dir (expand-file-name ".reviewed" (file-name-directory file)))
             (refetch (lambda ()
                        (setq prompts nil)
                        (cl-letf (((symbol-function 'y-or-n-p) (lambda (_q) t)))
                          (tibetan-cascade-fetch (list :source src :sent-nums '(9) :label "Satz 9") t))
                        (cdr (car prompts))))
             (status (lambda () (with-current-buffer bcat-status-buffer-name (buffer-string)))))
        ;; nobody reviewed it: as before
        (let ((user (funcall refetch)))
          (should-not (string-match-p "reviewed analysis" user))
          (should-not (file-exists-p kept-dir))
          (should-not (string-match-p "CAT_REVIEWED" (bcat-sentence-test--text-of file)))
          (should-not (string-match-p "geprüfte Fassung" (funcall status))))
        ;; a correction by hand
        (with-temp-file file
          (insert (replace-regexp-in-string (regexp-quote "*Structure:* no finite verb")
                                            "*Structure:* nominal predicate, no finite verb"
                                            (bcat-sentence-test--text-of file) t t)))
        (should (bcat-sentence-reviewed file))
        (let* ((reviewed (bcat-sentence-test--text-of file))
               (user (funcall refetch))
               (copies (directory-files kept-dir nil "\\.org\\'"))
               (new (bcat-sentence-test--text-of file)))
          ;; sent with the request
          (should (string-match-p
                   (regexp-quote (concat "The decisions in this reviewed analysis stand. "
                                         "Depart from one only if you state explicitly why it is wrong"))
                   user))
          (should (string-match-p "nominal predicate, no finite verb" user))
          (should (< (string-match "The decisions in this reviewed analysis stand" user)
                     (string-match "Sentence 9" user)))
          ;; kept, word for word
          (should (= 1 (length copies)))
          (should (string-match-p "\\`20[0-9-]\\{8\\} [0-9]\\{4\\} sent-009-bden\\.org\\'" (car copies)))
          (should (equal reviewed (bcat-sentence-test--text-of (expand-file-name (car copies) kept-dir))))
          ;; the new file: the answer's, not reviewed, naming the version before
          (should-not (string-match-p "nominal predicate" new))
          (should-not (string-match-p "^#\\+CAT_REVIEWED:" new))
          (should (string-match-p (concat "^#\\+CAT_REVIEWED_BEFORE: " (regexp-quote (concat ".reviewed/" (car copies))) "$")
                                  new))
          (should-not (bcat-sentence-reviewed file))
          (should (string-match-p "geprüfte Fassung: 1 Zeile anders — C-c u d" (funcall status)))
          ;; C-c u d: the kept version against the file
          (let ((shown nil))
            (cl-letf (((symbol-function 'diff) (lambda (old new &rest _) (setq shown (list old new)) nil)))
              (with-current-buffer (find-file-noselect file)
                (unwind-protect (bcat-sentence-show-departures)
                  (set-buffer-modified-p nil) (kill-buffer))))
            (should (equal (list (expand-file-name (car copies) kept-dir) file) shown)))
          ;; C-c u L keeps the pointer
          (should (bcat-relayout-file file))
          (should (string-match-p "^#\\+CAT_REVIEWED_BEFORE: \\.reviewed/20[0-9-]+ [0-9]+ sent-009-bden\\.org$" (bcat-sentence-test--text-of file)))
          ;; the next fetch: the kept version again, no second copy
          (let ((user (funcall refetch)))
            (should (string-match-p "The decisions in this reviewed analysis stand" user))
            (should (string-match-p "nominal predicate, no finite verb" user))
            (should (equal copies (directory-files kept-dir nil "\\.org\\'")))
            (should (string-match-p (concat "^#\\+CAT_REVIEWED_BEFORE: " (regexp-quote (concat ".reviewed/" (car copies))) "$")
                                    (bcat-sentence-test--text-of file)))))))))

(ert-deftest bcat-sentence-fetch-reports-self-corrections ()
  "5.12. (Prüfung MSA IX.64/65: „bhūte kṛdanta — actually gdv.“ in
print): the status of the fetch names the places where the answer takes
a statement back in the same breath; the file has the text as it came."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (bcat-sentence-test--with-stubs
        (replace-regexp-in-string "\"gloss\": \"invisible\""
                                  "\"gloss\": \"invisible\", \"note\": \"a noun — actually an adjective\""
                                  bcat-sentence-test--answer t t)
      (bcat-sentence-test--fetch src)
      (let ((status (with-current-buffer bcat-status-buffer-name (buffer-string))))
        (should (string-match-p "Text prüfen: Selbstkorrektur im Text: „a noun — actually an adjective“" status))))))

(ert-deftest bcat-sentence-fetch-reports-foreign-letters ()
  "20.11. (Tantrāloka-Sitzung: after a fetch TĀ 1012 read „kalayет“ —
Cyrillic е and т in a Sanskrit word; „Eine Prüfung auf fremde
Schriftzeichen nach dem Abruf wäre billig“): the status of the fetch
names the words of the answer that mix Latin with look-alike letters of
another script; nothing is changed in silence."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (bcat-sentence-test--with-stubs
        (replace-regexp-in-string "\"gloss\": \"invisible\"" "\"gloss\": \"invisibле\""
                                  bcat-sentence-test--answer t t)
      (bcat-sentence-test--fetch src)
      (let ((status (with-current-buffer bcat-status-buffer-name (buffer-string))))
        (should (string-match-p "Zeichen prüfen: invisibле" status))
        (should (string-match-p "invisibле" (bcat-sentence-test--file-text src)))))
    (bcat-sentence-test--with-stubs bcat-sentence-test--answer
      (cl-letf (((symbol-function 'y-or-n-p) (lambda (_q) t)))
        (tibetan-cascade-fetch (list :source src :sent-nums '(9) :label "Satz 9") t))
      (should-not (string-match-p "Zeichen prüfen"
                                  (with-current-buffer bcat-status-buffer-name
                                    (goto-char (point-max))
                                    (buffer-substring (line-beginning-position 0) (point-max))))))))

(ert-deftest bcat-sentence-sanskrit-checklist ()
  "20.11.: a Sanskrit fetch sends the tool's checklist
\(Templates/analysis/checklist-sanskrit.org — 23 rules, its comment
left out) in its system prompt; a list of its own in the folder of the
source replaces it (the cascade of the templates); a Tibetan source
gets none."
  (bcat-sentence-test--with-sa-source
    (let* ((sentence (bcat-sentence--sentence 1007 src))
           (sys (car (bcat-sentence--prompts sentence src nil)))
           (list (bcat-sentence--sanskrit-checklist src)))
      (should (= 23 (with-temp-buffer (insert list) (how-many "^[0-9]+\\. " (point-min) (point-max)))))
      (should-not (string-match-p "begin_comment\\|MASSGEBLICH" list))
      (should (string-match-p "^\\* Padapāṭha and sandhi$" list))
      (should (string-match-p "^Checklist — " sys))
      (should (string-match-p "^Padapāṭha and sandhi:$" sys))
      (should (string-match-p "^1\\. The padapāṭha gives every word in its pausa form" sys))
      (should (string-match-p "^5\\. /jananī/, /janaka/: √jan causative" sys))
      (should (string-match-p "^20\\. Spelling: bahuvrīhi, not bahuvīhi\\.$" sys))
      (should (string-match-p "^23\\. Do not correct the transmitted text silently" sys))
      ;; a list of the course's own replaces the tool's
      (let ((own (expand-file-name "Templates/analysis/checklist-sanskrit.org" (file-name-directory src))))
        (make-directory (file-name-directory own) t)
        (with-temp-file own (insert "#+begin_comment\nx\n#+end_comment\n* Own\n1. Only this rule.\n"))
        (let ((sys (car (bcat-sentence--prompts sentence src nil))))
          (should (string-match-p "^Own:\n1\\. Only this rule\\.$" sys))
          (should-not (string-match-p "√jan causative\\|bahuvīhi" sys))))))
  (bcat-sentence-test--with-source
    (should-not (string-match-p "Checklist"
                                (car (bcat-sentence--prompts (bcat-sentence--sentence 9 src) src nil))))))

(ert-deftest bcat-sentence-fetch-keeps-overview-in-front ()
  "16.11. (Tantrāloka 1009–1040): „Worum es geht“, written by hand
before the first section, must survive C-c u G — and C-u C-c u G —
word for word, once, and in its place — not after the Footnotes with
the file's other own sections.  Its place until 18.11.: in front.
Since then (Carsten: „als Drittes ‚Worum es geht‘“) the third part,
after * Philology — a text standing in front moves there."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (let ((file (tibetan-sentence--filepath 9 folder src))
          (front (concat "\n\n* Worum es geht\n" bcat-sentence-test--overview "\n\n* Working Translation\n")))
      (bcat-sentence-test--put-overview file "* Text")
      (bcat-sentence-test--with-stubs bcat-sentence-test--answer
        (bcat-sentence-test--fetch src)
        (let ((text (bcat-sentence-test--file-text src)))
          (should (string-match-p "^⟦38⟧ \\*Translation:\\*" text))
          (should (string-match-p (regexp-quote front) text))
          (should (< (string-match "^\\* Text$" text) (string-match "^\\* Philology$" text)
                     (string-match "^\\* Worum es geht$" text)))
          (should (= 1 (bcat-sentence-test--overview-count text))))
        (cl-letf (((symbol-function 'y-or-n-p) (lambda (&rest _) t)))
          (tibetan-cascade-fetch (list :source src :sent-nums '(9) :label "Satz 9") t))
        (let ((text (bcat-sentence-test--file-text src)))
          (should (string-match-p (regexp-quote front) text))
          (should (= 1 (bcat-sentence-test--overview-count text))))))))

(ert-deftest bcat-sentence-fetch-keeps-overview-sanskrit ()
  "The same in a Sanskrit file (Tantrāloka 1012): „Worum es geht“,
written in front, is the third part after C-c u G — after * Text (the
recitation) and * Philology."
  (bcat-sentence-test--with-sa-source
    (bcat-sentence-test--create-n src 1007)
    (bcat-sentence-test--put-overview (tibetan-sentence--filepath 1007 folder src) "* Text")
    (bcat-sentence-test--with-stubs (bcat-sentence-test--sa-answer)
      (bcat-sentence-test--fetch-n src 1007)
      (let ((text (bcat-sentence-test--file-text-n src 1007)))
        (should (string-match-p (regexp-quote "* Philology\n** ⟦685⟧\n") text))
        (should (string-match-p
                 (regexp-quote (concat "\n\n* Worum es geht\n" bcat-sentence-test--overview
                                       "\n\n* Working Translation\n"))
                 text))
        (should (string-match-p "\\`\\(?:#\\+.*\n\\)+\n\\* Text\n#\\+begin_verse\n" text))
        (should (= 1 (bcat-sentence-test--overview-count text)))))))

(defun bcat-sentence-test--with-overview (answer &optional subject)
  "ANSWER (JSON text) with an `overview' as its last field — SUBJECT its
subject (default: the compound of TĀ 1.1)."
  (let ((end (string-match "}[ \t\n]*\\'" answer)))
    (concat (substring answer 0 end)
            ", \"overview\": {\"subject\": \"" (or subject "das Kompositum /anuttarāmṛtakulam/ aus Vers 1.1.") "\","
            " \"steps\": [\"/anuttara/: das Höchste.\", \"/amṛta/: gelesen als /a-mṛta/.\"],"
            " \"move\": \"„tot“ bereitet das Wortspiel vor.\","
            " \"questions\": [\"Warum „tot“ statt „vergänglich“?\", \"Wessen Körper?\"]}}")))

(defun bcat-sentence-test--generated (&optional subject)
  "The text `bcat-sentence-test--with-overview' gives the section."
  (concat "*Erklärt wird:* " (or subject "das Kompositum /anuttarāmṛtakulam/ aus Vers 1.1.") "\n\n"
          "*Der Gedankengang:*\n1. /anuttara/: das Höchste.\n2. /amṛta/: gelesen als /a-mṛta/.\n\n"
          "*Der Kniff:* „tot“ bereitet das Wortspiel vor.\n\n"
          "*Fragen für die Diskussion:*\n- Warum „tot“ statt „vergänglich“?\n- Wessen Körper?"))

(defun bcat-sentence-test--section (text)
  "The section „Worum es geht“ of TEXT, from its heading up to the next
L1 heading."
  (and (string-match "^\\* Worum es geht\n\\(?:.\\|\n\\)*?\n\\(\\* \\)" text)
       (substring text (match-beginning 0) (match-beginning 1))))

(ert-deftest bcat-sentence-fetch-writes-overview ()
  "16.11.: C-c u G fills „Worum es geht“ from the answer's `overview' —
the third part since 18.11. (until then in front), marked as generated (:GENERATED_HASH: of its text).  A later
fetch replaces a generated section nobody touched; once it is changed
by hand it stays, and the mark is gone."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (let ((file (tibetan-sentence--filepath 9 folder src))
          (refetch (lambda (answer)
                     (bcat-sentence-test--with-stubs answer
                       (cl-letf (((symbol-function 'y-or-n-p) (lambda (&rest _) t)))
                         (tibetan-cascade-fetch (list :source src :sent-nums '(9) :label "Satz 9") t))))))
      (bcat-sentence-test--with-stubs (bcat-sentence-test--with-overview bcat-sentence-test--answer)
        (bcat-sentence-test--fetch src))
      (let ((text (bcat-sentence-test--text-of file))
            (generated (bcat-sentence-test--generated)))
        (should (string-match-p "^⟦38⟧ \\*Translation:\\*" text))
        (should (equal (concat "* Worum es geht\n:PROPERTIES:\n:GENERATED_HASH: "
                               (bcat-analysis-overview-hash generated) "\n:END:\n" generated "\n\n")
                       (bcat-sentence-test--section text)))
        (should (string-match-p "\n\n\\* Worum es geht\n\\(?:.\\|\n\\)*?\n\n\\* Working Translation\n" text))
        (should (< (string-match "^\\* Philology$" text) (string-match "^\\* Worum es geht$" text)))
        (should (equal (cons generated (bcat-analysis-overview-hash generated))
                       (bcat-sentence--overview text))))
      ;; untouched: the next answer's
      (funcall refetch (bcat-sentence-test--with-overview bcat-sentence-test--answer "die zweite Fassung."))
      (let ((text (bcat-sentence-test--text-of file))
            (generated (bcat-sentence-test--generated "die zweite Fassung.")))
        (should (equal (cons generated (bcat-analysis-overview-hash generated))
                       (bcat-sentence--overview text)))
        (should (= 1 (bcat-sentence-test--overview-count text))))
      ;; changed by hand: stays, whatever the answer says
      (with-temp-buffer
        (insert-file-contents file)
        (goto-char (point-min))
        (search-forward "die zweite Fassung.")
        (replace-match "die zweite Fassung, von mir ergänzt." t t)
        (write-region (point-min) (point-max) file nil 0))
      (funcall refetch (bcat-sentence-test--with-overview bcat-sentence-test--answer "die dritte Fassung."))
      (let ((text (bcat-sentence-test--text-of file)))
        (should (equal (concat "* Worum es geht\n"
                               (bcat-sentence-test--generated "die zweite Fassung, von mir ergänzt.") "\n\n")
                       (bcat-sentence-test--section text)))
        (should-not (string-match-p "GENERATED_HASH\\|dritte Fassung" text))))))

(ert-deftest bcat-sentence-segments-part-three-parts ()
  "18.11.: in a file of three parts the ⟦N⟧ translations with the
references per segment stand under ** Segment N in * Philology — the
part read for them begins at the first ** Segment N and ends with
* Philology; the marks of the tables and of the concepts before it do
not count (a file not analysed yet has none of the translations), nor
does what follows in „Worum es geht“.  A file of the earlier form: its
* Segments, as before."
  (let ((new (concat "* Text\n#+begin_verse\nཆོས།\nchos/\n#+end_verse\n\n* Philology\n⟦7⟧\n| a |\n\n"
                     "** Concepts\n⟦7⟧ c\n\n** Translations compared\n*Translation:* T\n\n"
                     "** Segment 7\n⟦7⟧ *Translation:* t\n\n** Segment 8\n\n*Structure:* s\n\n"
                     "* Worum es geht\n⟦7⟧ nicht hier\n\n* Working Translation\n"))
        (old (concat "* Text\n⟦7⟧\n| a |\n\n* Sentence\n** Concepts\n⟦7⟧ c\n\n"
                     "* Segments\n** Segment 7\n⟦7⟧ *Translation:* t\n\n* Working Translation\n")))
    (should (equal "** Segment 7\n⟦7⟧ *Translation:* t\n\n** Segment 8\n\n*Structure:* s\n\n"
                   (bcat-sentence--segments-part new)))
    (should (equal "** Segment 7\n⟦7⟧ *Translation:* t\n\n" (bcat-sentence--segments-part old)))
    ;; a rump of three parts without the segments' details: nothing
    (should (equal "" (bcat-sentence--segments-part "* Text\nx\n\n* Philology\n⟦7⟧\n| a |\n\n* Working Translation\n")))
    (should (member "Philology" bcat-sentence--tool-sections))))

(ert-deftest bcat-sentence-overview-mark-in-any-buffer ()
  "18.11. (trial run of C-c u L over the Sanskrit sentence files, from a
batch Emacs: TĀ 001 lost the drawer of its generated „Worum es geht“):
the mark of a generated section is its hash, whatever buffer is
current.  In a Lisp buffer (*scratch*: batch runs, emacsclient) a line
end is no whitespace for the regexp class \\S-, the mark came with the
line end, was not the hash of the text, the text counted as written by
hand — the next C-c u G would not have renewed it."
  (let* ((body "*Erklärt wird:* Vers 1.1.")
         (hash (bcat-analysis-overview-hash body))
         (text (concat "#+TITLE: x\n\n* Worum es geht\n:PROPERTIES:\n:GENERATED_HASH: " hash "\n:END:\n"
                       body "\n\n* Text\n")))
    (dolist (mode '(fundamental-mode emacs-lisp-mode))
      (with-temp-buffer
        (funcall mode)
        (should (equal (cons body hash) (bcat-sentence--overview text)))))))

(ert-deftest bcat-sentence-fetch-overview-keeps-hand-text ()
  "16.11. (Tantrāloka 1009–1040): „Am Inhalt meiner Handtexte bitte
nichts ändern“ — the section written by hand stays word for word when
the answer brings an overview of its own, at C-c u G and at C-u C-c u G."
  (bcat-sentence-test--with-sa-source
    (bcat-sentence-test--create-n src 1007)
    (let ((file (tibetan-sentence--filepath 1007 folder src))
          (hand (concat "* Worum es geht\n" bcat-sentence-test--overview "\n\n")))
      (bcat-sentence-test--put-overview file "* Text")
      (bcat-sentence-test--with-stubs (bcat-sentence-test--with-overview (bcat-sentence-test--sa-answer)
                                                                         "etwas ganz anderes.")
        (bcat-sentence-test--fetch-n src 1007)
        (should (string-match-p (regexp-quote "* Philology\n** ⟦685⟧\n") (bcat-sentence-test--text-of file)))
        (should (equal hand (bcat-sentence-test--section (bcat-sentence-test--text-of file))))
        (cl-letf (((symbol-function 'y-or-n-p) (lambda (&rest _) t)))
          (tibetan-cascade-fetch (list :source src :sent-nums '(1007) :label "Satz 1007") t))
        (should (equal hand (bcat-sentence-test--section (bcat-sentence-test--text-of file))))))))

(ert-deftest bcat-sentence-prompt-neighbours ()
  "16.11.: the overview may refer to the sentence before and after
\(„zweite Runde“, „Rückverweis auf 1016“) — the request gives both as
context, marked as not to be analysed: the Sanskrit as transmitted, the
Tibetan as it stands.  A sentence without neighbours gets no such
block."
  (bcat-sentence-test--with-sa-source
    (bcat-sentence-test--create-n src 1007)
    (bcat-sentence-test--create-n src 1008)
    (bcat-sentence-test--with-stubs (bcat-sentence-test--sa-answer)
      (bcat-sentence-test--fetch-n src 1007)
      (let ((user (cdr (car prompts))))
        (should (string-match-p
                 (regexp-quote (concat "Neighbouring sentences (context for the overview only — do not analyse them):\n"
                                       "Sentence 1008 (after): iha khalu śāstrādāv alaukikāśīrvādamukhena parāmṛśati\n\n"
                                       "Sentence 1007"))
                 user))
        (should-not (string-match-p "(before)" user)))
      (bcat-sentence-test--fetch-n src 1008)
      (let ((user (cdr (car prompts))))
        (should (string-match-p
                 (regexp-quote (concat "Sentence 1007 (before): atra madvāgaśaktāpi yanniyantraṇamullaset / "
                                       "tatpārameśvaraṃ śrīmanmahānandavijṛmbhitam // 7\n\nSentence 1008"))
                 user))
        (should-not (string-match-p "(after)" user)))))
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (bcat-sentence-test--with-stubs bcat-sentence-test--answer
      (bcat-sentence-test--fetch src)
      (should-not (string-match-p "Neighbouring sentences" (cdr (car prompts)))))))

(ert-deftest bcat-sentence-templates-overview-first ()
  "Every template of a sentence file and of a commentary document has
the section „Worum es geht“ with the field `overview', none without.
It is the third part, right after * Philology (Carsten: read first
when preparing, not needed in the reading) — in a sentence file since
18.11., in a commentary document since 22.11."
  (let ((bcat-template-directory
         (expand-file-name "../Templates/analysis"
                           (file-name-directory (locate-library "bcat-sentence-test")))))
    (dolist (name '("tibetan" "sanskrit" "bilingual" "bilingual-tibetan" "commentary"))
      (let* ((with (bcat-template-render-named name '((overview . "Erste Zeile.\n\n- Frage?"))))
             (without (bcat-template-render-named name '()))
             (l1 (let ((pos 0) (out '()))
                   (while (string-match "^\\* \\(.*\\)$" with pos)
                     (push (match-string 1 with) out)
                     (setq pos (match-end 0)))
                   (nreverse out))))
        (ert-info ((format "Vorlage %s" name))
          (should (equal '("Philology" "Worum es geht" "Working Translation")
                         (seq-take (member "Philology" l1) 3)))
          ;; (an empty * Philology — no sentences in this context —
          ;; leaves no blank line before it in the commentary's)
          (should (string-match-p "\n\n?\\* Worum es geht\nErste Zeile\\.\n\n- Frage\\?\n\n\\* " with))
          (should-not (string-match-p "Worum es geht" without)))))))

(ert-deftest bcat-sentence-fetch-keeps-reference-text ()
  "28.10., bDen 9: Claude copied Lindtner's verse without his note, and
the note was gone from the file.  The paragraphs under Translations
compared are the reference texts as given (note included); only the
bold marks come from the answer."
  (bcat-sentence-test--with-source
    (with-temp-file (expand-file-name "refs.org" dir)
      (insert "#+TITLE: Lindtner 1981, versweise\n\n** Sentence 9\n*** Lindtner 1981\n"
              "[It is also] inexpressible (avācya) and invisible (adraṣṭavya). [fn:l9]\n\n"
              "[fn:l9] Lindtner 1981, S. 197: Eimer's \"Befleckungen\" is wrong.\n"))
    (bcat-sentence-test--create src)
    ;; As on 28.10.: the answer still carries its own copy of the
    ;; reference — without the note.
    (bcat-sentence-test--with-stubs
        (replace-regexp-in-string
         (regexp-quote " \"comparison\": \"\"}")
         (concat " \"references\": [{\"name\": \"Lindtner 1981\", \"text\":"
                 " \"[It is also] inexpressible (avācya) and invisible (adraṣṭavya).\"}],"
                 " \"comparison\": \"\"}")
         bcat-sentence-test--answer t t)
      (bcat-sentence-test--fetch src))
    ;; The note stays — since 1.11. at the end of Translations compared,
    ;; where the next heading ends the footnote (SDA 10: in the middle
    ;; it swallowed the paragraphs after it).
    (let ((text (bcat-sentence-test--file-text src)))
      (should (string-match-p
               (regexp-quote (concat "*Lindtner 1981:* [It is also] inexpressible (avācya) and "
                                     "invisible (adraṣṭavya). [fn:l9]\n\n"))
               text))
      (should (string-match-p
               ;; 18.11.: the machine translation last, under its heading
               (regexp-quote (concat "\n\n[fn:l9] Lindtner 1981, S. 197: Eimer's \"Befleckungen\" is wrong.\n\n"
                                     "*** DharmaMitra (machine translation, for completeness)\n*DharmaMitra:* "))
               text)))))

(ert-deftest bcat-sentence-fetch-unreadable-answer-keeps-file ()
  "An answer without a readable JSON object changes nothing; the hook
for C-c u H does not run."
  (bcat-sentence-test--with-source
    (let ((before (bcat-sentence-test--create src))
          (bcat-analysis-response-directory (expand-file-name "responses" dir)))
      (bcat-sentence-test--with-stubs "Sorry, I cannot help with that."
        (bcat-sentence-test--fetch src)
        (should (= 1 submits))
        (should-not done)
        (should (equal before (bcat-sentence-test--file-text src)))))))

(ert-deftest bcat-sentence-fetch-unreadable-answer-is-kept ()
  "28.10., Satz 9: „Antwort … nicht lesbar“ and the answer was gone —
nothing to diagnose.  An unreadable answer is saved under
`bcat-analysis-response-directory' (sentence file name + time), and
the message names the JSON error and that file."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (let* ((bcat-analysis-response-directory (expand-file-name "responses" dir))
           (answer "{\"segments\": [], \"t\": 1 2}")
           (messages '()))
      (cl-letf (((symbol-function 'message)
                 (lambda (fmt &rest args)
                   (push (apply #'format-message fmt args) messages))))
        (bcat-sentence-test--with-stubs answer
          (bcat-sentence-test--fetch src)))
      (let ((saved (directory-files bcat-analysis-response-directory t
                                    "\\`sent-009-bden-.*\\.txt\\'")))
        (should (= 1 (length saved)))
        (should (equal answer (with-temp-buffer
                                (insert-file-contents (car saved))
                                (buffer-string))))
        (should (cl-some (lambda (m)
                           (and (string-match-p "nicht lesbar" m)
                                (string-match-p "JSON-Fehler bei Zeichen 25" m)
                                (string-match-p (regexp-quote (car saved)) m)))
                         messages))))))

(ert-deftest bcat-sentence-fetch-respects-defer-mt ()
  "#+TIBETAN_DEFER_MT: t (Portfolio) — no request at all."
  (bcat-sentence-test--with-source
    (with-temp-file src
      (insert (replace-regexp-in-string
               "#\\+TIBETAN_LAYOUT: cascade\n"
               "#+TIBETAN_LAYOUT: cascade\n#+TIBETAN_DEFER_MT: t\n"
               bcat-sentence-test--source)))
    (bcat-sentence-test--with-stubs bcat-sentence-test--answer
      (bcat-sentence-test--fetch src)
      (should (= 0 submits)))))

(ert-deftest bcat-sentence-fetch-state ()
  "What C-c u G still has to do for a template file: `full' while a
segment has no ⟦N⟧ translation, nil when complete, `align' when a
reference was added under Translations compared that no segment shows."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (let ((file (tibetan-sentence--filepath 9 folder src)))
      (should (eq 'full (bcat-sentence-fetch-state file '(38 39))))
      (bcat-sentence-test--with-stubs bcat-sentence-test--answer
        (bcat-sentence-test--fetch src))
      (should-not (bcat-sentence-fetch-state file '(38 39)))
      (with-temp-buffer
        (insert-file-contents file)
        (bcat-sentence-test--goto-compared-end)
        (insert "*Ruegg 1981:* A newly added rendering.\n\n")
        (write-region (point-min) (point-max) file nil 0))
      (should (eq 'align (bcat-sentence-fetch-state file '(38 39)))))))

(ert-deftest bcat-sentence-machine-translation-is-never-unaligned ()
  "22.11., MSA XI.15–20: five verses analysed in the morning were sent to
Claude again by the next C-c u G, both files of each pair.  Since 18.11.
the machine translation is no reference („Dharma Mitra ist inzwischen
für mich keine Referenz mehr“): it stands last under Translations
compared, under a heading of its own, and no segment shows it any more
— but it still counted as „a reference no segment shows“, so EVERY
analysed file was in the state `align'.  The test of that state had
not seen it: its answer still carried DharmaMitra in the segments.  A
machine translation alone is no reason for that state; a reference
added by hand still is."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (let ((file (tibetan-sentence--filepath 9 folder src))
          ;; the answer as it comes since 18.11.: no machine translation
          ;; among the references of a segment
          (answer (replace-regexp-in-string
                   "{\"name\": \"DharmaMitra\", \"text\": \"[^\"]*\"}" ""
                   (replace-regexp-in-string
                    ",[ \n]*{\"name\": \"DharmaMitra\", \"text\": \"[^\"]*\"}" ""
                    bcat-sentence-test--answer t t)
                   t t)))
      (bcat-sentence-test--with-stubs answer
        (bcat-sentence-test--fetch src))
      (let ((text (bcat-sentence-test--file-text src)))
        (should (string-match-p "^\\*DharmaMitra:\\* " text))
        (should-not (string-match-p "^\\*DharmaMitra:\\* "
                                    (bcat-sentence--segments-part text))))
      (should (assoc "DharmaMitra" (bcat-sentence--compared file)))
      (should-not (bcat-sentence-fetch-state file '(38 39)))
      ;; a second C-c u G: nothing sent
      (bcat-sentence-test--with-stubs answer
        (bcat-sentence-test--fetch src)
        (should (= 0 submits)))
      ;; a reference added by hand: that is to be placed
      (with-temp-buffer
        (insert-file-contents file)
        (bcat-sentence-test--goto-compared-end)
        (insert "*Ruegg 1981:* A newly added rendering.\n\n")
        (write-region (point-min) (point-max) file nil 0))
      (should (assoc "Ruegg 1981" (bcat-sentence--unaligned file)))
      (should (eq 'align (bcat-sentence-fetch-state file '(38 39)))))))

;; ----------------------------------------------------------------------------
;; Step 3c — a reference added by hand gets its segment parts
;; ----------------------------------------------------------------------------

(defconst bcat-sentence-test--align-answer
  (concat "{\"segments\": ["
          "{\"num\": 38, \"references\": [{\"name\": \"Ruegg 1981\", \"text\": \"*Unsayable* and unseen,\"}],"
          " \"shift\": \"Ruegg 1981: modal „unsayable“ for „indescribable“\"},"
          "{\"num\": 39, \"references\": [{\"name\": \"Ruegg 1981\", \"text\": \"unchanging, unconditioned.\"}], \"shift\": \"\"}],"
          " \"comparison\": \"Ruegg reads a modal nuance.\"}")
  "Alignment answer for the reference Ruegg 1981 added by hand.")

(defun bcat-sentence-test--goto-compared-end ()
  "Point to the end of the translations under Translations compared in
the current buffer — where a reference is added by hand: before the
next heading (the points for the discussion, since 18.11.; else the
next section)."
  (goto-char (point-min))
  (re-search-forward "^\\*\\* Translations compared$")
  (re-search-forward "^\\*+ ")
  (beginning-of-line))

(defun bcat-sentence-test--add-reference (file name text)
  "Add the paragraph *NAME:* TEXT under Translations compared of FILE."
  (with-temp-buffer
    (insert-file-contents file)
    (bcat-sentence-test--goto-compared-end)
    (insert (format "*%s:* %s\n\n" name text))
    (write-region (point-min) (point-max) file nil 0)))

(ert-deftest bcat-sentence-align-merge-three-parts ()
  "18.11.: a reference added by hand gets its segment parts in a file of
three parts too — the new part goes into the segment's block under
** Segment N of * Philology, not to the mark of its table or of its
concept before; the comparison's sentence after the references under
Translations compared."
  (let* ((text (concat "* Text\n#+begin_verse\nབརྗོད།\nbrjod/\n#+end_verse\n\n"
                       "* Philology\n⟦38⟧\n| t |\n\n→ Own one.\n\n*Translation:* Own.\n\n"
                       "** Concepts\n⟦38⟧ *brjod* — to say\n\n"
                       "** Translations compared\n*Translation:* Own.\n\n*Ruegg 1981:* Unsayable and unseen, unchanging.\n\n"
                       "** Segment 38\n⟦38⟧ *Translation:* Own one.\n\n*Structure:* s\n\n"
                       "** Segment 39\n⟦39⟧ *Translation:* Own two.\n\n"
                       "* Worum es geht\n⟦38⟧ steht auch hier.\n\n* Working Translation\n"))
         (out (bcat-sentence--align-merge text (bcat-analysis-parse bcat-sentence-test--align-answer))))
    (should (string-match-p (regexp-quote "* Philology\n⟦38⟧\n| t |\n\n→ Own one.\n") out))
    (should (string-match-p (regexp-quote "** Concepts\n⟦38⟧ *brjod* — to say\n\n") out))
    (should (string-match-p
             (regexp-quote "** Segment 38\n⟦38⟧ *Translation:* Own one. \\\\\n*Ruegg 1981:* *Unsayable* and unseen,")
             out))
    (should (string-match-p (regexp-quote "⟦39⟧ *Translation:* Own two. \\\\\n*Ruegg 1981:* unchanging, unconditioned.\n") out))
    (should (string-match-p (regexp-quote "Ruegg reads a modal nuance.\n\n** Segment 38\n") out))
    (should (string-match-p (regexp-quote "* Worum es geht\n⟦38⟧ steht auch hier.\n\n* Working Translation\n") out))))

(ert-deftest bcat-sentence-compared-machine-last ()
  "18.11.: the machine translation stands last under Translations
compared, under a heading of its own — it is still one of the
references of the file (its text whole, every paragraph), and one
fetched later (30.10.: the daily limit) is added there, the heading
with it."
  (bcat-sentence-test--with-source
    (let ((file (expand-file-name "sent-009-x.org" dir)))
      (with-temp-file file
        (insert "* Philology\n** Translations compared\n*Translation:* T\n\n*Lindtner 1981:* L.\n\n"
                "*** Discussion points\nNone: the translations agree in substance.\n\n"
                "*** DharmaMitra (machine translation, for completeness)\n*DharmaMitra:* One.\n\nTwo.\n\n"
                "** Segment 38\n⟦38⟧ *Translation:* t\n"))
      (should (equal '(("Translation" . "T") ("Lindtner 1981" . "L.") ("DharmaMitra" . "One.\n\nTwo."))
                     (bcat-sentence--compared file)))
      ;; a reference pasted at the very end of the section counts too
      (with-temp-buffer
        (insert-file-contents file)
        (goto-char (point-min))
        (re-search-forward "^\\*\\* Segment 38$")
        (beginning-of-line)
        (insert "*Ruegg 1981:* Pasted last.\n\n")
        (write-region (point-min) (point-max) file nil 0))
      (should (equal '(("Translation" . "T") ("Lindtner 1981" . "L.") ("DharmaMitra" . "One.\n\nTwo.")
                       ("Ruegg 1981" . "Pasted last."))
                     (bcat-sentence--compared file)))
      ;; added later
      (with-temp-file file
        (insert "* Philology\n** Translations compared\n*Translation:* T\n\n*Lindtner 1981:* L.\n\n"
                "*** Discussion points\nNone: the translations agree in substance.\n\n"
                "** Segment 38\n⟦38⟧ *Translation:* t\n"))
      (bcat-sentence--add-compared file "DharmaMitra" "It is supreme.")
      (bcat-sentence--add-compared file "Ruegg 1981" "R.")
      (let ((text (bcat-sentence-test--text-of file)))
        (should (string-match-p
                 (regexp-quote (concat "*Lindtner 1981:* L.\n\n*Ruegg 1981:* R.\n\n*** Discussion points\n"
                                       "None: the translations agree in substance.\n\n"
                                       "*** DharmaMitra (machine translation, for completeness)\n"
                                       "*DharmaMitra:* It is supreme.\n\n** Segment 38\n"))
                 text))
        (should (equal '("Translation" "Lindtner 1981" "Ruegg 1981" "DharmaMitra")
                       (mapcar #'car (bcat-sentence--compared file))))))))

(ert-deftest bcat-sentence-renamed-reference-is-not-hand-added ()
  "3.12. (MSA IX: „Dharmachakra 2014 (Vers)“ → „… (verse)“): a block of
the reference file renamed, its text unchanged — the copy the sentence
file still has under the old name is no reference added by hand (it was
sent a second time, under the old name); the marks of a fetch and the
paragraph mark „Verse:“ do not hide it.  Another text under a name the
reference file does not have still is one."
  (let ((current '(("Thurman 2004" . "Verse: [T] Through art.\n\nBhāṣya: [T] The emanation body.")
                   ("Dharmachakra 2014 (verse)" . "As it always displays creativity,\nGreat enlightenment. [x.64]")
                   ("Padmakara 2018 (verse)" . "Verse: [P X.64]\nBy constantly displaying.\n\nBhāṣya: none")))
        (stored '(("Translation" . "Own.")
                  ("Thurman 2004" . "[T (Textebene)] Through art. The emanation body.")
                  ("Dharmachakra 2014 (Vers)" . "As it always displays *creativity*,\nGreat  enlightenment. [x.64]")
                  ("Padmakara 2018 (Vers)" . "[P X.64]\nBy constantly displaying.")
                  ("Nagao 1958" . "Wie der Mond.")
                  ("DharmaMitra" . "Through continually revealing."))))
    (should (equal '(("Dharmachakra 2014 (Vers)" . "Dharmachakra 2014 (verse)")
                     ("Padmakara 2018 (Vers)" . "Padmakara 2018 (verse)"))
                   (bcat-sentence--renamed-references current stored)))
    (should (equal '(("Nagao 1958" . "Wie der Mond."))
                   (bcat-sentence--extra-references current stored)))
    ;; nothing renamed: as before
    (should-not (bcat-sentence--renamed-references current '(("Thurman 2004" . "x") ("Nagao 1958" . "y"))))
    (should (equal '(("Nagao 1958" . "y"))
                   (bcat-sentence--extra-references current '(("Thurman 2004" . "x") ("Nagao 1958" . "y")))))))

(ert-deftest bcat-sentence-renamed-reference-sent-once ()
  "The references C-c u G sends for a file fetched before a block of the
reference file was renamed: the block once, under its new name."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--with-stubs bcat-sentence-test--answer
      (bcat-sentence-test--fetch src))
    (let ((file (tibetan-sentence--filepath 9 folder src)))
      (should (equal '("Lindtner 1981") (mapcar #'car (bcat-sentence--references-for file 9 src))))
      (with-temp-file (expand-file-name "refs.org" dir)
        (insert (replace-regexp-in-string "Lindtner 1981$" "Lindtner 1981 (verse)" bcat-sentence-test--refs t t)))
      (should (equal '("Lindtner 1981 (verse)")
                     (mapcar #'car (bcat-sentence--references-for file 9 src)))))))

(ert-deftest bcat-sentence-compared-stops-at-the-units ()
  "The references under Translations compared are the *NAME:* paragraphs
above the units of the comparison (*** Overview …, 2.11.).  5.11., TĀ
1.1: the decisions of an earlier comparison (*Entscheidungen:* in its
*** Übersetzungsvorschlag) were read as a reference — sent to Claude as
„E = Entscheidungen“, in TĀ 1006 placed per segment."
  (let ((file (make-temp-file "bcat-compared" nil ".org")))
    (unwind-protect
        (progn
          (with-temp-file file
            (insert "* Sentence\n** Translations compared\n"
                    "*Translation:* Own.\n\n*Dyczkowski 2023:* D.\n\n*DharmaMitra:* DM.\n\n"
                    "*** Übersicht\nSigel: C = Translation (oben)\n\n"
                    "*** Übersetzungsvorschlag\n*Vorschlag:*\n#+begin_quote\nP.\n#+end_quote\n\n"
                    "*Entscheidungen:* Einheit 5: gupta „bewahrt“.\n\n"
                    "*** Die Stellen im Einzelnen\n**** 1. /x/ — gelb\n*Befund:* b\n\n"
                    "*Gewicht:* g\n\n"
                    "* Segments\n"))
          (should (equal '(("Translation" . "Own.") ("Dyczkowski 2023" . "D.") ("DharmaMitra" . "DM."))
                         (bcat-sentence--compared file))))
      (delete-file file))))

(ert-deftest bcat-sentence-own-translations-labelled ()
  "The own translation of a segment is read with or without its
„*Translation:*“ label (29.10.; the files of 28.10. have none) — the
alignment request gets the bare sentence."
  (should (equal '((38 . "Inexpressible,") (39 . "unchanging."))
                 (bcat-sentence--own-translations
                  (concat "⟦38⟧ *Translation:* Inexpressible, \\\\\n"
                          "*Lindtner 1981:* x\n\n⟦39⟧ unchanging.\n")))))

(ert-deftest bcat-sentence-align-merge ()
  "The pure merge: the new reference's part goes into each segment's
translation block after the existing references, its „→“ line after
the existing ones, every line but the last with the org line break; the
plain paragraph under Translations compared becomes the marked one; the
comparison sentence is added; nothing else changes."
  (let* ((text (concat "* Segments\n** Segment 38\n| t |\n\n"
                       "⟦38⟧ Own. \\\\\n*Lindtner 1981:* L. \\\\\n→ Lindtner 1981: x\n\n"
                       "*Structure:* s\n\n"
                       "** Segment 39\n| t |\n\n⟦39⟧ Own two.\n\n"
                       "* Sentence\n** Grammar\nG\n\n** Translations compared\n"
                       "*Translation:* Own. Own two.\n\n*Lindtner 1981:* L.\n\n"
                       "*Ruegg 1981:* Unsayable and unseen, unchanging, unconditioned.\n\n"
                       "* Working Translation\n"))
         (out (bcat-sentence--align-merge text (bcat-analysis-parse bcat-sentence-test--align-answer))))
    (should (string-match-p
             (regexp-quote (concat "⟦38⟧ Own. \\\\\n*Lindtner 1981:* L. \\\\\n*Ruegg 1981:* *Unsayable* and unseen, \\\\\n"
                                   "→ Lindtner 1981: x \\\\\n→ Ruegg 1981: modal „unsayable“ for „indescribable“\n\n*Structure:* s"))
             out))
    (should (string-match-p (regexp-quote "⟦39⟧ Own two. \\\\\n*Ruegg 1981:* unchanging, unconditioned.\n\n* Sentence") out))
    (should (string-match-p (regexp-quote "*Ruegg 1981:* *Unsayable* and unseen, unchanging, unconditioned.\n\nRuegg reads a modal nuance.\n\n* Working Translation") out))
    (should (string-match-p (regexp-quote "*Lindtner 1981:* L.\n\n*Ruegg") out))
    (should (string-match-p "^\\*Structure:\\* s$" out))))

(ert-deftest bcat-sentence-align-merge-new-layout ()
  "31.10., the order of TĀ 1006: ⟦N⟧ labels the tables under * Text and
the concepts under * Sentence too, and * Sentence comes before
* Segments.  The new reference's part still goes into the segment's
translation block under * Segments; tables and concepts stay as they
are."
  (let* ((text (concat "* Text\n⟦38⟧\n| t |\n\n*Translation:* Own.\n\n"
                       "* Sentence\n** Grammar\nG\n\n** Concepts\n⟦38⟧ *term* — a note.\n\n"
                       "** Translations compared\n*Translation:* Own. Own two.\n\n*Lindtner 1981:* L.\n\n"
                       "*Ruegg 1981:* Unsayable and unseen, unchanging, unconditioned.\n\n"
                       "* Segments\n** Segment 38\n⟦38⟧ Own. \\\\\n*Lindtner 1981:* L.\n\n*Structure:* s\n\n"
                       "** Segment 39\n⟦39⟧ Own two.\n\n"
                       "* Working Translation\n"))
         (out (bcat-sentence--align-merge text (bcat-analysis-parse bcat-sentence-test--align-answer))))
    (should (string-match-p (regexp-quote "** Concepts\n⟦38⟧ *term* — a note.\n\n") out))
    (should (string-match-p (regexp-quote "* Text\n⟦38⟧\n| t |\n") out))
    (should (string-match-p
             (regexp-quote (concat "⟦38⟧ Own. \\\\\n*Lindtner 1981:* L. \\\\\n*Ruegg 1981:* *Unsayable* and unseen, \\\\\n"
                                   "→ Ruegg 1981: modal „unsayable“ for „indescribable“\n\n*Structure:* s"))
             out))
    (should (string-match-p (regexp-quote "Ruegg reads a modal nuance.\n\n* Segments") out))))

(ert-deftest bcat-sentence-align-merge-footnotes-last ()
  "The comparison sentence of a reference added by hand goes before the
footnote definitions at the end of Translations compared — after one it
would be swallowed into the footnote (SDA 10, 1.11.)."
  (let* ((text (concat "* Sentence\n** Translations compared\n"
                       "*Translation:* Own. Own two.\n\n*Lindtner 1981:* L. [fn:l]\n\n"
                       "*Ruegg 1981:* Unsayable and unseen, unchanging, unconditioned.\n\n"
                       "[fn:l] Lindtner's note.\n\n"
                       "* Segments\n** Segment 38\n⟦38⟧ Own.\n\n** Segment 39\n⟦39⟧ Own two.\n"))
         (out (bcat-sentence--align-merge text (bcat-analysis-parse bcat-sentence-test--align-answer))))
    (should (string-match-p (regexp-quote "Ruegg reads a modal nuance.\n\n[fn:l] Lindtner's note.\n\n* Segments") out))))

(ert-deftest bcat-sentence-align-merge-before-units ()
  "2.11.: Translations compared has the units of the comparison below the
translations (*** Übersicht …).  The marked paragraph of a reference
added by hand and its comparison sentence stay above them, the footnote
definitions after them; the units stay as they are."
  (let* ((text (concat "* Sentence\n** Translations compared\n"
                       "*Translation:* Own. Own two.\n\n*Lindtner 1981:* L. [fn:l]\n\n"
                       "*Ruegg 1981:* Unsayable and unseen, unchanging, unconditioned.\n\n"
                       "[fn:l] Lindtner's note.\n\n"
                       "*** Übersicht\nSigel: C = Translation (oben), L = Lindtner 1981\n\n"
                       "*** Die Stellen im Einzelnen\n**** 1. /brjod du med pa/ — gelb\n*Befund:* b\n\n"
                       "* Segments\n** Segment 38\n⟦38⟧ Own.\n\n** Segment 39\n⟦39⟧ Own two.\n"))
         (out (bcat-sentence--align-merge text (bcat-analysis-parse bcat-sentence-test--align-answer))))
    (should (string-match-p (regexp-quote "*Ruegg 1981:* *Unsayable* and unseen, unchanging, unconditioned.\n\nRuegg reads a modal nuance.\n\n[fn:l] Lindtner's note.\n\n*** Übersicht\n") out))
    (should (string-match-p (regexp-quote "*** Die Stellen im Einzelnen\n**** 1. /brjod du med pa/ — gelb\n*Befund:* b\n\n* Segments") out))))

(ert-deftest bcat-sentence-fetch-aligns-added-reference ()
  "Carsten: „Wenn ich weitere Vergleichsübersetzungen einfüge
funktioniert das dann automatisch bei C-c u G?“ — yes: a filled file
with a reference added under Translations compared gets ONE small
request (the new reference, the segments with their translations — no
DharmaMitra, no full analysis); the parts land in the segments, the
file is complete afterwards, the hook (C-c u H) runs."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (let ((file (tibetan-sentence--filepath 9 folder src)))
      (bcat-sentence-test--with-stubs bcat-sentence-test--answer
        (bcat-sentence-test--fetch src))
      (bcat-sentence-test--add-reference file "Ruegg 1981"
                                         "Unsayable and unseen, unchanging, unconditioned.")
      (let ((dm-calls 0))
        (bcat-sentence-test--with-stubs bcat-sentence-test--align-answer
          (cl-letf (((symbol-function 'tibetan-dharmamitra-api-chat-translate)
                     (lambda (&rest _) (cl-incf dm-calls) "DM")))
            (bcat-sentence-test--fetch src))
          (should (= 1 submits))
          (should (= 0 dm-calls))
          (let ((user (cdr (car prompts))))
            (should (string-match-p "=== Ruegg 1981 ===\nUnsayable" user))
            (should-not (string-match-p "=== Lindtner 1981 ===" user))
            (should (string-match-p "Translation: Indescribable and invisible," user)))
          (let ((text (bcat-sentence-test--file-text src)))
            (should (string-match-p (regexp-quote "*Ruegg 1981:* *Unsayable* and unseen, \\\\") text))
            (should (string-match-p "^→ Ruegg 1981: modal" text)))
          (should-not (bcat-sentence-fetch-state file '(38 39)))
          (should (equal (list file) done)))))))

(defconst bcat-sentence-test--dm-align-answer
  (concat "{\"segments\": ["
          "{\"num\": 38, \"references\": [{\"name\": \"DharmaMitra\", \"text\": \"Inexpressible and invisible,\"}], \"shift\": \"\"},"
          "{\"num\": 39, \"references\": [{\"name\": \"DharmaMitra\", \"text\": \"unchanging and unconditioned\"}], \"shift\": \"\"}],"
          " \"comparison\": \"\"}")
  "Alignment answer placing DharmaMitra's translation.")

(defun bcat-sentence-test--without-dm (file)
  "Remove every DharmaMitra paragraph and line from FILE."
  (let ((text (bcat-sentence-test--text-of file)))
    (with-temp-file file
      (insert (replace-regexp-in-string "^\\*DharmaMitra:\\*.*\\(?:\n\\|\\'\\)" "" text)))))

(ert-deftest bcat-sentence-fetch-fills-missing-dharmamitra ()
  "Carsten 30.10.: „C-c u G sollte Dharma Mitra ggf. auch Claude
abholen, wenn sie leer sind.“  TĀ 1000–1007 were analysed while
DharmaMitra's daily limit held — complete, but without DharmaMitra, and
C-c u G called them complete.  Such a file is `dm': C-c u G fetches
DharmaMitra alone and places it with ONE small alignment request (no
new analysis); the file is complete afterwards, the hook (C-c u H) runs.
While the limit holds: no Claude request, the status says why."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (let ((file (tibetan-sentence--filepath 9 folder src)))
      (bcat-sentence-test--with-stubs bcat-sentence-test--answer
        (bcat-sentence-test--fetch src))
      (bcat-sentence-test--without-dm file)
      (should (eq 'dm (bcat-sentence-fetch-state file '(38 39))))
      ;; The limit holds: nothing for Claude.
      (let ((bcat-status-show nil) (bcat-status--entries (make-hash-table :test 'equal)))
        (bcat-sentence-test--with-stubs bcat-sentence-test--dm-align-answer
          (cl-letf (((symbol-function 'tibetan-dharmamitra-api-chat-translate) (lambda (&rest _) nil))
                    ((symbol-function 'tibetan-dharmamitra-api-limit-reached-p) (lambda () t)))
            (bcat-sentence-test--fetch src))
          (should (= 0 submits))
          (should (string-match-p "DharmaMitra: Tageslimit erreicht"
                                  (with-current-buffer bcat-status-buffer-name (buffer-string))))
          (kill-buffer bcat-status-buffer-name)))
      (should (eq 'dm (bcat-sentence-fetch-state file '(38 39))))
      ;; DharmaMitra answers: one alignment request, no analysis.
      (let ((dm-calls 0))
        (bcat-sentence-test--with-stubs bcat-sentence-test--dm-align-answer
          (cl-letf (((symbol-function 'tibetan-dharmamitra-api-chat-translate)
                     (lambda (&rest _) (cl-incf dm-calls) "Inexpressible and invisible, unchanging and unconditioned.")))
            (bcat-sentence-test--fetch src))
          (should (= 1 dm-calls))
          (should (equal '("bcat-align") kinds))
          (should (string-match-p "=== DharmaMitra ===\nInexpressible" (cdr (car prompts))))
          (let ((text (bcat-sentence-test--file-text src)))
            (should (string-match-p "^\\*DharmaMitra:\\* Inexpressible and invisible, unchanging" text))
            (should (string-match-p "^\\*DharmaMitra:\\* Inexpressible and invisible,$" text))
            (should (< (string-match "^\\*\\* Translations compared" text)
                       (string-match "^\\*DharmaMitra:\\* Inexpressible and invisible, unchanging" text)
                       (string-match "^\\* Working Translation" text))))
          (should-not (bcat-sentence-fetch-state file '(38 39)))
          (should (equal (list file) done)))))))

;; ----------------------------------------------------------------------------
;; Sanskrit (§5.74, Carsten 29.10.)
;; ----------------------------------------------------------------------------

(defun bcat-sentence-test--sa-answer ()
  "Claude's answer for TĀ sentence 1007 (Sanskrit contract)."
  (with-temp-buffer
    (insert-file-contents
     (expand-file-name "fixtures/bcat-analysis-sent-1007.json"
                       (file-name-directory (locate-library "bcat-sentence-test"))))
    (buffer-string)))

(defun bcat-sentence-test--fetch-n (src n)
  "C-c u G on sentence N of SRC."
  (tibetan-cascade-fetch (list :source src :sent-nums (list n) :label (format "Satz %d" n))))

(defun bcat-sentence-test--file-text-n (src n)
  (with-temp-buffer
    (insert-file-contents (tibetan-sentence--filepath
                           n (file-name-as-directory
                              (expand-file-name "analysis" (file-name-directory src)))
                           src))
    (buffer-string)))

(ert-deftest bcat-sentence-fetch-sanskrit ()
  "C-c u G on a Sanskrit sentence: the Sanskrit prompt (padapāṭha,
Devavāṇīpraveśikā terms) with the segments as transmitted, ONE request;
the answer lands in the Sanskrit template — recitation kept, padapāṭha
with vocabulary under * Text, tables, Forms per segment — and the hook
\(C-c u H) runs."
  (bcat-sentence-test--with-sa-source
    (bcat-sentence-test--create-n src 1007)
    (bcat-sentence-test--with-stubs (bcat-sentence-test--sa-answer)
      (bcat-sentence-test--fetch-n src 1007)
      (should (= 1 submits))
      (let ((sys (car (car prompts))) (user (cdr (car prompts))))
        (should (string-match-p "Devavāṇīpraveśikā" sys))
        (should (string-match-p (regexp-quote "[685] atra madvāgaśaktāpi yanniyantraṇamullaset /") user))
        (should-not (string-match-p "Wylie" user)))
      (let ((text (bcat-sentence-test--file-text-n src 1007)))
        ;; 31.10. abends (TĀ 1006): the recitation without the metre's
        ;; description; no padapāṭha under * Text, the tables instead.
        (should (string-match-p "^\\* Text\n#\\+begin_verse\nअत्र" text))
        (should-not (string-match-p "Śloka (Anuṣṭubh)\\|atra \\[here\\]" text))
        ;; 9.11.: ⟦N⟧ a heading, the original in bold under it
        (should (string-match-p (regexp-quote "* Philology\n** ⟦685⟧\n*atra mad-vāk aśaktā api yat niyantraṇam ullaset /*\n\n| atra |") text))
        (should (string-match-p (regexp-quote "| atra | mad-vāk ") text))
        (should (string-match-p "^\\*Forms:\\*\n- /mad-vāk/ — vāc- f\\." text))
        (should (string-match-p "^⟦685⟧ \\*Translation:\\* Although my speech" text))
        (should (string-match-p "^\\*Dyczkowski 2023:\\* Although my speech is powerless here" text))
        (should-not (string-match-p "Wylie\\|steinert:" text)))
      (should (= 1 (length done))))))

(ert-deftest bcat-sentence-padapatha-check-marked ()
  "16.11. (Carsten über die Tantrāloka-Session): a padapāṭha that leaves
out what the text has is not corrected in silence — a message and the
status name sentence and segment, and under ⟦N⟧ the file shows
„*Prüfen:*“ with what is missing.  C-c u L keeps the segment whole
\(the line is no end of it) and sets the line anew; corrected by hand in
the bold line, it is gone."
  (bcat-sentence-test--with-sa-source
    (bcat-sentence-test--create-n src 1007)
    (let ((file (tibetan-sentence--filepath 1007 folder src))
          (answer (replace-regexp-in-string ",[ \n]*{[ \n]*\"word\": \"ullaset\"[^}]*}" ""
                                            (bcat-sentence-test--sa-answer)))
          (messages '()))
      (cl-letf (((symbol-function 'message)
                 (lambda (fmt &rest args) (push (apply #'format fmt args) messages))))
        (bcat-sentence-test--with-stubs answer
          (bcat-sentence-test--fetch-n src 1007)))
      (should (cl-some (lambda (m) (string-match-p "Satz 1007 ⟦685⟧: Padapāṭha weicht vom Text ab" m))
                       messages))
      (let ((text (bcat-sentence-test--text-of file)))
        (should (string-match-p
                 (regexp-quote "** ⟦685⟧\n*atra mad-vāk aśaktā api yat niyantraṇam /*\n\n*Prüfen:* Padapāṭha weicht vom Text ab — im Text, nicht im Padapāṭha: „ullaset“")
                 text))
        (should-not (string-match-p "⟦686⟧\n\\*[^\n]*\\*\n\n\\*Prüfen" text)))
      ;; C-c u L: the segment stays whole, the line comes again
      (bcat-relayout-file file)
      (let ((text (bcat-sentence-test--text-of file)))
        (should (string-match-p "\\*Prüfen:\\* Padapāṭha weicht vom Text ab" text))
        (should (string-match-p "^→ " text))
        (should (string-match-p "^| atra | mad-vāk" text))
        ;; corrected by hand: the line is gone
        (with-temp-file file
          (insert (replace-regexp-in-string "\\*atra mad-vāk aśaktā api yat niyantraṇam /\\*"
                                            "*atra mad-vāk aśaktā api yat niyantraṇam ullaset /*" text t t))))
      (bcat-relayout-file file)
      (should-not (string-match-p "Prüfen:" (bcat-sentence-test--text-of file))))))

(ert-deftest bcat-sentence-padapatha-check-status ()
  "16.11., TĀ 1001 (the first real fetch): the message came, the status
line did not say „Padapāṭha prüfen“ — the step was not among the steps
the line shows.  It stands after Claude's."
  (bcat-sentence-test--with-sa-source
    (bcat-sentence-test--create-n src 1007)
    (let ((bcat-status--entries (make-hash-table :test 'equal))
          (bcat-status-show nil)
          (answer (replace-regexp-in-string ",[ \n]*{[ \n]*\"word\": \"ullaset\"[^}]*}" ""
                                            (bcat-sentence-test--sa-answer))))
      (when (get-buffer bcat-status-buffer-name) (kill-buffer bcat-status-buffer-name))
      (bcat-sentence-test--with-stubs answer
        (bcat-sentence-test--fetch-n src 1007))
      (let ((text (with-current-buffer bcat-status-buffer-name (buffer-string))))
        (should (string-match-p "^  Satz 1007  .*Claude ✓ · Padapāṭha prüfen: ⟦685⟧" text)))
      (kill-buffer bcat-status-buffer-name))))

(ert-deftest bcat-sentence-fetch-aligns-sanskrit-reference ()
  "A reference added by hand to a filled Sanskrit file: the small
alignment request speaks of a Sanskrit sentence and shows the segments
as transmitted with their translation — no Tibetan, no Wylie."
  (bcat-sentence-test--with-sa-source
    (bcat-sentence-test--create-n src 1007)
    (let ((file (tibetan-sentence--filepath 1007 folder src)))
      (bcat-sentence-test--with-stubs (bcat-sentence-test--sa-answer)
        (bcat-sentence-test--fetch-n src 1007))
      (bcat-sentence-test--add-reference file "Silburn 1998" "Although my speech is incapable here.")
      (bcat-sentence-test--with-stubs
          (concat "{\"segments\": [{\"num\": 685, \"references\": [{\"name\": \"Silburn 1998\","
                  " \"text\": \"Although my speech is incapable here.\"}], \"shift\": \"\"},"
                  " {\"num\": 686, \"references\": [], \"shift\": \"\"}], \"comparison\": \"\"}")
        (bcat-sentence-test--fetch-n src 1007)
        (should (= 1 submits))
        (let ((sys (car (car prompts))) (user (cdr (car prompts))))
          (should (string-match-p "a Sanskrit sentence" sys))
          (should-not (string-match-p "Tibetan" sys))
          (should (string-match-p (regexp-quote "[685] atra madvāgaśaktāpi yanniyantraṇamullaset /\n     Translation: Although my speech (vāc)") user))
          (should-not (string-match-p "Wylie\\|Tibetan" user)))
        (should (string-match-p "^\\*Silburn 1998:\\* Although my speech is incapable here\\.$"
                                (bcat-sentence-test--file-text-n src 1007)))))))

;; ----------------------------------------------------------------------------
;; Bilingual — Sanskrit with the Tibetan translation (§5.74, Carsten 30.10.)
;; ----------------------------------------------------------------------------

(defconst bcat-sentence-test--bil-source
  (concat "#+TITLE: Abhidharmasamuccaya — CAT-Quelle (Sanskrit)\n"
          "#+TIBETAN_LAYOUT: cascade\n"
          "#+CAT_TEMPLATE: bilingual\n"
          "#+CAT_PARALLEL: ../Tibetisch/kunbtus-cat.org\n"
          "#+SOURCE_LANG: sa\n"
          "#+TIBETAN_TARGET_LANG: en\n"
          "#+TIBETAN_SENTENCE_REFS: refs.org\n"
          "#+TIBETAN_CLAUDE_CONTEXT: Asaṅga, Abhidharmasamuccaya (Sanskrit).\n\n"
          "* Sanskrit Text\n** Section skandha\n"
          "*** Sentence 3\n"
          "**** Segment 22\nkasmāt pañcaiva skandhāḥ.\n"
          "**** Segment 23\npañcākārātmavastūdbhāvanatām upādāya.\n\n"
          "*** Sentence 4\n"
          "**** Segment 34\nkasmād aṣṭādaśaiva dhātavaḥ.\n")
  "A bilingual source: AS sentence 3 (two segments) in Sanskrit, and a
sentence 4 that the Tibetan lacks.")

(defconst bcat-sentence-test--bil-tibetan
  (concat "#+TITLE: Chos mngon pa kun las btus pa — CAT-Quelle\n"
          "#+TIBETAN_LAYOUT: cascade\n"
          "#+CAT_TEMPLATE: tibetan\n"
          "#+TIBETAN_TARGET_LANG: en\n"
          "#+TIBETAN_CLAUDE_CONTEXT: Asaṅga, chos mngon pa kun las btus pa (Toh 4049).\n\n"
          "* Tibetan Text\n** Section skandha\n"
          "*** Sentence 3\n"
          "**** Segment 77\nཅིའི་ཕྱིར་ཕུང་པོ་རྣམས་ལྔ་ཁོ་ན་ཞེ་ན།\n"
          "**** Segment 78\nབདག་གི་གཞི་རྣམ་པ་ལྔ་བརྗོད་པའི་ཕྱིར་ཏེ།\n"
          "**** Segment 79\nབདག་གི་གཞི་ལུས་ཡོངས་སུ་གཟུང་བ་དང་བཅས་པ་བརྗོད་པ་དང་།\n")
  "Its Tibetan translation: sentence 3 in three segments (77 for 22,
78–79 for 23).")

(defmacro bcat-sentence-test--with-bil-source (&rest body)
  "Temp bilingual pair: SRC (Sanskrit/asam-cat.org, refs.org beside it)
and its Tibetan (Tibetisch/kunbtus-cat.org) in DIR; FOLDER = SRC's
analysis/.  No dictionary (nil rows)."
  (declare (indent 0))
  `(let* ((dir (make-temp-file "bcat-bil-" t))
          (src (expand-file-name "Sanskrit/asam-cat.org" dir))
          (folder (file-name-as-directory (expand-file-name "Sanskrit/analysis" dir)))
          (bcat-sentence-templates t)
          (bcat-analysis-response-directory (expand-file-name "responses" dir))
          (bcat-template-directory
           (expand-file-name "../Templates/analysis"
                             (file-name-directory (locate-library "bcat-sentence-test")))))
     (unwind-protect
         (progn
           (make-directory (expand-file-name "Sanskrit" dir) t)
           (make-directory (expand-file-name "Tibetisch" dir) t)
           (with-temp-file src (insert bcat-sentence-test--bil-source))
           (with-temp-file (expand-file-name "Sanskrit/refs.org" dir)
             (insert "#+TITLE: Rahula/Boin-Webb\n\n** Sentence 3\n*** Rahula/Boin-Webb 2001\n"
                     "Why are there only five aggregates? Because of the five methods.\n"))
           (with-temp-file (expand-file-name "Tibetisch/kunbtus-cat.org" dir)
             (insert bcat-sentence-test--bil-tibetan))
           (cl-letf (((symbol-function 'tibetan-gloss-table--unit-rows) (lambda (&rest _) nil)))
             ,@body))
       (dolist (b (buffer-list))
         (when (and (buffer-file-name b)
                    (string-prefix-p (file-truename dir)
                                     (file-truename (buffer-file-name b))))
           (with-current-buffer b (set-buffer-modified-p nil))
           (kill-buffer b)))
       (delete-directory dir t))))

(defconst bcat-sentence-test--bil-answer-sa
  (concat
   "{\"segments\": ["
   "{\"num\": 22, \"words\": [{\"word\": \"kasmāt\", \"lemma\": \"kim\", \"formation\": \"—\", \"parts\": \"\", \"gloss\": \"why\", \"form\": \"pron. abl. sg.\"},"
   " {\"word\": \"pañca\", \"lemma\": \"pañcan\", \"formation\": \"—\", \"parts\": \"\", \"gloss\": \"five\", \"form\": \"num.\"},"
   " {\"word\": \"eva\", \"lemma\": \"eva\", \"formation\": \"—\", \"parts\": \"\", \"gloss\": \"only\", \"form\": \"ind.\"},"
   " {\"word\": \"skandhāḥ\", \"lemma\": \"skandha\", \"formation\": \"—\", \"parts\": \"\", \"gloss\": \"aggregates\", \"form\": \"m. nom. pl.\"}],"
   " \"translation\": \"Why are there just five aggregates? —\","
   " \"references\": [{\"name\": \"Rahula/Boin-Webb 2001\", \"text\": \"Why are there only five aggregates?\"},"
   "                  {\"name\": \"DharmaMitra\", \"text\": \"Inexpressible and invisible,\"}],"
   " \"shift\": [], \"sandhi\": \"pañca + eva → pañcaiva\", \"forms\": [], \"compounds\": [],"
   " \"structure\": \"\", \"note\": \"\", \"concepts\": \"\"},"
   "{\"num\": 23, \"words\": [{\"word\": \"pañca-ākāra-ātma-vastu-udbhāvanatām\", \"lemma\": \"x\", \"formation\": \"x\", \"parts\": \"x\", \"gloss\": \"fivefold self-basis\", \"form\": \"f. acc. sg.\"},"
   " {\"word\": \"upādāya\", \"lemma\": \"upa-ā-√dā\", \"formation\": \"upa-ā-√dā-ya\", \"parts\": \"x\", \"gloss\": \"on account of\", \"form\": \"ger.\"}],"
   " \"translation\": \"On account of their bringing to light the basis of self in five modes.\","
   " \"references\": [{\"name\": \"Rahula/Boin-Webb 2001\", \"text\": \"Because of the five methods.\"},"
   "                  {\"name\": \"DharmaMitra\", \"text\": \"Unchanging and unconditioned—\"}],"
   " \"shift\": [], \"sandhi\": \"\", \"forms\": [], \"compounds\": [],"
   " \"structure\": \"\", \"note\": \"\", \"concepts\": \"\"}],"
   " \"grammar\": \"Question and answer.\","
   " \"translation\": \"Why are there just five aggregates? — On account of their bringing to light the basis of self in five modes.\","
   " \"comparison\": \"\"}")
  "The Sanskrit answer for the test sentence 3.")

(defconst bcat-sentence-test--bil-answer-bo
  (concat
   "{\"segments\": ["
   "{\"num\": 77, \"sanskrit\": 22, \"words\": [{\"wylie\": \"ci'i phyir\", \"gloss\": \"why\", \"function\": \"INT\"},"
   " {\"wylie\": \"phung po\", \"gloss\": \"aggregate\", \"function\": \"N\"}, {\"wylie\": \"rnams\", \"gloss\": \"plural\", \"function\": \"PL\"},"
   " {\"wylie\": \"lnga\", \"gloss\": \"five\", \"function\": \"NUM\"}, {\"wylie\": \"kho na\", \"gloss\": \"only\", \"function\": \"ADV\"},"
   " {\"wylie\": \"zhe na\", \"gloss\": \"if one asks\", \"function\": \"QUOT\"}]},"
   "{\"num\": 78, \"sanskrit\": 23, \"words\": []},"
   "{\"num\": 79, \"sanskrit\": 23, \"words\": []}],"
   " \"differences\": [{\"sanskrit\": 23, \"text\": \"/udbhāvanatā/ is rendered /brjod pa/ („stating“).\"}],"
   " \"rendering\": \"The Tibetan states the self-basis rather than bringing it to light.\"}")
  "The Tibetan answer for the test sentence 3: 77 with 22, 78–79 with 23.")

(defun bcat-sentence-test--bil-answers (kind)
  "The canned answer for the request KIND."
  (if (equal kind "bcat-tibetan") bcat-sentence-test--bil-answer-bo bcat-sentence-test--bil-answer-sa))

(ert-deftest bcat-sentence-create-bilingual ()
  "C-c u A (no AI) on a bilingual source: the bilingual template — the
Sanskrit as Devanāgarī over IAST, the Tibetan of the same sentence from
#+CAT_PARALLEL as Uchen over Wylie, a link to it in the header; no
recitation; the segments have no Tibetan yet (Claude assigns it)."
  (bcat-sentence-test--with-bil-source
    (let ((text (bcat-sentence-test--create-n src 3)))
      (should (string-match-p "^#\\+CAT_TEMPLATE: bilingual$" text))
      (should (string-match-p (regexp-quote "#+CAT_PARALLEL: [[file:../../Tibetisch/kunbtus-cat.org::*Sentence 3][kunbtus-cat.org / Sentence 3]]") text))
      (should (string-match-p "^#\\+CAT_PARALLEL_SEGMENTS: 77, 78, 79$" text))
      (should (string-match-p (regexp-quote "* Text\n#+begin_verse\nकस्मात् पञ्चैव स्कन्धाः।\nkasmāt pañcaiva skandhāḥ.\n") text))
      (should (string-match-p (regexp-quote "#+begin_verse\nཅིའི་ཕྱིར་ཕུང་པོ་རྣམས་ལྔ་ཁོ་ན་ཞེ་ན།\nci'i phyir phung po rnams lnga kho na zhe na/\n") text))
      (should (string-match-p "^\\*\\* Segment 22$" text))
      (should-not (string-match-p "Recitation\\|· Tib\\.\\|Differences" text))
      ;; Carsten 30.10.: no IAST block without Devanāgarī — before C-c u G
      ;; it only repeated the lines under the Devanāgarī.
      (should (= 1 (with-temp-buffer (insert text)
                     (how-many "^kasmāt pañcaiva skandhāḥ\\.$" (point-min) (point-max))))))))

(ert-deftest bcat-sentence-create-bilingual-without-tibetan ()
  "A sentence the Tibetan lacks: the Sanskrit alone, no empty Tibetan
block, no parallel link."
  (bcat-sentence-test--with-bil-source
    (let ((text (bcat-sentence-test--create-n src 4)))
      (should (string-match-p "kasmād aṣṭādaśaiva dhātavaḥ\\." text))
      (should-not (string-match-p "CAT_PARALLEL\\|[ༀ-࿿]" text))
      (should-not (string-match-p "#\\+begin_verse\n#\\+end_verse" text)))))

(ert-deftest bcat-sentence-fetch-bilingual ()
  "C-c u G on a bilingual sentence: first the Sanskrit request (as for a
Sanskrit source), then — with its answer — the Tibetan request: the
Sanskrit lines with the translations of the Sanskrit answer, the
Tibetan with Wylie, the Tibetan source's context.  The file gets each
Sanskrit segment's Tibetan (heading, Uchen over glossed Wylie), the
differences, the rendering; C-c u H runs once, at the end."
  (bcat-sentence-test--with-bil-source
    (bcat-sentence-test--create-n src 3)
    (bcat-sentence-test--with-stubs #'bcat-sentence-test--bil-answers
      (bcat-sentence-test--fetch-n src 3)
      (should (equal '("bcat-tibetan" "bcat-analysis") kinds))
      (should (string-match-p "Devavāṇīpraveśikā" (car (nth 1 prompts))))
      (let ((sys (car (car prompts))) (user (cdr (car prompts))))
        (should (string-match-p "never decrease" sys))
        (should (string-match-p (regexp-quote "Asaṅga, chos mngon pa kun las btus pa (Toh 4049).\n\nSentence 3 — Sanskrit segments:\n[22] kasmāt pañcaiva skandhāḥ.\n     Translation: Why are there just five aggregates? —\n") user))
        (should (string-match-p (regexp-quote "Tibetan segments:\n[77] Tibetan: ཅིའི་ཕྱིར་ཕུང་པོ་རྣམས་ལྔ་ཁོ་ན་ཞེ་ན།\n     Wylie: ci'i phyir phung po rnams lnga kho na zhe na/\n") user)))
      (let ((text (bcat-sentence-test--file-text-n src 3)))
        (should (string-match-p "^\\*\\* Segment 22 · Tib\\. 77$" text))
        (should (string-match-p "^\\*\\* Segment 23 · Tib\\. 78–79$" text))
        ;; 1.11.: the Sanskrit part, then the Tibetan part, jump marks
        ;; both ways; the differences after the last Tibetan segment of
        ;; a group.
        (should (string-match-p "^\\*\\* <<skt-23>>⟦23⟧ · \\[\\[tib-78\\]\\[Tib\\. 78–79\\]\\]\n\\*[^*\n]+\\*\n\n| " text))
        (should (string-match-p (regexp-quote "<<tib-77>>⟦77⟧ · [[skt-22][Skt. 22]]\n| ཅིའི་ཕྱིར") text))
        (should (< (string-match "^\\* Philology$" text) (string-match "^\\*\\* <<skt-22>>" text)
                   (string-match "^\\*\\* Tibetan$" text) (string-match "^<<tib-77>>" text)))
        ;; (78 and 79 have neither words nor translation in this answer;
        ;; 79, the last of the group, still gets its mark for the
        ;; differences.)
        (should (string-match-p (regexp-quote "<<tib-79>>⟦79⟧ · [[skt-23][Skt. 23]]\n\n*Differences:* /udbhāvanatā/ is rendered /brjod pa/ („stating“).\n\n** Concepts") text))
        (should (string-match-p (regexp-quote "** Segment 23 · Tib. 78–79\n:PROPERTIES:\n:VISIBILITY: folded\n:END:\n⟦23⟧ *Translation:* On account of") text))
        (should (string-match-p "^\\*\\* Tibetan rendering\nThe Tibetan states the self-basis" text))
        (should (string-match-p "^⟦22⟧ \\*Translation:\\* Why are there just five aggregates" text)))
      (should (= 1 (length done)))
      (should-not (bcat-sentence-fetch-state (tibetan-sentence--filepath 3 folder src) '(22 23))))))

(ert-deftest bcat-sentence-fetch-bilingual-rebuilds-sanskrit-file ()
  "A sentence file built from the Sanskrit template whose source then
switches to bilingual: C-c u G rebuilds it in the bilingual form (as
an old-layout file — notes kept) and runs both requests; left as it
was, the Tibetan answer would have had no place in it."
  (bcat-sentence-test--with-bil-source
    (with-temp-file src
      (insert (replace-regexp-in-string "#\\+CAT_TEMPLATE: bilingual" "#+CAT_TEMPLATE: sanskrit"
                                        bcat-sentence-test--bil-source)))
    (bcat-sentence-test--create-n src 3)
    (let ((file (tibetan-sentence--filepath 3 folder src)))
      (should (equal "sanskrit" (bcat-sentence-file-p file)))
      (bcat-sentence-test--set-notes file "Meine Notiz.")
      (with-temp-file src (insert bcat-sentence-test--bil-source))
      (bcat-sentence-test--with-stubs #'bcat-sentence-test--bil-answers
        (bcat-sentence-test--fetch-n src 3)
        (should (equal '("bcat-tibetan" "bcat-analysis") kinds))
        (should (equal "bilingual" (bcat-sentence-file-p file)))
        (let ((text (bcat-sentence-test--file-text-n src 3)))
          (should (string-match-p "^\\*\\* Segment 23 · Tib\\. 78–79$" text))
          (should (string-match-p "^\\* My Notes\nMeine Notiz\\.$" text)))))))

(ert-deftest bcat-sentence-fetch-bilingual-tibetan-unreadable ()
  "The Tibetan answer unreadable: the file keeps the Sanskrit analysis,
the answer is kept, no PDF — and C-c u G still has the sentence to do
\(both requests again: the Tibetan one needs the Sanskrit answer)."
  (bcat-sentence-test--with-bil-source
    (bcat-sentence-test--create-n src 3)
    (bcat-sentence-test--with-stubs (lambda (kind)
                                      (if (equal kind "bcat-tibetan")
                                          "Sorry, no JSON."
                                        bcat-sentence-test--bil-answer-sa))
      (bcat-sentence-test--fetch-n src 3)
      (let ((text (bcat-sentence-test--file-text-n src 3)))
        (should (string-match-p "^⟦22⟧ \\*Translation:\\* Why are there just five" text))
        (should-not (string-match-p "· Tib\\." text)))
      (should (null done))
      (should (directory-files bcat-analysis-response-directory nil "\\`sent-003"))
      (should (eq 'full (bcat-sentence-fetch-state (tibetan-sentence--filepath 3 folder src) '(22 23)))))))

;; ----------------------------------------------------------------------------
;; The pair — both files from one C-c u G, linked (Carsten 30.10.)
;; ----------------------------------------------------------------------------

(defconst bcat-sentence-test--pair-tibetan
  (replace-regexp-in-string
   "#\\+CAT_TEMPLATE: tibetan\n"
   "#+CAT_TEMPLATE: bilingual-tibetan\n#+CAT_PARALLEL: ../Sanskrit/asam-cat.org\n#+TIBETAN_SENTENCE_REFS: refs-bo.org\n"
   bcat-sentence-test--bil-tibetan)
  "The Tibetan source as the partner of the bilingual Sanskrit one.")

(defmacro bcat-sentence-test--with-pair (&rest body)
  "Like `bcat-sentence-test--with-bil-source', the Tibetan source as its
partner (#+CAT_TEMPLATE: bilingual-tibetan, #+CAT_PARALLEL back) with
a reference of its own; TSRC is the Tibetan source, TFOLDER its
analysis/."
  (declare (indent 0))
  `(bcat-sentence-test--with-bil-source
     (let ((tsrc (expand-file-name "Tibetisch/kunbtus-cat.org" dir))
           (tfolder (file-name-as-directory (expand-file-name "Tibetisch/analysis" dir))))
       (with-temp-file tsrc (insert bcat-sentence-test--pair-tibetan))
       (with-temp-file (expand-file-name "Tibetisch/refs-bo.org" dir)
         (insert "#+TITLE: Rahula/Boin-Webb\n\n** Sentence 3\n*** Rahula/Boin-Webb 2001\n"
                 "Why are there only five aggregates? Because of the five methods.\n"))
       (ignore tfolder)
       ,@body)))

(defconst bcat-sentence-test--pair-answer-bo
  (concat
   "{\"segments\": ["
   "{\"num\": 77, \"sanskrit\": 22, \"words\": [{\"wylie\": \"ci'i phyir\", \"gloss\": \"why\", \"function\": \"INT\"},"
   " {\"wylie\": \"phung po\", \"gloss\": \"aggregate\", \"function\": \"N\"}, {\"wylie\": \"rnams\", \"gloss\": \"plural\", \"function\": \"PL\"},"
   " {\"wylie\": \"lnga\", \"gloss\": \"five\", \"function\": \"NUM\"}, {\"wylie\": \"kho na\", \"gloss\": \"only\", \"function\": \"ADV\"},"
   " {\"wylie\": \"zhe na\", \"gloss\": \"if one asks\", \"function\": \"QUOT\"}],"
   " \"translation\": \"Why are the aggregates only five? — if one asks:\","
   " \"references\": [{\"name\": \"Rahula/Boin-Webb 2001\", \"text\": \"Why are there only five aggregates?\"},"
   "                  {\"name\": \"DharmaMitra\", \"text\": \"Inexpressible and invisible,\"}],"
   " \"shift\": \"\", \"structure\": \"the question\", \"note\": \"\", \"concepts\": \"\"},"
   "{\"num\": 78, \"sanskrit\": 23, \"words\": [], \"translation\": \"because they state the basis of self in five modes:\","
   " \"references\": [{\"name\": \"Rahula/Boin-Webb 2001\", \"text\": \"Because of the five methods.\"},"
   "                  {\"name\": \"DharmaMitra\", \"text\": \"Unchanging and unconditioned—\"}],"
   " \"shift\": \"\", \"structure\": \"\", \"note\": \"\", \"concepts\": \"\"},"
   "{\"num\": 79, \"sanskrit\": 23, \"words\": [], \"translation\": \"the body with what it appropriated,\","
   " \"references\": [], \"shift\": \"\", \"structure\": \"\", \"note\": \"\", \"concepts\": \"\"}],"
   " \"differences\": [{\"sanskrit\": 23, \"text\": \"/udbhāvanatā/ is rendered /brjod pa/ („stating“).\"}],"
   " \"grammar\": \"Question and causal answer.\","
   " \"translation\": \"Why are the aggregates only five? — because they state the basis of self.\","
   " \"comparison\": \"\","
   " \"rendering\": \"The Tibetan states the self-basis rather than bringing it to light.\"}")
  "The Tibetan answer of the pair test: the full Tibetan analysis with
the assignment 77 → 22, 78–79 → 23.")

(defun bcat-sentence-test--pair-answers (kind)
  "The canned answer of the pair test for the request KIND."
  (if (equal kind "bcat-tibetan") bcat-sentence-test--pair-answer-bo bcat-sentence-test--bil-answer-sa))

(defun bcat-sentence-test--text-of (file)
  (with-temp-buffer (insert-file-contents file) (buffer-string)))

(ert-deftest bcat-sentence-create-pair-links ()
  "Carsten 30.10.: „mit dem Link kann ich aus dem Sanskrit auf denselben
Satz im Tibetischen springen“.  In a pair each sentence file links the
other's sentence file in its header; C-c u A on the Tibetan source
builds its file from the bilingual-tibetan template — the Sanskrit of
the sentence as Devanāgarī over IAST in * Text, after the Tibetan
original (1.11.: after the Tibetan part, under * Sanskrit; 18.11.: both
originals in * Text)."
  (bcat-sentence-test--with-pair
    (let ((text (bcat-sentence-test--create-n src 3)))
      (should (string-match-p (regexp-quote "#+CAT_PARALLEL: [[file:../../Tibetisch/analysis/sent-003-kunbtus.org][sent-003-kunbtus.org]]") text)))
    (let ((text (bcat-sentence-test--create-n tsrc 3)))
      (should (string-match-p "^#\\+CAT_TEMPLATE: bilingual-tibetan$" text))
      (should (string-match-p (regexp-quote "#+CAT_PARALLEL: [[file:../../Sanskrit/analysis/sent-003-asam.org][sent-003-asam.org]]") text))
      (should (string-match-p "^#\\+CAT_PARALLEL_SEGMENTS: 22, 23$" text))
      ;; 1.11.: the Tibetan part first, then the Sanskrit part.
      (should (string-match-p (regexp-quote "#+end_verse\n\n#+begin_verse\nकस्मात् पञ्चैव स्कन्धाः।\nkasmāt pañcaiva skandhāḥ.\n") text))
      (should (< (string-match "^\\* Text$" text) (string-match "कस्मात्" text) (string-match "^\\* Philology$" text)))
      (should (string-match-p "^\\*\\* Segment 77$" text)))))

(ert-deftest bcat-sentence-fetch-pair ()
  "C-c u G on a sentence of the pair: the Sanskrit request, then the
Tibetan one with the whole Tibetan analysis — its references are the
Tibetan source's and DharmaMitra on the Tibetan.  Its landing writes
BOTH files: the bilingual Sanskrit file and the Tibetan file (full
analysis, per segment its Sanskrit segment, the Sanskrit lines and the
differences at the first of a group); notes in the Tibetan file stay.
The PDF is made of the Sanskrit file only („nur die zweisprachige“)."
  (bcat-sentence-test--with-pair
    (bcat-sentence-test--create-n src 3)
    (let ((tfile (tibetan-sentence--filepath 3 tfolder tsrc))
          (file (tibetan-sentence--filepath 3 folder src)))
      (bcat-sentence-test--create-n tsrc 3)
      (bcat-sentence-test--set-notes tfile "Tibetische Notiz.")
      (bcat-sentence-test--with-stubs #'bcat-sentence-test--pair-answers
        (bcat-sentence-test--fetch-n src 3)
        (should (equal '("bcat-tibetan" "bcat-analysis") kinds))
        (let ((sys (car (car prompts))) (user (cdr (car prompts))))
          (should (string-match-p "\"concepts\"" sys))
          (should (string-match-p (regexp-quote "Reference translations:\n=== Rahula/Boin-Webb 2001 ===\nWhy are there only five aggregates? Because of the five methods.\n=== DharmaMitra ===\nInexpressible and invisible") user)))
        (should (equal (list file) done))
        (let ((text (bcat-sentence-test--text-of file)))
          (should (string-match-p "^\\*\\* Segment 23 · Tib\\. 78–79$" text)))
        (let ((text (bcat-sentence-test--text-of tfile)))
          (should (equal "bilingual-tibetan" (bcat-sentence-file-p tfile)))
          (should (string-match-p "^\\*\\* Segment 77 · Skt\\. 22$" text))
          (should (string-match-p "^\\*\\* Segment 79 · Skt\\. 23$" text))
          ;; 1.11., mirrored: both originals at the top, per Tibetan
          ;; segment its table and translation, after the last of a
          ;; group the Sanskrit segment and the differences.
          (should (string-match-p (regexp-quote "#+begin_verse\nकस्मात् पञ्चैव स्कन्धाः।\nkasmāt pañcaiva skandhāḥ.\n") text))
          ;; (78 and 79 have no words in this answer: no table, so no
          ;; mark — their translations, then the group's differences.)
          (should (string-match-p (regexp-quote "→ the body with what it appropriated,\n\n*Differences:* /udbhāvanatā/") text))
          (should (string-match-p (regexp-quote "** <<skt-23>>⟦23⟧ · [[tib-78][Tib. 78–79]]\n*pañca-ākāra-ātma-vastu-udbhāvanatām upādāya.*\n\n| pañca-ākāra-ātma-vastu-udbhāvanatām") text))
          (should (< (string-match "^→ the body with what it appropriated,$" text) (string-match "^\\*Differences:\\*" text)))
          ;; 18.11.: the translation of the sentence closes * Text; after
          ;; the last segment's differences what justifies it, then the
          ;; Sanskrit part
          (should (string-match-p (concat (regexp-quote "*Differences:* /udbhāvanatā/ is rendered /brjod pa/ („stating“).\n\n")
                                          "\\(?:\\*[A-Z][a-z]+:\\* [^\n]*\n\n\\)*\\*\\* Sanskrit\n")
                                  text))
          (should (string-match-p "#\\+end_verse\n\n\\*Translation:\\* [^\n]+\n\n\\* Philology\n" text))
          (should (string-match-p (regexp-quote "** Segment 78 · Skt. 23\n:PROPERTIES:\n:VISIBILITY: folded\n:END:\n⟦78⟧ *Translation:* because they state") text))
          (should (= 1 (with-temp-buffer (insert text) (how-many "^\\*Differences:\\*" (point-min) (point-max)))))
          (should (string-match-p "^⟦77⟧ \\*Translation:\\* Why are the aggregates only five" text))
          (should (string-match-p "^\\*\\* Tibetan rendering\nThe Tibetan states" text))
          (should (string-match-p "^\\* My Notes\nTibetische Notiz\\.$" text)))
        (should-not (bcat-sentence-fetch-state tfile '(77 78 79)))
        (should-not (bcat-sentence-fetch-state file '(22 23)))))))

(ert-deftest bcat-sentence-fetch-pair-from-tibetan ()
  "C-c u G in the Tibetan source of a pair goes through the Sanskrit:
the same two requests, both files, the PDF of the Sanskrit file."
  (bcat-sentence-test--with-pair
    (bcat-sentence-test--with-stubs #'bcat-sentence-test--pair-answers
      (bcat-sentence-test--fetch-n tsrc 3)
      (should (equal '("bcat-tibetan" "bcat-analysis") kinds))
      (should (equal (list (tibetan-sentence--filepath 3 folder src)) done))
      (should (string-match-p "^\\*\\* Segment 77 · Skt\\. 22$"
                              (bcat-sentence-test--text-of (tibetan-sentence--filepath 3 tfolder tsrc)))))))

(ert-deftest bcat-sentence-fetch-pair-completes-partner ()
  "A complete Sanskrit file whose Tibetan partner is missing or not yet
analysed: the sentence is still to do — both requests again (the
Tibetan one needs the Sanskrit answer)."
  (bcat-sentence-test--with-pair
    (bcat-sentence-test--with-stubs #'bcat-sentence-test--pair-answers
      (bcat-sentence-test--fetch-n src 3))
    (let ((tfile (tibetan-sentence--filepath 3 tfolder tsrc)))
      (delete-file tfile)
      (bcat-sentence-test--with-stubs #'bcat-sentence-test--pair-answers
        (bcat-sentence-test--fetch-n src 3)
        (should (= 2 submits))
        (should (file-exists-p tfile))))))

(ert-deftest bcat-sentence-force-question-counts-pair-requests ()
  "C-u C-c u G asks before analysing anew and names the requests: for a
sentence of the pair two DharmaMitra and two Claude requests (Sanskrit,
Tibetan), not „one each“."
  (bcat-sentence-test--with-pair
    (let ((questions '()))
      (bcat-sentence-test--with-stubs #'bcat-sentence-test--pair-answers
        (cl-letf (((symbol-function 'y-or-n-p) (lambda (q) (push q questions) nil)))
          (tibetan-cascade-fetch (list :source src :sent-nums '(3) :label "Satz 3") t)))
      (should (string-match-p "je zwei DharmaMitra- und zwei Claude-Abrufe (Sanskrit, Tibetisch)"
                              (car questions))))))

(defun bcat-sentence-test--sa-answer-with-layers ()
  "Claude's answer for TĀ 1007 with the meanings of the members and the
layers of the resolution for the compound of segment 686 (18.11.)."
  (let* ((answer (bcat-sentence-test--sa-answer))
         (at "     \"parts\": \"śrī glory · -mat having · mahā great · ā-√nand (1) rejoice · vi- apart · √jṛmbh (1) open · -ita ppp\",\n")
         (pos (string-search at answer)))
    (cl-assert pos)
    (concat (substring answer 0 (+ pos (length at)))
            "     \"members\": \"glorious · great · bliss · unfolding\",\n"
            "     \"layers\": [{\"part\": \"…-vijṛmbhitam\", \"role\": \"tatpuruṣa, head\", \"phrase\": \"the unfolding of\"}, "
            "{\"part\": \"śrīmat-\", \"role\": \"karmadhāraya\", \"phrase\": \"glorious\"}, "
            "{\"part\": \"…-mahā-ānanda-\", \"role\": \"karmadhāraya\", \"phrase\": \"great bliss\"}],\n"
            (substring answer (+ pos (length at))))))

(ert-deftest bcat-sentence-fetch-members-and-layers ()
  "18.11. (Carsten, TĀ 1016; „B, bau es so ein“): C-c u G with an answer
that gives the meanings of a compound's members and the layers of its
resolution writes both under the compound in the table of its segment —
a line per member, „member: meaning ← parts“, then the steps of the
resolution —, the parts of the other words under them; no Word
Formation; C-c u L leaves the file as it is."
  (bcat-sentence-test--with-sa-source
    (bcat-sentence-test--create-n src 1007)
    (let ((file (tibetan-sentence--filepath 1007 folder src)))
      (bcat-sentence-test--with-stubs (bcat-sentence-test--sa-answer-with-layers)
        (bcat-sentence-test--fetch-n src 1007))
      (let* ((text (bcat-sentence-test--text-of file))
             (tables (progn (should (string-match "^\\*\\* ⟦686⟧\n\\*[^\n]*\\*\n\n\\(\\(?:|[^\n]*\n\\)+\\)" text))
                            (match-string 1 text)))
             (columns (bcat-analysis-band-columns tables)))
        (should (equal '("tat" "pārameśvaram" "śrīmat-mahā-ānanda-vijṛmbhitam") (mapcar #'caar columns)))
        (should-not (cdr (nth 0 columns)))
        (should (equal '("supreme" "lord" "/vṛddhi/ + -a belonging to") (cdr (nth 1 columns))))
        (should (equal '("śrīmat: glorious ← /śrī/ glory · /-mat/ having"
                         "mahā: great"
                         "ānanda: bliss ← /ā-√nand/ (1) rejoice"
                         "vijṛmbhitam: unfolding ← /vi-/ apart · /√jṛmbh/ (1) open · /-ita/ ppp"
                         "…-vijṛmbhitam [tatpuruṣa, head] the unfolding of"
                         "śrīmat- [karmadhāraya] glorious"
                         "…-mahā-ānanda- [karmadhāraya] great bliss")
                       (cdr (nth 2 columns))))
        (should-not (string-match-p "Word Formation" text))
        (bcat-relayout-file file)
        (should (equal text (bcat-sentence-test--text-of file)))))))

(ert-deftest bcat-sentence-word-formation-open-by-default ()
  "18.11. (Carsten: „erstmal standardmäßig nicht eingeklappt“; the same
day the parts went under the words in the table): C-c u G writes no
Word Formation; C-c u L takes the block of a file written before into
the table, its drawer :VISIBILITY: folded with it.  What stood there
and belongs to no word stays under Word Formation — open; folded only
with `bcat-sentence-word-formation-folded'."
  (bcat-sentence-test--with-sa-source
    (bcat-sentence-test--create-n src 1007)
    (let ((file (tibetan-sentence--filepath 1007 folder src))
          (count (lambda (re text) (with-temp-buffer (insert text) (how-many re (point-min) (point-max))))))
      (bcat-sentence-test--with-stubs (bcat-sentence-test--sa-answer)
        (bcat-sentence-test--fetch-n src 1007))
      (should-not (string-match-p "Word Formation" (bcat-sentence-test--text-of file)))
        ;; 19.11.: the one drawer that folds is the Word Analysis's
        (should-not (string-match-p "^\\*\\*\\* Word Formation\n:PROPERTIES:" (bcat-sentence-test--text-of file)))
      ;; a file written before 18.11.: a block per segment, folded — in
      ;; the first a table of no word of the segment
      (let* ((new (bcat-sentence-test--text-of file))
             (old (replace-regexp-in-string
                   "^\\(→ Although [^\n]*\n\n\\)"
                   (concat "\\1*** Word Formation\n:PROPERTIES:\n:VISIBILITY: folded\n:END:\n"
                           "| q | r |\n|---+---|\n| s | t |\n\n")
                   new)))
        (should-not (equal old new))
        (let ((coding-system-for-write 'utf-8-unix)) (with-temp-file file (insert old)))
        (bcat-relayout-file file)
        (let ((text (bcat-sentence-test--text-of file)))
          ;; (19.11.: the Word Analysis opens folded — not the parts)
          (should-not (string-match-p "Word Formation\n:PROPERTIES:" text))
          (should (= 1 (funcall count "^\\*\\*\\* Word Formation$" text)))
          (should (string-match-p "^\\*\\*\\* Word Formation\n| q | r |\n|---\\+---|\n| s | t |$" text))))
      (let ((bcat-sentence-word-formation-folded t))
        (bcat-relayout-file file)
        (should (string-match-p "^\\*\\*\\* Word Formation\n:PROPERTIES:\n:VISIBILITY: folded\n:END:\n| q | r |"
                                (bcat-sentence-test--text-of file)))))))

(ert-deftest bcat-sentence-write-folds-word-formation ()
  "9.11. (TĀ 1009): Word Formation is folded when the file opens
\(:VISIBILITY: folded) — and also after C-c u G or C-c u L write into
a buffer that visits the file: the writer applies the property, the
rest stays open."
  (let* ((file (make-temp-file "bcat-fold-" nil ".org"))
         (text (concat "#+STARTUP: showall\n* Text\n** ⟦1⟧\n*a*\n\n| a |\n\n→ t\n\n"
                       "*** Word Formation\n:PROPERTIES:\n:VISIBILITY: folded\n:END:\n"
                       "| x |\n|---|\n| y |\n\n** Translation\n*Translation:* T\n"))
         (buf (find-file-noselect file)))
    (unwind-protect
        (with-current-buffer buf
          (let ((org-mode-hook nil)) (org-mode))
          (bcat-sentence--write file text)
          (goto-char (point-min))
          (re-search-forward "^| x |")
          (should (invisible-p (point)))
          (goto-char (point-min))
          (re-search-forward "^→ t")
          (should-not (invisible-p (point)))
          (re-search-forward "^\\*Translation:\\* T")
          (should-not (invisible-p (point))))
      (with-current-buffer buf (set-buffer-modified-p nil))
      (kill-buffer buf)
      (delete-file file))))

(ert-deftest bcat-sentence-write-switches-colours-on ()
  "9.11. (TĀ 1010): an old cascade file without #+CAT_TEMPLATE was open
when C-c u G rebuilt it after the template — `org-mode-hook' had run on
the old text, so `bcat-faces-mode' stayed off: the → translation was
neither green nor italic, the keyword lines not folded, as in 1009.
The writer switches the colours on when the new text has a template."
  (let* ((dir (make-temp-file "bcat-colours-" t))
         (file (expand-file-name "sent-1010-x.org" dir))
         (old "#+TITLE: Sentence 1010 Analysis\n#+TIBETAN_LAYOUT: cascade\n* Translation\nT\n")
         (new (concat "#+TITLE: Sentence 1010 Analysis\n#+CAT_TEMPLATE: sanskrit\n"
                      "* Text\n** ⟦1⟧\n*a*\n\n→ t\n"))
         buf)
    (with-temp-file file (insert old))
    (unwind-protect
        (progn
          (setq buf (find-file-noselect file))
          (with-current-buffer buf
            (should (derived-mode-p 'org-mode))
            (should-not (bound-and-true-p bcat-faces-mode))
            (bcat-sentence--write file new)
            (should (bound-and-true-p bcat-faces-mode))))
      (when buf
        (with-current-buffer buf (set-buffer-modified-p nil))
        (kill-buffer buf))
      (delete-directory dir t))))

;; ----------------------------------------------------------------------------
;; The sigla of a document (3.12.)
;; ----------------------------------------------------------------------------

(ert-deftest bcat-sentence-sigla-of-the-source ()
  "3.12. (MSA IX.64: the comparison called Lévi 1911 „L“, the siglum of
the edition Lévi 1907).  A document has its sigla in the file its source
names with #+TIBETAN_SIGLA: — there „#+CAT_SIGLUM: SIGLUM = NAME“ gives
a reference of the comparison its siglum, and every term of its list
\(„- L :: Lévi 1907“) is a siglum that is taken.  The whole file is
read, not only its head.  nil without such a file."
  (let* ((dir (file-name-as-directory (make-temp-file "bcat-sigla-" t)))
         (src (expand-file-name "Sanskrit-9/msa-cat.org" dir))
         (coding-system-for-write 'utf-8-unix))
    (unwind-protect
        (progn
          (make-directory (expand-file-name "Sanskrit-9" dir) t)
          (make-directory (expand-file-name "Resources" dir) t)
          (with-temp-file src (insert "#+TITLE: MSA\n#+TIBETAN_SIGLA: ../Resources/siglen.org\n\n* Text\n"))
          ;; named, but not there
          (should-not (bcat-sentence-sigla src))
          (with-temp-file (expand-file-name "Resources/siglen.org" dir)
            (insert "#+TITLE: Siglen\n"
                    "# Siglen im Vergleich: #+CAT_SIGLUM: <Siglum> = <Name der Referenz>\n"
                    "#+CAT_SIGLUM: Lé = Lévi 1911\n"
                    "#+CAT_SIGLUM:  Lé-e =  Lévi 1911 (engl.) \n"
                    "#+CAT_SIGLUM: ohne Gleichheitszeichen\n\n"
                    "*Editions*\n- L :: Lévi, Sylvain (1907).\n- D4026 :: sDe-dge.\n\n"
                    "*Translations*\n- Lé :: Lévi (1911).\n- ein Punkt ohne Siglum\n"
                    (make-string 5000 ?x) "\n- DM :: DharmaMitra\n"))
          (should (equal '(:declared (("Lévi 1911" . "Lé") ("Lévi 1911 (engl.)" . "Lé-e"))
                           :reserved ("L" "D4026" "Lé" "DM"))
                         (bcat-sentence-sigla src)))
          (should-not (bcat-sentence-sigla nil))
          ;; a source that names no sigla file
          (with-temp-file src (insert "#+TITLE: MSA\n\n* Text\n"))
          (should-not (bcat-sentence-sigla src)))
      (delete-directory dir t))))

(ert-deftest bcat-sentence-reference-part-under-its-full-name ()
  "4.12., MSA IX.65 (sent-138-msa.org): the answer named the parts of
„Dharmachakra 2014 (verse)“ and „Padmakara 2018 (verse)“ at the segments
without „(verse)“.  The file showed them under the short names, so the
two references under Translations compared counted as added by hand
\(`bcat-sentence--unaligned', state `align'): the next C-c u G would
have sent an alignment request for translations that are placed — and
set them at the segments a second time.  The part stands under the name
of its reference; the file is complete, and a second C-c u G asks
nothing."
  (bcat-sentence-test--with-source
    (with-temp-file (expand-file-name "refs.org" dir)
      (insert (replace-regexp-in-string (regexp-quote "*** Lindtner 1981\n")
                                        "*** Lindtner 1981 (verse)\n"
                                        bcat-sentence-test--refs t t)))
    (bcat-sentence-test--create src)
    (let ((file (tibetan-sentence--filepath 9 folder src)))
      (bcat-sentence-test--with-stubs bcat-sentence-test--answer
        (bcat-sentence-test--fetch src)
        (should (= 1 submits))
        (should (string-match-p "=== Lindtner 1981 (verse) ===" (cdr (car prompts))))
        (should (string-match-p
                 (regexp-quote "⟦38⟧ *Translation:* Indescribable and invisible, \\\\\n*Lindtner 1981 (verse):*")
                 (bcat-sentence-test--file-text src)))
        (should-not (bcat-sentence--unaligned file))
        (should-not (bcat-sentence-fetch-state file '(38 39)))
        (bcat-sentence-test--fetch src)
        (should (= 1 submits))))))

(ert-deftest bcat-sentence-reference-shown-under-its-short-name ()
  "MSA IX.65 as it is on disk (sent-138-msa.org, landed 4.12.): the
segments show the parts of „Dharmachakra 2014 (verse)“ under
„Dharmachakra 2014“.  C-c u L does not change that — what the file
shows wins over the kept answer.  The reference is placed all the same:
not „added by hand“ (`bcat-sentence--unaligned'), the file complete, no
alignment request on the next C-c u G.  A reference that IS added by
hand is still found, and a short name that is a reference of its own
\(Lévi 1911 beside Lévi 1911 (engl.)) stands for itself alone."
  (bcat-sentence-test--with-source
    (with-temp-file (expand-file-name "refs.org" dir)
      (insert (replace-regexp-in-string (regexp-quote "*** Lindtner 1981\n")
                                        "*** Lindtner 1981 (verse)\n"
                                        bcat-sentence-test--refs t t)))
    (bcat-sentence-test--create src)
    (let ((file (tibetan-sentence--filepath 9 folder src)))
      (bcat-sentence-test--with-stubs bcat-sentence-test--answer
        (bcat-sentence-test--fetch src)
        ;; as it landed before: the part under the short name
        (bcat-sentence--write file (replace-regexp-in-string
                                    "\\\\\\\\\n\\*Lindtner 1981 (verse):\\*" "\\\\\n*Lindtner 1981:*"
                                    (bcat-sentence--text file) t t))
        (should (string-match-p "^\\*Lindtner 1981:\\* "
                                (bcat-sentence--segments-part (bcat-sentence--text file))))
        (should (assoc "Lindtner 1981 (verse)" (bcat-sentence--compared file)))
        (should-not (bcat-sentence--unaligned file))
        (should-not (bcat-sentence-fetch-state file '(38 39)))
        (bcat-sentence-test--fetch src)
        (should (= 1 submits))
        ;; added by hand: found as before
        (bcat-sentence--add-compared file "Ruegg 1981" "Unsayable and unseen.")
        (should (equal '("Ruegg 1981") (mapcar #'car (bcat-sentence--unaligned file))))
        (should (eq 'align (bcat-sentence-fetch-state file '(38 39)))))))
  ;; the short name a reference of its own, shown under it: the one with
  ;; the qualifier, added by hand, is not shown by that
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (let ((file (tibetan-sentence--filepath 9 folder src)))
      (bcat-sentence-test--with-stubs bcat-sentence-test--answer
        (bcat-sentence-test--fetch src)
        (should-not (bcat-sentence--unaligned file))
        (bcat-sentence--add-compared file "Lindtner 1981 (engl.)" "Inexpressible and invisible.")
        (should (equal '("Lindtner 1981 (engl.)") (mapcar #'car (bcat-sentence--unaligned file))))))))

(ert-deftest bcat-sentence-second-opinion-once-per-analysis ()
  "C-c u G through the fetch (MSA IX.65, 5.12.): the analysis names an
ambiguity — Fable is asked blind, once.  A reference added by hand
afterwards is placed by ONE alignment request; Fable is not asked again
for an analysis that has its second opinion.  C-u C-c u G writes a new
analysis: without the block of the old one, and asked about anew."
  (require 'bcat-second-opinion)
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (let* ((file (tibetan-sentence--filepath 9 folder src))
           (analysis (replace-regexp-in-string
                      (regexp-quote " \"comparison\": \"\"}")
                      (concat " \"comparison\": \"\", \"ambiguities\": [{\"passage\": \"/bltar med pa/\","
                              " \"segment\": 38, \"readings\": [\"‘invisible’\", \"‘not to be looked at’\"],"
                              " \"chosen\": \"‘invisible’\", \"why\": \"The parallel has adraṣṭavya.\"}]}")
                      bcat-sentence-test--answer t t))
           (bcat-model "claude-opus-5-5") (bcat-second-opinion-model "claude-fable-5-2")
           (bcat-second-opinion-auto t))
      (bcat-sentence-test--with-stubs
          (lambda (kind)
            (pcase kind
              ("second-opinion"
               "{\"opinions\": [{\"place\": 1, \"choice\": 1, \"reading\": \"\", \"sense\": \"invisible\", \"reason\": \"As the parallel.\"}]}")
              ("bcat-align" "{\"segments\": []}")
              (_ analysis)))
        (add-hook 'bcat-sentence-after-fetch-functions #'bcat-second-opinion-after-fetch)
        (cl-letf (((symbol-function 'tibetan-discussion-paper--temp-source-p) #'ignore)
                  ((symbol-function 'bcat-export-after-fetch) #'ignore))
          (clrhash bcat-second-opinion--pending)
          (bcat-sentence-test--fetch src)
          (should (equal '("second-opinion" "bcat-analysis") kinds))
          (should (string-match-p "^\\*\\*\\* Second opinion" (bcat-sentence-test--file-text src)))
          ;; a reference added by hand: ONE alignment request, no more
          (bcat-sentence--add-compared file "Ruegg 1981" "Unsayable and unseen.")
          (bcat-sentence-test--fetch src)
          (should (equal '("bcat-align" "second-opinion" "bcat-analysis") kinds))
          (should (string-match-p "^\\*\\*\\* Second opinion" (bcat-sentence-test--file-text src)))
          ;; a new analysis: asked about anew
          (cl-letf (((symbol-function 'y-or-n-p) (lambda (&rest _) t)))
            (tibetan-cascade-fetch (list :source src :sent-nums '(9) :label "Satz 9") t))
          (should (equal '("second-opinion" "bcat-analysis") (seq-take kinds 2)))
          (should (= 5 submits)))))))

(provide 'bcat-sentence-test)
;;; bcat-sentence-test.el ends here
