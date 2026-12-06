;;; bcat-commentary-test.el --- Tests for verses with commentary (MSA)  -*- lexical-binding: t; -*-

;;; Commentary:
;; §5.74, Carsten 30.10.: the MSA reading — Sanskrit and Tibetan verse
;; read together, the bhāṣya below the verse („als zusätzliche Section
;; (unten) mit Text und hint“), Sthiramati's commentary as a document of
;; its own, both linked; C-c u G analyses both and puts both on the
;; reMarkable.  Fixture: a small MSA trio (Sanskrit, Tibetan, Sthiramati)
;; with the real text of IX.16, IX.15 and IX.17 short.  The sources do
;; not share sentence numbers — only Sections and :VERSE:.  Temp dirs
;; only; no network; no AI call.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'bcat-sentence-test)
(require 'bcat-commentary)
(require 'bcat-dossier)
(require 'bcat-relayout)
(require 'bcat-export)

(defconst bcat-commentary-test--sanskrit
  (concat "#+TITLE: Mahāyānasūtrālaṃkāra IX mit Bhāṣya — CAT-Quelle (Sanskrit)\n"
          "#+TIBETAN_LAYOUT: cascade\n"
          "#+CAT_TEMPLATE: bilingual\n"
          "#+CAT_PARALLEL: ../Tibetisch/mdo-cat.org\n"
          "#+CAT_COMMENTARY: ../Sthiramati/savbh-cat.org\n"
          "#+SOURCE_LANG: sa\n"
          "#+TIBETAN_TARGET_LANG: en\n"
          "#+TIBETAN_SENTENCE_REFS: refs.org\n"
          "#+TIBETAN_CLAUDE_CONTEXT: Asaṅga, Mahāyānasūtrālaṃkāra IX (bodhi), with the bhāṣya.\n\n"
          "* Sanskrit Text\n"
          "** Section IX.15\n"
          "*** Sentence 34\n:PROPERTIES:\n:VERSE: MSA IX.15\n:END:\n"
          "**** Segment 88\npañca skandhāḥ /\n"
          "**** Segment 89\naṣṭādaśa dhātavaḥ // 15\n"
          "** Section IX.16\n"
          "*** Sentence 35\n"
          "**** Segment 91\natha pañcamaḥ ślokaḥ /\n"
          "*** Sentence 36\n:PROPERTIES:\n:VERSE: MSA IX.16\n:END:\n"
          "**** Segment 92\nyathodabhājane bhinne candrabimbaṃ na dṛśyate /\n"
          "**** Segment 93\ntathā duṣṭeṣu sattveṣu buddhabimbaṃ na dṛśyate // 16\n"
          "*** Sentence 37\n"
          "**** Segment 94\nanena pañcamena sarvagatatve 'pyabhājanabhūteṣu sattveṣu abuddhabimbadarśanaṃ dṛṣṭāntena sādhayati /\n"
          "** Section IX.17\n"
          "*** Sentence 38\n:PROPERTIES:\n:VERSE: MSA IX.17\n:END:\n"
          "**** Segment 95\ndvādaśāyatanāni // 17\n")
  "Sanskrit: IX.15 (verse), IX.16 (intro, verse, bhāṣya), IX.17 (verse).")

(defconst bcat-commentary-test--tibetan
  (concat "#+TITLE: mdo sde'i rgyan, Kap. IX — CAT-Quelle\n"
          "#+TIBETAN_LAYOUT: cascade\n"
          "#+CAT_TEMPLATE: bilingual-tibetan\n"
          "#+CAT_PARALLEL: ../Sanskrit/msa-cat.org\n"
          "#+TIBETAN_TARGET_LANG: en\n"
          "#+TIBETAN_CLAUDE_CONTEXT: mdo sde'i rgyan (D4026), Tibetan of the MSA with the bhāṣya.\n\n"
          "* Tibetan Text\n"
          "** Section IX.15\n"
          "*** Sentence 62\n:PROPERTIES:\n:VERSE: MSA IX.15\n:END:\n"
          "**** Segment 135\nཕུང་པོ་ལྔ། །\n"
          "**** Segment 136\nཁམས་བཅོ་བརྒྱད། །\n"
          "** Section IX.16\n"
          "*** Sentence 64\n:PROPERTIES:\n:VERSE: MSA IX.16\n:END:\n"
          "**** Segment 139\nཇི་ལྟར་ཆུ་ཡི་སྣོད་ཆག་ན། །\n"
          "**** Segment 140\nཟླ་བའི་གཟུགས་བརྙན་མི་སྣང་བ། །\n"
          "**** Segment 141\nདེ་བཞིན་སེམས་ཅན་ངན་པ་ལ། །\n"
          "**** Segment 142\nསངས་རྒྱས་གཟུགས་ཀྱང་མི་སྣང་ངོ་། །\n"
          "*** Sentence 65\n"
          "**** Segment 143\nལྔ་པ་འདིས་ནི་ཐམས་ཅད་དུ་སོང་བ་ཡིན་ཡང་སྣོད་དུ་མ་གྱུར་པའི་སེམས་ཅན་རྣམས་ལ་སངས་རྒྱས་ཀྱི་སྐུ་མི་སྣང་བ་དཔེས་སྒྲུབ་པར་བྱེད་དོ། །\n"
          "** Section IX.17\n"
          "*** Sentence 66\n:PROPERTIES:\n:VERSE: MSA IX.17\n:END:\n"
          "**** Segment 144\nསྐྱེ་མཆེད་བཅུ་གཉིས། །\n")
  "Tibetan: the same verses, other sentence numbers.")

(defconst bcat-commentary-test--sthiramati
  (concat "#+TITLE: Sthiramati, mdo sde'i rgyan gyi 'grel bshad, Kap. IX — CAT-Quelle\n"
          "#+TIBETAN_LAYOUT: cascade\n"
          "#+CAT_TEMPLATE: commentary\n"
          "#+CAT_COMMENTS_ON: ../Sanskrit/msa-cat.org\n"
          "#+TIBETAN_TARGET_LANG: en\n"
          "#+TIBETAN_CLAUDE_CONTEXT: Sthiramati, Sūtrālaṃkāravṛttibhāṣya (D4034).\n\n"
          "* Tibetan Text\n"
          "** Section IX.15\n"
          "*** Sentence 250\n"
          "**** Segment 600\nཕུང་པོ་ལྔ། །\n"
          "**** Segment 601\nཞེས་བྱ་བ་སྨོས་ཏེ།\n"
          "** Section IX.16\n"
          "*** Sentence 258\n"
          "**** Segment 626\nདཔེ་བསྟན་པའི་ཕྱིར།\n"
          "**** Segment 627\nཇི་ལྟར་ཆུ་ཡི་སྣོད་ཆག་ན། །\n"
          "*** Sentence 259\n"
          "**** Segment 628\nཟླ་བའི་གཟུགས་བརྙན་མི་སྣང་བཞིན། །\n"
          "*** Sentence 260\n"
          "**** Segment 629\nཞེས་བྱ་བ་སྨོས་ཏེ།\n"
          "**** Segment 630\nདཔེར་ན་ཆུ་མེད་པའི་སྣོད་དུ་ཡང་ཟླ་བའི་གཟུགས་བརྙན་མི་འབྱུང་ལ་སྣོད་ཆག་པའི་ནང་དུ་ཡང་ཟླ་བའི་གཟུགས་བརྙན་མི་འབྱུང་སྟེ་འདི་ནི་དཔེའོ། །\n"
          "*** Sentence 261\n"
          "**** Segment 631\nདོན་བསྟན་པའི་ཕྱིར།\n"
          "**** Segment 632\nདེ་བཞིན་སེམས་ཅན་ངན་པ་ལ། །\n"
          "*** Sentence 262\n"
          "**** Segment 633\nསངས་རྒྱས་གཟུགས་ནི་མི་སྣང་ངོ་། །\n"
          "*** Sentence 263\n"
          "**** Segment 634\nཞེས་བྱ་བ་སྨོས་ཏེ།\n"
          "**** Segment 635\nདེ་དང་འདྲ་བར་སེམས་ཅན་གང་གི་སེམས་ཀྱི་རྒྱུད་ཆུའི་སྣོད་དང་འདྲ་བ་ལ་བསོད་ནམས་དང་ཡེ་ཤེས་ཀྱི་ཆུས་མ་བཀང་བ་དང་། །\n")
  "Sthiramati: IX.15 and IX.16 — his IX.16 covers IX.17 too (no Section of its own).")

(defmacro bcat-commentary-test--with-msa (&rest body)
  "The MSA trio in DIR: SRC (Sanskrit), TSRC (Tibetan), CSRC (Sthiramati);
FOLDER, TFOLDER, CFOLDER their analysis/; refs.org beside SRC with a
reference for verse IX.16.  No dictionary (nil rows)."
  (declare (indent 0))
  `(let* ((dir (make-temp-file "bcat-msa-" t))
          (src (expand-file-name "Sanskrit/msa-cat.org" dir))
          (tsrc (expand-file-name "Tibetisch/mdo-cat.org" dir))
          (csrc (expand-file-name "Sthiramati/savbh-cat.org" dir))
          (folder (file-name-as-directory (expand-file-name "Sanskrit/analysis" dir)))
          (tfolder (file-name-as-directory (expand-file-name "Tibetisch/analysis" dir)))
          (cfolder (file-name-as-directory (expand-file-name "Sthiramati/analysis" dir)))
          (bcat-sentence-templates t)
          (bcat-analysis-response-directory (expand-file-name "responses" dir))
          (bcat-template-directory
           (expand-file-name "../Templates/analysis"
                             (file-name-directory (locate-library "bcat-sentence-test")))))
     (unwind-protect
         (progn
           (dolist (d '("Sanskrit" "Tibetisch" "Sthiramati"))
             (make-directory (expand-file-name d dir) t))
           (with-temp-file src (insert bcat-commentary-test--sanskrit))
           (with-temp-file tsrc (insert bcat-commentary-test--tibetan))
           (with-temp-file csrc (insert bcat-commentary-test--sthiramati))
           (with-temp-file (expand-file-name "Sanskrit/refs.org" dir)
             (insert "#+TITLE: Thurman\n\n** Sentence 36\n*** Thurman 2004\n"
                     "Just as the reflection of the moon cannot be seen in a broken water pot, so the buddha's reflection is not seen in evil beings.\n"))
           (cl-letf (((symbol-function 'tibetan-gloss-table--unit-rows) (lambda (&rest _) nil)))
             ,@body))
       (dolist (b (buffer-list))
         (when (and (buffer-file-name b)
                    (string-prefix-p (file-truename dir)
                                     (file-truename (buffer-file-name b))))
           (with-current-buffer b (set-buffer-modified-p nil))
           (kill-buffer b)))
       (delete-directory dir t))))

(defun bcat-commentary-test--bhasya-with-verse (src)
  "Write #+CAT_BHASYA: with-verse into the head of the Sanskrit source
SRC: the bhāṣya of a verse stays in the verse's file, a block below the
verse — the reading of 30.10.2026 („als zusätzliche Section (unten) mit
Text und hint“), and with it the bhāṣya as a commentary document of
22.11.  A source has to ask for it since Carsten's word of 4.12. on the
sentence pair of its own: „der Schalter sollte an sich default an sein“
\(`bcat-sentence-bhasya-pair-p')."
  (let ((text (bcat-sentence-test--text-of src)))
    (with-temp-file src
      (insert (replace-regexp-in-string "^#\\+SOURCE_LANG: sa\n"
                                        "#+SOURCE_LANG: sa\n#+CAT_BHASYA: with-verse\n" text t t)))))

;; ----------------------------------------------------------------------------
;; The verse: Sanskrit and Tibetan by :VERSE:, the bhāṣya below
;; ----------------------------------------------------------------------------

(ert-deftest bcat-verse-pairs-by-verse ()
  "The MSA sources share Sections and :VERSE:, not sentence numbers:
the Sanskrit verse IX.16 (sentence 36) goes with the Tibetan verse
IX.16 (sentence 64) — its pādas, its file in the header link."
  (bcat-commentary-test--with-msa
    (let ((text (bcat-sentence-test--create-n src 36)))
      (should (string-match-p (regexp-quote (format "#+CAT_PARALLEL: [[file:../../Tibetisch/analysis/%s]"
                                                    (file-name-nondirectory
                                                     (tibetan-sentence--filepath 64 tfolder tsrc))))
                              text))
      (should (string-match-p "^#\\+CAT_PARALLEL_SEGMENTS: 139, 140, 141, 142$" text))
      (should (string-match-p (regexp-quote "ཇི་ལྟར་ཆུ་ཡི་སྣོད་ཆག་ན། །\nji ltar chu yi snod chag na/ /") text))
      (should-not (string-match-p "ལྔ་པ་འདིས" (car (split-string text "^\\*\\* Commentary")))))))

(ert-deftest bcat-verse-bhasya-section ()
  "Carsten 30.10.: the bhāṣya „im Vers als zusätzliche Section (unten)
mit Text und hint“.  The other sentences of the verse's Section — the
intro before it, the bhāṣya after — stand below the analysis, the
Sanskrit as Devanāgarī over IAST, the Tibetan as Uchen over Wylie; in
the Tibetan verse file too.  A verse without bhāṣya has no section."
  (bcat-commentary-test--with-msa
    (let ((text (bcat-sentence-test--create-n src 36)))
      (should (string-match-p
               (regexp-quote (concat "** Commentary\n*** Bhāṣya\n#+begin_verse\n"
                                     "अथ पञ्चमः श्लोकः ।\natha pañcamaḥ ślokaḥ /\n"
                                     "अनेन पञ्चमेन"))
               text))
      (should (string-match-p (regexp-quote "ལྔ་པ་འདིས་ནི་") text))
      (should (string-match-p (regexp-quote "lnga pa 'dis ni thams cad du song ba") text))
      ;; 31.10. abends: the commentary at the end, after the
      ;; explanations („Kommentare … die unbedingt mit rein müssen“).
      ;; 18.11., three parts: the last heading of * Philology, one
      ;; level down
      (should (< (string-match "^\\* Philology$" text) (string-match "^\\*\\* Segment [0-9]" text)
                 (string-match "^\\*\\* Commentary$" text)
                 (string-match "^\\* Working Translation$" text))))
    (should (string-match-p "^\\*\\* Commentary\n\\*\\*\\* Bhāṣya$" (bcat-sentence-test--create-n tsrc 64)))
    (should-not (string-match-p "Bhāṣya" (bcat-sentence-test--create-n src 38)))))

(ert-deftest bcat-verse-bhasya-section-once ()
  "The rebuild (C-c u G) keeps a file's own L1 sections (`* Handout'),
but the Bhāṣya is the template's: written anew, never carried over as
the file's own — else every landing appends it once more."
  (bcat-commentary-test--with-msa
    (bcat-sentence-test--create-n src 36)
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--verse-answers
      (bcat-sentence-test--fetch-n src 36))
    (dolist (file (list (tibetan-sentence--filepath 36 folder src)
                        (bcat-sentence-partner-file 36 src)))
      (should (= 1 (cl-count "*** Bhāṣya" (split-string (bcat-sentence-test--text-of file) "\n")
                             :test #'equal))))))

(ert-deftest bcat-verse-bhasya-sentence-opens-verse-file ()
  "A bhāṣya sentence has no file of its own: creating it (C-c u A, the
batch) gives the verse file of its Section — and never overwrites one
that exists."
  (bcat-commentary-test--with-msa
    (bcat-commentary-test--bhasya-with-verse src)
    (let ((verse-file (tibetan-sentence--filepath 36 folder src)))
      (should (file-equal-p verse-file (bcat-sentence-ensure-file 37 src)))
      (should (file-exists-p verse-file))
      (should-not (file-exists-p (tibetan-sentence--filepath 37 folder src)))
      (bcat-sentence-test--set-notes verse-file "Meine Notiz.")
      (bcat-sentence-ensure-file 35 src)
      (tibetan-cascade--ensure-files src (list (list :sent-num 37 :segs '((94 . "x")))))
      (should (string-match-p "^\\* My Notes\nMeine Notiz\\.$" (bcat-sentence-test--text-of verse-file)))
      (should-not (file-exists-p (tibetan-sentence--filepath 35 folder src))))))

(ert-deftest bcat-verse-fetch-from-bhasya-sentence ()
  "C-c u G on a bhāṣya sentence analyses its verse: the Sanskrit request
for sentence 36, then the Tibetan one with the Tibetan verse IX.16
\(139–142, not the bhāṣya 143); both verse files carry the bhāṣya."
  (bcat-commentary-test--with-msa
    (bcat-sentence-test--with-stubs
        (lambda (kind)
          (if (equal kind "bcat-tibetan")
              (concat "{\"segments\": [{\"num\": 139, \"sanskrit\": 92, \"words\": [], \"translation\": \"Just as, when\"},"
                      " {\"num\": 140, \"sanskrit\": 92, \"words\": [], \"translation\": \"the moon\"},"
                      " {\"num\": 141, \"sanskrit\": 93, \"words\": [], \"translation\": \"likewise\"},"
                      " {\"num\": 142, \"sanskrit\": 93, \"words\": [], \"translation\": \"the Buddha\"}],"
                      " \"differences\": [], \"grammar\": \"g\", \"translation\": \"t\", \"comparison\": \"\", \"rendering\": \"r\"}")
            (concat "{\"segments\": [{\"num\": 92, \"words\": [], \"translation\": \"Just as the image of the moon\"},"
                    " {\"num\": 93, \"words\": [], \"translation\": \"so the image of the Buddha\"}],"
                    " \"grammar\": \"g\", \"translation\": \"t\", \"comparison\": \"\"}")))
      (bcat-sentence-test--fetch-n src 37)
      (should (equal '("bcat-analysis" "bcat-tibetan") (seq-take (reverse kinds) 2)))
      (let ((user (cdr (nth (- (length prompts) 2) prompts))))
        (should (string-match-p (regexp-quote "[139] Tibetan: ཇི་ལྟར") user))
        (should-not (string-match-p "\\[143\\]" user)))
      (let ((text (bcat-sentence-test--text-of (tibetan-sentence--filepath 36 folder src))))
        (should (string-match-p "^\\*\\* Segment 92 · Tib\\. 139–140$" text))
        (should (string-match-p "^\\*\\*\\* Bhāṣya$" text)))
      (should (string-match-p "^\\*\\*\\* Bhāṣya$" (bcat-sentence-test--text-of
                                              (tibetan-sentence--filepath 64 tfolder tsrc)))))))

(defconst bcat-commentary-test--verse-answer-sa
  (concat "{\"segments\": [{\"num\": 92, \"words\": [], \"translation\": \"Just as the image of the moon\","
          " \"references\": [{\"name\": \"Thurman 2004\", \"text\": \"Just as the reflection of the moon\"},"
          " {\"name\": \"DharmaMitra\", \"text\": \"Inexpressible\"}]},"
          " {\"num\": 93, \"words\": [], \"translation\": \"so the image of the Buddha\"}],"
          " \"grammar\": \"g\", \"translation\": \"t\", \"comparison\": \"\","
          " \"bhasya_hint\": \"The bhāṣya reads the broken pot as the being who is no vessel (/abhājanabhūta/).\"}")
  "The Sanskrit answer for verse IX.16, with the hint on the bhāṣya.")

(defconst bcat-commentary-test--verse-answer-bo
  (concat "{\"segments\": [{\"num\": 139, \"sanskrit\": 92, \"words\": [], \"translation\": \"Just as, when\","
          " \"references\": [{\"name\": \"DharmaMitra\", \"text\": \"Inexpressible\"}]},"
          " {\"num\": 140, \"sanskrit\": 92, \"words\": [], \"translation\": \"the moon\"},"
          " {\"num\": 141, \"sanskrit\": 93, \"words\": [], \"translation\": \"likewise\"},"
          " {\"num\": 142, \"sanskrit\": 93, \"words\": [], \"translation\": \"the Buddha\"}],"
          " \"differences\": [], \"grammar\": \"g\", \"translation\": \"t\", \"comparison\": \"\", \"rendering\": \"r\"}")
  "The Tibetan answer for verse IX.16.")

(defun bcat-commentary-test--verse-answers (kind)
  (if (equal kind "bcat-tibetan") bcat-commentary-test--verse-answer-bo bcat-commentary-test--verse-answer-sa))

(ert-deftest bcat-verse-bhasya-hint ()
  "The *Hint:* under the bhāṣya: the Sanskrit request of a verse gets
its bhāṣya in both languages as context (it helps the analysis of the
verse too) and returns `bhasya_hint' — what in it matters for reading
the verse; it stands in both verse files.  A source without verses
keeps its prompt unchanged."
  (bcat-commentary-test--with-msa
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--verse-answers
      (bcat-sentence-test--fetch-n src 36)
      (let* ((first (nth (1- (length prompts)) prompts))
             (sys (car first)) (user (cdr first)))
        (should (string-match-p "\"bhasya_hint\"" sys))
        (should (string-match-p (regexp-quote "Bhāṣya on this verse (context):\nSanskrit: atha pañcamaḥ ślokaḥ / anena pañcamena") user))
        (should (string-match-p (regexp-quote "Tibetan: lnga pa 'dis ni thams cad du song ba") user)))
      (dolist (f (list (tibetan-sentence--filepath 36 folder src)
                       (tibetan-sentence--filepath 64 tfolder tsrc)))
        (should (string-match-p "^\\*Hint:\\* The bhāṣya reads the broken pot"
                                (bcat-sentence-test--text-of f))))))
  (should-not (string-match-p "bhasya" (bcat-analysis-sanskrit-system-prompt "en"))))

(ert-deftest bcat-verse-bhasya-translation ()
  "Carsten 5.11.: Vasubandhu translated (the reading dossier shows the
bhāṣya with its translation).  The Sanskrit request of a verse asks for
`bhasya_translation' beside the hint; it stands under ** Bhāṣya in both
verse files as *Translation:*, C-c u L keeps it, the dossier shows it."
  (bcat-commentary-test--with-msa
    (bcat-sentence-test--with-stubs
        (lambda (kind)
          (if (equal kind "bcat-tibetan") bcat-commentary-test--verse-answer-bo
            (replace-regexp-in-string
             "\"bhasya_hint\": " "\"bhasya_translation\": \"Now the fifth verse: by this fifth one …\", \"bhasya_hint\": "
             bcat-commentary-test--verse-answer-sa t t)))
      (bcat-sentence-test--fetch-n src 36)
      (should (string-match-p "\"bhasya_translation\"" (car (nth (1- (length prompts)) prompts))))
      (dolist (f (list (tibetan-sentence--filepath 36 folder src)
                       (tibetan-sentence--filepath 64 tfolder tsrc)))
        (let ((text (bcat-sentence-test--text-of f)))
          (should (string-match "^\\*\\*\\* Bhāṣya\n" text))
          (should (string-match-p "^\\*Translation:\\* Now the fifth verse: by this fifth one …$"
                                  (substring text (match-end 0))))))
      (let ((file (tibetan-sentence--filepath 36 folder src)))
        (bcat-relayout-file file)
        (should (string-match-p "^\\*Translation:\\* Now the fifth verse" (bcat-sentence-test--text-of file)))
        (should (equal "*Translation:* Now the fifth verse: by this fifth one …"
                       (alist-get 'translation
                                  (bcat-dossier-bhasya-layer
                                   (plist-get (bcat-relayout-file-context file) :context)))))))))

;; ----------------------------------------------------------------------------
;; Lemmata: which pāda a commentary segment quotes
;; ----------------------------------------------------------------------------

(ert-deftest bcat-verse-bhasya-translation-of-the-tibetan ()
  "Carsten 3.12. (through the MSA session): the Tibetan verse file
carried the translation of the SANSKRIT bhāṣya word for word.  The
Tibetan request of a verse pair gets the Tibetan bhāṣya and answers
`bhasya_translation' — translated from the Tibetan —; it stands under
*** Bhāṣya of the Tibetan file, the Sanskrit file keeps the translation
of the Sanskrit.  A Tibetan answer without one: the Sanskrit one, as
before (`bcat-verse-bhasya-translation')."
  (bcat-commentary-test--with-msa
    (bcat-commentary-test--bhasya-with-verse src)
    (let ((sa (replace-regexp-in-string
               "\"bhasya_hint\": "
               "\"bhasya_translation\": \"Now the fifth verse: by this fifth one …\", \"bhasya_hint\": "
               bcat-commentary-test--verse-answer-sa t t))
          (bo (replace-regexp-in-string
               "\"rendering\": "
               "\"bhasya_translation\": \"This fifth one establishes by an example …\", \"rendering\": "
               bcat-commentary-test--verse-answer-bo t t)))
      (bcat-sentence-test--with-stubs
          (lambda (kind)
            (cond ((equal kind "bcat-tibetan") bo)
                  ((string-prefix-p "bcat-commentary" kind) bcat-commentary-test--answer-16)
                  (t sa)))
        (bcat-sentence-test--fetch-n src 36)
        (let ((pr (nth (cl-position "bcat-tibetan" kinds :test #'equal) prompts)))
          (should (string-match-p "\"bhasya_translation\"" (car pr)))
          (should (string-match-p "^- bhasya_translation: .*from the Tibetan" (car pr)))
          (should (string-match-p (regexp-quote "lnga pa 'dis ni thams cad du song ba") (cdr pr))))
        (let ((skt (bcat-sentence-test--text-of (tibetan-sentence--filepath 36 folder src)))
              (tib (bcat-sentence-test--text-of (tibetan-sentence--filepath 64 tfolder tsrc))))
          (should (string-match "^\\*\\*\\* Bhāṣya\n" skt))
          (should (string-match-p "^\\*Translation:\\* Now the fifth verse: by this fifth one …$"
                                  (substring skt (match-end 0))))
          (should-not (string-match-p "This fifth one establishes" skt))
          (should (string-match "^\\*\\*\\* Bhāṣya\n" tib))
          (should (string-match-p "^\\*Translation:\\* This fifth one establishes by an example …$"
                                  (substring tib (match-end 0))))
          (should-not (string-match-p "Now the fifth verse" tib)))))))

(ert-deftest bcat-tibetan-prompt-bhasya-only-for-a-verse-pair ()
  "The Tibetan request asks for `bhasya_translation' only where a
Tibetan file of its own takes it — a verse pair (MSA); elsewhere (AS,
one bilingual file) the prompt is as before."
  (should-not (string-match-p "bhasya" (bcat-analysis-tibetan-system-prompt "en")))
  (should (string-match-p "\"bhasya_translation\"" (bcat-analysis-tibetan-system-prompt "en" t)))
  (should-not (string-match-p "Bhāṣya"
                              (bcat-analysis-tibetan-user-prompt
                               36 "MSA IX.16" '((92 "yathā" "Just as")) '((139 "ཇི་ལྟར" "ji ltar")) nil)))
  (should (string-match-p
           (regexp-quote "\n\nBhāṣya on this verse — Tibetan, to translate (bhasya_translation):\nlnga pa 'dis ni/ dpes sgrub par byed do/ /")
           (bcat-analysis-tibetan-user-prompt
            36 "MSA IX.16" '((92 "yathā" "Just as")) '((139 "ཇི་ལྟར" "ji ltar")) nil
            nil nil nil '("lnga pa 'dis ni/" "dpes sgrub par byed do/ /")))))

(ert-deftest bcat-tibetan-prompt-asks-for-the-difference-in-content ()
  "Carsten 4.12. (after reading msa-IX.64.pdf, through the MSA session):
the reader is to be told, before any analysis, where Sanskrit and
Tibetan differ in content — or could be read so (IX.64 /mahāmāya/
against /thabs chen/); what is merely formal stays with the differences
of the analysis.  The Tibetan request of every bilingual sentence asks
for `substantive_difference' (\"\" where there is none); that of a verse
pair for `bhasya_difference' too, and gets the Sanskrit bhāṣya to
compare."
  (let ((plain (bcat-analysis-tibetan-system-prompt "en"))
        (verse (bcat-analysis-tibetan-system-prompt "en" t)))
    (dolist (sys (list plain verse))
      (should (string-match-p (regexp-quote "\"rendering\": \"…\", \"substantive_difference\": \"…\"") sys))
      (should (string-match-p "^- substantive_difference: .*\"\" when" sys))
      (should (string-match-p "^- substantive_difference: .*word order" sys)))
    (should-not (string-match-p "bhasya" plain))
    (should (string-match-p (regexp-quote "\"bhasya_difference\": \"…\"") verse))
    (should (string-match-p "^- bhasya_difference: " verse)))
  (let ((args '(36 "MSA IX.16" ((92 "yathā" "Just as")) ((139 "ཇི་ལྟར" "ji ltar")) nil nil nil nil)))
    ;; without a Sanskrit bhāṣya the prompt is as before
    (should-not (string-match-p "to compare"
                                (apply #'bcat-analysis-tibetan-user-prompt
                                       (append args '(("lnga pa 'dis ni/"))))))
    (should (string-match-p
             (regexp-quote (concat "\n\nBhāṣya on this verse — Sanskrit, to compare (bhasya_difference):\n"
                                   "anena pañcamena dṛṣṭāntena sādhayati /"
                                   "\n\nBhāṣya on this verse — Tibetan, to translate (bhasya_translation):\n"
                                   "lnga pa 'dis ni/"))
             (apply #'bcat-analysis-tibetan-user-prompt
                    (append args '(("lnga pa 'dis ni/")
                                   ("anena pañcamena" "dṛṣṭāntena sādhayati /"))))))))

(ert-deftest bcat-tibetan-prompt-counts-a-chosen-reading-as-difference ()
  "The fetch of MSA IX.64 on 4.12. (Opus 5.5) left `substantive_difference'
empty — at Carsten's own example: the Sanskrit as given reads
„mahāmāyo[mahopāyo]“ (the transmitted reading with the editor's
emendation in brackets), the Tibetan /thabs chen/ renders one of the
two, so the model saw no difference and put the matter into
`differences'.  The rule says so itself now: a Sanskrit with two
readings — a variant, an emendation in brackets beside the transmitted
one — whose Tibetan goes with one of them IS such a difference, and the
answer names the reading the Tibetan renders and what the other says."
  (dolist (sys (list (bcat-analysis-tibetan-system-prompt "en")
                     (bcat-analysis-tibetan-system-prompt "en" t)))
    (should (string-match-p "^- substantive_difference: .*emendation in brackets" sys))
    (should (string-match-p "^- substantive_difference: .*goes with one of them" sys))
    (should (string-match-p "^- substantive_difference: .*which reading the Tibetan renders" sys))))

(ert-deftest bcat-tibetan-prompt-leaves-no-difference-empty ()
  "The second Tibetan request of MSA IX.64 on 4.12. (Opus 5.5, with the
rule on readings) filled `bhasya_difference' with three sentences that
end „No substantive difference exists between the two bhāṣyas on this
verse“ — and spoke of the reading of the verse there.  The handout would
print that under „Sanskrit and Tibetan differ“.  Both rules say it now:
where there is no difference the field stays empty, no sentence says
that the two agree; and the bhāṣya's field is about the two bhāṣyas, not
about the readings of the verse."
  (let ((plain (bcat-analysis-tibetan-system-prompt "en"))
        (verse (bcat-analysis-tibetan-system-prompt "en" t)))
    (dolist (sys (list plain verse))
      (should (string-match-p "^- substantive_difference: .*never a sentence saying that" sys)))
    (should (string-match-p "^- bhasya_difference: .*never a sentence saying that" verse))
    (should (string-match-p "^- bhasya_difference: .*not the readings of the verse" verse))))

(defun bcat-commentary-test--difference-texts (file)
  "(SENTENCE . BHASYA): what the sentence FILE says where Sanskrit and
Tibetan differ in content — the body of its section, the *Difference:*
under its bhāṣya; nil for what it does not have."
  (let ((text (bcat-sentence-test--text-of file)))
    (cons (and (string-match "^\\*\\* Sanskrit and Tibetan differ\n\\(.*\\)\n\n\\*\\* Tibetan rendering$" text)
               (match-string 1 text))
          (and (string-match "^\\*\\*\\* Bhāṣya\n" text)
               (string-match "^\\*Translation:\\* .*\n\n\\*Difference:\\* \\(.*\\)\n\n\\*Hint:\\* "
                             text (match-end 0))
               (match-string 1 text)))))

(ert-deftest bcat-verse-difference-in-content-lands ()
  "Carsten 4.12.: what the Tibetan answer says of a difference in content
stands in both files of the pair — `substantive_difference' as
** Sanskrit and Tibetan differ, before ** Tibetan rendering;
`bhasya_difference' under *** Bhāṣya as *Difference:*, after its
translation.  The request gets the Sanskrit bhāṣya.  C-c u L keeps both,
from the answer kept and from the file alone.  An answer without them:
no heading, no line."
  (let ((verse "The Sanskrit speaks of the image (/bimba/) of the Buddha, the Tibetan of his body (/sku/).")
        (bhasya "The Tibetan bhāṣya leaves out /pañcamena/."))
    (bcat-commentary-test--with-msa
      (bcat-commentary-test--bhasya-with-verse src)
      (let ((bo (replace-regexp-in-string
                 "\"rendering\": "
                 (format "\"substantive_difference\": \"%s\", \"bhasya_difference\": \"%s\", \"rendering\": "
                         verse bhasya)
                 bcat-commentary-test--verse-answer-bo t t))
            ;; with the translation of the bhāṣya, as every fetch since 5.11.
            (sa (replace-regexp-in-string
                 "\"bhasya_hint\": "
                 "\"bhasya_translation\": \"Now the fifth verse: by this fifth one …\", \"bhasya_hint\": "
                 bcat-commentary-test--verse-answer-sa t t)))
        (bcat-sentence-test--with-stubs
            (lambda (kind)
              (cond ((equal kind "bcat-tibetan") bo)
                    ((string-prefix-p "bcat-commentary" kind) bcat-commentary-test--answer-16)
                    (t sa)))
          (bcat-sentence-test--fetch-n src 36)
          (let ((pr (nth (cl-position "bcat-tibetan" kinds :test #'equal) prompts)))
            (should (string-match-p
                     (regexp-quote (concat "\n\nBhāṣya on this verse — Sanskrit, to compare (bhasya_difference):\n"
                                           "atha pañcamaḥ ślokaḥ / anena pañcamena sarvagatatve"))
                     (cdr pr))))
          (dolist (f (list (tibetan-sentence--filepath 36 folder src)
                           (tibetan-sentence--filepath 64 tfolder tsrc)))
            (should (equal (cons verse bhasya) (bcat-commentary-test--difference-texts f)))
            ;; C-c u L, with the answer kept …
            (bcat-relayout-file f)
            (should (equal (cons verse bhasya) (bcat-commentary-test--difference-texts f)))
            ;; … and from the file alone
            (delete-file (bcat-sentence--answers-file f))
            (bcat-relayout-file f)
            (should (equal (cons verse bhasya) (bcat-commentary-test--difference-texts f)))
            (let ((ctx (plist-get (bcat-relayout-file-context f) :context)))
              (should (equal verse (alist-get 'substantive-difference ctx)))
              (should (equal bhasya (alist-get 'bhasya-difference ctx))))))))
    ;; an answer without them
    (bcat-commentary-test--with-msa
      (bcat-commentary-test--bhasya-with-verse src)
      (bcat-sentence-test--with-stubs
          (lambda (kind)
            (cond ((equal kind "bcat-tibetan") bcat-commentary-test--verse-answer-bo)
                  ((string-prefix-p "bcat-commentary" kind) bcat-commentary-test--answer-16)
                  (t bcat-commentary-test--verse-answer-sa)))
        (bcat-sentence-test--fetch-n src 36)
        (dolist (f (list (tibetan-sentence--filepath 36 folder src)
                         (tibetan-sentence--filepath 64 tfolder tsrc)))
          (let ((text (bcat-sentence-test--text-of f)))
            (should (string-match-p "^\\*\\* Tibetan rendering$" text))
            (should-not (string-match-p "Sanskrit and Tibetan differ\\|\\*Difference:\\*" text))))))))

(defconst bcat-commentary-test--padas
  '((139 . "ji ltar chu yi snod chag na/ /")
    (140 . "zla ba'i gzugs brnyan mi snang ba/ /")
    (141 . "de bzhin sems can ngan pa la/ /")
    (142 . "sangs rgyas gzugs kyang mi snang ngo / /"))
  "The Tibetan pādas of MSA IX.16.")

(ert-deftest bcat-commentary-lemma ()
  "Sthiramati quotes the pādas as lemmata, now and then with his own
reading.  A segment is the lemma of a pāda when it consists of the
pāda's wording (a closing quote marker aside) and covers most of it;
its readings are the syllables where it differs.  An explanation that
uses the pāda's words (630) is no lemma; neither is an introduction."
  (cl-flet ((lemma (w) (bcat-commentary-lemma w bcat-commentary-test--padas)))
    (should (equal '(139) (lemma "ji ltar chu yi snod chag na/ /")))
    (should (equal '(140 ("bzhin" . "ba")) (lemma "zla ba'i gzugs brnyan mi snang bzhin/ /")))
    (should (equal '(142 ("ni" . "kyang")) (lemma "sangs rgyas gzugs ni mi snang ngo / /")))
    (should (equal '(140) (lemma "zla ba'i gzugs brnyan mi snang ba zhes bya ba la/")))
    (should-not (lemma "dper na chu med pa'i snod du yang zla ba'i gzugs brnyan mi 'byung la snod chag pa'i nang du yang zla ba'i gzugs brnyan mi 'byung ste 'di ni dpe'o/ /"))
    (should-not (lemma "dpe bstan pa'i phyir/"))
    (should-not (lemma "zhes bya ba smos te/"))))

(ert-deftest bcat-commentary-lemma-without-the-final-particle ()
  "6.12. (Prüfung MSA IX.64, ⟦1886⟧: „D4034 reads /po/ for /no/“): a
pāda that closes its sentence ends in the sentence-final particle —
thabs chen no is chen po with no, the metre drops the po.  Quoted
before „zhes bya ba“ the particle falls away and the word stands whole
\(chen po, snang ba, yin pa): the pāda's wording, no reading.  A reading
stays one: another word in the particle's place, and mo after chen —
no sentence-final particle there, which repeats the final consonant."
  (cl-flet ((lemma (w p) (bcat-commentary-lemma w (list (cons 1 p)))))
    ;; MSA IX.64d as D4034 quotes it
    (should (equal '(1) (lemma "rnam par grol ba'i thabs chen po/ /"
                               "rnam par grol ba'i thabs chen no/ /")))
    (should (equal '(1) (lemma "sangs rgyas gzugs kyang mi snang ba zhes bya ba la/"
                               "sangs rgyas gzugs kyang mi snang ngo / /")))
    ;; after a vowel the particle is no syllable of its own
    (should (equal '(1) (lemma "gzhan ni sprul pa'i sku yin pa zhes bya ba ni/"
                               "gzhan ni sprul pa'i sku yin pa'o/ /")))
    (should (equal '(1 ("bzhin" . "ngo")) (lemma "sangs rgyas gzugs kyang mi snang bzhin/ /"
                                                 "sangs rgyas gzugs kyang mi snang ngo / /")))
    (should (equal '(1 ("po" . "mo")) (lemma "rnam par grol ba'i thabs chen po/ /"
                                             "rnam par grol ba'i thabs chen mo/ /")))
    (should (equal '(1 ("pa" . "go")) (lemma "sangs rgyas gzugs kyang mi snang pa/ /"
                                             "sangs rgyas gzugs kyang mi snang go / /")))))

(defconst bcat-commentary-test--padas-60
  '((459 . "sangs rgyas rnams kyi sku dbye ba/ /")
    (460 . "rang bzhin longs spyod rdzogs pa dang / /")
    (461 . "gzhan ni sprul pa'i sku yin te/ /")
    (462 . "dang po gnyis pa'i rten yin no/ /"))
  "The Tibetan pādas of MSA IX.60.")

(ert-deftest bcat-commentary-claude-lemma-forms ()
  "30.10., first real run (MSA IX.60): Claude named all five quotations —
in the translations („As for \"the nature and …\" (verse line 2 [460])“)
— but no lemma line came of it beyond the tool's two.  The `lemma'
field is read as the pāda's number (459), as the line's place in the
verse (2 → the second pāda) or as text naming either („[460]“); the
prompt asks for the number in brackets and keeps line numbers out of
the translations."
  (bcat-commentary-test--with-msa
    (let ((l (bcat-commentary--lemmata
              "Section IX.16" csrc
              '((segments ((num . 630) (lemma . 2))
                          ((num . 631) (lemma . "[141]"))
                          ((num . 629) (lemma . "line 3"))
                          ((num . 626) (lemma . 0)))))))
      (should (equal 140 (cadr (assq 630 l))))
      (should (equal 141 (cadr (assq 631 l))))
      (should (equal 141 (cadr (assq 629 l))))
      (should-not (assq 626 l))))
  (let ((sys (bcat-commentary-system-prompt "en")))
    (should (string-match-p "number in square brackets" sys))
    (should (string-match-p "never a verse line's number" sys))))

(ert-deftest bcat-commentary-lemmata-marked ()
  "MSA IX.60: Sthiramati quotes in his own wording and word order, often
only part of a pāda — what stands before his quote marker („… zhes bya
ba la/“, „… ces bya bas“; also in the next segment) is a lemma when at
least half of it stands in one pāda, „in his own wording“.  A quotation
of the bhāṣya is no verse lemma.  „thog ma gnyis po'i gnas“ for „dang
po gnyis pa'i rten“ is left to Claude."
  (let ((lemmata (bcat-commentary-lemmata
                  '((1780 . "sangs rgyas kyi sku rnam par dbye ba'i tshigs su bcad pa bdun te zhes bya ba la/")
                    (1781 . "gong du sku gsum tha dad du 'jug pa mdo tsam du bstan nas/")
                    (1783 . "rang bzhin dang ni zhes bya ni/")
                    (1786 . "rdzogs longs spyod ces bya bas rdzogs par longs spyod pa'i sku bstan te/")
                    (1790 . "sprul pa'i sku yang gzhan yin te/ /")
                    (1791 . "zhes bya ba la/")
                    (1795 . "sangs rgyas rnams kyi sku dbye ba/ /")
                    (1798 . "thog ma gnyis po'i gnas yin no/ /")
                    (1799 . "zhes bya ba la thog ma ni chos kyi sku la bya ste/"))
                  bcat-commentary-test--padas-60
                  '("sangs rgyas kyi sku rab tu dbye ba la tshigs su bcad pa bdun no/ /"))))
    (should (equal '((1783 460 . free) (1786 460 . free) (1790 461 . free) (1795 459))
                   lemmata))))

;; --- A half-verse quoted in lines of its own (6.12., second review of IX.65) --

(defconst bcat-commentary-test--padas-65
  '((504 . "sku gsum dag gis sangs rgyas kyi/ /")
    (505 . "sku bsdus par ni shes bya ste/ /")
    (506 . "sku gsum dag gis rang gzhan gyi/ /")
    (507 . "don 'di rten dang bcas par bstan/ /"))
  "MSA IX.65 in D4026, its four pādas.")

(defconst bcat-commentary-test--segments-65
  '((1896 . "ston pa'o/ /")
    (1897 . "sangs rgyas sku yang bsdu ba ni/ /")
    (1898 . "sku gsum du yang shes par bya/ /")
    (1899 . "zhes bya ba la/")
    (1900 . "sangs rgyas rnams kyi sku ni mdor bsdu na rnam pa gsum du shes par bya ste/")
    (1906 . "bdag dang gzhan don gnas bcas pa/ /")
    (1907 . "sku gsum dag gis shin tu gnas/ /")
    (1908 . "zhes bya ba la/"))
  "Sthiramati on MSA IX.65 (D4034): the verse as D4034 has it, in two
half-verses, and what stands around them.")

(defmacro bcat-commentary-test--with-sdud (&rest body)
  "BODY with Hill's table knowing one verb: sdud, bsdus, bsdu, sdus."
  (declare (indent 0))
  `(cl-letf (((symbol-function 'bcat-verbs-forms)
              (lambda (form) (and (member form '("sdud" "bsdus" "bsdu" "sdus"))
                                  '((:lemma "sdud"))))))
     ,@body))

(ert-deftest bcat-commentary-half-verse-in-lines-of-its-own ()
  "6.12.2026, second review of MSA IX.65 (Werkzeug 6): D4034 carries a
translation of the verse of its own, and the lemma lines set it against
D4026 line by line — „sangs rgyas sku yang bsdu ba ni“ against 504 „sku
gsum dag gis sangs rgyas kyi“, „sku gsum du yang shes par bya“ against
505 „sku bsdus par ni shes bya ste“, each „not verbatim“.  The two
translations divide the words of the half-verse otherwise over its two
lines: /sku gsum/ of the second line stands in 504, /bsdu ba/ of the
first in 505 (bsdus, the same verb).  Two free quotations in segments
that follow each other, of the two pādas of one half-verse, one with a
word of the other's pāda: both are the lemma of both lines."
  (bcat-commentary-test--with-sdud
    (should (equal '((1897 504 free 505) (1898 505 free 504)
                     (1906 506 free 507) (1907 507 free 506))
                   (bcat-commentary-divided
                    '((1897 504 . free) (1898 505 . free) (1906 506 . free) (1907 507 . free))
                    bcat-commentary-test--segments-65
                    (list bcat-commentary-test--padas-65))))
    ;; whichever line Claude named for which
    (should (equal '((1897 505 free 504) (1898 504 free 505))
                   (bcat-commentary-divided
                    '((1897 505 . free) (1898 504 . free))
                    bcat-commentary-test--segments-65
                    (list bcat-commentary-test--padas-65))))))

(ert-deftest bcat-commentary-divided-leaves-the-other-lemmata ()
  "What is no half-verse quoted in two lines of its own stays: a free
quotation alone (MSA IX.64, „rtag tu mya ngan 'das ston pa“ for 496: the
words of that pāda in another order), a pair one of which gives its
pāda's wording, two free quotations that do not follow each other, two
of pādas that make no half-verse (505 and 506), a pair without a word of
the other line — and a verse of three lines has no pairs."
  (bcat-commentary-test--with-sdud
    (let ((padas-64 '((495 . "bzo dang skye dang byang chub che/ /")
                      (496 . "mya ngan 'das pa rtag ston pas/ /")
                      (497 . "sangs rgyas sprul pa'i sku 'di ni/ /")
                      (498 . "rnam par grol ba'i thabs chen no/ /")))
          (segments-64 '((1883 . "bzo dang skye dang byang chub che/ /")
                         (1884 . "rtag tu mya ngan 'das ston pa/ /")
                         (1885 . "sangs rgyas sprul pa'i sku 'di ni/ /")
                         (1886 . "rnam par grol ba'i thabs chen po/ /"))))
      (dolist (lemmata '(((1883 495) (1884 496 . free) (1885 497) (1886 498))
                         ;; both free, but each line keeps to its own pāda's words
                         ((1883 495 . free) (1884 496 . free))))
        (should (equal lemmata
                       (bcat-commentary-divided lemmata segments-64 (list padas-64))))))
    (dolist (lemmata '(;; the second gives its pāda's wording
                       ((1897 504 . free) (1898 505))
                       ;; not one after the other
                       ((1897 504 . free) (1900 505 . free))
                       ;; 505 and 506: second and third line
                       ((1897 505 . free) (1898 506 . free))))
      (should (equal lemmata
                     (bcat-commentary-divided lemmata bcat-commentary-test--segments-65
                                              (list bcat-commentary-test--padas-65)))))
    ;; three lines: no half-verses
    (should (equal '((1897 504 . free) (1898 505 . free))
                   (bcat-commentary-divided
                    '((1897 504 . free) (1898 505 . free))
                    bcat-commentary-test--segments-65
                    (list (butlast bcat-commentary-test--padas-65)))))))

(ert-deftest bcat-commentary-divided-only-lines-of-verse ()
  "A sentence of prose that takes up the words of two pādas is no line
of verse (the bhāṣya on MSA XI.15, segments 360–361 — found when the
step was tried on the documents there are, 6.12.): the two lines of a
half-verse quoted in lines of its own are about as long as its pādas.
D4034 on IX.63 is such a pair: „gnyis la“ stands in its first line, in
D4026's second."
  (bcat-commentary-test--with-sdud
    (let ((lemmata '((360 357 . free) (361 358 . free))))
      (should (equal lemmata
                     (bcat-commentary-divided
                      lemmata
                      '((360 . "ji ltar sgyu ma de la sgyu ma byas pa rta dang glang po che dang gser la sogs pa'i gzugs de'i ngo bor snang ba de bzhin du yang dag pa ma yin pa'i kun tu rtog pa de la gnyis su 'khrul pa gzung ba dang /")
                        (361 . "'dzin pa nyid du snang ba kun brtags pa'i ngo bo nyid kyi rnam par rig par bya'o/ /"))
                      '(((355 . "ji ltar sgyu ma de bzhin du/ /")
                         (356 . "yang dag ma yin kun rtog brjod/ /")
                         (357 . "sgyu ma byas pa ji lta bar/ /")
                         (358 . "de bzhin gnyis su 'khrul pa brjod/ /")))))))
    (should (equal '((1869 487 free 488) (1870 488 free 487))
                   (bcat-commentary-divided
                    '((1869 487 . free) (1870 488 . free))
                    '((1869 . "gnyis la don gnyis phun sum tshogs/ /")
                      (1870 . "rnam pa kun du rab tu gnas/ /"))
                    '(((485 . "sangs rgyas sprul pa dpag med pa/ /")
                       (486 . "sprul pa'i skur ni 'dod pa ste/ /")
                       (487 . "don gnyis phun sum tshogs pa ni/ /")
                       (488 . "rnam pa thams cad gnyis la gnas/ /"))))))))

(ert-deftest bcat-commentary-lemma-line-of-a-divided-half-verse ()
  "The lemma line of such a quotation names both pādas, the lower first,
each with its link, and says how they are quoted — in the name of the
witness or the commentator like every free quotation."
  (should (equal "not verbatim, the two lines divided otherwise"
                 (bcat-commentary-reading-text '(free 505) '("D4034" . t))))
  (should (equal "in his own wording, the two lines divided otherwise"
                 (bcat-commentary-reading-text '(free 505) '("Phywa pa"))))
  (bcat-commentary-test--with-msa
    (bcat-commentary-test--with-siglum csrc "D4034")
    (let* ((doc (bcat-sentence-ensure-file 259 csrc))
           (section (bcat-commentary--doc-section doc csrc))
           (verses (bcat-commentary--verses section src csrc))
           (reader (bcat-commentary--reader csrc)))
      (dolist (hit '((140 free 139) (139 free 140)))
        (let ((line (bcat-commentary--lemma-line hit verses src doc reader)))
          (should (string-match-p
                   (concat "\\`verse, \\[\\[file:[^]]+::Segment 139\\]\\[Tib\\. 139\\]\\]"
                           "–\\[\\[file:[^]]+::Segment 140\\]\\[140\\]\\]"
                           ".* — not verbatim, the two lines divided otherwise\\'")
                   line))))
      ;; a lemma of one pāda as before
      (should (string-match-p "\\`verse, \\[\\[file:[^]]+::Segment 140\\]\\[Tib\\. 140\\]\\] — not verbatim\\'"
                              (bcat-commentary--lemma-line '(140 . free) verses src doc reader))))))

(ert-deftest bcat-commentary-lemmata-go-through-divided ()
  "Both ways to the lemmata of a Section tell the divided half-verses:
the tool's own (C-c u A) and Claude's with the tool's (C-c u G) — each
hands `bcat-commentary-divided' the Section's segments and the pādas
verse by verse, the verse that follows included."
  (bcat-commentary-test--with-msa
    (let ((seen '()))
      (cl-letf (((symbol-function 'bcat-commentary-divided)
                 (lambda (lemmata wylies groups)
                   (push (list wylies groups) seen)
                   (cons '(0 0 . divided) lemmata))))
        (should (equal '(0 0 . divided) (car (bcat-commentary-lemmata-for "Section IX.15" csrc))))
        (should (equal '(0 0 . divided)
                       (car (bcat-commentary--lemmata "Section IX.15" csrc '((segments . nil))))))
        (should (= 2 (length seen)))
        (dolist (call seen)
          (should (equal (bcat-commentary--segment-wylies "Section IX.15" csrc) (nth 0 call)))
          ;; verse by verse: the verse of IX.15, then IX.16 that follows
          (should (equal (append (bcat-commentary--padas
                                  (bcat-commentary--verses "Section IX.15" src csrc) src)
                                 (bcat-commentary--padas
                                  (bcat-commentary--following-verses "Section IX.15" src csrc) src))
                         (apply #'append (nth 1 call))))
          (should (= 2 (length (nth 1 call)))))))))

(ert-deftest bcat-commentary-redivided ()
  "C-c u L, the text: the lemma line of a segment that ends in a free
reading is given the line of today where there is one (a function of the
segment); a line that states a reading, a line already told, a segment
the function has nothing for stay.  The text itself when nothing
changes."
  (let* ((old (concat "*** Segment 1897\n*Lemma:* verse, [[file:a.org::Segment 504][Tib. 504]] (Skt. [[file:b.org::Segment 309][309]]) — not verbatim\n\n"
                      "*** Segment 1898\n*Lemma:* verse, [[file:a.org::Segment 505][Tib. 505]] — in his own wording\n\n"
                      "*** Segment 1884\n*Lemma:* verse, [[file:a.org::Segment 496][Tib. 496]] — not verbatim\n\n"
                      "*** Segment 1886\n*Lemma:* verse, [[file:a.org::Segment 498][Tib. 498]] — D4034 reads /po/ for /no/\n"))
         (asked '())
         (line-of (lambda (seg)
                    (push seg asked)
                    (and (memq seg '(1897 1898 1886)) (format "verse, NEW %d" seg))))
         (new (bcat-commentary-redivided old line-of)))
    (should (equal (concat "*** Segment 1897\n*Lemma:* verse, NEW 1897\n\n"
                           "*** Segment 1898\n*Lemma:* verse, NEW 1898\n\n"
                           "*** Segment 1884\n*Lemma:* verse, [[file:a.org::Segment 496][Tib. 496]] — not verbatim\n\n"
                           "*** Segment 1886\n*Lemma:* verse, [[file:a.org::Segment 498][Tib. 498]] — D4034 reads /po/ for /no/\n")
                   new))
    ;; only the lines that end in a free reading are asked about
    (should (equal '(1884 1898 1897) asked))
    (let ((same "*** Segment 1\n*Lemma:* verse, Tib. 5 — verbatim\n"))
      (should (eq same (bcat-commentary-redivided same (lambda (_seg) "x")))))))

(ert-deftest bcat-commentary-relabelled-keeps-the-divided ()
  "A lemma line of a divided half-verse changes hands like every free
quotation (`bcat-commentary-relabelled'): „in his own wording, the two
lines divided otherwise“ of a commentary kept in translation becomes
„not verbatim, …“."
  (let ((old "*** Segment 7\n*Lemma:* verse, Tib. 504–505 — in his own wording, the two lines divided otherwise\n"))
    (should (equal "*** Segment 7\n*Lemma:* verse, Tib. 504–505 — not verbatim, the two lines divided otherwise\n"
                   (bcat-commentary-relabelled old '("D4034" . t))))))

(ert-deftest bcat-commentary-relayout-tells-the-divided-half-verses ()
  "C-c u L on a commentary document hands its text to
`bcat-commentary-redivided' with a function of the segment — no request."
  (bcat-commentary-test--with-msa
    (let ((doc (bcat-sentence-ensure-file 259 csrc))
          (seen nil) (fired nil))
      (cl-letf (((symbol-function 'tibetan-discussion--submit) (lambda (&rest _) (setq fired t)))
                ((symbol-function 'bcat-commentary-redivided)
                 (lambda (text line-of)
                   (setq seen (and (functionp line-of) (string-match-p "^\\*Lemma:\\* " text) t))
                   (concat text "# redivided\n"))))
        (bcat-relayout-file doc)
        (should seen)
        (should-not fired)
        (should (string-match-p "^# redivided$" (bcat-sentence-test--text-of doc)))))))

;; --- The verse that follows (5.12., review of MSA IX.64/65, cause 6) --------

(ert-deftest bcat-commentary-following-verse ()
  "5.12., review of MSA IX.64/65: Sthiramati's Section on IX.64–65 goes
on to IX.66 — „gnas dang bsam pa rnams dang ni / las kyang de dang
mtshungs par 'dod“ is IX.66ab, and its two lines stood as lemmata of
IX.65cd.  The verse that follows a commentary Section is the lead's
verse after the last one the Section covers: Sthiramati's IX.15 ends
where his IX.16 begins — IX.16 follows; his IX.16 covers IX.17 too, the
last verse — none follows.  The bhāṣya of a verse is that verse's alone
and has none."
  (bcat-commentary-test--with-msa
    (should (equal '(36) (mapcar (lambda (v) (plist-get v :sent-num))
                                 (bcat-commentary--following-verses "Section IX.15" src csrc))))
    (should-not (bcat-commentary--following-verses "Section IX.16" src csrc))
    (should-not (bcat-commentary--following-verses "Section IX.16" src tsrc))))

(ert-deftest bcat-commentary-lemmata-of-the-following-verse ()
  "A segment that consists of a line of the verse that follows is that
line's lemma (a commentator who quotes in the verse's wording) — its
wording only: a free quotation of the following verse is left to
Claude, who sees that verse in the request (the syllables of „snod chag
ces bya bas“ stand in many a sentence)."
  (should (equal '((600 135) (602 139))
                 (bcat-commentary-lemmata
                  '((600 . "phung po lnga/ /")
                    (601 . "zhes bya ba smos te/")
                    (602 . "ji ltar chu yi snod chag na/ /")
                    (603 . "zhes bya ba la/")
                    (604 . "snod chag ces bya bas ni snod chag pa bstan te/"))
                  '((135 . "phung po lnga/ /") (136 . "khams bco brgyad/ /"))
                  nil
                  '((139 . "ji ltar chu yi snod chag na/ /")
                    (140 . "zla ba'i gzugs brnyan mi snang ba/ /"))))))

(ert-deftest bcat-commentary-lemma-of-the-following-verse ()
  "Claude names a line of the verse that follows (the request lists it
with its numbers): the segment is that line's lemma, and its line in
the document says of which verse — with the link into that verse's
Tibetan file once there is one.  Such a line is no lemma of the verses
the Section covers: the verse files' links do not count it."
  (bcat-commentary-test--with-msa
    (let ((l (bcat-commentary--lemmata
              "Section IX.15" csrc
              '((segments ((num . 600) (lemma . 135))
                          ((num . 601) (lemma . 139)))))))
      (should (equal 135 (cadr (assq 600 l))))
      (should (equal '(139 . free) (cdr (assq 601 l)))))
    (let* ((verses (bcat-commentary--verses "Section IX.15" src csrc))
           (next (bcat-commentary--following-verses "Section IX.15" src csrc))
           (doc (bcat-commentary-file "Section IX.15" csrc)))
      (should (equal "following verse (MSA IX.16), Tib. 139 — in his own wording"
                     (bcat-commentary--lemma-line '(139 . free) verses src doc '("Sthiramati") next)))
      ;; the verse's own line as before
      (should (string-match-p "\\`verse, .*Tib\\. 135\\(?:\\]\\]\\)? — verbatim\\'"
                              (bcat-commentary--lemma-line '(135) verses src doc '("Sthiramati") next)))
      ;; the following verse analysed: its Tibetan file is linked
      (let ((tfile (bcat-sentence-partner-file 36 src)))
        (make-directory (file-name-directory tfile) t)
        (with-temp-file tfile (insert "#+TITLE: x\n\n* Philology\n** Segment 139 · Skt. 92\n"))
        (should (equal (concat "following verse (MSA IX.16), "
                               "[[file:../../Tibetisch/analysis/" (file-name-nondirectory tfile)
                               "::Segment 139][Tib. 139]] (Skt. [[file:../../Sanskrit/analysis/"
                               (file-name-nondirectory (tibetan-sentence--filepath 36 folder src))
                               "::Segment 92][92]]) — not verbatim")
                       (bcat-commentary--lemma-line '(139 . free) verses src doc '("D4034" . t) next)))))
    ;; in the document
    (let* ((ctx (bcat-commentary-rump-context "Section IX.15" csrc nil '((600 135) (601 139 . free))))
           (segs (alist-get 'segments (car (alist-get 'sentences ctx)))))
      (should (string-prefix-p "verse, " (alist-get 'lemma (nth 0 segs))))
      (should (string-prefix-p "following verse (MSA IX.16), " (alist-get 'lemma (nth 1 segs)))))))

(ert-deftest bcat-commentary-reading-text ()
  "A lemma's readings as text for the files: „verbatim“ without any; a
free quotation „in his own wording“ of a commentator, „not verbatim“ of
a witness; else who reads what for the verse's wording — the witness
the source names (D4034), not the commentator, where there is one.
5.12., review of MSA IX.64: the quotations of the verse in D4034 were
put down to Sthiramati („in his own wording“, „Sthiramati reads /po/
for /no/“) — they are the wording of the commentary's translators; and
every commentary's were, the bhāṣya's and Phywa pa's too."
  (should (equal "verbatim" (bcat-commentary-reading-text nil '("D4034" . t))))
  (should (equal "verbatim" (bcat-commentary-reading-text nil '("Phywa pa"))))
  (should (equal "not verbatim" (bcat-commentary-reading-text 'free '("D4034" . t))))
  (should (equal "in his own wording" (bcat-commentary-reading-text 'free '("Phywa pa"))))
  (should (equal "D4034 reads /po/ for /no/"
                 (bcat-commentary-reading-text '(("po" . "no")) '("D4034" . t))))
  (should (equal "Phywa pa reads /ni/ for /kyang/; adds /dang/; omits /yi/"
                 (bcat-commentary-reading-text '(("ni" . "kyang") ("dang" . "") ("" . "yi"))
                                               '("Phywa pa")))))

(defun bcat-commentary-test--with-siglum (source siglum)
  "Write #+TIBETAN_SIGLUM: SIGLUM into the head of SOURCE."
  (let ((coding-system-for-write 'utf-8-unix))
    (with-temp-buffer
      (insert-file-contents source)
      (insert "#+TIBETAN_SIGLUM: " siglum "\n")
      (write-region nil nil source nil 'silent))))

(ert-deftest bcat-commentary-reader ()
  "Whose wording a lemma is said to be (NAME . WITNESS): the witness a
commentary source names with #+TIBETAN_SIGLUM — for the bhāṣya of a
pair's Tibetan source, a translation by what it is, „the Bhāṣya“ at
least; else the commentator in short."
  (bcat-commentary-test--with-msa
    (should (equal '("Sthiramati") (bcat-commentary--reader csrc)))
    (should (equal '("the Bhāṣya" . t) (bcat-commentary--reader tsrc)))
    (bcat-commentary-test--with-siglum csrc "D4034")
    (bcat-commentary-test--with-siglum tsrc "D4026")
    (should (equal '("D4034" . t) (bcat-commentary--reader csrc)))
    (should (equal '("D4026" . t) (bcat-commentary--reader tsrc)))))

(ert-deftest bcat-commentary-lemma-of-the-witness ()
  "The document of a commentary whose source names its witness says the
lemmata of the witness: C-c u A in Sthiramati's source with
#+TIBETAN_SIGLUM: D4034 — „D4034 reads /bzhin/ for /ba/“, not
„Sthiramati reads“."
  (bcat-commentary-test--with-msa
    (bcat-commentary-test--with-siglum csrc "D4034")
    (let ((text (bcat-sentence-test--text-of (bcat-sentence-ensure-file 259 csrc))))
      (should (string-match-p (regexp-quote "[Tib. 139]] — verbatim") text))
      (should (string-match-p (regexp-quote "[Tib. 140]] — D4034 reads /bzhin/ for /ba/") text))
      (should (string-match-p (regexp-quote "[Tib. 142]] — D4034 reads /ni/ for /kyang/") text))
      (should-not (string-match-p "Sthiramati reads" text)))))

(ert-deftest bcat-commentary-relabelled ()
  "The *Lemma:* lines of a document written before 5.12. in the wording
of today, without a fetch: „in his own wording“ and „Sthiramati reads“
become the witness's where the source names one; the commentator's stay
\(under his name: a bhāṣya document of MSA XI said „Sthiramati adds“).
Only the lemma lines; the text itself when nothing changes."
  (let ((old (concat "*** Segment 627\n*Lemma:* verse, [[file:a.org::Segment 139][Tib. 139]] — verbatim\n\n"
                     "*Lemma:* verse, [[file:a.org::Segment 140][Tib. 140]] (Skt. [[file:b.org::Segment 92][92]])"
                     " — in his own wording\n\n"
                     "*Lemma:* verse, Tib. 141 — Sthiramati reads /po/ for /no/; adds /dang/\n\n"
                     "*Note:* in his own wording — Sthiramati reads /po/ for /no/\n")))
    (should (equal (concat "*** Segment 627\n*Lemma:* verse, [[file:a.org::Segment 139][Tib. 139]] — verbatim\n\n"
                           "*Lemma:* verse, [[file:a.org::Segment 140][Tib. 140]] (Skt. [[file:b.org::Segment 92][92]])"
                           " — not verbatim\n\n"
                           "*Lemma:* verse, Tib. 141 — D4034 reads /po/ for /no/; adds /dang/\n\n"
                           "*Note:* in his own wording — Sthiramati reads /po/ for /no/\n")
                   (bcat-commentary-relabelled old '("D4034" . t))))
    (should (string-match-p (regexp-quote "Tib. 141 — the Bhāṣya reads /po/ for /no/; adds /dang/")
                            (bcat-commentary-relabelled old '("the Bhāṣya" . t))))
    (should (eq old (bcat-commentary-relabelled old '("Sthiramati"))))
    (let ((new (bcat-commentary-relabelled old '("D4034" . t))))
      (should (eq new (bcat-commentary-relabelled new '("D4034" . t))))
      ;; and back, should the source lose its siglum
      (should (equal (replace-regexp-in-string "Sthiramati reads /po/ for /no/; adds" "Phywa pa reads /po/ for /no/; adds"
                                               old t t)
                     (bcat-commentary-relabelled new '("Phywa pa")))))))

(ert-deftest bcat-commentary-relayout-relabels-the-lemmata ()
  "C-c u L on a commentary document written before 5.12. puts its lemma
lines in the wording of today (`bcat-commentary-relabelled') — no
request; a second run changes nothing."
  (bcat-commentary-test--with-msa
    (let* ((doc (bcat-sentence-ensure-file 259 csrc))
           (before (bcat-sentence-test--text-of doc))
           (fired nil))
      (should (string-match-p (regexp-quote "[Tib. 140]] — Sthiramati reads /bzhin/ for /ba/") before))
      (bcat-commentary-test--with-siglum csrc "D4034")
      (cl-letf (((symbol-function 'tibetan-discussion--submit) (lambda (&rest _) (setq fired t))))
        (should (equal doc (bcat-relayout-file doc)))
        (let ((text (bcat-sentence-test--text-of doc)))
          (should-not fired)
          (should (string-match-p (regexp-quote "[Tib. 140]] — D4034 reads /bzhin/ for /ba/") text))
          (should-not (string-match-p "Sthiramati reads" text))
          (should (equal doc (bcat-relayout-file doc)))
          (should (equal text (bcat-sentence-test--text-of doc))))))))

(ert-deftest bcat-commentary-relayout-reads-the-lemmata-again ()
  "6.12. (Prüfung MSA IX.64, ⟦1886⟧): C-c u L on a commentary document
finds the reading a lemma line states again in the segment and the pāda
it names (`bcat-commentary-reread') — a document written before 6.12.
says „D4034 reads /po/ for /no/“ of a pāda quoted without its
sentence-final particle.  No request; the reading the sources bear out
stays; a second run changes nothing."
  (bcat-commentary-test--with-msa
    (bcat-commentary-test--with-siglum csrc "D4034")
    (let ((doc (bcat-sentence-ensure-file 259 csrc))
          (fired nil))
      (let ((text (bcat-sentence-test--text-of doc)))
        (should (string-match-p (regexp-quote "[Tib. 139]] — verbatim") text))
        (should (string-match-p (regexp-quote "[Tib. 140]] — D4034 reads /bzhin/ for /ba/") text))
        ;; what the tool wrote of such a line before: pāda 139 is quoted word for word
        (let ((coding-system-for-write 'utf-8-unix))
          (with-temp-file doc
            (insert (replace-regexp-in-string (regexp-quote "[Tib. 139]] — verbatim")
                                              "[Tib. 139]] — D4034 reads /po/ for /no/" text t t)))))
      (cl-letf (((symbol-function 'tibetan-discussion--submit) (lambda (&rest _) (setq fired t))))
        (should (equal doc (bcat-relayout-file doc)))
        (let ((text (bcat-sentence-test--text-of doc)))
          (should-not fired)
          (should (string-match-p (regexp-quote "[Tib. 139]] — verbatim") text))
          (should-not (string-match-p "reads /po/ for /no/" text))
          (should (string-match-p (regexp-quote "[Tib. 140]] — D4034 reads /bzhin/ for /ba/") text))
          (should (equal doc (bcat-relayout-file doc)))
          (should (equal text (bcat-sentence-test--text-of doc))))))))

(ert-deftest bcat-commentary-reread ()
  "The readings of a document's *Lemma:* lines as they are found today:
only a line that states a reading is asked about, with its segment and
the pāda it names; what is found stands in the reader's name, „verbatim“
without a reading; a line the sources no longer bear out as the pāda's
wording stays.  The text itself when nothing changes."
  (let* ((old (concat "*** Segment 627\n*Lemma:* verse, [[file:a.org::Segment 139][Tib. 139]] — verbatim\n\n"
                      "*** Segment 628\n*Lemma:* verse, [[file:a.org::Segment 140][Tib. 140]] (Skt. [[file:b.org::Segment 92][92]])"
                      " — D4034 reads /po/ for /no/\n\n"
                      "*** Segment 629\n*Lemma:* verse, Tib. 141 — not verbatim\n\n"
                      "*** Segment 630\n*Lemma:* following verse (MSA IX.17), Tib. 143 — D4034 reads /ni/ for /kyang/; adds /dang/\n\n"
                      "*** Segment 631\n*Lemma:* verse, Tib. 142 — D4034 omits /yi/\n\n"
                      "*Note:* D4034 reads /po/ for /no/\n"))
         (asked '())
         (of (lambda (seg pada)
               (push (list seg pada) asked)
               (pcase seg (628 '(t)) (630 '(t ("ni" . "kyang"))) (_ nil))))
         (new (bcat-commentary-reread old of '("D4034" . t))))
    (should (equal '((628 140) (630 143) (631 142)) (reverse asked)))
    (should (equal (concat "*** Segment 627\n*Lemma:* verse, [[file:a.org::Segment 139][Tib. 139]] — verbatim\n\n"
                           "*** Segment 628\n*Lemma:* verse, [[file:a.org::Segment 140][Tib. 140]] (Skt. [[file:b.org::Segment 92][92]])"
                           " — verbatim\n\n"
                           "*** Segment 629\n*Lemma:* verse, Tib. 141 — not verbatim\n\n"
                           "*** Segment 630\n*Lemma:* following verse (MSA IX.17), Tib. 143 — D4034 reads /ni/ for /kyang/\n\n"
                           "*** Segment 631\n*Lemma:* verse, Tib. 142 — D4034 omits /yi/\n\n"
                           "*Note:* D4034 reads /po/ for /no/\n")
                   new))
    (should (eq new (bcat-commentary-reread new (lambda (seg _) (pcase seg (630 '(t ("ni" . "kyang"))))) '("D4034" . t))))))

(ert-deftest bcat-commentary-relayout-checks-verb-stems ()
  "5.12. (Prüfung MSA IX.64/65: „V pf.“ at ston pa in the Sthiramati
document): C-c u L on a document written before sets the label of a
verb's stem by the table of verb stems — in place, no request; a second
pass changes nothing."
  (bcat-commentary-test--with-msa
    (make-directory cfolder t)
    (let ((doc (expand-file-name "comm-IX.16-savbh.org" cfolder))
          (fired nil)
          (bcat-verbs--index nil))
      (bcat-verbs-load '(("ston" "Present: {ston} CD.\nPast: {bstan} CD.\nFuture: {bstan} CD.\nImperative: {ston} CD.")))
      (with-temp-file doc
        (insert (replace-regexp-in-string (regexp-quote "| V · verbal noun     | COM    |")
                                          "| V pf. · verbal noun | COM    |"
                                          bcat-commentary-test--shad-document t t)))
      (should (string-match-p "V pf\\. · verbal noun" (bcat-sentence-test--text-of doc)))
      (cl-letf (((symbol-function 'tibetan-discussion--submit) (lambda (&rest _) (setq fired t))))
        (should (equal doc (bcat-relayout-file doc)))
        (let ((text (bcat-sentence-test--text-of doc)))
          (should-not fired)
          (should (string-match-p "| V pres\\. · verbal noun +| COM +|" text))
          (should-not (string-match-p "V pf\\." text))
          (should (equal doc (bcat-relayout-file doc)))
          (should (equal text (bcat-sentence-test--text-of doc))))))))

(ert-deftest bcat-commentary-names-no-field ()
  "5.12.: the commentary's request has the rule against naming a field
of the JSON, and C-c u L on a document written before takes such a name
out of the tool's part — in place, no request; the user's own sections
keep every letter."
  (should (string-match-p "Never name a field of this JSON" (bcat-commentary-system-prompt "en")))
  (bcat-commentary-test--with-msa
    (make-directory cfolder t)
    (let ((doc (expand-file-name "comm-IX.16-savbh.org" cfolder))
          (fired nil))
      (with-temp-file doc
        (insert (replace-regexp-in-string
                 (regexp-quote "* My Notes\nNotiz.") "* My Notes\nNotiz: bhasya_hint."
                 (replace-regexp-in-string
                  (regexp-quote "*Structure:* /skye ba ston pa/ COM")
                  "*Structure:* /skye ba ston pa/ COM; see substantive_difference"
                  bcat-commentary-test--shad-document t t)
                 t t)))
      (cl-letf (((symbol-function 'tibetan-discussion--submit) (lambda (&rest _) (setq fired t))))
        (should (equal doc (bcat-relayout-file doc)))
        (let ((text (bcat-sentence-test--text-of doc)))
          (should-not fired)
          (should (string-match-p (regexp-quote "COM; see „Sanskrit and Tibetan differ“\n") text))
          (should (string-match-p (regexp-quote "* My Notes\nNotiz: bhasya_hint.") text))
          (should (equal doc (bcat-relayout-file doc)))
          (should (equal text (bcat-sentence-test--text-of doc))))))))

(ert-deftest bcat-verse-partner-file-numbers ()
  "30.10.: the Tibetan file of a verse pair was handled under the
SANSKRIT sentence number — prepared as sentence 36 of the Tibetan source
\(a stray sent-036-mdo.org), its header „Sentence 36“, its references
looked up for sentence 36.  In the MSA the numbers differ: the Tibetan
verse IX.16 is sentence 64, and only its file exists."
  (bcat-commentary-test--with-msa
    (bcat-commentary-test--bhasya-with-verse src)
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--verse-answers
      (bcat-sentence-test--fetch-n src 36))
    (should (equal (list (file-name-nondirectory (tibetan-sentence--filepath 64 tfolder tsrc)))
                   (directory-files tfolder nil "\\`sent-")))
    (let ((text (bcat-sentence-test--text-of (tibetan-sentence--filepath 64 tfolder tsrc))))
      (should (string-match-p "^#\\+TITLE: Sentence 64 Analysis$" text))
      (should (string-match-p (regexp-quote "#+SOURCE: [[file:../mdo-cat.org::*Sentence 64]") text))
      (should (string-match-p "^#\\+CAT_PARALLEL_SEGMENTS: 92, 93$" text)))))
;; ----------------------------------------------------------------------------
;; The commentary document (no AI)
;; ----------------------------------------------------------------------------

(ert-deftest bcat-commentary-section-and-file ()
  "One commentary document per Sthiramati Section, beside his source:
verse IX.16 → comm-IX.16-savbh.org; IX.17, which has no Section of its
own with him, is covered by IX.16 (Sthiramati's IX.2 covers IX.3)."
  (bcat-commentary-test--with-msa
    (should (equal "Section IX.16" (bcat-commentary-section "Section IX.16" src csrc)))
    (should (equal "Section IX.16" (bcat-commentary-section "Section IX.17" src csrc)))
    (should (equal "Section IX.15" (bcat-commentary-section "Section IX.15" src csrc)))
    (should (equal (expand-file-name "comm-IX.16-savbh.org" cfolder)
                   (bcat-commentary-file "Section IX.16" csrc)))))

(defconst bcat-commentary-test--phywa
  (concat "#+TITLE: Phywa pa chos kyi seng ge, mDo sde rgyan gyi bshad pa — CAT-Quelle\n"
          "#+TIBETAN_LAYOUT: cascade\n"
          "#+CAT_TEMPLATE: commentary\n"
          "#+CAT_COMMENTS_ON: ../Sanskrit/msa-cat.org\n"
          "#+CAT_SHORT: Phywa pa\n"
          "#+TIBETAN_TARGET_LANG: en\n\n"
          "* Phywa pa\n"
          "** Section IX.15–17 Einleitung\n"
          "*** Sentence 2001                                              :phywa:\n"
          "**** Segment 1\nདོན་བཅུ་ལས།\n"
          "** Section IX.15–16 sgyu ma'i mtshan nyid\n"
          "*** Sentence 15\n:PROPERTIES:\n:VERSE: MSA IX.15 (tib. X.15)\n:END:\n"
          "**** Segment 10\nཕུང་པོ་ལྔ། །\n"
          "*** Sentence 16\n:PROPERTIES:\n:VERSE: MSA IX.16 (tib. X.16)\n:END:\n"
          "**** Segment 11\nཇི་ལྟར་ཆུ་ཡི་སྣོད་ཆག་ན། །\n"
          "*** Sentence 2003                                              :phywa:\n"
          "**** Segment 20\nཇི་ལྟར་ཆུ་ཡི་སྣོད་ཆག་ན། །\n"
          "**** Segment 21\nཞེས་པ་ནི་དཔེའོ། །\n"
          "*** Sentence 2004                                              :phywa:\n"
          "**** Segment 22\nདེ་ལྟར་ན་སྒྱུ་མའི་མཚན་ཉིད་དོ། །\n"
          "** Section IX.17 dpe dang sbyar ba\n"
          "*** Sentence 17\n:PROPERTIES:\n:VERSE: MSA IX.17 (tib. X.17)\n:END:\n"
          "**** Segment 12\nསྐྱེ་མཆེད་བཅུ་གཉིས། །\n"
          "*** Sentence 2005                                              :phywa:\n"
          "**** Segment 23\nདཔེ་དང་སྦྱར་བའོ། །\n")
  "A commentary as Phywa pa's on MSA XI.15–20 (22.11.): he comments on
pairs of verses under titles of his own, after an introduction to the
whole group, and his source has the root verses with it.")

(defmacro bcat-commentary-test--with-phywa (&rest body)
  "As `bcat-commentary-test--with-msa', the commentary of the Sanskrit
source being PSRC (Phywa pa, PFOLDER its analysis/) instead of
Sthiramati."
  (declare (indent 0))
  `(bcat-commentary-test--with-msa
     (let* ((psrc (expand-file-name "Phywa/phywa-cat.org" dir))
            (pfolder (file-name-as-directory (expand-file-name "Phywa/analysis" dir))))
       (make-directory (expand-file-name "Phywa" dir) t)
       (with-temp-file psrc (insert bcat-commentary-test--phywa))
       (with-temp-file src
         (insert (replace-regexp-in-string "\\.\\./Sthiramati/savbh-cat\\.org" "../Phywa/phywa-cat.org"
                                           bcat-commentary-test--sanskrit t)))
       (ignore pfolder)
       ,@body)))

(ert-deftest bcat-commentary-sections-by-range ()
  "Carsten 22.11. (MSA XI with Phywa pa: „so wie bei IX … + Phya Pa“;
the dossier stays „je Vers“): Phywa pa comments on pairs of verses
under titles of his own — „XI.15–16 sgyu ma'i mtshan nyid“ — after an
introduction to the group, „XI.15–20 Einleitung“.  A Section of a
commentary whose title begins with a range of verse Sections covers
those; a verse has every Section that covers it, the widest first —
but one that only introduces a group (a narrower one covers the verse
too) stands at the first verse of its range alone.  „The“ Section of a
verse is the narrowest.  A commentary with Sections named like the
verses' (Sthiramati) is as before: his IX.16 covers IX.17."
  (bcat-commentary-test--with-phywa
    (should (equal '("Section IX.15–17 Einleitung" "Section IX.15–16 sgyu ma'i mtshan nyid")
                   (bcat-commentary-sections "Section IX.15" src psrc)))
    (should (equal '("Section IX.15–16 sgyu ma'i mtshan nyid")
                   (bcat-commentary-sections "Section IX.16" src psrc)))
    (should (equal '("Section IX.17 dpe dang sbyar ba")
                   (bcat-commentary-sections "Section IX.17" src psrc)))
    (should (equal "Section IX.15–16 sgyu ma'i mtshan nyid"
                   (bcat-commentary-section "Section IX.15" src psrc)))
    ;; what a Section covers, and the verses there
    (should (equal '("Section IX.15" "Section IX.16")
                   (bcat-commentary--covered "Section IX.15–16 sgyu ma'i mtshan nyid" src psrc)))
    (should (equal '("Section IX.15" "Section IX.16" "Section IX.17")
                   (bcat-commentary--covered "Section IX.15–17 Einleitung" src psrc)))
    (should (equal '(34 36)
                   (mapcar (lambda (v) (plist-get v :sent-num))
                           (bcat-commentary--verses "Section IX.15–16 sgyu ma'i mtshan nyid" src psrc))))
    ;; its document
    (should (equal (expand-file-name "comm-IX.15-16-sgyu-ma-i-mtshan-nyid-phywa.org" pfolder)
                   (bcat-commentary-file "Section IX.15–16 sgyu ma'i mtshan nyid" psrc)))
    ;; Sthiramati, named like the verses
    (should (equal '("Section IX.16") (bcat-commentary-sections "Section IX.17" src csrc)))
    (should (equal '("Section IX.16") (bcat-commentary-sections "Section IX.16" src csrc)))
    (should (equal '("Section IX.16" "Section IX.17") (bcat-commentary--covered "Section IX.16" src csrc)))))

(ert-deftest bcat-commentary-root-verses-are-no-commentary ()
  "Phywa pa's source has the root verses with it (Sentence 15, 16 with
:VERSE:, before his sentences on them).  In a commentary source a
sentence with :VERSE: is the text commented on, not commentary: it is
no sentence of the commentary document, and nothing is asked about it."
  (bcat-commentary-test--with-phywa
    (should (equal '(2003 2004)
                   (mapcar (lambda (s) (plist-get s :sent-num))
                           (bcat-commentary--sentences "Section IX.15–16 sgyu ma'i mtshan nyid" psrc))))
    (should (equal '(2001)
                   (mapcar (lambda (s) (plist-get s :sent-num))
                           (bcat-commentary--sentences "Section IX.15–17 Einleitung" psrc))))
    ;; Sthiramati's has none
    (should (= 6 (length (bcat-commentary--sentences "Section IX.16" csrc))))))

(defun bcat-commentary-test--phywa-answer (kind file)
  "Claude's answer for a request of KIND about FILE in the Phywa trio:
the verse IX.15 or IX.16 (either language), or one of Phywa pa's
Sections — by the name of the document."
  (let ((name (file-name-nondirectory file)))
    (cond
     ((string-prefix-p "bcat-commentary" kind)
      (format "{\"segments\": [%s], \"sentences\": []}"
              (mapconcat (lambda (n) (bcat-commentary-test--segment n 0 (format "Phywa pa %d." n)))
                         (cond ((string-match-p "Einleitung" name) '(1))
                               ((string-match-p "mtshan-nyid" name) '(20 21 22))
                               (t '(23)))
                         ", ")))
     ((string-match-p "sent-03[46]-\\|sent-06[24]-" name)
      (let ((first (string-match-p "sent-034-\\|sent-062-" name)))
        (if (equal kind "bcat-tibetan")
            (if first
                (concat "{\"segments\": [{\"num\": 135, \"sanskrit\": 88, \"words\": [], \"translation\": \"The five\"},"
                        " {\"num\": 136, \"sanskrit\": 89, \"words\": [], \"translation\": \"the eighteen\"}],"
                        " \"differences\": [], \"grammar\": \"g\", \"translation\": \"t\", \"comparison\": \"\", \"rendering\": \"r\"}")
              bcat-commentary-test--verse-answer-bo)
          (if first
              (concat "{\"segments\": [{\"num\": 88, \"words\": [], \"translation\": \"The five aggregates,\"},"
                      " {\"num\": 89, \"words\": [], \"translation\": \"the eighteen elements.\"}],"
                      " \"grammar\": \"g\", \"translation\": \"t\", \"comparison\": \"\", \"bhasya_hint\": \"\"}")
            bcat-commentary-test--verse-answer-sa)))))))

(defmacro bcat-commentary-test--with-file-stubs (answer &rest body)
  "BODY with `bcat-sentence-test--with-stubs', every request answered by
ANSWER, a function of the request's kind and its file."
  (declare (indent 1))
  `(bcat-sentence-test--with-stubs #'ignore
     (cl-letf (((symbol-function 'tibetan-discussion--submit)
                (lambda (kind file thunk land &optional _fail)
                  (cl-incf submits)
                  (push kind kinds)
                  (push (funcall thunk) prompts)
                  (funcall land file (funcall ,answer kind file))
                  t)))
       ,@body)))

(defmacro bcat-commentary-test--with-phywa-stubs (&rest body)
  "BODY with every request answered by `bcat-commentary-test--phywa-answer'."
  (declare (indent 0))
  `(bcat-commentary-test--with-file-stubs #'bcat-commentary-test--phywa-answer ,@body))

(ert-deftest bcat-commentary-fetch-every-section-of-a-verse ()
  "Carsten 22.11.: „je Vers“, Phywa pa as the third layer, „so wie bei IX
… + Phya Pa“.  C-c u G on the verses IX.15 and IX.16: the two pairs,
and Phywa pa's Sections that cover them — the introduction to the group
\(it stands at IX.15) and the Section on the pair IX.15–16 —, each
analysed ONCE although the pair's belongs to both verses; his Section
on IX.17 is not touched.  The documents hold his sentences only, not
the root verses of his source.  Each verse's PDF is exported once, when
all of it is there (5.11.: „doppelten Upload weg“) — IX.16 too, whose
commentary came with IX.15 —, and each of his documents once, when it
lands (22.11.: files of their own)."
  (bcat-commentary-test--with-phywa
    (bcat-commentary-test--bhasya-with-verse src)
    (let ((exports '())
          (intro (expand-file-name "comm-IX.15-17-Einleitung-phywa.org" pfolder))
          (pair (expand-file-name "comm-IX.15-16-sgyu-ma-i-mtshan-nyid-phywa.org" pfolder))
          (rest (expand-file-name "comm-IX.17-dpe-dang-sbyar-ba-phywa.org" pfolder)))
      (cl-letf (((symbol-function 'bcat-export-file) (lambda (f) (push f exports) nil))
                ((symbol-function 'tibetan-discussion-paper--temp-source-p) #'ignore))
        (let ((bcat-export-auto t))
          (bcat-commentary-test--with-phywa-stubs
            (add-hook 'bcat-sentence-after-fetch-functions #'bcat-export-after-fetch)
            (tibetan-cascade-fetch (list :source src :sent-nums '(34 36) :label "IX.15–16"))
            ;; two verse pairs, two Sections of the commentary
            (should (= 2 (cl-count-if (lambda (k) (string-prefix-p "bcat-commentary" k)) kinds)))
            (should (= 6 (length kinds))))))
      (should (file-exists-p intro))
      (should (file-exists-p pair))
      (should-not (file-exists-p rest))
      (let ((text (bcat-sentence-test--text-of pair)))
        (should (string-match-p "^\\*\\* Sentence 2003$" text))
        (should (string-match-p "^\\*\\* Sentence 2004$" text))
        (should-not (string-match-p "^\\*+ Sentence 1[56]$" text))
        (should (string-match-p "Phywa pa 21\\." text))
        (should-not (bcat-commentary-incomplete-p "Section IX.15–16 sgyu ma'i mtshan nyid" psrc)))
      (should (string-match-p "Phywa pa 1\\." (bcat-sentence-test--text-of intro)))
      ;; one export per verse — and, since 22.11. (files of their own),
      ;; one per document of the commentary
      (should (equal (sort (list (tibetan-sentence--filepath 34 folder src) (tibetan-sentence--filepath 36 folder src)
                                 intro pair)
                           #'string<)
                     (sort (mapcar #'expand-file-name exports) #'string<))))))

(defmacro bcat-commentary-test--with-bhasya (&rest body)
  "As `bcat-commentary-test--with-msa', the Sanskrit source naming two
commentaries: its own Tibetan parallel — the bhāṣya there is to be
analysed — and Sthiramati; the bhāṣya stays with the verse
\(`bcat-commentary-test--bhasya-with-verse'), else it were a sentence
pair of its own and no document."
  (declare (indent 0))
  `(bcat-commentary-test--with-msa
     (with-temp-file src
       (insert (replace-regexp-in-string
                "^#\\+CAT_COMMENTARY: \\.\\./Sthiramati/savbh-cat\\.org$"
                "#+CAT_COMMENTARY: ../Tibetisch/mdo-cat.org\n#+CAT_COMMENTARY: ../Sthiramati/savbh-cat.org"
                bcat-commentary-test--sanskrit t)))
     (bcat-commentary-test--bhasya-with-verse src)
     ,@body))

(defun bcat-commentary-test--bhasya-answer (kind file)
  "Claude's answer in the trio with the bhāṣya as a commentary: for the
bhāṣya's document (comm-…-mdo.org) its one segment, else as
`bcat-commentary-test--answers'."
  (if (and (string-prefix-p "bcat-commentary" kind)
           (string-match-p "-mdo\\.org\\'" file))
      (format "{\"segments\": [%s], \"sentences\": [{\"num\": 65, \"grammar\": \"/sgrub par byed do/ closes the sentence.\"}]}"
              (bcat-commentary-test--segment 143 0 "By this fifth verse he proves by an example …"))
    (bcat-commentary-test--answers kind)))

(ert-deftest bcat-commentary-sources-with-bhasya ()
  "Carsten 22.11. (what he misses of the Tibetan in the MSA dossier: the
full analysis of the verse „und das tibetische Bhāṣya analysiert“).
The bhāṣya is a commentary on the verse and is analysed as one: the
Sanskrit source names its Tibetan parallel as a commentary
\(#+CAT_COMMENTARY, as many lines as there are commentaries), and the
sentences of that source that are no verses are the commentary — the
bhāṣya of each verse Section, of that Section only.  A verse without
bhāṣya has no such Section.  „The“ commentary of a verse stays the
first real one (Sthiramati)."
  (bcat-commentary-test--with-bhasya
    (should (equal (list tsrc csrc) (bcat-commentary-sources src)))
    (should (equal (list tsrc csrc) (bcat-commentary-sources tsrc)))
    (should (equal csrc (bcat-commentary-source src)))
    (should (bcat-commentary-bhasya-p tsrc))
    (should-not (bcat-commentary-bhasya-p csrc))
    (should (equal src (bcat-commentary-lead tsrc)))
    (should (equal "Bhāṣya" (bcat-commentary--author tsrc)))
    (should (equal '("Section IX.16") (bcat-commentary-sections "Section IX.16" src tsrc)))
    (should (equal '(65) (mapcar (lambda (s) (plist-get s :sent-num))
                                 (bcat-commentary--sentences "Section IX.16" tsrc))))
    (should (equal '("Section IX.16") (bcat-commentary--covered "Section IX.16" src tsrc)))
    (should (equal (expand-file-name "comm-IX.16-mdo.org" tfolder)
                   (bcat-commentary-file "Section IX.16" tsrc)))
    ;; IX.15 and IX.17 have no bhāṣya in the Tibetan source: nothing
    ;; there, and the bhāṣya of IX.16 does not reach over to IX.17
    (should-not (bcat-commentary-sections "Section IX.15" src tsrc))
    (should-not (bcat-commentary-sections "Section IX.17" src tsrc)))
  ;; one commentary, as before
  (bcat-commentary-test--with-msa
    (should (equal (list csrc) (bcat-commentary-sources src)))
    (should (equal csrc (bcat-commentary-source src)))))

(ert-deftest bcat-commentary-fetch-bhasya-with-verse ()
  "C-c u G on the verse IX.16 with two commentaries named: the verse
pair, Sthiramati's Section and the bhāṣya's — the bhāṣya's document
\(comm-IX.16-mdo.org beside the Tibetan source) with the full analysis
of its Tibetan sentence.  Its request is told the Sanskrit of the
passage (the bhāṣya is a translation; Phywa pa's or Sthiramati's
commentary is not).  One PDF for the verse, when all three are in; the
two documents are exported themselves (22.11.)."
  (bcat-commentary-test--with-bhasya
    (let ((exports '())
          (bhasya (expand-file-name "comm-IX.16-mdo.org" tfolder))
          (sthiramati (expand-file-name "comm-IX.16-savbh.org" cfolder)))
      (cl-letf (((symbol-function 'bcat-export-file) (lambda (f) (push f exports) nil))
                ((symbol-function 'tibetan-discussion-paper--temp-source-p) #'ignore))
        (let ((bcat-export-auto t))
          (bcat-commentary-test--with-file-stubs #'bcat-commentary-test--bhasya-answer
            (add-hook 'bcat-sentence-after-fetch-functions #'bcat-export-after-fetch)
            (bcat-sentence-test--fetch-n src 36)
            (should (= 2 (cl-count-if (lambda (k) (string-prefix-p "bcat-commentary" k)) kinds)))
            (should (= 4 (length kinds)))
            ;; the request for the bhāṣya: with its Sanskrit
            (let ((user (cdr (cl-find-if (lambda (pr) (string-match-p (regexp-quote "Sentence 65\n[143] Tibetan:") (cdr pr)))
                                         prompts))))
              (should user)
              (should (string-match-p
                       (regexp-quote "The Sanskrit of this passage:\natha pañcamaḥ ślokaḥ /\nanena pañcamena sarvagatatve")
                       user)))
            ;; Sthiramati's request: no Sanskrit of his own
            (should-not (string-match-p "The Sanskrit of this passage"
                                        (cdr (cl-find-if (lambda (pr) (string-match-p (regexp-quote "Sentence 258\n") (cdr pr)))
                                                         prompts)))))))
      (should (file-exists-p sthiramati))
      (should (file-exists-p bhasya))
      (let ((text (bcat-sentence-test--text-of bhasya)))
        (should (string-match-p "^#\\+TITLE: Bhāṣya zu MSA IX\\.16$" text))
        (should (string-match-p "^\\*\\* Sentence 65$" text))
        (should-not (string-match-p "^\\*+ Sentence 64$" text))
        (should (string-match-p "^⟦143⟧ \\*Translation:\\* By this fifth verse he proves by an example" text))
        (should-not (bcat-commentary-incomplete-p "Section IX.16" tsrc)))
      ;; the verse once, when all three are in; each document when it lands
      (should (equal (sort (list (tibetan-sentence--filepath 36 folder src) bhasya sthiramati) #'string<)
                     (sort (mapcar #'expand-file-name exports) #'string<))))))

(ert-deftest bcat-commentary-create ()
  "C-c u A in Sthiramati's source (no AI): the commentary document of the
sentence's Section — the verses it covers (Tibetan) at the top with
links to the verse files, then Sthiramati sentence by sentence (Uchen
over Wylie, segments with tables), each lemma marked with the pāda it
quotes and how he reads it.  A second C-c u A never overwrites it."
  (bcat-commentary-test--with-msa
    (let* ((file (bcat-sentence-ensure-file 259 csrc))
           (text (bcat-sentence-test--text-of file)))
      (should (file-equal-p (expand-file-name "comm-IX.16-savbh.org" cfolder) file))
      (should (string-match-p "^#\\+TITLE: Sthiramati zu MSA IX.16, MSA IX.17$" text))
      (should (string-match-p "^#\\+CAT_TEMPLATE: commentary$" text))
      (should (string-match-p (regexp-quote "#+CAT_VERSE: [[file:../../Sanskrit/analysis/sent-036-msa.org][MSA IX.16]]") text))
      (should (string-match-p "^#\\+SENTENCES: 258, 259, 260, 261, 262, 263$" text))
      (should (string-match-p (regexp-quote "** Verse\n#+begin_verse\nཇི་ལྟར་ཆུ་ཡི་སྣོད་ཆག་ན། །\nji ltar chu yi snod chag na/ /") text))
      (should (string-match-p (regexp-quote "སྐྱེ་མཆེད་བཅུ་གཉིས། །") text))
      (should (string-match-p "^\\*\\* Sentence 258$" text))
      (should (string-match-p "^\\*\\*\\* Segment 627$" text))
      (should (string-match-p (regexp-quote "*Lemma:* verse, [[file:../../Tibetisch/analysis/sent-064-mdo.org::Segment 139][Tib. 139]] — verbatim") text))
      (should (string-match-p (regexp-quote "[Tib. 140]] — Sthiramati reads /bzhin/ for /ba/") text))
      (should (string-match-p (regexp-quote "[Tib. 142]] — Sthiramati reads /ni/ for /kyang/") text))
      (should (= 4 (with-temp-buffer (insert text) (how-many "^\\*Lemma:\\*" (point-min) (point-max)))))
      (bcat-sentence-test--set-notes file "Notiz zum Kommentar.")
      (should (file-equal-p file (bcat-sentence-ensure-file 263 csrc)))
      (tibetan-cascade--ensure-files csrc (list (list :sent-num 260 :segs '((629 . "x")))))
      (should (string-match-p "^\\* My Notes\nNotiz zum Kommentar\\.$" (bcat-sentence-test--text-of file)))
      (should-not (directory-files cfolder nil "\\`sent-")))))

(defun bcat-commentary-test--l1 (text)
  "The headings of level 1 of TEXT."
  (let ((out '()) (pos 0))
    (while (string-match "^\\* \\(.+\\)$" text pos)
      (push (match-string 1 text) out)
      (setq pos (match-end 0)))
    (nreverse out)))

(defun bcat-commentary-test--part (text title)
  "The L1 section TITLE of TEXT, from its heading to the next L1."
  (when (string-match (format "^\\* %s[ \t]*\n" (regexp-quote title)) text)
    (let ((start (match-beginning 0)))
      (substring text start (if (string-match "^\\* " text (match-end 0)) (match-beginning 0) (length text))))))

(ert-deftest bcat-commentary-document-in-three-parts ()
  "Carsten 22.11.: „Ich denke, dass bhasya, Phya Pa und Sthiramati eigene
Dateien, auch untergliedert in Philologie und worum es geht sein
sollten.“  A commentary document has the three parts of a sentence
file: * Text — the verse commented on, the commentary sentence by
sentence (Uchen over Wylie, its translation), the translation of the
whole closing it; * Philology — per sentence its grammar and its
segments (folded: table, structure, note, lemma, the ⟦N⟧ translation);
* Worum es geht — after them.  The user's sections follow."
  (bcat-commentary-test--with-msa
    ;; without AI
    (let* ((file (bcat-commentary-create "Section IX.16" csrc))
           (text (bcat-sentence-test--text-of file)))
      (should (equal '("Text" "Philology" "Working Translation" "My Notes" "Footnotes")
                     (bcat-commentary-test--l1 text)))
      (let ((part (bcat-commentary-test--part text "Text")))
        (should (string-match-p "\\`\\* Text\n\\*\\* Verse\n#\\+begin_verse\n" part))
        (should (string-match-p "^\\*\\* Sentence 258\n#\\+begin_verse\nདཔེ་བསྟན་པའི་ཕྱིར།\ndpe bstan pa'i phyir/$" part))
        (should (string-match-p "^\\*\\* Translation$" part))
        (should-not (string-match-p "^\\*\\*\\* Segment" part)))
      (let ((part (bcat-commentary-test--part text "Philology")))
        (should (string-match-p "^\\*\\* Sentence 258$" part))
        (should (string-match-p "^\\*\\*\\* Segment 626\n:PROPERTIES:\n:VISIBILITY: folded\n:END:$" part))
        (should (string-match-p "^\\*Lemma:\\* verse, " part))))
    ;; analysed
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-sentence-test--fetch-n src 36))
    (let* ((doc (expand-file-name "comm-IX.16-savbh.org" cfolder))
           (text (bcat-sentence-test--text-of doc))
           (first (bcat-commentary-test--part text "Text"))
           (second (bcat-commentary-test--part text "Philology")))
      (should (string-match-p "^\\*\\* Sentence 258\n\\(?:.*\n\\)*?\\*Translation:\\* To show the example: „Just as, when a vessel of water is broken,$"
                              first))
      (should (string-match-p "^\\*\\* Translation\nTo show the example: „Just as, when" first))
      (should-not (string-match-p "^⟦627⟧" first))
      (should (string-match-p "^⟦627⟧ \\*Translation:\\* „Just as, when a vessel of water is broken," second))
      (should (string-match-p "^\\*\\* Sentence 258\n\\(?:.*\n\\)*?\\*Grammar:\\* /dpe bstan pa'i phyir/ introduces the lemma\\.$" second))
      (should-not (bcat-commentary-incomplete-p "Section IX.16" csrc))
      (should (equal '((627 139) (628 140) (630 140) (632 141) (633 142))
                     (bcat-commentary--doc-lemmata doc csrc))))))

(defconst bcat-commentary-test--old-document
  (concat "#+TITLE: Sthiramati zu MSA IX.16\n#+OPTIONS: toc:nil\n#+CAT_TEMPLATE: commentary\n"
          "#+SOURCE: [[file:../savbh-cat.org::*Section IX.16][savbh-cat.org / Section IX.16]]\n"
          "#+SENTENCES: 258, 259\n#+SEGMENTS: 626, 627, 628\n\n"
          "* Worum es geht\n:PROPERTIES:\n:GENERATED_HASH: abc\n:END:\n*Erklärt wird:* der Vergleich.\n\n"
          "* Verse\n#+begin_verse\nཇི་ལྟར་ཆུ་ཡི་སྣོད་ཆག་ན། །\nji ltar chu yi snod chag na/ /\n#+end_verse\n\n"
          "Verse: [[file:../../Sanskrit/analysis/sent-036-msa.org][MSA IX.16]]\n\n"
          "* Sentence 258\n#+begin_verse\nདཔེ་བསྟན་པའི་ཕྱིར།\ndpe bstan pa'i phyir/\nཇི་ལྟར་ཆུ་ཡི་སྣོད་ཆག་ན། །\nji ltar chu yi snod chag na/ /\n#+end_verse\n\n"
          "#+begin_verse\ndpe [example] bstan pa'i [showing] phyir [in order to]\n#+end_verse\n\n"
          "*Translation:* To show the example: „Just as, when a vessel of water is broken,\n\n"
          "** Segment 626\n| དཔེ | བསྟན་པའི | ཕྱིར |\n| dpe | bstan pa'i | phyir |\n\n"
          "*Structure:* /dpe/ [object] bstan pa =yi= phyir\n\n"
          "⟦626⟧ *Translation:* To show the example: \\\\\n*DharmaMitra:* In order to show an example,\n\n"
          "** Segment 627\n| ཇི་ལྟར | ཆུ་ཡི |\n| ji ltar | chu yi |\n\n"
          "*Lemma:* verse, [[file:../../Tibetisch/analysis/sent-064-mdo.org::Segment 139][Tib. 139]] — verbatim\n\n"
          "⟦627⟧ *Translation:* „Just as, when a vessel of water is broken,\n\n"
          "*Grammar:* /dpe bstan pa'i phyir/ introduces the lemma.\n\n"
          "* Sentence 259\n#+begin_verse\nཟླ་བའི་གཟུགས་བརྙན་མི་སྣང་བཞིན། །\nzla ba'i gzugs brnyan mi snang bzhin/ /\n#+end_verse\n\n"
          "*Translation:* the reflection of the moon does not appear“ —\n\n"
          "** Segment 628\n| ཟླ་བའི | གཟུགས་བརྙན |\n| zla ba'i | gzugs brnyan |\n\n"
          "⟦628⟧ *Translation:* the reflection of the moon does not appear“ —\n\n"
          "* Commentary\n** Translation\nTo show the example: „Just as, when a vessel of water is broken, the reflection of the moon does not appear“ —\n\n"
          "* Working Translation\nMeine Fassung.\n\n* My Notes\nNotiz.\n\n* Footnotes\n")
  "A commentary document as written before 22.11.: „Worum es geht“ in
front, a Section per sentence with its segments below, the whole
translation under * Commentary.")

(ert-deftest bcat-commentary-reads-the-old-layout ()
  "The commentary documents fetched before 22.11. (MSA IX.60–63 with
Sthiramati; XI.15–20 from the morning of that day) stay as they are
until they are set anew — and are read as if they had the three parts
\(`bcat-commentary-legacy-text'): nothing of them is lost, the user's
sections stand, a document in three parts comes back as it is."
  (let* ((new (bcat-commentary-legacy-text bcat-commentary-test--old-document))
         (first (bcat-commentary-test--part new "Text"))
         (second (bcat-commentary-test--part new "Philology")))
    (should (equal '("Text" "Philology" "Worum es geht" "Working Translation" "My Notes" "Footnotes")
                   (bcat-commentary-test--l1 new)))
    (should (string-prefix-p "#+TITLE: Sthiramati zu MSA IX.16\n" new))
    ;; * Text: the verse, each sentence with its lines and translation, the whole
    (should (string-match-p "\\`\\* Text\n\\*\\* Verse\n#\\+begin_verse\nཇི་ལྟར་ཆུ་ཡི་སྣོད་ཆག་ན། །\n" first))
    (should (string-match-p (regexp-quote "Verse: [[file:../../Sanskrit/analysis/sent-036-msa.org][MSA IX.16]]") first))
    (should (string-match-p (regexp-quote (concat "** Sentence 258\n#+begin_verse\nདཔེ་བསྟན་པའི་ཕྱིར།\ndpe bstan pa'i phyir/\n"
                                                  "ཇི་ལྟར་ཆུ་ཡི་སྣོད་ཆག་ན། །\nji ltar chu yi snod chag na/ /\n#+end_verse\n\n"
                                                  "*Translation:* To show the example: „Just as, when a vessel of water is broken,\n"))
                            first))
    (should (string-match-p "^\\*\\* Sentence 259\n" first))
    (should (string-match-p "^\\*\\* Translation\nTo show the example: „Just as, when a vessel of water is broken, the reflection" first))
    (should-not (string-match-p "Segment\\|Grammar\\|dpe \\[example\\]" first))
    ;; * Philology: per sentence the glossed line, the grammar, the segments folded
    (should (string-match-p (regexp-quote (concat "** Sentence 258\n#+begin_verse\ndpe [example] bstan pa'i [showing] phyir [in order to]\n#+end_verse\n\n"
                                                  "*Grammar:* /dpe bstan pa'i phyir/ introduces the lemma.\n\n"
                                                  "*** Segment 626\n:PROPERTIES:\n:VISIBILITY: folded\n:END:\n| དཔེ | བསྟན་པའི | ཕྱིར |\n"))
                            second))
    (should (string-match-p (regexp-quote "*** Segment 627\n:PROPERTIES:\n:VISIBILITY: folded\n:END:\n") second))
    (should (string-match-p "^⟦627⟧ \\*Translation:\\* „Just as, when a vessel of water is broken,$" second))
    (should (string-match-p "^\\*\\* Sentence 259\n\\*\\*\\* Segment 628\n" second))
    (should (= 1 (with-temp-buffer (insert second) (how-many "^\\*Grammar:\\*" (point-min) (point-max)))))
    ;; the rest as it was
    (should (string-match-p (regexp-quote "* Worum es geht\n:PROPERTIES:\n:GENERATED_HASH: abc\n:END:\n*Erklärt wird:* der Vergleich.\n") new))
    (should (string-match-p "^\\* Working Translation\nMeine Fassung\\.$" new))
    (should (string-match-p "^\\* My Notes\nNotiz\\.$" new))
    (should-not (string-match-p "^\\* Commentary$\\|^\\* Verse$\\|^\\* Sentence " new))
    ;; once is enough
    (should (equal new (bcat-commentary-legacy-text new))))
  ;; the readers take either layout
  (let ((old (make-temp-file "comm-IX.16-" nil ".org"))
        (new (make-temp-file "comm-IX.16-" nil ".org")))
    (unwind-protect
        (progn
          (with-temp-file old (insert bcat-commentary-test--old-document))
          (with-temp-file new (insert (bcat-commentary-legacy-text bcat-commentary-test--old-document)))
          (should (equal '((627 139)) (bcat-commentary--doc-lemmata old nil)))
          (should (equal '((627 139)) (bcat-commentary--doc-lemmata new nil)))
          (let ((items (lambda (file)
                         (mapcar (lambda (i) (list (alist-get 'head i) (alist-get 'lines i)
                                                   (alist-get 'item-translation i)))
                                 (bcat-dossier-commentary-items file (make-hash-table)
                                                                (file-name-directory file))))))
            (should (equal (funcall items old) (funcall items new)))
            (should (equal '("258" "259") (mapcar #'car (funcall items new))))
            ;; the line of the segment that takes up the verse: bold
            (should (string-match-p (regexp-quote "\n*ཇི་ལྟར་ཆུ་ཡི་སྣོད་ཆག་ན། །*\n") (nth 1 (car (funcall items new)))))
            (should (equal "To show the example: „Just as, when a vessel of water is broken,"
                           (nth 2 (car (funcall items new)))))))
      (delete-file old) (delete-file new))))

(ert-deftest bcat-commentary-relayout-sets-the-document-anew ()
  "Carsten 22.11. („Ohne neuen Abruf umsetzen“): C-c u L brings a
commentary document of the old order into the three parts, in place and
without a request — header, „Worum es geht“ and the user's sections
stay word for word, the tool's stamp is that of the new text (the
document does not count as edited by hand); a second pass leaves the
file as it is."
  (bcat-commentary-test--with-msa
    (make-directory cfolder t)
    (let ((doc (expand-file-name "comm-IX.16-savbh.org" cfolder))
          (fired nil))
      (with-temp-file doc (insert bcat-commentary-test--old-document))
      (cl-letf (((symbol-function 'tibetan-discussion--submit) (lambda (&rest _) (setq fired t))))
        (should (equal doc (bcat-relayout-file doc)))
        (let ((text (bcat-sentence-test--text-of doc)))
          (should-not fired)
          (should (equal '("Text" "Philology" "Worum es geht" "Working Translation" "My Notes" "Footnotes")
                         (bcat-commentary-test--l1 text)))
          (should (string-prefix-p "#+TITLE: Sthiramati zu MSA IX.16\n" text))
          (should (string-match-p "^#\\+SENTENCES: 258, 259$" text))
          (should (string-match-p (regexp-quote "* Worum es geht\n:PROPERTIES:\n:GENERATED_HASH: abc\n:END:\n*Erklärt wird:* der Vergleich.\n") text))
          (should (string-match-p "^\\* Working Translation\nMeine Fassung\\.$" text))
          (should (string-match-p "^\\* My Notes\nNotiz\\.$" text))
          (should (string-match-p "^\\*\\*\\* Segment 627\n:PROPERTIES:\n:VISIBILITY: folded\n:END:$" text))
          ;; the stamp of what stands there: not reviewed, not edited
          (should (equal (bcat-sentence--body-hash text) (bcat-sentence--text-header text "CAT_WRITTEN")))
          (should-not (bcat-sentence-reviewed doc))
          ;; once is enough
          (should (equal doc (bcat-relayout-file doc)))
          (should (equal text (bcat-sentence-test--text-of doc))))))))

(defconst bcat-commentary-test--shad-document
  (concat "#+TITLE: Sthiramati zu MSA IX.16\n#+OPTIONS: toc:nil\n#+CAT_TEMPLATE: commentary\n"
          "#+SOURCE: [[file:../savbh-cat.org::*Section IX.16][savbh-cat.org / Section IX.16]]\n"
          "#+SENTENCES: 258, 259\n#+SEGMENTS: 626, 627, 628, 629\n\n"
          "* Text\n** Verse\n#+begin_verse\nཇི་ལྟར་ཆུ་ཡི་སྣོད་ཆག་ན། །\nji ltar chu yi snod chag na/ /\n#+end_verse\n\n"
          "** Sentence 258\n#+begin_verse\nསྐྱེ་བ་སྟོན་པ་དང་།\nskye ba ston pa dang /\n"
          "གནས་དང་བཅས་པ་ནི།\ngnas dang bcas pa ni/\nམདོ་ལས།\nmdo las/\n#+end_verse\n\n"
          "*Translation:* Displaying birth, and what has a basis: from the sūtra.\n\n"
          "** Sentence 259\n#+begin_verse\nཡིན་པའི་ཕྱིར་རོ། །\nyin pa'i phyir ro/ /\n#+end_verse\n\n"
          "*Translation:* because it is.\n\n"
          "** Translation\nDisplaying birth, and what has a basis: from the sūtra, because it is.\n\n"
          "* Philology\n** Sentence 258\n#+begin_verse\n"
          ;; 626: the dictionaries' line — the answer's last word had the shad
          "skye ba [birth; production…] ston pa [verb: indicate; teach…] dang [COM] /\n"
          ;; 627: the answer's line, its gloss longer than the table's cell
          "gnas dang bcas pa [possessing foundation/basis] ni [as for] /\n"
          ;; 628: the dictionaries' line, and the table does not cover the line
          "mdo [sūtra (01-Hopkins2015)] las [ABL/CONV:las (abl.)] /\n"
          "#+end_verse\n\n"
          "*Grammar:* Three members.\n\n"
          "*** Segment 626\n:PROPERTIES:\n:VISIBILITY: folded\n:END:\n"
          "| སྐྱེ་བ་སྟོན་པ                 | དང     |\n"
          "| [[steinert:skye ba ston pa][skye ba ston pa]] | [[steinert:dang /][dang /]] |\n"
          "| displaying birth    | and    |\n"
          "| V · verbal noun     | COM    |\n\n"
          "*Structure:* /skye ba ston pa/ COM\n\n"
          "⟦626⟧ *Translation:* Displaying birth, and\n\n"
          "*** Segment 627\n:PROPERTIES:\n:VISIBILITY: folded\n:END:\n"
          "| གནས་དང་བཅས་པ                | ནི      |\n"
          "| [[steinert:gnas dang bcas pa][gnas dang bcas pa]]          | [[steinert:ni][ni]]     |\n"
          "| possessing foundation/bas… | as for |\n"
          "| ADJ                        | TOP    |\n\n"
          "⟦627⟧ *Translation:* what has a basis:\n\n"
          "*** Segment 628\n:PROPERTIES:\n:VISIBILITY: folded\n:END:\n"
          "| མདོ   |\n| [[steinert:mdo][mdo]]   |\n| sūtra |\n| N     |\n\n"
          "⟦628⟧ *Translation:* from the sūtra,\n\n"
          ;; 259: no glossed block; the table has the shad all the same
          "** Sentence 259\n*Grammar:* A reason.\n\n"
          "*** Segment 629\n:PROPERTIES:\n:VISIBILITY: folded\n:END:\n"
          "| ཡིན་པའི      | ཕྱིར་རོ         |\n"
          "| [[steinert:yin pa'i][yin pa'i]] | [[steinert:phyir ro/ /][phyir ro/ /]] |\n"
          "| being    | because     |\n"
          "| COP      | PART        |\n\n"
          "⟦629⟧ *Translation:* because it is.\n\n"
          "* Worum es geht\n*Erklärt wird:* der Grund.\n\n"
          "* Working Translation\nMeine Fassung.\n\n* My Notes\nNotiz.\n\n* Footnotes\n")
  "A commentary document in three parts as fetched on 3.–4.12. (MSA
IX.64–65): the last word of a line with its shad in the tables, the
dictionaries' glosses in the lines such words did not cover.")

(ert-deftest bcat-commentary-reglossed ()
  "5.12., review of MSA IX.64–65: 31 of 54 glossed lines of the
Sthiramati document showed the dictionaries' glosses, the tables under
them the answer's words — with the shad in the last one.  Set anew
without a request, a line shows the words of its segment's tables: the
shad off the words, the dictionaries' line replaced by the tables' —
or, where the tables do not cover the line, by the line as
transmitted.  A line that already is the tables' stays as written (its
gloss in full where the table cut it); everything else word for word,
and a second pass changes nothing."
  (let* ((old bcat-commentary-test--shad-document)
         (new (bcat-commentary-reglossed old))
         (second (bcat-commentary-test--part new "Philology")))
    (should (string-match-p
             (regexp-quote (concat "** Sentence 258\n#+begin_verse\n"
                                   "skye ba ston pa [displaying birth] dang [COM] /\n"
                                   "gnas dang bcas pa [possessing foundation/basis] ni [as for] /\n"
                                   "mdo las/\n"
                                   "#+end_verse\n\n*Grammar:* Three members.\n"))
             second))
    ;; the tables: no shad in a word, the particle without a link
    (should-not (string-match-p "/\\]" new))
    (should (string-match-p "^| \\[\\[steinert:skye ba ston pa\\]\\[skye ba ston pa\\]\\] +| dang +|$" second))
    (should (string-match-p (regexp-quote "[[steinert:phyir ro][phyir ro]]") second))
    ;; a sentence without glossed lines gets none
    (should (string-match-p "^\\*\\* Sentence 259\n\\*Grammar:\\* A reason\\.$" second))
    ;; the rest word for word
    (should (equal (bcat-commentary-test--part old "Text") (bcat-commentary-test--part new "Text")))
    (dolist (line '("*Structure:* /skye ba ston pa/ COM" "⟦626⟧ *Translation:* Displaying birth, and"
                    "| possessing foundation/bas… | as for |" "⟦629⟧ *Translation:* because it is."
                    "* Worum es geht\n*Erklärt wird:* der Grund." "* Working Translation\nMeine Fassung."))
      (should (string-match-p (regexp-quote line) new)))
    (should (equal new (bcat-commentary-reglossed new)))
    ;; a document without such words is the very text it was
    (should (eq new (bcat-commentary-reglossed new)))))

(ert-deftest bcat-commentary-relayout-repairs-the-glossed-lines ()
  "C-c u L on a commentary document fetched before 5.12. repairs its
glossed lines and tables in place (`bcat-commentary-reglossed') — no
request, and the tool's stamp is that of the new text: the document
does not count as edited by hand."
  (bcat-commentary-test--with-msa
    (make-directory cfolder t)
    (let ((doc (expand-file-name "comm-IX.16-savbh.org" cfolder))
          (fired nil))
      (with-temp-file doc (insert bcat-commentary-test--shad-document))
      (cl-letf (((symbol-function 'tibetan-discussion--submit) (lambda (&rest _) (setq fired t))))
        (should (equal doc (bcat-relayout-file doc)))
        (let ((text (bcat-sentence-test--text-of doc)))
          (should-not fired)
          (should (string-match-p "^skye ba ston pa \\[displaying birth\\] dang \\[COM\\] /$" text))
          (should-not (string-match-p "/\\]\\|birth; production" text))
          (should (equal (bcat-sentence--body-hash text) (bcat-sentence--text-header text "CAT_WRITTEN")))
          (should-not (bcat-sentence-reviewed doc))
          (should (equal doc (bcat-relayout-file doc)))
          (should (equal text (bcat-sentence-test--text-of doc))))))))

(ert-deftest bcat-commentary-relayout-from-document-and-sources ()
  "C-c u L, where it is pressed: in a commentary document — that
document, nothing else (not the verse files its sentences belong to);
on a Section of the commentary source — the document of that Section;
on a verse of the Sanskrit source — the verse's files and the
commentary documents that cover it."
  (bcat-commentary-test--with-msa
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-sentence-test--fetch-n src 36))
    (let* ((doc (expand-file-name "comm-IX.16-savbh.org" cfolder))
           (verse (tibetan-sentence--filepath 36 folder src))
           (old (concat (replace-regexp-in-string
                         "\\`\\(?:.*\n\\)*?\n" ""
                         bcat-commentary-test--old-document)))
           (head (let ((text (bcat-sentence-test--text-of doc)))
                   (substring text 0 (string-match "^\\* " text))))
           (reset (lambda () (with-temp-file doc (insert head old))))
           (three (lambda () (equal "Text" (car (bcat-commentary-test--l1 (bcat-sentence-test--text-of doc))))))
           (press (lambda (file heading)
                    (with-current-buffer (find-file-noselect file)
                      (unwind-protect
                          (progn
                            (goto-char (point-min))
                            (when heading (re-search-forward heading))
                            (bcat-relayout))
                        (kill-buffer))))))
      ;; in the document: it alone
      (funcall reset)
      (should-not (funcall three))
      (should (equal (list doc) (funcall press doc nil)))
      (should (funcall three))
      ;; on its Section in the commentary source
      (funcall reset)
      (should (equal (list doc) (funcall press csrc "^\\*\\* Section IX\\.16")))
      (should (funcall three))
      ;; on the verse in the Sanskrit source: the verse's files and the document
      (funcall reset)
      (let ((done (funcall press src "^\\*\\*\\* Sentence 36")))
        (should (member verse done))
        (should (member doc done)))
      (should (funcall three)))))

(ert-deftest bcat-commentary-fetch-keeps-a-corrected-document ()
  "Carsten 20.11. (sentence files: „ja, beides so machen“), now for the
commentary documents too — in three parts their generated text carries
the tool's stamp: a document corrected by hand is not replaced in
silence by a new fetch.  The corrected version is kept in
analysis/.reviewed/, the new document names it (#+CAT_REVIEWED_BEFORE,
C-c u d shows the difference) and does not itself count as reviewed."
  (bcat-commentary-test--with-msa
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-sentence-test--fetch-n src 36))
    (let ((doc (expand-file-name "comm-IX.16-savbh.org" cfolder)))
      (should-not (bcat-sentence-reviewed doc))
      ;; a correction by hand, in * Text
      (let ((text (bcat-sentence-test--text-of doc)))
        (should (string-match-p "^\\*Translation:\\* To show the example: " text))
        (with-temp-file doc
          (insert (replace-regexp-in-string "^\\*Translation:\\* To show the example: "
                                            "*Translation:* Um das Beispiel zu zeigen (korrigiert): "
                                            text t t))))
      (should (bcat-sentence-reviewed doc))
      ;; … and a new fetch of the commentary
      (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
        (bcat-commentary-fetch "Section IX.16" csrc))
      (let* ((text (bcat-sentence-test--text-of doc))
             (before (bcat-sentence--text-header text "CAT_REVIEWED_BEFORE")))
        (should-not (string-match-p "korrigiert" text))
        (should-not (string-match-p "^#\\+CAT_REVIEWED:" text))
        (should-not (bcat-sentence-reviewed doc))
        (should (and before (string-match-p "\\`\\.reviewed/.* comm-IX\\.16-savbh\\.org\\'" before)))
        (should (string-match-p "Um das Beispiel zu zeigen (korrigiert)"
                                (bcat-sentence-test--text-of (expand-file-name before cfolder))))
        ;; the copy is no commentary document of the folder
        (should (equal '("comm-IX.16-savbh.org") (directory-files cfolder nil "\\`comm-")))
        (should (> (bcat-sentence--departures doc) 0))))))

(ert-deftest bcat-commentary-verse-links ()
  "The verse files link the commentary: in the header, and per segment
the Sthiramati sentences with the lemmata of its pādas — known once the
Tibetan request has assigned the pādas (C-c u G).  Since 31.10. abends
under * Commentary, „⟦N⟧ *Sthiramati:* …“, before the bhāṣya — nowhere
else."
  (bcat-commentary-test--with-msa
    (should (string-match-p (regexp-quote "#+CAT_COMMENTARY: [[file:../../Sthiramati/analysis/comm-IX.16-savbh.org][Sthiramati zu MSA IX.16, MSA IX.17]]")
                            (bcat-sentence-test--create-n src 36)))
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--verse-answers
      (bcat-sentence-test--fetch-n src 36))
    (let ((text (bcat-sentence-test--text-of (tibetan-sentence--filepath 36 folder src)))
          (link (lambda (n) (format "[[file:../../Sthiramati/analysis/comm-IX.16-savbh.org::*Sentence %d][%d]]" n n))))
      (should (string-match-p (regexp-quote (format "** Commentary\n⟦92⟧ *Sthiramati:* lemmata in %s, %s\n\n⟦93⟧ *Sthiramati:* lemmata in %s, %s\n\n*** Bhāṣya"
                                                    (funcall link 258) (funcall link 259)
                                                    (funcall link 261) (funcall link 262)))
                              text))
      (should (= 2 (with-temp-buffer (insert text) (how-many "\\*Sthiramati:\\* lemmata" (point-min) (point-max))))))
    (should (string-match-p (regexp-quote "*Sthiramati:* lemmata in [[file:../../Sthiramati/analysis/comm-IX.16-savbh.org::*Sentence 258][258]]")
                            (bcat-sentence-test--text-of (tibetan-sentence--filepath 64 tfolder tsrc))))))

;; ----------------------------------------------------------------------------
;; C-c u G: the commentary analysed with the verse
;; ----------------------------------------------------------------------------

(defun bcat-commentary-test--segment (num lemma translation)
  (format "{\"num\": %d, \"lemma\": %d, \"words\": [], \"translation\": %S, \"references\": [], \"shift\": \"\", \"structure\": \"\", \"note\": \"\", \"concepts\": \"\"}"
          num lemma translation))

(defconst bcat-commentary-test--answer-16
  (concat "{\"segments\": ["
          (mapconcat #'identity
                     (list (bcat-commentary-test--segment 626 0 "To show the example:")
                           (bcat-commentary-test--segment 627 139 "„Just as, when a vessel of water is broken,")
                           (bcat-commentary-test--segment 628 140 "the reflection of the moon does not appear“ —")
                           (bcat-commentary-test--segment 629 0 "so he says;")
                           (bcat-commentary-test--segment 630 140 "for example, in a vessel without water …")
                           (bcat-commentary-test--segment 631 0 "To show the meaning:")
                           (bcat-commentary-test--segment 632 141 "„likewise to bad beings")
                           (bcat-commentary-test--segment 633 142 "the form of the Buddha does not appear“ —")
                           (bcat-commentary-test--segment 634 0 "so he says;")
                           (bcat-commentary-test--segment 635 0 "in the same way, beings whose mental continuum …"))
                     ", ")
          "], \"sentences\": [{\"num\": 258, \"grammar\": \"/dpe bstan pa'i phyir/ introduces the lemma.\"},"
          " {\"num\": 260, \"grammar\": \"/zhes bya ba smos te/ closes the quotation.\"}]}")
  "Claude's answer for Sthiramati on IX.16 (segments 626–635); it takes
630 as a lemma of 140 too (the tool does not).")

(defun bcat-commentary-test--answers (kind)
  (cond ((equal kind "bcat-tibetan") bcat-commentary-test--verse-answer-bo)
        ((string-prefix-p "bcat-commentary" kind) bcat-commentary-test--answer-16)
        (t bcat-commentary-test--verse-answer-sa)))

(ert-deftest bcat-commentary-fetch-with-verse ()
  "Carsten 30.10.: „bei C-c u G immer beide analysiert und auf das
Remarkable gepusht“.  C-c u G on the verse IX.16: the verse pair (two
requests) and the commentary — DharmaMitra once for the whole part, then
ONE request for the whole commentary with the verse; the document gets
the full analysis, Claude's lemmata (630 too), the running translation;
the verse files link the lemma sentences; both documents go to the
reMarkable (the hook runs for the verse file and the commentary)."
  (bcat-commentary-test--with-msa
    (bcat-commentary-test--bhasya-with-verse src)
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-sentence-test--fetch-n src 36)
      (should (equal 1 (cl-count "bcat-commentary-1" kinds :test #'equal)))
      (should (= 3 (length kinds)))
      (let* ((pr (nth (cl-position "bcat-commentary-1" kinds :test #'equal) prompts))
             (sys (car pr)) (user (cdr pr)))
        (should (string-match-p "\"lemma\"" sys))
        (should (string-match-p "\"sentences\"" sys))
        (should (string-match-p (regexp-quote "[139] ji ltar chu yi snod chag na/ /") user))
        (should (string-match-p (regexp-quote "Sentence 258\n[626] Tibetan: དཔེ་བསྟན་པའི་ཕྱིར།") user))
        (should (string-match-p (regexp-quote "=== DharmaMitra ===\nInexpressible") user))
        (should-not (string-match-p "Thurman" user)))
      (let ((doc (expand-file-name "comm-IX.16-savbh.org" cfolder)))
        (let ((text (bcat-sentence-test--text-of doc)))
          (should (string-match-p "^⟦627⟧ \\*Translation:\\* „Just as, when a vessel of water is broken," text))
          (should (string-match-p "^\\*Grammar:\\* /dpe bstan pa'i phyir/ introduces the lemma\\.$" text))
          (should (string-match-p (regexp-quote "[92]]) — in his own wording\n\n⟦630⟧") text))
          (should (string-match-p (regexp-quote "[92]]) — Sthiramati reads /bzhin/ for /ba/") text))
          (should (string-match-p "^\\*\\* Translation\nTo show the example: „Just as, when" text))
          (should-not (bcat-commentary-incomplete-p "Section IX.16" csrc)))
        (should (member doc done))
        (should (member (tibetan-sentence--filepath 36 folder src) done)))
      ;; After the commentary has landed: its lemmata (260 too) in the
      ;; verse file, under * Commentary, the old line gone.
      (let ((text (bcat-sentence-test--text-of (tibetan-sentence--filepath 36 folder src))))
        (should (string-match-p "^\\*\\* Commentary\n⟦92⟧ \\*Sthiramati:\\* lemmata in .*\\]\\[258\\]\\], .*\\]\\[259\\]\\], .*\\]\\[260\\]\\]\n\n⟦93⟧"
                                text))
        (should (= 2 (with-temp-buffer (insert text) (how-many "\\*Sthiramati:\\* lemmata" (point-min) (point-max)))))))))

(defconst bcat-commentary-test--answer-15
  (concat "{\"segments\": ["
          (bcat-commentary-test--segment 600 135 "„The five aggregates“ —")
          ", "
          (bcat-commentary-test--segment 601 139 "so he says.")
          "], \"sentences\": [{\"num\": 250, \"grammar\": \"/zhes bya ba smos te/ closes the quotation.\"}]}")
  "Claude's answer for Sthiramati on IX.15 (segments 600, 601); it takes
601 — for the test — as a quotation of IX.16a, the verse that follows.")

(ert-deftest bcat-commentary-request-names-the-following-verse ()
  "The request of a commentary Section lists the verse that follows —
its Tibetan lines with their numbers, its Sanskrit — before the
commentary, and the lemma rule says what to do with a line of it; a
Section no verse follows says nothing of one.  What Claude names of it
lands as a lemma line of the following verse, and the verse's file
does not link it as its own."
  (let ((user (bcat-commentary-user-prompt
               '((135 . "phung po lnga/ /"))
               '((250 (600 "ཕུང་པོ་ལྔ། །" "phung po lnga/ /")))
               nil nil nil
               '("MSA IX.16" ((139 . "ji ltar chu yi snod chag na/ /"))
                 "yathodabhājane bhinne candrabimbaṃ na dṛśyate /"))))
    (should (string-match-p (regexp-quote "The verse that follows (MSA IX.16)") user))
    (should (string-match-p (regexp-quote "[139] ji ltar chu yi snod chag na/ /") user))
    (should (string-match-p "yathodabhājane bhinne" user))
    (should (< (or (string-match "The verse that follows" user) most-positive-fixnum)
               (string-match "The commentary — sentences" user))))
  (should-not (string-match-p "verse that follows"
                              (bcat-commentary-user-prompt '((135 . "phung po lnga/ /"))
                                                           '((250 (600 "ཕུང་པོ་ལྔ། །" "phung po lnga/ /")))
                                                           nil)))
  (should (string-match-p "verse that follows" (bcat-commentary-system-prompt "en")))
  (bcat-commentary-test--with-msa
    (bcat-sentence-test--with-stubs bcat-commentary-test--answer-15
      (bcat-status-begin "C-c u G" "IX.15"
                         (list (cons (expand-file-name "comm-IX.15-savbh.org" cfolder)
                                     "Sthiramati zu MSA IX.15")))
      (bcat-commentary-fetch "Section IX.15" csrc)
      (let ((user (cdr (car prompts))))
        (should (string-match-p (regexp-quote "The verse that follows (MSA IX.16)") user))
        (should (string-match-p (regexp-quote "[139] ji ltar chu yi snod chag na/ /") user))
        (should (string-match-p "yathodabhājane bhinne candrabimbaṃ na dṛśyate" user))
        ;; its bhāṣya is no part of it
        (should-not (string-match-p "anena pañcamena" user)))
      (let ((text (bcat-sentence-test--text-of (expand-file-name "comm-IX.15-savbh.org" cfolder))))
        (should (string-match-p "^\\*Lemma:\\* following verse (MSA IX\\.16), Tib\\. 139 — in his own wording$" text))
        (should (string-match-p "^\\*Lemma:\\* verse, .*Tib\\. 135" text)))
      ;; the verse's own lemmata are the verse's alone; the run says that
      ;; the Section goes on to the next verse — the Section's boundary
      ;; in the source is his to look at
      (let ((doc (expand-file-name "comm-IX.15-savbh.org" cfolder)))
        (should (equal '((600 135)) (bcat-commentary--doc-lemmata doc csrc)))
        (should (equal "geht zum Folgevers MSA IX.16 über (⟦601⟧) — Abschnittsgrenze in savbh-cat.org prüfen"
                       (bcat-commentary-following-finding doc)))
        (should (string-match-p
                 "Sthiramati zu MSA IX\\.15 .*geht zum Folgevers MSA IX\\.16 über (⟦601⟧)"
                 (with-current-buffer bcat-status-buffer-name (buffer-string))))))
    ;; a Section no verse follows
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-commentary-fetch "Section IX.16" csrc)
      (should-not (string-match-p "verse that follows" (cdr (car prompts))))
      (should-not (bcat-commentary-following-finding
                   (expand-file-name "comm-IX.16-savbh.org" cfolder))))))

(ert-deftest bcat-commentary-fetch-keeps-overview ()
  "16.11.: a commentary document's „Worum es geht“, written by hand,
survives C-c u G word for word — since 22.11. as the third part, after
* Philology, as in a sentence file."
  (bcat-commentary-test--with-msa
    (let ((doc (bcat-commentary-ensure-file 258 csrc)))
      (bcat-sentence-test--put-overview doc "* Text")
      (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
        (bcat-sentence-test--fetch-n src 36))
      (let ((text (bcat-sentence-test--text-of doc)))
        (should (string-match-p "^⟦627⟧ \\*Translation:\\*" text))
        (should (string-match-p
                 (regexp-quote (concat "\n\n* Worum es geht\n" bcat-sentence-test--overview
                                       "\n\n* Working Translation\n"))
                 text))
        (should (= 1 (bcat-sentence-test--overview-count text)))))))

(ert-deftest bcat-commentary-fetch-writes-overview ()
  "16.11.: the commentary document gets its „Worum es geht“ from the
answer of its request — what the commentator does with the verse —,
marked as generated.  It is the commentary's: the PDF of the verse does
not show it (22.11.)."
  (bcat-commentary-test--with-msa
    (bcat-sentence-test--with-stubs
        (lambda (kind)
          (let ((answer (bcat-commentary-test--answers kind)))
            (if (string-prefix-p "bcat-commentary" kind)
                (bcat-sentence-test--with-overview answer "Vers IX.16, Pāda für Pāda.")
              answer)))
      (bcat-sentence-test--fetch-n src 36))
    (let* ((doc (expand-file-name "comm-IX.16-savbh.org" cfolder))
           (text (bcat-sentence-test--text-of doc))
           (generated (bcat-sentence-test--generated "Vers IX.16, Pāda für Pāda.")))
      (should (string-match-p "^⟦627⟧ \\*Translation:\\*" text))
      (should (equal (concat "* Worum es geht\n:PROPERTIES:\n:GENERATED_HASH: "
                             (bcat-analysis-overview-hash generated) "\n:END:\n" generated "\n\n")
                     (bcat-sentence-test--section text)))
      (should (string-match-p "^\\* Philology\n\\(?:.\\|\n\\)*?\n\n\\* Worum es geht\n\\(?:.\\|\n\\)*?\n\n\\* Working Translation\n"
                              text))
      ;; 22.11.: not in the PDF of the verse — the commentary is a file
      ;; of its own, with its own „Worum es geht“
      (let ((pdf (bcat-dossier-pdf-text doc)))
        (should-not (string-match-p "Pāda für Pāda" (plist-get pdf :text)))
        (should-not (plist-get pdf :overview))))))

(ert-deftest bcat-commentary-merged-overview ()
  "A commentary in parts (MSA IX.8: 72 sentences): the overviews of the
parts as one — the first subject, the steps and questions of all in the
order of the parts, the moves joined.  19.11.: the first context, the
terms and the places to watch of all (a term named twice once)."
  (let* ((run (list :answers
                    (list (cons 2 '((segments) (sentences)
                                    (overview (context . "zweiter Teil des Kommentars.")
                                              (subject . "zweiter Teil.") (steps "Schritt C.")
                                              (terms "/kāya/: Körper." "/dharma/: Lehre.")
                                              (move . "Zitat als Beleg.")
                                              (reading ((segment . 9) (text . "Zitat bis /zhes/.") (unit . 0)))
                                              (questions "Frage 2?"))))
                          (cons 1 '((segments) (sentences)
                                    (overview (context . "MSA IX.8, Sthiramati.")
                                              (subject . "Vers IX.8.") (steps "Schritt A." "Schritt B.")
                                              (terms "/kāya/: Körper.")
                                              (move . "Etymologie.")
                                              (reading ((segment . 3) (text . "Lemma zuerst.") (unit . 0)))
                                              (questions "Frage 1?")))))))
         (merged (bcat-commentary--merged run)))
    (should (equal (concat "*Wo wir sind:* MSA IX.8, Sthiramati.\n\n"
                           "*Erklärt wird:* Vers IX.8.\n\n"
                           "*Der Gedankengang:*\n1. Schritt A.\n2. Schritt B.\n3. Schritt C.\n\n"
                           "*Begriffe, die man kennen muss:*\n- /kāya/: Körper.\n- /dharma/: Lehre.\n\n"
                           "*Der Kniff:* Etymologie. Zitat als Beleg.\n\n"
                           "*Beim Lesen beachten:*\n- 3: Lemma zuerst.\n- 9: Zitat bis /zhes/.\n\n"
                           "*Fragen für die Diskussion:*\n- Frage 1?\n- Frage 2?")
                   (bcat-analysis-overview merged))))
  (should-not (bcat-analysis-overview
               (bcat-commentary--merged (list :answers (list (cons 1 '((segments) (sentences)))))))))

(ert-deftest bcat-commentary-status-line ()
  "30.10., IX.60: the commentary's PDF failed and the status said
„Sthiramati: ✓“ — the error stood only in *Messages*.  The commentary
has a line of its own below its verse: its DharmaMitra and Claude
steps, and the PDF and upload of its document (or their error)."
  (bcat-commentary-test--with-msa
    (let ((bcat-status--entries (make-hash-table :test 'equal))
          (bcat-status-show nil))
      (when (get-buffer bcat-status-buffer-name) (kill-buffer bcat-status-buffer-name))
      (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
        (bcat-sentence-test--fetch-n src 36))
      (let ((doc (expand-file-name "comm-IX.16-savbh.org" cfolder)))
        (bcat-status-step doc :pdf "PDF: Fehler — Unable to resolve link")
        (let ((text (with-current-buffer bcat-status-buffer-name (buffer-string))))
          (should (string-match-p
                   "^  Satz 36  .*\n  Sthiramati zu MSA IX.16, MSA IX.17  .*✓ · PDF: Fehler — Unable to resolve link$"
                   text))
          (should-not (string-match-p "Satz 36 .*Sthiramati" text))))
      (kill-buffer bcat-status-buffer-name))))

(ert-deftest bcat-commentary-dharmamitra-once-per-part ()
  "Carsten 30.10.: „Prinzipiell wäre es gut, wenn wir Dharma Mitra nur
1x abholen und dann entsprechend auf die Segmente aufteilen.“  One
commentary run took a DharmaMitra request per Sthiramati sentence (IX.60:
14, twice) and DharmaMitra's daily limit (100) was gone.  Now one request
per part — the whole part's Tibetan — and Claude splits it onto the
segments (references per segment)."
  (bcat-commentary-test--with-msa
    (bcat-commentary-test--bhasya-with-verse src)
    (let ((dm-texts '()))
      (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
        (cl-letf (((symbol-function 'tibetan-dharmamitra-api-chat-translate)
                   (lambda (text &rest _) (push text dm-texts) "Inexpressible and invisible")))
          (bcat-sentence-test--fetch-n src 36)))
      ;; Two for the verse pair (Sanskrit, Tibetan), one for the commentary.
      (should (= 3 (length dm-texts)))
      (should (cl-some (lambda (t) (and (string-match-p "དཔེ་བསྟན་པའི་ཕྱིར" t)
                                        (string-match-p "ཞེས་བྱ་བ་སྨོས་ཏེ" t)))
                       dm-texts)))))

(ert-deftest bcat-commentary-missing-dharmamitra-no-new-analysis ()
  "DharmaMitra missing (daily limit) in the Tibetan partner file or in
the commentary must not make C-c u G analyse the verse or the
commentary anew — that costs Claude requests; only a missing analysis
does."
  (bcat-commentary-test--with-msa
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-sentence-test--fetch-n src 36))
    (bcat-sentence-test--without-dm (bcat-sentence-partner-file 36 src))
    (bcat-sentence-test--without-dm (expand-file-name "comm-IX.16-savbh.org" cfolder))
    (should-not (bcat-sentence--pair-state (tibetan-sentence--filepath 36 folder src)
                                           (bcat-sentence--sentence 36 src) src))
    (should-not (bcat-commentary-incomplete-p "Section IX.16" csrc))))

(ert-deftest bcat-verse-partner-reference-is-no-new-analysis ()
  "22.11., MSA XI.15: in the Tibetan file of the pair a reference stood
under Translations compared that no segment shows („Lévi 1911“ — the
answer had placed only „Lévi 1911 (engl.)“).  The state of a pair
counted that as `full': the next C-c u G analysed BOTH files anew, two
Claude requests, and overwrote the analysis of the morning — on every
C-c u G, for the reference stays unplaced.  Only a Tibetan file that is
not analysed makes the pair `full' (the Tibetan request needs the
Sanskrit answer).  A filled analysis is renewed on request only
\(C-u C-c u G)."
  (bcat-commentary-test--with-msa
    (bcat-commentary-test--bhasya-with-verse src)
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-sentence-test--fetch-n src 36))
    (let ((file (tibetan-sentence--filepath 36 folder src))
          (partner (bcat-sentence-partner-file 36 src)))
      (should-not (bcat-sentence--pair-state file (bcat-sentence--sentence 36 src) src))
      (with-temp-buffer
        (insert-file-contents partner)
        (bcat-sentence-test--goto-compared-end)
        (insert "*Lévi 1911:* Comme la lune dans un vase brisé.\n\n")
        (write-region (point-min) (point-max) partner nil 0))
      (should (assoc "Lévi 1911" (bcat-sentence--unaligned partner)))
      (should-not (eq 'full (bcat-sentence--pair-state file (bcat-sentence--sentence 36 src) src)))
      ;; C-c u G again: no analysis of the verse
      (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
        (bcat-sentence-test--fetch-n src 36)
        (should-not (member "bcat-analysis" kinds))
        (should-not (member "bcat-tibetan" kinds))))
    ;; a Tibetan file without analysis: both again, as before
    (let ((partner (bcat-sentence-partner-file 36 src)))
      (with-temp-file partner
        (insert (replace-regexp-in-string "^⟦[0-9]+⟧ [^\n]*\n" ""
                                          (bcat-sentence-test--text-of partner))))
      (should (eq 'full (bcat-sentence--pair-state (tibetan-sentence--filepath 36 folder src)
                                                   (bcat-sentence--sentence 36 src) src))))))

(ert-deftest bcat-commentary-fetch-in-parts ()
  "A long commentary goes in parts (IX.8: 72 sentences): at most
`bcat-commentary-chunk-segments' segments per request, at sentence
boundaries; each part lands as it comes, the document is complete when
all have."
  (bcat-commentary-test--with-msa
    (let ((bcat-commentary-chunk-segments 4))
      (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
        (bcat-sentence-test--fetch-n src 36)
        (should (equal '("bcat-commentary-1" "bcat-commentary-2" "bcat-commentary-3")
                       (sort (cl-remove-if-not (lambda (k) (string-prefix-p "bcat-commentary" k)) kinds)
                             #'string<)))
        (should-not (bcat-commentary-incomplete-p "Section IX.16" csrc))))))

(ert-deftest bcat-commentary-part-knows-the-rest-of-the-passage ()
  "6.12. (Prüfung MSA IX.64, ⟦1908⟧: „opens the subsequent prose gloss
\(not given here)“ — the gloss follows in the next sentence, which went
with the second part of the request): a commentary that goes in parts
shows each part what stands before and after it — the other sentences
in Wylie under their segment numbers, to read, not to analyse —, and
the rules say so.  A commentary in one part has the request it had."
  (let* ((verse '((139 . "ji ltar chu yi snod chag na/ /")))
         (part '((260 (630 "དཔེར་ན།" "dper na/"))))
         (plain (bcat-commentary-user-prompt verse part nil))
         (user (bcat-commentary-user-prompt
                verse part nil nil nil nil
                '(((259 (627 "ཇི་ལྟར།" "ji ltar chu yi snod chag na/ /") (628 "ཞེས།" "zhes bya ba la/")))
                  . ((261 (640 "དེ་བཞིན།" "de bzhin du sbyar ro/")))))))
    (should-not (string-match-p "this part" plain))
    (should (equal plain (bcat-commentary-user-prompt verse part nil nil nil nil '(nil))))
    (should (string-match-p (regexp-quote "Sentence 259\n[627] ji ltar chu yi snod chag na/ /\n[628] zhes bya ba la/")
                            user))
    (should (string-match-p (regexp-quote "Sentence 261\n[640] de bzhin du sbyar ro/") user))
    ;; in the order of the text: what stands before, the part, what follows
    (let ((before (string-match "\\[627\\] " user))
          (own (string-match "The commentary — sentences and segments" user))
          (after (string-match "\\[640\\] " user)))
      (should (and before own after (< before own after))))
    ;; to read, not to analyse: Wylie alone
    (should-not (string-match-p "ཇི་ལྟར།\\|དེ་བཞིན།" user)))
  (should (string-match-p "before or after the part" (bcat-commentary-system-prompt "en")))
  (bcat-commentary-test--with-msa
    (let ((bcat-commentary-chunk-segments 4))
      (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
        (bcat-sentence-test--fetch-n src 36)
        (let* ((by-kind (cl-mapcar #'cons kinds prompts))
               (own "The commentary — sentences and segments")
               (first (cddr (assoc "bcat-commentary-1" by-kind)))
               (second (cddr (assoc "bcat-commentary-2" by-kind)))
               (third (cddr (assoc "bcat-commentary-3" by-kind))))
          (should-not (string-match-p "Before this part" first))
          (should (string-match-p "After this part" first))
          (should (string-match-p "Before this part" second))
          (should (string-match-p "After this part" second))
          (should (string-match-p "Before this part" third))
          (should-not (string-match-p "After this part" third))
          ;; the first segment of the passage: the first part's own, the others' context
          (should (> (string-match "\\[626\\] " first) (string-match own first)))
          (should (< (string-match "\\[626\\] " second) (string-match own second)))
          (should (< (string-match "\\[626\\] " third) (string-match own third)))))))
  (bcat-commentary-test--with-msa
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-sentence-test--fetch-n src 36)
      (let ((user (cddr (assoc "bcat-commentary-1" (cl-mapcar #'cons kinds prompts)))))
        (should user)
        (should-not (string-match-p "this part" user))))))

(ert-deftest bcat-commentary-layers ()
  "6.12. (Carsten: „Ja, einbauen“ — the cross-check against bhāṣya,
Sthiramati and the Sanskrit; Prüfung MSA IX.64/65): the layers on a
verse as transmitted text, read from the sources, nothing fetched — the
verse in Sanskrit and in Tibetan by line, the bhāṣya in both, every
commentator named for the verse with the segments of the Sections that
cover it.  Each (KEY NAME . LINES); a request leaves out what it gives
itself."
  (bcat-commentary-test--with-msa
    (bcat-commentary-test--with-siglum csrc "D4034")
    (let* ((v16 (bcat-sentence--sentence 36 src))
           (v17 (bcat-sentence--sentence 38 src))
           (layers (bcat-commentary-layers (list v16) src)))
      (should (equal (list 'verse-sanskrit 'verse-tibetan 'bhasya-sanskrit 'bhasya-tibetan csrc)
                     (mapcar #'car layers)))
      (should (equal '("The verse — Sanskrit" "MSA IX.16"
                       "[92] yathodabhājane bhinne candrabimbaṃ na dṛśyate /"
                       "[93] tathā duṣṭeṣu sattveṣu buddhabimbaṃ na dṛśyate // 16")
                     (cdr (assq 'verse-sanskrit layers))))
      (let ((tib (cdr (assq 'verse-tibetan layers))))
        (should (equal "The verse — Tibetan" (car tib)))
        (should (equal '("MSA IX.16" "[139] ji ltar chu yi snod chag na/ /") (cl-subseq tib 1 3)))
        (should (= 6 (length tib))))
      (should (equal '("The bhāṣya — Sanskrit" "MSA IX.16" "atha pañcamaḥ ślokaḥ /")
                     (cl-subseq (cdr (assq 'bhasya-sanskrit layers)) 0 3)))
      (should (string-prefix-p "lnga pa 'dis ni thams cad du song ba"
                               (nth 2 (cdr (assq 'bhasya-tibetan layers)))))
      (let ((sth (cdr (assoc csrc layers))))
        (should (equal "Sthiramati (D4034)" (car sth)))
        (should (equal "[626] dpe bstan pa'i phyir/" (nth 1 sth)))
        (should (= 10 (length (cdr sth))))
        (should (string-prefix-p "[635] " (car (last sth)))))
      ;; what a request gives itself
      (should (equal '(verse-tibetan bhasya-sanskrit bhasya-tibetan)
                     (mapcar #'car (bcat-commentary-layers (list v16) src (list 'verse-sanskrit csrc)))))
      ;; a verse without bhāṣya under a Section of the commentator that covers it
      (should (equal (list 'verse-sanskrit 'verse-tibetan csrc)
                     (mapcar #'car (bcat-commentary-layers (list v17) src))))
      ;; the verses of a commentator's Section: each by its name, his text once
      (let ((both (bcat-commentary-layers (list v16 v17) src)))
        (should (member "MSA IX.17" (cdr (assq 'verse-sanskrit both))))
        (should (member "[95] dvādaśāyatanāni // 17" (cdr (assq 'verse-sanskrit both))))
        (should (= 10 (length (cddr (assoc csrc both))))))
      (should-not (bcat-commentary-layers nil src)))))

(ert-deftest bcat-analysis-layers-in-the-requests ()
  "The layers in a request: one block after the passage — each layer
under its name, to check against, not to analyse —, and one rule in the
system prompt of a document read with layers.  Without layers the
requests are what they were."
  (let ((layers '(("The verse — Tibetan" "MSA IX.16" "[139] ji ltar chu yi snod chag na/ /")
                  ("Sthiramati (D4034)" "[626] dpe bstan pa'i phyir/"))))
    (should (equal "" (bcat-analysis--layers-block nil)))
    (let ((block (bcat-analysis--layers-block layers)))
      (should (string-match-p
               (regexp-quote (concat "The verse — Tibetan:\nMSA IX.16\n[139] ji ltar chu yi snod chag na/ /\n\n"
                                     "Sthiramati (D4034):\n[626] dpe bstan pa'i phyir/"))
               block))
      (should (string-match-p "analyse none of it" block)))
    (let ((plain (bcat-analysis-sanskrit-user-prompt 36 "MSA IX.16" '((92 "yathā")) nil))
          (user (bcat-analysis-sanskrit-user-prompt 36 "MSA IX.16" '((92 "yathā")) nil
                                                    nil nil nil nil nil layers)))
      (should-not (string-match-p "other layers" plain))
      (should (equal plain (bcat-analysis-sanskrit-user-prompt 36 "MSA IX.16" '((92 "yathā")) nil
                                                               nil nil nil nil nil nil)))
      (should (string-match-p (regexp-quote "Sthiramati (D4034):\n[626] dpe bstan pa'i phyir/") user))
      (should (< (string-match "segments:" user)
                 (or (string-match "Sthiramati (D4034)" user) 0)
                 (string-match "Return the JSON" user))))
    (let ((plain (bcat-analysis-tibetan-user-prompt 36 "MSA IX.16" '((92 "yathā" "as")) '((139 "ཇི" "ji ltar")) nil))
          (user (bcat-analysis-tibetan-user-prompt 36 "MSA IX.16" '((92 "yathā" "as")) '((139 "ཇི" "ji ltar")) nil
                                                   nil nil nil nil nil layers)))
      (should-not (string-match-p "other layers" plain))
      (should (string-match-p (regexp-quote "Sthiramati (D4034):\n[626] dpe bstan pa'i phyir/") user)))
    (should-not (string-match-p "Other layers" (bcat-analysis-sanskrit-system-prompt "en" t)))
    (should (string-match-p "- Other layers: " (bcat-analysis-sanskrit-system-prompt "en" t nil nil t)))
    (should-not (string-match-p "Other layers" (bcat-analysis-tibetan-system-prompt "en" t)))
    (should (string-match-p "- Other layers: " (bcat-analysis-tibetan-system-prompt "en" t t)))))

(ert-deftest bcat-verse-requests-read-the-other-layers ()
  "C-c u G on a verse read with its bhāṣya and a commentator: the
Sanskrit request of the verse has the Tibetan verse and the
commentator's text beside the bhāṣya it had; the Tibetan request the
commentator's; the requests of the bhāṣya as a sentence pair the verse
in both languages and the commentator's — none what it gives itself.
The rule stands in the system prompt of each."
  (bcat-commentary-test--with-msa
    (should (bcat-sentence--layered-p src))
    (should-not (bcat-sentence--layered-p csrc))
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-sentence-test--fetch-n src 36)
      (cl-flet ((request (head) (cl-find-if (lambda (p) (string-match-p head (cdr p))) prompts))
                (times (needle text) (let ((n 0) (pos 0))
                                       (while (string-match (regexp-quote needle) text pos)
                                         (setq n (1+ n) pos (match-end 0)))
                                       n)))
        (let ((skt (request "Sentence 36 (MSA IX\\.16) — segments"))
              (tib (request "Sentence 36 (MSA IX\\.16) — Sanskrit segments"))
              (sth "[626] dpe bstan pa'i phyir/"))
          (should skt)
          (should tib)
          (should (string-match-p "- Other layers: " (car skt)))
          (should (string-match-p "- Other layers: " (car tib)))
          (should (= 1 (times sth (cdr skt))))
          (should (= 1 (times "[139] ji ltar chu yi snod chag na/ /" (cdr skt))))
          ;; its own segments and the bhāṣya below it are no layers of it
          (should (string-match-p "Bhāṣya on this verse (context):" (cdr skt)))
          (should-not (string-match-p "The verse — Sanskrit:\\|The bhāṣya — " (cdr skt)))
          (should (= 1 (times "yathodabhājane bhinne" (cdr skt))))
          (should (= 1 (times sth (cdr tib))))
          (should-not (string-match-p "The verse — \\|The bhāṣya — " (cdr tib)))
          (should (= 1 (times "yathodabhājane bhinne" (cdr tib)))))
        ;; the bhāṣya as a sentence pair of its own
        (let ((skt (request "Sentence 35 — segments"))
              (tib (request "Sentence 35 — Sanskrit segments")))
          (progn
            (should skt)
            (should tib)
            (should (string-match-p (regexp-quote "The verse — Sanskrit:\nMSA IX.16\n[92] yathodabhājane bhinne")
                                    (cdr skt)))
            (should (string-match-p (regexp-quote "[139] ji ltar chu yi snod chag na/ /") (cdr skt)))
            (should (string-match-p (regexp-quote "[626] dpe bstan pa'i phyir/") (cdr skt)))
            (should-not (string-match-p "The bhāṣya — Sanskrit:" (cdr skt)))
            (should (string-match-p (regexp-quote "The verse — Sanskrit:\nMSA IX.16\n[92] yathodabhājane bhinne")
                                    (cdr tib)))
            (should (string-match-p (regexp-quote "[626] dpe bstan pa'i phyir/") (cdr tib)))
            (should-not (string-match-p "The bhāṣya — " (cdr tib)))))))))

(ert-deftest bcat-commentary-request-reads-the-other-layers ()
  "6.12. (Prüfung MSA IX.64/65: /gnas bcas pa/ not taken as /sāśraya/,
/bsdu ba/ not as /saṃgraha/, the three bodies assigned against the
bhāṣya): the request of a commentator's Section is given the verses it
comments on in Sanskrit and their bhāṣya in both languages — Sthiramati
explains the bhāṣya too, and his Tibetan renders their terms.  Not the
Tibetan verse a second time, not his own text.  The bhāṣya's request
\(the Tibetan source as a commentary) is given the verse in Sanskrit and
the commentators.  The rule stands in the system prompt."
  (let* ((layers '(("The verse — Sanskrit" "MSA IX.16" "[92] yathodabhājane bhinne")))
         (verse '((139 . "ji ltar chu yi snod chag na/ /")))
         (part '((260 (630 "དཔེར་ན།" "dper na/"))))
         (plain (bcat-commentary-user-prompt verse part nil))
         (user (bcat-commentary-user-prompt verse part nil nil nil nil nil layers)))
    (should-not (string-match-p "other layers" plain))
    (should (string-match-p (regexp-quote "The verse — Sanskrit:\nMSA IX.16\n[92] yathodabhājane bhinne") user))
    (should (< (string-match "The verse (Tibetan, by line)" user)
               (string-match "The verse — Sanskrit:" user)
               (string-match "The commentary — sentences" user))))
  (should (string-match-p "- Other layers: " (bcat-commentary-system-prompt "en")))
  (bcat-commentary-test--with-msa
    (bcat-commentary-test--with-siglum csrc "D4034")
    ;; the commentator: Section IX.16 covers IX.16 and IX.17
    (should (equal '("The verse — Sanskrit" "The bhāṣya — Sanskrit" "The bhāṣya — Tibetan")
                   (mapcar #'car (bcat-commentary--request-layers "Section IX.16" src csrc))))
    ;; the bhāṣya as a commentary: its Sanskrit goes with the passage
    (should (equal '("The verse — Sanskrit" "Sthiramati (D4034)")
                   (mapcar #'car (bcat-commentary--request-layers "Section IX.16" src tsrc))))
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-sentence-test--fetch-n src 36)
      (let ((user (cddr (assoc "bcat-commentary-1" (cl-mapcar #'cons kinds prompts)))))
        (should user)
        (should (string-match-p (regexp-quote "The verse — Sanskrit:\nMSA IX.16\n[92] yathodabhājane bhinne") user))
        (should (string-match-p "MSA IX\\.17\n\\[95\\] dvādaśāyatanāni" user))
        (should (string-match-p (regexp-quote "The bhāṣya — Sanskrit:\nMSA IX.16\natha pañcamaḥ ślokaḥ /") user))
        (should (string-match-p "The bhāṣya — Tibetan:\nMSA IX\\.16\nlnga pa 'dis ni" user))
        (should-not (string-match-p "The verse — Tibetan:" user))
        (should-not (string-match-p "Sthiramati (D4034):" user))))))

(ert-deftest bcat-commentary-fetch-only-what-is-missing ()
  "The verse analysed, the commentary not (or the other way round):
C-c u G does only what is missing.  From Sthiramati's source it goes to
the verses his Section covers (IX.16 and IX.17)."
  (bcat-commentary-test--with-msa
    (bcat-commentary-test--bhasya-with-verse src)
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-sentence-test--fetch-n src 36))
    (delete-file (expand-file-name "comm-IX.16-savbh.org" cfolder))
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-sentence-test--fetch-n src 36)
      (should (equal '("bcat-commentary-1") kinds)))
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-sentence-test--fetch-n csrc 259)
      (should (equal '("bcat-analysis" "bcat-tibetan") (delete-dups (sort (copy-sequence kinds) #'string<))))
      (should (file-exists-p (tibetan-sentence--filepath 38 folder src))))))

(ert-deftest bcat-commentary-fetch-unreadable-part ()
  "A part of the commentary unreadable: the document keeps what landed,
the answer is kept, no PDF of the commentary, and the commentary stays
to do."
  (bcat-commentary-test--with-msa
    (bcat-sentence-test--with-stubs (lambda (kind)
                                      (if (string-prefix-p "bcat-commentary" kind)
                                          "{\"segments\": [{\"num\": 626, \"translation\": \"cut off"
                                        (bcat-commentary-test--answers kind)))
      (bcat-sentence-test--fetch-n src 36)
      (let ((doc (expand-file-name "comm-IX.16-savbh.org" cfolder)))
        (should-not (member doc done))
        (should (bcat-sentence-fetch-state doc '(626 627)))
        (should (directory-files bcat-analysis-response-directory nil "\\`comm-IX"))))))

(defun bcat-commentary-test--part-answer (segments sentences)
  "A commentary answer: SEGMENTS ((NUM . TRANSLATION) …) and SENTENCES
((NUM . GRAMMAR) …)."
  (concat "{\"segments\": ["
          (mapconcat (lambda (s) (bcat-commentary-test--segment (car s) 0 (cdr s))) segments ", ")
          "], \"sentences\": ["
          (mapconcat (lambda (s) (format "{\"num\": %d, \"grammar\": %S}" (car s) (cdr s))) sentences ", ")
          "]}"))

(defun bcat-commentary-test--answers-in-parts (kind)
  "Sthiramati on IX.16 in three parts of at most four segments
\(626–628, 629–632, 633–635), each part with its own segments — but the
second counts its four itself, 1–4."
  (pcase kind
    ("bcat-commentary-1" (bcat-commentary-test--part-answer
                          '((626 . "To show the example:") (627 . "„Just as …") (628 . "… does not appear“"))
                          '((258 . "First.") (259 . "Second."))))
    ("bcat-commentary-2" (bcat-commentary-test--part-answer
                          '((1 . "so he says;") (2 . "for example …") (3 . "To show the meaning:")
                            (4 . "„likewise …"))
                          '((260 . "Third.") (261 . "Fourth."))))
    ("bcat-commentary-3" (bcat-commentary-test--part-answer
                          '((633 . "… does not appear“ —") (634 . "so he says;") (635 . "in the same way …"))
                          '((262 . "Fifth.") (263 . "Sixth."))))
    (_ (bcat-commentary-test--answers kind))))

(ert-deftest bcat-commentary-fetch-part-without-its-segments ()
  "6.12. (MSA IX.64/65, Sthiramati 812–814): the second part of the
commentary answered — readable, with the grammar of its sentences — but
gave its eight segments under numbers of its own; none of ⟦1909⟧–⟦1916⟧
got an analysis, the status said „✓“, and the PDFs were set from the
document.  A run whose parts all answered but left segments of the
Section without analysis does not end with ✓: the status names the
segments, the document keeps what landed, there is no PDF of the
commentary, and the commentary stays to do."
  (bcat-commentary-test--with-msa
    (let ((bcat-commentary-chunk-segments 4)
          (bcat-status--entries (make-hash-table :test 'equal))
          (bcat-status-show nil))
      (when (get-buffer bcat-status-buffer-name) (kill-buffer bcat-status-buffer-name))
      (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers-in-parts
        (bcat-sentence-test--fetch-n src 36)
        (let* ((doc (expand-file-name "comm-IX.16-savbh.org" cfolder))
               (text (bcat-sentence-test--text-of doc))
               (status (with-current-buffer bcat-status-buffer-name (buffer-string)))
               (line (and (string-match "^  Sthiramati zu MSA IX.16.*$" status) (match-string 0 status))))
          ;; what landed stands, the commentary stays to do
          (should (string-match-p "^⟦627⟧ \\*Translation:\\* „Just as …" text))
          (should (string-match-p "^⟦635⟧ \\*Translation:\\* in the same way …" text))
          (should (string-match-p "^\\*Grammar:\\* Third\\.$" text))
          (should-not (string-match-p "^⟦629⟧ " text))
          (should (eq 'open (bcat-commentary-state "Section IX.16" csrc)))
          ;; … and the run says so
          (should line)
          (should (string-match-p (regexp-quote "4 Segmente ohne Analyse (629–632) — erneut C-c u G") line))
          (should-not (string-match-p "✓" line))
          (should-not (member doc done))))
      (kill-buffer bcat-status-buffer-name))))

(ert-deftest bcat-commentary-part-without-its-segments-is-kept ()
  "6.12. (Sthiramati 812–814): what the second part had answered was
gone — only an unreadable answer was kept —, so how it had numbered its
segments could only be guessed from its notes.  The answer of a part
that leaves segments of its own without analysis is kept like an
unreadable one, and a message names the part, the segments, the numbers
the answer gives instead, and the file."
  (bcat-commentary-test--with-msa
    (let ((bcat-commentary-chunk-segments 4) (said '()))
      (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers-in-parts
        (cl-letf* ((orig (symbol-function 'message))
                   ((symbol-function 'message)
                    (lambda (fmt &rest args)
                      (when fmt (push (apply #'format fmt args) said))
                      (apply orig fmt args))))
          (bcat-sentence-test--fetch-n src 36)))
      (should (file-directory-p bcat-analysis-response-directory))
      (let ((kept (directory-files bcat-analysis-response-directory t "\\`comm-IX\\.16-savbh-.*\\.txt\\'")))
        ;; the one part, as it came
        (should (= 1 (length kept)))
        (should (equal (bcat-commentary-test--answers-in-parts "bcat-commentary-2")
                       (bcat-sentence-test--text-of (car kept))))
        (should (member (format "C-c u G: Kommentar comm-IX.16-savbh.org, Teil 2: Segmente 629–632 ohne Analyse (die Antwort nennt die Segmente 1–4) — Antwort: %s"
                                (car kept))
                        said))))))

(ert-deftest bcat-commentary-fetch-no-answer-releases ()
  "11.11. (MSA IX.62, C-u C-c u G ohne Netz): the commentary request
ended without an answer, its run stayed registered — the next C-c u G
skipped the commentary („Nothing while one runs already“) and the
verse's PDF waited for it for ever („PDF folgt mit dem Rest des
Verses“).  A part without answer counts like an unreadable one: the run
is gone, the status says to fetch again, the verse waits no longer, and
the next C-c u G asks for the commentary again."
  (bcat-commentary-test--with-msa
    (bcat-commentary-test--bhasya-with-verse src)
    (let ((doc (expand-file-name "comm-IX.16-savbh.org" cfolder))
          (verse (tibetan-sentence--filepath 36 folder src)))
      (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
        (cl-letf (((symbol-function 'tibetan-discussion--submit)
                   (lambda (kind file thunk land &optional fail)
                     (push kind kinds)
                     (funcall thunk)
                     (if (string-prefix-p "bcat-commentary" kind)
                         (when fail (funcall fail file "no response"))
                       (funcall land file (bcat-commentary-test--answers kind)))
                     t)))
          (bcat-sentence-test--fetch-n src 36))
        (should (member "bcat-commentary-1" kinds))
        (should-not (gethash doc bcat-commentary--runs))
        (should-not (bcat-dossier-export-pending-p verse))
        (should-not (member doc done))
        (should (bcat-commentary-incomplete-p "Section IX.16" csrc)))
      ;; again, now with answers: the commentary is asked for again
      (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
        (bcat-sentence-test--fetch-n src 36)
        (should (member "bcat-commentary-1" kinds))
        (should (member doc done))
        (should-not (bcat-commentary-incomplete-p "Section IX.16" csrc))))))

;; ----------------------------------------------------------------------------
;; A document of the old order is replaced, not doubled (23.11., MSA IX.63)
;; ----------------------------------------------------------------------------

(ert-deftest bcat-commentary-fetch-replaces-the-old-order ()
  "23.11. (MSA IX.63, seen 3.12.): the document was fetched from the old
order (* Verse, a Section per sentence) — and the new one, in three
parts, still carried the old * Verse and * Sentence 791 … after
* Footnotes: since 22.11. the template writes no such Sections, so the
rebuild took them for someone's own and kept them.  They are the
analysis the fetch replaces: gone; the user's sections stand, once.
\(The old document here has two of the six sentences of the source: it
is asked for, `bcat-commentary-fetch-a-stale-document-on-a-yes'.)"
  (bcat-commentary-test--with-msa
    (make-directory cfolder t)
    (let ((doc (expand-file-name "comm-IX.16-savbh.org" cfolder)))
      (with-temp-file doc (insert bcat-commentary-test--old-document))
      (cl-letf (((symbol-function 'y-or-n-p) (lambda (_prompt) t)))
        (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
          (bcat-sentence-test--fetch-n src 36)
          (should (member "bcat-commentary-1" kinds))))
      (let ((text (bcat-sentence-test--text-of doc)))
        (should (string-match-p "^\\* Philology$" text))
        (should-not (string-match-p "^\\* Verse$" text))
        (should-not (string-match-p "^\\* Sentence [0-9]" text))
        (should-not (string-match-p "^\\* Commentary$" text))
        (should (string-match-p "^\\* Working Translation\nMeine Fassung\\.$" text))
        (should (string-match-p "^\\* My Notes\nNotiz\\.$" text))
        (should (= 1 (with-temp-buffer (insert text) (how-many "^⟦627⟧ " (point-min) (point-max)))))))))

;; ----------------------------------------------------------------------------
;; The source divided anew after the analysis (3.12.: „Gliederung
;; veraltet“ — here „Satzteilung“: „Gliederung“ is the sa bcad)
;; ----------------------------------------------------------------------------

(defun bcat-commentary-test--edit (file fn)
  "Change the text of FILE with FN (called in a buffer holding it) and
give it a later time: the sentences of a source are read again when its
time changed (`bcat-sentence--sentences')."
  (with-temp-buffer
    (insert-file-contents file)
    (goto-char (point-min))
    (funcall fn)
    (write-region (point-min) (point-max) file nil 0))
  (set-file-times file (time-add (current-time) 5)))

(defun bcat-commentary-test--join (file num)
  "Sentence NUM of the source FILE goes into the one before it."
  (bcat-commentary-test--edit
   file (lambda ()
          (re-search-forward (format "^\\*\\*\\* Sentence %d\n" num))
          (replace-match ""))))

(ert-deftest bcat-commentary-stale-when-the-source-is-divided-anew ()
  "3.12. (Sthiramati IX after M-x bcat-quotation-resentence): a
commentary document analysed in the sentences its source had then.
Divided anew, the source has other sentences — but every segment still
has its translation, so C-c u G took the document for complete and it
kept the old sentences for ever.  A state of its own
\(`bcat-commentary-state': `stale'), told from the sentences the
document is written in against those of the source; a missing document
is `missing', one without analysis `open', not stale."
  (bcat-commentary-test--with-msa
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-sentence-test--fetch-n src 36))
    (should-not (bcat-commentary-stale-p "Section IX.16" csrc))
    (should-not (bcat-commentary-state "Section IX.16" csrc))
    (should (eq 'missing (bcat-commentary-state "Section IX.15" csrc)))
    (should-not (bcat-commentary-stale-p "Section IX.15" csrc))
    ;; a document without analysis (C-c u A) is open, whatever its sentences
    (bcat-commentary-create "Section IX.15" csrc)
    (should (eq 'open (bcat-commentary-state "Section IX.15" csrc)))
    ;; 259 goes into 258: the pāda with the one before it
    (bcat-commentary-test--join csrc 259)
    (should (bcat-commentary-stale-p "Section IX.16" csrc))
    (should (eq 'stale (bcat-commentary-state "Section IX.16" csrc)))
    (should (bcat-commentary-incomplete-p "Section IX.16" csrc))
    (should (eq 'open (bcat-commentary-state "Section IX.15" csrc)))))

(ert-deftest bcat-commentary-stale-by-the-division-not-the-numbers ()
  "The same sentence numbers and the same segments, divided otherwise
\(3.12.: 161 = 424, 162 = 425–427 where the first run had 161 = 424–427):
stale all the same — the document is compared sentence by sentence."
  (bcat-commentary-test--with-msa
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-sentence-test--fetch-n src 36))
    ;; 630 leaves 260 and opens 261
    (bcat-commentary-test--edit
     csrc (lambda ()
            (re-search-forward "^\\*\\*\\* Sentence 261\n")
            (replace-match "")
            (goto-char (point-min))
            (re-search-forward "^\\*\\*\\*\\* Segment 630\n")
            (goto-char (match-beginning 0))
            (insert "*** Sentence 261\n")))
    (should (equal '(260 629) (let ((s (bcat-sentence--sentence 260 csrc)))
                                (cons (plist-get s :sent-num) (mapcar #'car (plist-get s :segs))))))
    (should (eq 'stale (bcat-commentary-state "Section IX.16" csrc)))))

(ert-deftest bcat-commentary-old-order-is-not-stale ()
  "MSA IX.60–62 stand in the old order (* Sentence 754 with ** Segment
1780): read as the new one — a document whose sentences are those of
the source is not stale, whatever order it has."
  (bcat-commentary-test--with-msa
    (make-directory cfolder t)
    ;; the source with what the old document has: 258 = 626, 627; 259 = 628
    (bcat-commentary-test--edit
     csrc (lambda ()
            (re-search-forward "^\\*\\*\\* Sentence 260\n")
            (delete-region (match-beginning 0) (point-max))))
    (let ((doc (expand-file-name "comm-IX.16-savbh.org" cfolder)))
      (with-temp-file doc (insert bcat-commentary-test--old-document))
      (should (equal '((258 626 627) (259 628)) (bcat-commentary--doc-division doc)))
      (should-not (bcat-commentary-stale-p "Section IX.16" csrc))
      (should-not (bcat-commentary-state "Section IX.16" csrc))
      (bcat-commentary-test--join csrc 259)
      (should (eq 'stale (bcat-commentary-state "Section IX.16" csrc))))))

(ert-deftest bcat-commentary-fetch-a-stale-document-on-a-yes ()
  "3.12., Carsten („gern bauen“): C-c u G on the verse then fetches the
commentary alone — the verse is complete.  It replaces an analysis that
is there, so it asks first; on a no nothing is fetched and the document
stays as it is, on a yes ONE request for the commentary, and the
document stands in the sentences of the source.  The status line of the
document says why it was fetched."
  (bcat-commentary-test--with-msa
    (bcat-commentary-test--bhasya-with-verse src)
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-sentence-test--fetch-n src 36))
    (bcat-commentary-test--join csrc 259)
    (let ((doc (expand-file-name "comm-IX.16-savbh.org" cfolder))
          (asked '()))
      ;; no: nothing fetched, the document as it was
      (cl-letf (((symbol-function 'y-or-n-p) (lambda (prompt) (push prompt asked) nil)))
        (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
          (bcat-sentence-test--fetch-n src 36)
          (should-not kinds)))
      (should (= 1 (length asked)))
      (should (string-match-p (regexp-quote (bcat-commentary-label "Section IX.16" csrc)) (car asked)))
      (should (string-match-p "neu geteilt" (car asked)))
      (should (string-match-p "^\\*\\* Sentence 259$" (bcat-sentence-test--text-of doc)))
      (should (eq 'stale (bcat-commentary-state "Section IX.16" csrc)))
      ;; yes: the commentary alone
      (let ((bcat-status-show nil)
            (bcat-status--entries (make-hash-table :test 'equal)))
        (when (get-buffer bcat-status-buffer-name) (kill-buffer bcat-status-buffer-name))
        (cl-letf (((symbol-function 'y-or-n-p) (lambda (_prompt) t)))
          (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
            (bcat-sentence-test--fetch-n src 36)
            (should (equal '("bcat-commentary-1") kinds))))
        (should (string-match-p "Sätze der Quelle neu geteilt"
                                (with-current-buffer bcat-status-buffer-name (buffer-string))))
        (kill-buffer bcat-status-buffer-name))
      (let ((text (bcat-sentence-test--text-of doc)))
        (should-not (string-match-p "^\\*\\* Sentence 259$" text))
        (should (string-match-p "^⟦628⟧ \\*Translation:\\* the reflection of the moon" text))
        (should (equal '(258 626 627 628) (car (bcat-commentary--doc-division doc)))))
      (should-not (bcat-commentary-state "Section IX.16" csrc))
      ;; and again: complete, no question
      (setq asked '())
      (cl-letf (((symbol-function 'y-or-n-p) (lambda (prompt) (push prompt asked) nil)))
        (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
          (bcat-sentence-test--fetch-n src 36)
          (should-not kinds)))
      (should-not asked))))

;; ----------------------------------------------------------------------------
;; A Section set in the source after the analysis: the document follows it
;; without a fetch (6.12.2026, MSA IX.64/65)
;; ----------------------------------------------------------------------------

(ert-deftest bcat-commentary-overview-divided-by-segments ()
  "6.12. (Sthiramati on MSA IX.64/65, one „Worum es geht“ for both
verses): the overview of a document divided along a Section head.  The
items of its lists go by the segments they name — a range counts with
all it spans; an item that names segments of both parts, or none of the
document's, goes to both; numbered points are counted anew; a list left
without items goes with its label.  Prose stays whole in every part:
it was written for the whole."
  (let* ((overview (concat "*Wo wir sind:* Both verses.\n\n"
                           "*Der Gedankengang:*\n"
                           "1. In 626–628 the example.\n"
                           "2. In 630 its explanation,\n   over two lines.\n"
                           "3. In 634 the close.\n"
                           "4. On 496 of the root text (2004), no segment of ours.\n\n"
                           "*Der Kniff:* Prose that names 627 alone.\n\n"
                           "*Beim Lesen beachten:*\n"
                           "- 633: one for the first.\n"
                           "- 632–635: one across both.\n\n"
                           "*Fragen für die Diskussion:*\n"
                           "- In 627 only the first?\n"))
         (parts (bcat-commentary-overview-divided
                 overview '((626 627 628 629 630 631 632 633) (634 635)))))
    (should (equal (concat "*Wo wir sind:* Both verses.\n\n"
                           "*Der Gedankengang:*\n"
                           "1. In 626–628 the example.\n"
                           "2. In 630 its explanation,\n   over two lines.\n"
                           "3. On 496 of the root text (2004), no segment of ours.\n\n"
                           "*Der Kniff:* Prose that names 627 alone.\n\n"
                           "*Beim Lesen beachten:*\n"
                           "- 633: one for the first.\n"
                           "- 632–635: one across both.\n\n"
                           "*Fragen für die Diskussion:*\n"
                           "- In 627 only the first?")
                   (car parts)))
    (should (equal (concat "*Wo wir sind:* Both verses.\n\n"
                           "*Der Gedankengang:*\n"
                           "1. In 634 the close.\n"
                           "2. On 496 of the root text (2004), no segment of ours.\n\n"
                           "*Der Kniff:* Prose that names 627 alone.\n\n"
                           "*Beim Lesen beachten:*\n"
                           "- 632–635: one across both.")
                   (cadr parts)))))

(defun bcat-commentary-test--head-before (file num label)
  "Set the Section head LABEL before sentence NUM of the source FILE."
  (bcat-commentary-test--edit
   file (lambda ()
          (re-search-forward (format "^\\*\\*\\* Sentence %d\n" num))
          (goto-char (match-beginning 0))
          (insert "** " label "\n"))))

(defun bcat-commentary-test--sentence-part (text title num)
  "The `** Sentence NUM' part under the level-1 section TITLE of TEXT."
  (let* ((span (bcat-commentary--l1-span text title))
         (part (substring text (car span) (cdr span)))
         (s (cdr (assoc (number-to-string num) (bcat-commentary--sentence-spans part)))))
    (and s (substring part (car s) (cdr s)))))

(defconst bcat-commentary-test--overview-16
  (concat "*Wo wir sind:* Sthiramati on IX.16 and IX.17.\n\n"
          "*Der Gedankengang:*\n"
          "1. In 626–628 the example.\n"
          "2. In 634–635 the close.\n\n"
          "*Beim Lesen beachten:*\n"
          "- 630: the vessel without water.")
  "A „Worum es geht“ written for the whole of Sthiramati's Section IX.16.")

(defun bcat-commentary-test--with-overview (doc overview &optional by-hand)
  "Give the commentary document DOC the section „Worum es geht“ with the
text OVERVIEW — generated (its mark), or BY-HAND (none) —, a note of the
user's, and an older day of analysis."
  (bcat-commentary-test--edit
   doc (lambda ()
         (re-search-forward "^#\\+LAST_ANALYZED:.*$")
         (replace-match "#+LAST_ANALYZED: 2026-11-30")
         (re-search-forward "^\\* Working Translation\n")
         (goto-char (match-beginning 0))
         (insert "* Worum es geht\n"
                 (if by-hand ""
                   (format ":PROPERTIES:\n:GENERATED_HASH: %s\n:END:\n"
                           (bcat-analysis-overview-hash overview)))
                 overview "\n\n")
         (re-search-forward "^\\* My Notes\n")
         (insert "Mine, on 630.\n"))))

(ert-deftest bcat-commentary-division-of-a-document ()
  "6.12.2026 (MSA IX.64/65): Sthiramati's Section IX.64 went on over the
next verse, so the document of that Section held both — 798–806 on
IX.64, 807–814 on IX.65.  Carsten, on „Sthiramati-Block je Vers
trennen“: „Ja“.  A Section head set in the source after the analysis
divides nothing in the sentences: the document is written in the very
sentences the source has, only under two heads.  That is told — the
Sections whose sentences ONE document holds, in order — from either
Section; not for a source divided anew in its sentences (that is
`stale' and needs a fetch), not where the later Section has a document
of its own."
  (bcat-commentary-test--with-msa
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-sentence-test--fetch-n src 36))
    (should-not (bcat-commentary--division-of "Section IX.16" csrc))
    (bcat-commentary-test--head-before csrc 263 "Section IX.17")
    (should (eq 'stale (bcat-commentary-state "Section IX.16" csrc)))
    (should (eq 'missing (bcat-commentary-state "Section IX.17" csrc)))
    (should (equal '("Section IX.16" "Section IX.17") (bcat-commentary--division-of "Section IX.16" csrc)))
    (should (equal '("Section IX.16" "Section IX.17") (bcat-commentary--division-of "Section IX.17" csrc)))
    (should-not (bcat-commentary--division-of "Section IX.15" csrc))
    ;; a document of its own for the later Section: nothing to divide
    (let ((own (bcat-commentary-file "Section IX.17" csrc)))
      (with-temp-file own (insert "#+TITLE: own\n"))
      (should-not (bcat-commentary--division-of "Section IX.16" csrc))
      (delete-file own))
    ;; the sentences themselves divided anew: no division explains that
    (bcat-commentary-test--join csrc 259)
    (should-not (bcat-commentary--division-of "Section IX.16" csrc))))

(ert-deftest bcat-commentary-follows-a-new-section-without-a-fetch ()
  "The document divided along the new head, without a request: one
document per Section, each with its header, its verse and the whole
translation of its sentences; every sentence — text, translation,
grammar, segments — word for word as analysed, with the day of that
analysis; the user's notes stay in the first; a generated „Worum es
geht“ goes by its segments (`bcat-commentary-overview-divided'), says
that it was written for both, and keeps a mark (the next fetch replaces
it); the undivided document is kept in archiv/.  Both are complete
afterwards: not stale, not missing."
  (bcat-commentary-test--with-msa
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-sentence-test--fetch-n src 36))
    (let* ((doc (expand-file-name "comm-IX.16-savbh.org" cfolder))
           (next (expand-file-name "comm-IX.17-savbh.org" cfolder)))
      (bcat-commentary-test--with-overview doc bcat-commentary-test--overview-16)
      (bcat-commentary-test--head-before csrc 263 "Section IX.17")
      (let ((old (bcat-sentence-test--text-of doc)))
        (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
          (should (equal (list doc next) (bcat-commentary-follow-sections "Section IX.17" csrc)))
          (should-not kinds))
        (let ((a (bcat-sentence-test--text-of doc))
              (b (bcat-sentence-test--text-of next)))
          ;; the sentences of each Section, and only they
          (should (equal '((258 626 627) (259 628) (260 629 630) (261 631 632) (262 633))
                         (bcat-commentary--doc-division doc)))
          (should (equal '((263 634 635)) (bcat-commentary--doc-division next)))
          (should-not (bcat-commentary-state "Section IX.16" csrc))
          (should-not (bcat-commentary-state "Section IX.17" csrc))
          ;; word for word
          (dolist (title '("Text" "Philology"))
            (dolist (n '(258 259 260 261 262))
              (should (equal (bcat-commentary-test--sentence-part old title n)
                             (bcat-commentary-test--sentence-part a title n))))
            (should (equal (bcat-commentary-test--sentence-part old title 263)
                           (bcat-commentary-test--sentence-part b title 263))))
          ;; header, verse, whole translation: each its own
          (should (string-match-p "^#\\+TITLE: Sthiramati zu MSA IX\\.16$" a))
          (should (string-match-p "^#\\+TITLE: Sthiramati zu MSA IX\\.17$" b))
          (should (string-match-p "^#\\+SENTENCES: 258, 259, 260, 261, 262$" a))
          (should (string-match-p "^#\\+SENTENCES: 263$" b))
          (should (string-match-p "^#\\+SOURCE: .*Section IX\\.17\\]\\]$" b))
          (should (string-match-p "^#\\+LAST_ANALYZED: 2026-11-30$" a))
          (should (string-match-p "^#\\+LAST_ANALYZED: 2026-11-30$" b))
          (should (string-match-p "^\\*\\* Verse\n#\\+begin_verse\nཇི་ལྟར་ཆུ་ཡི་སྣོད་ཆག་ན། །\n" a))
          (should-not (string-match-p "སྐྱེ་མཆེད་བཅུ་གཉིས" a))
          (should (string-match-p "^\\*\\* Verse\n#\\+begin_verse\nསྐྱེ་མཆེད་བཅུ་གཉིས། །\n" b))
          (should (string-match-p "^\\*\\* Translation\nTo show the example: .* the form of the Buddha does not appear“ —\n" a))
          (should (string-match-p "^\\*\\* Translation\nso he says; in the same way, beings whose mental continuum …\n" b))
          ;; the user's notes: the first document
          (should (string-match-p "^\\* My Notes\nMine, on 630\\.$" a))
          (should-not (string-match-p "Mine, on 630" b))
          ;; „Worum es geht“ by its segments, said, and still marked as generated
          (let ((oa (bcat-sentence--overview a))
                (ob (bcat-sentence--overview b)))
            (should (string-prefix-p "/Für MSA IX.16, MSA IX.17 zusammen geschrieben" (car oa)))
            (should (string-prefix-p "/Für MSA IX.16, MSA IX.17 zusammen geschrieben" (car ob)))
            (should (string-match-p "^1\\. In 626–628 the example\\.\n\n" (car oa)))
            (should-not (string-match-p "634–635" (car oa)))
            (should (string-match-p "^- 630: the vessel without water\\.$" (car oa)))
            (should (string-match-p "^1\\. In 634–635 the close\\.$" (car ob)))
            (should-not (string-match-p "Beim Lesen beachten" (car ob)))
            (should (string-match-p "^\\*Wo wir sind:\\* Sthiramati on IX\\.16 and IX\\.17\\.$" (car ob)))
            (should (equal (cdr oa) (bcat-analysis-overview-hash (car oa))))
            (should (equal (cdr ob) (bcat-analysis-overview-hash (car ob)))))
          ;; the undivided document is kept
          (let ((kept (directory-files (expand-file-name "archiv" cfolder) t "\\`comm-IX\\.16-savbh .*\\.org\\'")))
            (should (= 1 (length kept)))
            (should (equal old (bcat-sentence-test--text-of (car kept)))))
          ;; and again: nothing to do
          (should-not (bcat-commentary-follow-sections "Section IX.16" csrc))
          (should (equal a (bcat-sentence-test--text-of doc))))))))

(ert-deftest bcat-commentary-division-keeps-an-overview-written-by-hand ()
  "Carsten 16.11. („Am Inhalt meiner Handtexte bitte nichts ändern“): a
„Worum es geht“ written or changed by hand is not divided — it stays in
the first document, word for word and without a mark; the other gets
none."
  (bcat-commentary-test--with-msa
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-sentence-test--fetch-n src 36))
    (let ((doc (expand-file-name "comm-IX.16-savbh.org" cfolder))
          (next (expand-file-name "comm-IX.17-savbh.org" cfolder)))
      (bcat-commentary-test--with-overview doc bcat-commentary-test--overview-16 t)
      (bcat-commentary-test--head-before csrc 263 "Section IX.17")
      (should (bcat-commentary-follow-sections "Section IX.16" csrc))
      (should (equal (cons bcat-commentary-test--overview-16 nil)
                     (bcat-sentence--overview (bcat-sentence-test--text-of doc))))
      (should-not (bcat-sentence--overview (bcat-sentence-test--text-of next)))
      (should (equal '((263 634 635)) (bcat-commentary--doc-division next))))))

(ert-deftest bcat-commentary-division-names-each-verse-its-document ()
  "6.12.2026, found after the division of Sthiramati on MSA IX.64/65:
the verse files name their commentary document in the header
\(#+CAT_COMMENTARY), and the jump from the verse (C-c u K) follows it.
The division brought the lines under ** Commentary along but left the
header: the files of IX.65 still named comm-IX.64-savbh.org, „Sthiramati
zu MSA IX.64, MSA IX.65“ — from IX.65 the jump led to the commentary on
IX.64.  The header goes along with the division, in both languages, in
a file analysed and in one that is only a rump (C-c u A)."
  (bcat-commentary-test--with-msa
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-sentence-test--fetch-n src 36))
    (bcat-sentence-test--create-n src 38)
    (bcat-sentence-test--create-n tsrc 66)
    (let* ((doc (expand-file-name "comm-IX.16-savbh.org" cfolder))
           (next (expand-file-name "comm-IX.17-savbh.org" cfolder))
           (header (lambda (file) (bcat-sentence--header-value file "CAT_COMMENTARY")))
           (target (lambda (file) (car (bcat-commentary--link-target (funcall header file) file))))
           (v16 (tibetan-sentence--filepath 36 folder src))
           (t16 (tibetan-sentence--filepath 64 tfolder tsrc))
           (v17 (tibetan-sentence--filepath 38 folder src))
           (t17 (tibetan-sentence--filepath 66 tfolder tsrc)))
      ;; before: one document, named for both verses
      (dolist (file (list v16 t16 v17 t17))
        (should (equal doc (funcall target file))))
      (bcat-commentary-test--head-before csrc 263 "Section IX.17")
      (should (bcat-commentary-follow-sections "Section IX.16" csrc))
      (dolist (file (list v16 t16))
        (should (equal "[[file:../../Sthiramati/analysis/comm-IX.16-savbh.org][Sthiramati zu MSA IX.16]]"
                       (funcall header file))))
      (dolist (file (list v17 t17))
        (should (equal "[[file:../../Sthiramati/analysis/comm-IX.17-savbh.org][Sthiramati zu MSA IX.17]]"
                       (funcall header file)))
        (should (equal next (funcall target file)))))))

(ert-deftest bcat-commentary-relayout-and-fetch-follow-the-sections ()
  "Both ways to the document take the step.  C-c u L on the document
divides it before it sets it anew.  C-c u G on a verse whose commentary
is `stale' or `missing' only because of the new head divides — it does
not ask whether to analyse the commentary again and sends no request
for it (the verse IX.17 itself, not yet analysed, is fetched)."
  (bcat-commentary-test--with-msa
    (bcat-commentary-test--bhasya-with-verse src)
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-sentence-test--fetch-n src 36))
    (let ((doc (expand-file-name "comm-IX.16-savbh.org" cfolder))
          (next (expand-file-name "comm-IX.17-savbh.org" cfolder))
          (asked '()))
      (bcat-commentary-test--head-before csrc 263 "Section IX.17")
      (cl-letf (((symbol-function 'y-or-n-p) (lambda (prompt) (push prompt asked) nil)))
        (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
          (bcat-sentence-test--fetch-n src 38)
          (should-not (cl-find-if (lambda (k) (string-prefix-p "bcat-commentary" k)) kinds))))
      (should-not asked)
      (should (file-exists-p next))
      (should-not (bcat-commentary-state "Section IX.16" csrc))
      (should-not (bcat-commentary-state "Section IX.17" csrc))
      ;; C-c u L: the same from the document
      (delete-file next)
      (with-temp-file doc (insert (bcat-sentence-test--text-of
                                   (car (directory-files (expand-file-name "archiv" cfolder) t "\\.org\\'")))))
      (should (eq 'stale (bcat-commentary-state "Section IX.16" csrc)))
      ;; … and every document the division wrote is set anew with it
      (let* ((set '())
             (spy (lambda (file) (push (file-name-nondirectory file) set))))
        (advice-add 'bcat-commentary-relayout-file :before spy)
        (unwind-protect (bcat-commentary-relayout-file doc)
          (advice-remove 'bcat-commentary-relayout-file spy))
        (should (equal '("comm-IX.16-savbh.org" "comm-IX.17-savbh.org") (sort set #'string<))))
      (should (file-exists-p next))
      (should-not (bcat-commentary-state "Section IX.16" csrc))
      (should-not (bcat-commentary-state "Section IX.17" csrc)))))

(ert-deftest bcat-commentary-export-info ()
  "The commentary's PDF goes beside the verse's: on the reMarkable in the
folder of the work the verses belong to, named after the document; on
disk into the handouts folder of the verses' source."
  (bcat-commentary-test--with-msa
    (let ((info (bcat-export-info (bcat-sentence-ensure-file 259 csrc))))
      (should (equal "Mahāyānasūtrālaṃkāra IX mit Bhāṣya" (plist-get info :work)))
      ;; 22.11.: named after the verses it covers, then the commentator —
      ;; it sorts beside its verse („MSA IX.16“, „MSA IX.16–17 Sthiramati“)
      (should (equal "MSA IX.16–17 Sthiramati" (plist-get info :label)))
      (should (equal "Sthiramati" (plist-get info :folder)))
      ;; Carsten 30.10.: „im MSA Handoutsordner hätte ich jetzt auch den
      ;; Kommentar erwartet“ — beside the verse's msa-IX.16.pdf.
      (should (equal (expand-file-name "Sanskrit/handouts/msa-IX.16-17-Sthiramati.pdf" dir)
                     (plist-get info :handout)))
      (should-not (plist-get info :sent-num))
      (should (string-match-p
               (regexp-quote "{\\small Sthiramati · \\textit{Mahāyānasūtrālaṃkāra IX mit Bhāṣya} · MSA IX.16, MSA IX.17}")
               (bcat-export-head-lines (plist-get info :folder) (plist-get info :work)
                                       (plist-get info :sent-num) (plist-get info :verse)))))))

(ert-deftest bcat-commentary-document-names ()
  "Carsten 22.11. (bhāṣya, Phywa pa and Sthiramati as files of their
own; on the reMarkable „Gleicher Ordner, Name mit Zusatz“): a
commentary document is named after the verses it covers, then the
commentator in short (#+CAT_SHORT of his source, else his name) —
„MSA XI.15 Bhāṣya“, „MSA XI.15–16 Phywa pa“ —, a Section that
introduces a group of verses with its title after that („MSA XI.15–20
Phywa pa Einleitung“).  Its PDF lies beside the verse's under the same
name (msa-…)."
  (bcat-commentary-test--with-phywa
    (should (equal "MSA IX.15–17 Phywa pa Einleitung" (bcat-commentary-label "Section IX.15–17 Einleitung" psrc)))
    (should (equal "MSA IX.15–16 Phywa pa" (bcat-commentary-label "Section IX.15–16 sgyu ma'i mtshan nyid" psrc)))
    (should (equal "MSA IX.17 Phywa pa" (bcat-commentary-label "Section IX.17 dpe dang sbyar ba" psrc)))
    (let ((info (bcat-export-info (bcat-commentary-create "Section IX.15–16 sgyu ma'i mtshan nyid" psrc))))
      (should (equal "MSA IX.15–16 Phywa pa" (plist-get info :label)))
      (should (equal (expand-file-name "Sanskrit/handouts/msa-IX.15-16-Phywa-pa.pdf" dir)
                     (plist-get info :handout)))
      (should (equal "MSA IX.15, MSA IX.16" (plist-get info :verse))))
    (should (equal (expand-file-name "Sanskrit/handouts/msa-IX.15-17-Phywa-pa-Einleitung.pdf" dir)
                   (plist-get (bcat-export-info (bcat-commentary-create "Section IX.15–17 Einleitung" psrc))
                              :handout))))
  (bcat-commentary-test--with-bhasya
    (should (equal "MSA IX.16 Bhāṣya" (bcat-commentary-label "Section IX.16" tsrc)))
    (should (equal (expand-file-name "Sanskrit/handouts/msa-IX.16-Bhasya.pdf" dir)
                   (plist-get (bcat-export-info (bcat-commentary-create "Section IX.16" tsrc)) :handout)))
    ;; a commentator without #+CAT_SHORT: his name
    (should (equal "MSA IX.15 Sthiramati" (bcat-commentary-label "Section IX.15" csrc)))))

(defmacro bcat-commentary-test--with-export-stubs (&rest body)
  "Run BODY with the LaTeX run and the upload replaced: EXPORTED the
\((NAME . TEXT) …) given to `bcat-export-pdf' (latest first), UPLOADED
the ((PDF-NAME . LABEL) …) sent (latest first)."
  (declare (indent 0))
  `(let ((exported '()) (uploaded '()))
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
         ,@body))))

(ert-deftest bcat-commentary-export-own-pdfs ()
  "Carsten 22.11.: „bhasya, Phya Pa und Sthiramati eigene Dateien, auch
untergliedert in Philologie und worum es geht“; on the reMarkable
„Gleicher Ordner, Name mit Zusatz“.  C-c u H in a commentary document
exports the document itself — no longer the dossier of its verse —, as
two PDFs: the reading PDF (parts Text and Philology, a sentence of the
text jumping to its analysis and back) under the document's name — and,
since Carsten's „4x worum es geht“ (22.11.), its section „Worum es
geht“ not as a PDF of its own but in the one condensed document of its
verse („MSA IX.16 condensed“, in the verse's folder).  Carsten: „Ein
Dokument je Vers“, named „condensed“."
  (bcat-commentary-test--with-msa
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-sentence-test--fetch-n src 36))
    (let ((doc (expand-file-name "comm-IX.16-savbh.org" cfolder)))
      (bcat-sentence-test--put-overview doc "* Working Translation")
      (bcat-commentary-test--with-export-stubs
        (bcat-export-file doc)
        (should (equal '(("msa-IX.16-17-Sthiramati.pdf" . "MSA IX.16–17 Sthiramati")
                         ("msa-IX.16-condensed.pdf" . "MSA IX.16 condensed"))
                       (reverse uploaded)))
        (should (= 2 (length exported)))
        (let ((reading (cdr (cl-find-if-not (lambda (e) (string-match-p "condensed" (car e))) exported)))
              (overview (cdr (cl-find-if (lambda (e) (string-match-p "condensed" (car e))) exported))))
          ;; the document, not the dossier of the verse
          (should-not (string-match-p "^\\* Reading$\\|Lesedossier" reading))
          (should (string-match-p "\\`#\\+TITLE: MSA IX\\.16–17 Sthiramati\n" reading))
          (should (string-match-p "^\\* Text\n:PROPERTIES:\n:CUSTOM_ID: text\n:END:\n\\*\\* Verse\n" reading))
          (should (string-match-p "^\\* Philology\n:PROPERTIES:\n:CUSTOM_ID: philology\n:END:\n" reading))
          (should-not (string-match-p "^\\* Worum es geht$" reading))
          ;; a sentence of the text and its analysis: there and back
          (should (string-match-p (regexp-quote "** Sentence 258\n:PROPERTIES:\n:CUSTOM_ID: text-258\n:END:\n[[#phil-258][Analyse ↓]]\n#+begin_verse\n")
                                  reading))
          (should (string-match-p (regexp-quote "** Sentence 258\n:PROPERTIES:\n:CUSTOM_ID: phil-258\n:END:\n[[#text-258][Text ↑]]\n")
                                  reading))
          (should (string-match-p "^\\*\\*\\* Segment 627$" reading))
          (should (string-match-p "^⟦627⟧ \\*Translation:\\* „Just as, when a vessel of water is broken,$" reading))
          ;; its „Worum es geht“: a part of the verse's condensed, without the mark's drawer
          (should (string-match-p "\\`#\\+TITLE: MSA IX\\.16 — condensed\n" overview))
          (should (string-match-p "^\\* Sthiramati (IX\\.16–17)\n:PROPERTIES:\n:CUSTOM_ID: condensed-1\n:END:\n" overview))
          (should-not (string-match-p "GENERATED_HASH\\|^\\* Text$\\|^\\* Philology$" overview)))
        ;; beside the verse's PDFs
        (should (file-exists-p (expand-file-name "Sanskrit/handouts/msa-IX.16-17-Sthiramati.pdf" dir)))
        (should (file-exists-p (expand-file-name "Sanskrit/handouts/msa-IX.16-condensed.pdf" dir)))
        (should-not (file-exists-p (expand-file-name "Sanskrit/handouts/msa-IX.16-17-Sthiramati-worum-es-geht.pdf" dir)))
        (should-not (directory-files cfolder nil "\\.pdf\\'\\|\\`pdfview-"))))))

(ert-deftest bcat-commentary-condensed-one-per-verse ()
  "Carsten 22.11., with four „Worum es geht“ in the folder „MSA XI.15“
\(verse, bhāṣya, Phywa pa's pair, his introduction): „Ein Dokument je
Vers“, named „condensed“ (his word).  The section „Worum es geht“ of
the verse and of every commentary document that covers it stand in ONE
PDF „<Vers> condensed“ in the verse's folder, each a part of its own:
„Vers“, then the documents by their commentator (with the verses they
cover when more than this one).  The documents named „… Worum es geht“
that C-c u H put there before go into the archive of the folder they
lie in, in the same session, and the device index forgets them.  In one
run the condensed of a verse is set once, however many of its files
are exported."
  (let ((bcat-export-semester-regexp "\\`bcat-msa-"))
    (bcat-commentary-test--with-bhasya
      (bcat-commentary-test--with-file-stubs #'bcat-commentary-test--bhasya-answer
        (bcat-sentence-test--fetch-n src 36))
      (let* ((verse (tibetan-sentence--filepath 36 folder src))
             (bhasya (expand-file-name "comm-IX.16-mdo.org" tfolder))
             (sthiramati (expand-file-name "comm-IX.16-savbh.org" cfolder))
             (base (concat (file-name-nondirectory (directory-file-name dir)) "/Sanskrit"))
             (here (concat base "/MSA IX.16"))
             (index (expand-file-name "Sanskrit/handouts/.bcat-remarkable.eld" dir))
             (exported '()) (calls '()))
        (bcat-sentence-test--put-overview verse "* Text" "*Erklärt wird:* der Vers.")
        (bcat-sentence-test--put-overview bhasya "* Working Translation" "*Erklärt wird:* das Bhāṣya.")
        (bcat-sentence-test--put-overview sthiramati "* Working Translation" "*Erklärt wird:* Sthiramati.")
        (make-directory (file-name-directory index) t)
        (with-temp-file index
          (insert (format "((\"msa-IX.16-17-Sthiramati-worum-es-geht.pdf\" \"c\" \"2026-11-22 1305\") (\"msa-IX.16-Bhasya-worum-es-geht.pdf\" \"b\" \"2026-11-22 1304\" %S) (\"msa-IX.16-worum-es-geht.pdf\" \"a\" \"2026-11-22 1304\"))\n"
                          here)))
        (cl-letf (((symbol-function 'bcat-export-pdf)
                   (lambda (f &rest _)
                     (push (cons (file-name-nondirectory f)
                                 (with-temp-buffer (insert-file-contents f) (buffer-string)))
                           exported)
                     (let ((pdf (concat (file-name-sans-extension f) ".pdf")))
                       (with-temp-file pdf (insert "PDF")) pdf)))
                  ((symbol-function 'tibetan-discussion-paper--upload)
                   (lambda (pdf _title label &optional done folder stamp from)
                     (push (list (file-name-nondirectory pdf) label folder stamp from) calls)
                     (when done (funcall done t label)) t)))
          (let ((bcat-export-upload t))
            (bcat-export-file verse)
            (let ((condensed (assoc "msa-IX.16-condensed.pdf" calls))
                  (text (cdr (cl-find-if (lambda (e) (string-match-p "condensed" (car e))) exported))))
              ;; one document, in the verse's folder, the earlier ones out of the way
              (should (equal (list "msa-IX.16-condensed.pdf" "MSA IX.16 condensed" here nil
                                   (list (list base "MSA IX.16 Worum es geht" "2026-11-22 1304")
                                         (list here "MSA IX.16 Bhāṣya Worum es geht" "2026-11-22 1304")
                                         (list base "MSA IX.16–17 Sthiramati Worum es geht" "2026-11-22 1305")))
                             condensed))
              (should-not (cl-find-if (lambda (c) (string-match-p "worum-es-geht" (car c))) calls))
              ;; its parts
              (should (string-match-p "\\`#\\+TITLE: MSA IX\\.16 — condensed\n" text))
              (should (equal '("Vers" "Bhāṣya" "Sthiramati (IX.16–17)")
                             (let ((pos 0) (out '()))
                               (while (string-match "^\\* \\(.+\\)$" text pos)
                                 (push (match-string 1 text) out)
                                 (setq pos (match-end 0)))
                               (nreverse out))))
              (should (string-match-p "^\\* Bhāṣya\n:PROPERTIES:\n:CUSTOM_ID: condensed-1\n:END:\n\\*Erklärt wird:\\* das Bhāṣya\\.$" text))
              (should-not (string-match-p "GENERATED_HASH" text)))
            ;; the index: the condensed with its folder, the earlier ones gone
            (let ((entries (with-temp-buffer (insert-file-contents index) (read (current-buffer)))))
              (should (equal here (nth 3 (assoc "msa-IX.16-condensed.pdf" entries))))
              (should-not (cl-find-if (lambda (e) (string-match-p "worum-es-geht" (car e))) entries)))
            ;; C-c u H in a document: its reading PDF; the condensed of its
            ;; verse is on the device as it is — not set again
            (setq exported '() calls '())
            (bcat-export-file sthiramati)
            (should (equal '("msa-IX.16-17-Sthiramati.pdf") (mapcar #'car calls)))
            (should-not (cl-find-if (lambda (e) (string-match-p "condensed" (car e))) exported))
            ;; one run, everything asked for: the condensed once
            (setq exported '() calls '())
            (let ((bcat-export--condensed-done '())
                  (bcat-export-force-upload t))
              (bcat-export-file verse)
              (bcat-export-file bhasya)
              (bcat-export-file sthiramati))
            (should (= 1 (cl-count-if (lambda (e) (string-match-p "condensed" (car e))) exported)))))))))

(ert-deftest bcat-commentary-export-notes-and-old-layout ()
  "The PDF of a commentary document: its notes (Working Translation, My
Notes) as a part of their own when there are any; a document still in
the old order gives the same PDF as after C-c u L — and stays as it
is."
  (bcat-commentary-test--with-msa
    (make-directory cfolder t)
    (let ((doc (expand-file-name "comm-IX.16-savbh.org" cfolder)))
      (with-temp-file doc (insert bcat-commentary-test--old-document))
      (let* ((old (bcat-export-views doc))
             (view (plist-get old :view)))
        (should (string-match-p "^\\* Text\n:PROPERTIES:\n:CUSTOM_ID: text\n:END:\n" view))
        (should (string-match-p "^\\* Philology\n:PROPERTIES:\n:CUSTOM_ID: philology\n:END:\n" view))
        (should (string-match-p (regexp-quote "* Notes\n:PROPERTIES:\n:CUSTOM_ID: notes\n:END:\n** Working Translation\nMeine Fassung.\n\n** My Notes\nNotiz.\n")
                                view))
        (should-not (string-match-p "^\\* Footnotes" view))
        (should (string-match-p "^\\*Erklärt wird:\\* der Vergleich\\.$" (plist-get old :overview)))
        ;; the file was not written
        (should (equal bcat-commentary-test--old-document (bcat-sentence-test--text-of doc)))
        ;; … and after C-c u L the same
        (bcat-relayout-file doc)
        (should (equal old (bcat-export-views doc)))))
    ;; without notes and without „Worum es geht“: neither part
    (let* ((doc (bcat-commentary-create "Section IX.15" csrc))
           (views (bcat-export-views doc)))
      (should (plist-get views :view))
      (should-not (string-match-p "^\\* Notes$" (plist-get views :view)))
      (should-not (plist-get views :overview)))))

(ert-deftest bcat-commentary-landing-exports-document-and-verse ()
  "C-c u G ends with C-c u H for all that came: when a commentary
document lands, the document itself is exported (its own PDFs) and the
dossier of the verse that waited for it — each once."
  (bcat-commentary-test--with-msa
    (let ((exports '())
          (doc (expand-file-name "comm-IX.16-savbh.org" cfolder))
          (verse (tibetan-sentence--filepath 36 folder src)))
      (cl-letf (((symbol-function 'bcat-export-file) (lambda (f) (push (expand-file-name f) exports) nil))
                ((symbol-function 'tibetan-discussion-paper--temp-source-p) #'ignore))
        (let ((bcat-export-auto t))
          (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
            (add-hook 'bcat-sentence-after-fetch-functions #'bcat-export-after-fetch)
            (bcat-sentence-test--fetch-n src 36))))
      (should (equal (sort (list doc verse) #'string<) (sort exports #'string<))))))

(ert-deftest bcat-commentary-export-from-the-verse ()
  "C-c u H on a verse in the source puts all of the verse on the
reMarkable: its dossier — and, since the commentaries are files of
their own (22.11.), the commentary documents that cover it, as far as
the device does not have them as they are.  A document that is there
unchanged is not set again (C-u C-c u H sets and sends everything)."
  (bcat-commentary-test--with-msa
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-sentence-test--fetch-n src 36))
    (let ((press (lambda (&optional force)
                   (with-current-buffer (find-file-noselect src)
                     (unwind-protect
                         (progn
                           (goto-char (point-min))
                           (re-search-forward "^\\*\\*\\* Sentence 36")
                           (let ((current-prefix-arg force))
                             (bcat-export)))
                       (kill-buffer))))))
      (bcat-commentary-test--with-export-stubs
        (funcall press)
        (should (equal '(("msa-IX.16.pdf" . "MSA IX.16")
                         ("msa-IX.16-17-Sthiramati.pdf" . "MSA IX.16–17 Sthiramati"))
                       (reverse uploaded)))
        (should (equal '("pdfview-sent-036-msa.org" "pdfview-comm-IX.16-savbh.org")
                       (reverse (mapcar #'car exported)))))
      ;; again: the document is on the device as it is — not set, not sent
      (bcat-commentary-test--with-export-stubs
        (funcall press)
        (should-not uploaded)
        (should (equal '("pdfview-sent-036-msa.org") (mapcar #'car exported))))
      ;; a correction in the document's philology: it goes again — the
      ;; dossier, whose reading page shows the commentary's text and
      ;; translation only, is on the device as it is
      (let* ((doc (expand-file-name "comm-IX.16-savbh.org" cfolder))
             (text (bcat-sentence-test--text-of doc)))
        (should (string-match-p "^\\*Grammar:\\* /dpe bstan pa'i phyir/ introduces the lemma\\.$" text))
        (with-temp-file doc
          (insert (replace-regexp-in-string "introduces the lemma\\.$"
                                            "introduces the lemma (final clause)."
                                            text t t))))
      (bcat-commentary-test--with-export-stubs
        (funcall press)
        (should (equal '(("msa-IX.16-17-Sthiramati.pdf" . "MSA IX.16–17 Sthiramati")) uploaded)))
      ;; C-u: everything
      (bcat-commentary-test--with-export-stubs
        (funcall press '(4))
        (should (equal '("msa-IX.16.pdf" "msa-IX.16-17-Sthiramati.pdf") (reverse (mapcar #'car uploaded))))))))

(ert-deftest bcat-commentary-device-folder-per-verse ()
  "Carsten 22.11., with 32 documents for six verses in one folder: „Und
jetzt wären wahrscheinlich doch Unterordner je Vers auf dem Remarkable
besser.“  A verse that has documents of their own for its bhāṣya or
commentators gets a folder of its own below that of its source, named
as the verse; its dossier, „Worum es geht“ and the commentary documents
go there.  A document that covers several verses (Phywa pa's pair, his
introduction to a group) lies in the folder of the FIRST verse it
covers — no copies: notes on the device would be divided.  A source
without commentaries stays flat."
  (let ((bcat-export-semester-regexp "\\`bcat-msa-"))
    (bcat-commentary-test--with-phywa
      (let ((base (concat (file-name-nondirectory (directory-file-name dir)) "/Sanskrit"))
            (folder-of (lambda (file) (plist-get (bcat-export-info file) :device-folder))))
        ;; the verses
        (should (equal (concat base "/MSA IX.15") (funcall folder-of (bcat-sentence-ensure-file 34 src))))
        (should (equal (concat base "/MSA IX.16") (funcall folder-of (bcat-sentence-ensure-file 36 src))))
        ;; the flat folder of the source: where an earlier version may lie
        (should (equal base (plist-get (bcat-export-info (bcat-sentence-ensure-file 36 src)) :device-flat)))
        ;; Phywa pa: the pair and the introduction with the first verse
        (should (equal (concat base "/MSA IX.15")
                       (funcall folder-of (bcat-commentary-create "Section IX.15–16 sgyu ma'i mtshan nyid" psrc))))
        (should (equal (concat base "/MSA IX.15")
                       (funcall folder-of (bcat-commentary-create "Section IX.15–17 Einleitung" psrc))))
        (should (equal (concat base "/MSA IX.17")
                       (funcall folder-of (bcat-commentary-create "Section IX.17 dpe dang sbyar ba" psrc))))
        (should (equal base (plist-get (bcat-export-info (bcat-commentary-create "Section IX.17 dpe dang sbyar ba" psrc))
                                       :device-flat))))))
  ;; no commentaries: as before
  (let ((bcat-export-semester-regexp "\\`bcat-"))
    (bcat-sentence-test--with-source
      (bcat-sentence-test--create src)
      (let ((info (bcat-export-info (tibetan-sentence--filepath 9 folder src))))
        (should (plist-get info :device-folder))
        (should (equal (plist-get info :device-folder) (plist-get info :device-flat)))))))

(ert-deftest bcat-commentary-upload-into-the-verse-folder ()
  "The upload of a verse with commentaries goes into the verse's folder
\(22.11.) — and what C-c u H put on the device before, flat in the
folder of the source, is moved out of the way: the upload is told that
folder (FROM), and the device index remembers where each PDF lies
since.  A PDF put into the verse's folder before needs no FROM."
  (let ((bcat-export-semester-regexp "\\`bcat-msa-"))
    (bcat-commentary-test--with-msa
      (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
        (bcat-sentence-test--fetch-n src 36))
      (let* ((file (tibetan-sentence--filepath 36 folder src))
             (base (concat (file-name-nondirectory (directory-file-name dir)) "/Sanskrit"))
             (index (expand-file-name "Sanskrit/handouts/.bcat-remarkable.eld" dir))
             (calls '()))
        (cl-letf (((symbol-function 'bcat-export-pdf)
                   (lambda (f &rest _)
                     (let ((pdf (concat (file-name-sans-extension f) ".pdf")))
                       (with-temp-file pdf (insert "PDF")) pdf)))
                  ((symbol-function 'tibetan-discussion-paper--upload)
                   (lambda (pdf _title label &optional done folder stamp from)
                     (push (list (file-name-nondirectory pdf) label folder stamp from) calls)
                     (when done (funcall done t label)) t)))
          (let ((bcat-export-upload t))
            ;; as C-c u H left it until 22.11.: on the device, flat
            (make-directory (file-name-directory index) t)
            (with-temp-file index
              (insert "((\"msa-IX.16.pdf\" \"0123\" \"2026-11-14 0910\"))\n"))
            (bcat-export-file file)
            (should (equal (list (list "msa-IX.16.pdf" "MSA IX.16" (concat base "/MSA IX.16") "2026-11-14 0910"
                                       (list (list base "MSA IX.16" "2026-11-14 0910"))))
                           calls))
            ;; the index knows the folder now
            (should (equal (concat base "/MSA IX.16")
                           (nth 3 (bcat-export--device-entry (expand-file-name "Sanskrit/handouts/msa-IX.16.pdf" dir)))))
            ;; again, everything asked for: from its own folder, no FROM
            (setq calls '())
            (let ((bcat-export-force-upload t))
              (bcat-export-file file))
            (should (equal (concat base "/MSA IX.16") (nth 2 (car calls))))
            (should-not (nth 4 (car calls)))))))))

(ert-deftest bcat-commentary-verse-export-names ()
  "The verse's PDF: „MSA IX.16“ on the reMarkable, msa-IX.16.pdf in the
handouts of the Sanskrit source (Carsten 30.10.: „...IX.60.pdf“)."
  (bcat-commentary-test--with-msa
    (let ((info (bcat-export-info (bcat-sentence-ensure-file 36 src))))
      (should (equal "MSA IX.16" (plist-get info :label)))
      (should (equal (expand-file-name "Sanskrit/handouts/msa-IX.16.pdf" dir)
                     (plist-get info :handout))))))

(ert-deftest bcat-commentary-document-commands ()
  "C-c u G and C-c u H in the commentary document itself: it counts as
a sentence file of the template `commentary', and its scope is the
commentary source with the document's sentences — C-c u G goes on to
the verses it covers (`bcat-sentence-fetch')."
  (bcat-commentary-test--with-msa
    (let ((doc (bcat-sentence-ensure-file 259 csrc)))
      (should (equal "commentary" (bcat-sentence-file-p doc)))
      (with-current-buffer (find-file-noselect doc)
        (unwind-protect
            (let ((scope (tibetan-cascade--scope-at-point)))
              (should (file-equal-p csrc (plist-get scope :source)))
              (should (equal '(258 259 260 261 262 263) (plist-get scope :sent-nums)))
              (should (equal "Sthiramati zu MSA IX.16, MSA IX.17" (plist-get scope :label))))
          (kill-buffer))))))

(defun bcat-commentary-test--jump-from (file heading)
  "Run C-c u K in FILE with point on the line matching HEADING (nil: the
top); return (FILE . LINE) where it lands."
  (with-current-buffer (find-file-noselect file)
    (goto-char (point-min))
    (when heading (re-search-forward heading))
    (save-window-excursion
      (bcat-commentary-jump)
      (cons (buffer-file-name)
            (buffer-substring-no-properties (line-beginning-position) (line-end-position))))))

(ert-deftest bcat-commentary-jump ()
  "C-c u K, Carsten 30.10.: „Links in den Versen und Kommentaren zu den
entsprechenden Stellen“ — the counterpart of C-c u J between the verse
and its commentary.  From a verse segment to the first commentary
segment that quotes it (its *Lemma:* line names it, Sanskrit or
Tibetan); from a commentary segment with a lemma to the Tibetan pāda it
quotes; elsewhere in the commentary to the first verse; in a source to
the other source (verse ↔ the commentary's Section)."
  (bcat-commentary-test--with-msa
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-sentence-test--fetch-n src 36))
    (let ((doc (expand-file-name "comm-IX.16-savbh.org" cfolder))
          (skt (tibetan-sentence--filepath 36 folder src))
          (tib (bcat-sentence-partner-file 36 src)))
      (unwind-protect
          (progn
            (should (equal (cons doc "*** Segment 627")
                           (bcat-commentary-test--jump-from skt "^\\*\\* Segment 92")))
            (should (equal (cons doc "*** Segment 628")
                           (bcat-commentary-test--jump-from tib "^\\*\\* Segment 140")))
            (should (equal (cons tib "** Segment 142 · Skt. 93")
                           (bcat-commentary-test--jump-from doc "^\\*\\*\\* Segment 633")))
            (should (equal (car (bcat-commentary-test--jump-from doc nil)) skt))
            (should (equal (cons csrc "** Section IX.16")
                           (bcat-commentary-test--jump-from src "^\\*\\*\\*\\* Segment 93")))
            (should (equal (cons csrc "** Section IX.16")
                           (bcat-commentary-test--jump-from tsrc "^\\*\\*\\* Sentence 64")))
            (should (equal (cons src "*** Sentence 36")
                           (bcat-commentary-test--jump-from csrc "^\\*\\*\\* Sentence 259"))))
        (dolist (f (list doc skt tib src tsrc csrc))
          (let ((b (get-file-buffer f))) (when b (kill-buffer b))))))))

(provide 'bcat-commentary-test)
;;; bcat-commentary-test.el ends here
