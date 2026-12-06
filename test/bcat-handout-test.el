;;; bcat-handout-test.el --- Tests for the reading handout in two parts  -*- lexical-binding: t; -*-

;;; Commentary:
;; Carsten 3.12.2026 (through the MSA session, test case MSA IX.65): the
;; reading handout anew, the same for every template —
;;   Part 1 „Reading“, per unit verse → bhāṣya → commentary: the
;;     Sanskrit (Devanāgarī over IAST) with ONLY the translation of the
;;     Sanskrit, the Tibetan (Uchen over Wylie) with ONLY the translation
;;     of the Tibetan — a witness that is missing leaves no placeholder
;;     —, and only then, as an item of its own, the proposed
;;     translation, the reference translations and „Translations
;;     compared“;
;;   Part 2 „Philological analysis“, again per unit: the segments as
;;     before, the reference snippets of a segment at the segment;
;;   the language of the handout governs every fixed label (an English
;;     handout had „Satz 136“, „Analyse ↓“).
;; Behind `bcat-handout-layout' (default: the PDFs as before).  Temp dirs
;; only; no network; no AI call.

;;; Code:

(require 'ert)
(require 'cl-lib)

(let ((root (expand-file-name ".." (file-name-directory
                                    (or load-file-name buffer-file-name)))))
  (dolist (d '("persist" "core" "analysis" "philology" "data" "config" "doc-prep" "test"))
    (add-to-list 'load-path (expand-file-name d root))))

(require 'org)
(require 'bcat-handout)
(require 'bcat-dossier-test)

(defun bcat-handout-test--between (text from to)
  "TEXT from the first match of FROM up to the next match of TO (or its
end); nil without FROM."
  (when (string-match from text)
    (let ((beg (match-beginning 0)))
      (substring text beg (or (string-match to text (match-end 0)) (length text))))))

(defun bcat-handout-test--headings (text level)
  "The headings of LEVEL in TEXT, in order."
  (let ((out '()) (start 0)
        (re (format "^%s \\(.+\\)$" (regexp-quote (make-string level ?*)))))
    (while (string-match re text start)
      (push (match-string 1 text) out)
      (setq start (match-end 0)))
    (nreverse out)))

(defun bcat-handout-test--targets-resolve (text)
  "Non-nil when every jump of TEXT has its target: [[#ID] a :CUSTOM_ID:,
[[skt-N] / [[tib-N] / [[…point-N] a <<target>>."
  (let ((start 0) (ok t))
    (while (string-match "\\[\\[\\(#?\\)\\([^]:\n]+\\)\\]\\[" text start)
      (setq start (match-end 0))
      (let ((id (match-string 2 text)))
        (unless (if (equal (match-string 1 text) "#")
                    (string-match-p (concat "^:CUSTOM_ID: " (regexp-quote id) "$") text)
                  (string-match-p (regexp-quote (format "<<%s>>" id)) text))
          (setq ok nil))))
    ok))

(defconst bcat-handout-test--german
  '("Satz [0-9]" "Analyse" "Prüfen" "Meine Notizen" "noch nicht" "^\\*+ [0-9]* ?Vers\\b[^e]" "Lesedossier")
  "Fixed German strings an English handout had (msa-IX.64.pdf, 3.12.).")

;; ----------------------------------------------------------------------------
;; The words of the handout
;; ----------------------------------------------------------------------------

(ert-deftest bcat-handout-labels-in-both-languages ()
  "Every fixed label of the handout comes from one table, in English and
in German — the same keys in both, none empty."
  (let ((en (mapcar #'car (cdr (assoc "en" bcat-handout--labels))))
        (de (mapcar #'car (cdr (assoc "de" bcat-handout--labels)))))
    (should en)
    (should (equal (sort (copy-sequence en) #'string<) (sort (copy-sequence de) #'string<)))
    (dolist (key en)
      (should (bcat-dossier--filled (bcat-handout-label key "en")))
      (should (bcat-dossier--filled (bcat-handout-label key "de")))))
  (should (equal "Reading" (bcat-handout-label 'reading "en")))
  (should (equal "Philologische Detailanalyse" (bcat-handout-label 'analysis "de")))
  (should (equal "Translation of the Sanskrit" (bcat-handout-label 'translation-sanskrit "en")))
  (should (equal "Übersetzung des Tibetischen" (bcat-handout-label 'translation-tibetan "de")))
  ;; a language without words of its own: English
  (should (equal "Reading" (bcat-handout-label 'reading "fr"))))

(ert-deftest bcat-handout-head-line-in-the-language ()
  "The running head said „Satz 136“ in an English handout: the word for
the sentence is the caller's; without one as before."
  (should (string-match-p "· Sentence 136 ·" (bcat-export-head-lines "Sanskrit-9" "MSA" 136 "MSA IX.64" "Sentence")))
  (should (string-match-p "· Satz 136 ·" (bcat-export-head-lines "Sanskrit-9" "MSA" 136 "MSA IX.64"))))

(ert-deftest bcat-handout-padapatha-check-in-the-language ()
  "„Prüfen: Padapāṭha weicht vom Text ab“ stood in an English handout:
the finding in the language asked for; without one as before (the
sentence file keeps its German line)."
  (let ((samhita "buddhanirmāṇakāyo 'yaṃ mahāmāyo vimocane")
        (padapatha "buddha-nirmāṇa-kāyaḥ ayam mahā-māyaḥ mahā-upāyaḥ vimocane"))
    (should (string-match-p "\\`Padapāṭha weicht vom Text ab — nur im Padapāṭha: "
                            (bcat-analysis-padapatha-check samhita padapatha)))
    (should (string-match-p "\\`The padapāṭha differs from the text — only in the padapāṭha: "
                            (bcat-analysis-padapatha-check samhita padapatha "en")))
    (should (string-match-p "\\`Padapāṭha weicht vom Text ab"
                            (bcat-analysis-padapatha-check samhita padapatha "de")))))

(ert-deftest bcat-handout-work-title-in-the-language ()
  "The work in the running head: #+CAT_TITLE_<LANG> of the source when
it has one („… IX (bodhi) with Bhāṣya“ for „… mit Bhāṣya“), else its
#+TITLE up to „ — “."
  (let* ((dir (make-temp-file "bcat-handout-" t))
         (src (expand-file-name "msa-cat.org" dir)))
    (unwind-protect
        (progn
          (with-temp-file src
            (insert "#+TITLE: Mahāyānasūtrālaṃkāra IX (bodhi) mit Bhāṣya — CAT-Quelle (Sanskrit)\n"
                    "#+CAT_TITLE_EN: Mahāyānasūtrālaṃkāra IX (bodhi) with Bhāṣya\n\n* Text\n"))
          (should (equal "Mahāyānasūtrālaṃkāra IX (bodhi) with Bhāṣya" (bcat-handout-work-title src "en")))
          (should (equal "Mahāyānasūtrālaṃkāra IX (bodhi) mit Bhāṣya" (bcat-handout-work-title src "de"))))
      (delete-directory dir t))))

;; ----------------------------------------------------------------------------
;; The references: apart from the own translation, a machine's last
;; ----------------------------------------------------------------------------

(defconst bcat-handout-test--comparison
  (concat "*Translation:* By the constant showings of craft.\n\n"
          "*Thurman 2004:* Through its constant manifestation of art.\n\n"
          "*Lévi 1911:* Le corps Métamorphique des Bouddhas.\n\n"
          "Ce corps Métamorphique a de grands moyens.\n\n"
          "*** Discussion points\n"
          "**** <<point-1>>1. /mahāmāyo/ (⟦306⟧)\n"
          "- T :: „is the great art“\n\n"
          "*Not at issue:* Lévi keeps the plural.\n\n"
          "*** Ambiguities\n- /vimocane/ (⟦306⟧): locative of purpose\n\n"
          "*** Second opinion (Fable 5.2, blind)\n- /vimocane/ (⟦306⟧): as the analysis.\n\n"
          "*** DharmaMitra (machine translation, for completeness)\n"
          "*DharmaMitra:* Through continually revealing the crafts.\n\n64\n")
  "What stands under „** Translations compared“ of an analysed sentence
— the machine translated the verse number too (MSA IX.64).")

(ert-deftest bcat-handout-comparison-parted ()
  "Part 1 reads the translations apart from one another: the reference
translations without the own translation (it stands at its language),
a machine's last; „Translations compared“ is the points for the
discussion; the ambiguities and the second opinion are philology."
  (let ((parts (bcat-handout-comparison bcat-handout-test--comparison "en")))
    (should (equal (concat "*Thurman 2004:* Through its constant manifestation of art.\n\n"
                           "*Lévi 1911:* Le corps Métamorphique des Bouddhas.\n\n"
                           "Ce corps Métamorphique a de grands moyens.\n\n"
                           "*DharmaMitra:* Through continually revealing the crafts.")
                   (plist-get parts :references)))
    (should (string-match-p "\\`\\*\\*\\*\\*\\* <<point-1>>1\\. /mahāmāyo/" (plist-get parts :compared)))
    (should (string-match-p "^\\*Not at issue:\\* Lévi keeps the plural\\.$" (plist-get parts :compared)))
    (should-not (string-match-p "Discussion points\\|Ambiguities\\|Second opinion" (plist-get parts :compared)))
    (should (string-match-p "\\`\\*Ambiguities:\\*\n- /vimocane/" (plist-get parts :philology)))
    ;; 3.12.: „Second opinion“, neutral — the file's heading names the
    ;; model and that it answered blind, the handout does not
    (should (string-match-p "^\\*Second opinion:\\* as the analysis\\'" (plist-get parts :philology)))
    (should-not (string-match-p "Fable\\|blind" (plist-get parts :philology)))
    ;; the references as the file has them, each with its paragraphs; a
    ;; verse number the machine translated along is no paragraph of its
    ;; translation (3.12., IX.64: a lone „64“)
    (should (equal '(("Thurman 2004" . "Through its constant manifestation of art.")
                     ("Lévi 1911" . "Le corps Métamorphique des Bouddhas.\n\nCe corps Métamorphique a de grands moyens."))
                   (plist-get parts :stored)))
    (should (equal "*DharmaMitra:* Through continually revealing the crafts." (plist-get parts :machine))))
  ;; the titles of the philology in the language of the handout
  (let ((parts (bcat-handout-comparison bcat-handout-test--comparison "de")))
    (should (string-match-p "\\`\\*Mehrdeutigkeiten:\\*\n- /vimocane/" (plist-get parts :philology)))
    (should (string-match-p "^\\*Zweite Meinung:\\* wie die Analyse\\'" (plist-get parts :philology))))
  ;; nothing to compare: nothing
  (let ((parts (bcat-handout-comparison "*Translation:* t" "en")))
    (should-not (plist-get parts :references))
    (should-not (plist-get parts :compared))
    (should-not (plist-get parts :philology))))

(ert-deftest bcat-handout-second-opinion-brief-where-it-agrees ()
  "Carsten 6.12.2026 („2. ja“), handout of MSA IX.65: at all four
ambiguities the blind second opinion chose what the analysis had chosen,
and the PDF printed each with „— as the analysis“ and some five lines of
its own reasons.  Where the second opinion agrees, the handout says so
in a line: all places agreeing, „Second opinion: as the analysis“; where
some depart, those in full and the agreeing ones in a line each.  In the
words of the handout's language, whatever the file's.  The file keeps
every word."
  (let* ((with (lambda (&rest lines)
                 (concat "*Translation:* t\n\n*Thurman 2004:* r\n\n"
                         "*** Ambiguities\n- /yaḥ/ (⟦310⟧): relative pronoun (chosen) or demonstrative\n\n"
                         "*** Second opinion (Fable 5.2, blind)\n" (string-join lines "\n") "\n")))
         (philology (lambda (lang &rest lines)
                      (plist-get (bcat-handout-comparison (apply with lines) lang) :philology)))
         (same-1 "- /yaḥ/ (⟦310⟧): relative pronoun ‘who’ — as the analysis. The correlative /sa/ follows in pāda c.")
         (same-2 "- /dvayoḥ/ (⟦313⟧): genitive dual ‘of the two’ — as the analysis. The bhāṣya glosses it: so.")
         (other "- /sāśrayaḥ/ (⟦310⟧): bahuvrīhi ‘with its basis’ — differs from the analysis. It qualifies /svaparārthaḥ/.")
         (open "- /tad/ (⟦313⟧): open. Both readings stand."))
    ;; all agree: one line
    (should (equal (concat "*Ambiguities:*\n- /yaḥ/ (⟦310⟧): relative pronoun (chosen) or demonstrative\n\n"
                           "*Second opinion:* as the analysis")
                   (funcall philology "en" same-1 same-2)))
    (should (string-suffix-p "\n\n*Zweite Meinung:* wie die Analyse" (funcall philology "de" same-1 same-2)))
    ;; … also in a file written in German
    (should (string-suffix-p "\n\n*Second opinion:* as the analysis"
                             (funcall philology "en" "- /yaḥ/ (⟦310⟧): Relativpronomen ‘der’ — wie die Analyse. Das Korrelativ folgt.")))
    ;; some depart: those in full, the agreeing ones in a line each
    (should (string-suffix-p (concat "\n\n*Second opinion:*\n"
                                     "- /yaḥ/ (⟦310⟧): as the analysis\n"
                                     other "\n"
                                     "- /dvayoḥ/ (⟦313⟧): as the analysis\n"
                                     open)
                             (funcall philology "en" same-1 other same-2 open)))
    ;; nothing agrees, or no answer: as the file has it
    (should (string-suffix-p (concat "\n\n*Second opinion:*\n" other) (funcall philology "en" other)))
    (should (string-suffix-p "\n\n*Second opinion:*\nno answer" (funcall philology "en" "no answer")))))

(ert-deftest bcat-handout-segment-snippets ()
  "The reference snippets of a segment stand at the segment: its lines
under „Translations per segment“ without the own translation — that is
the → line right above."
  (should (equal "*Thurman 2004:* Just as the reflection of the moon \\\\\n*DharmaMitra:* Inexpressible"
                 (bcat-handout-snippets
                  (concat "⟦92⟧ *Translation:* Just as the image of the moon \\\\\n"
                          "*Thurman 2004:* Just as the reflection of the moon \\\\\n"
                          "*DharmaMitra:* Inexpressible"))))
  (should-not (bcat-handout-snippets "⟦93⟧ *Translation:* so the image of the Buddha"))
  (should-not (bcat-handout-snippets nil)))

(ert-deftest bcat-handout-reference-parts ()
  "3.12. (format agreed with the MSA session): a block of a reference
file may mark its paragraphs „Verse:“ and „Bhāṣya:“ — a mark opens its
part, the paragraphs after it belong to it; what stands before the
first mark, and a block without marks, is the verse.  A block may have
two bhāṣya parts (the uddeśa before the verse, the commentary after
it): joined in their order.  The marks are not part of the text."
  (should (equal '("[T] 64. Through art." . "[T] The emanation body.")
                 (bcat-handout-reference-parts
                  "Verse: [T] 64. Through art.\n\nBhāṣya: [T] The emanation body.")))
  (should (equal '("[L] 64. Le corps." . "[L] Uddeśa.\n\nCe corps.\n\nLévi’s notes: n.")
                 (bcat-handout-reference-parts
                  "Bhāṣya: [L] Uddeśa.\n\nVerse: [L] 64. Le corps.\n\nBhāṣya: Ce corps.\n\nLévi’s notes: n.")))
  (should (equal '("As it always displays creativity,\nGreat enlightenment. [x.64]")
                 (bcat-handout-reference-parts "As it always displays creativity,\nGreat enlightenment. [x.64]")))
  (should (equal '("Before.\n\nThe verse." . "Its commentary.")
                 (bcat-handout-reference-parts "Before.\n\nVerse: The verse.\n\nBhasya: Its commentary.")))
  ;; a bhāṣya alone: no verse part
  (should (equal '(nil . "Only the commentary.") (bcat-handout-reference-parts "Bhāṣya: Only the commentary.")))
  ;; „Verse“ inside a paragraph is no mark
  (should (equal '("The Verse: so.") (bcat-handout-reference-parts "The Verse: so."))))

;; ----------------------------------------------------------------------------
;; The handout of a verse with bhāṣya and commentary (MSA)
;; ----------------------------------------------------------------------------

(defmacro bcat-handout-test--with-msa-handout (&rest body)
  "The MSA fixture with verse IX.16 fetched; TEXT the handout of the
Sanskrit verse file FILE, PART1 and PART2 its two parts."
  (declare (indent 0))
  `(bcat-commentary-test--with-msa
     (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
       (bcat-sentence-test--fetch-n src 36))
     (let* ((file (tibetan-sentence--filepath 36 folder src))
            (handout (bcat-handout-text file))
            (text (plist-get handout :text))
            (part1 (bcat-handout-test--between text "^\\* Reading$" "^\\* "))
            (part2 (bcat-handout-test--between text "^\\* Philological analysis$" "^\\* ")))
       (ignore part1 part2)
       ,@body)))

(ert-deftest bcat-handout-two-parts ()
  "The handout has two parts — Reading, Philological analysis —, each
with the units verse → bhāṣya → commentary; led by the Sanskrit verse
file whichever file of the verse it is asked for."
  (bcat-handout-test--with-msa-handout
    (should (equal file (plist-get handout :lead)))
    (should (equal "en" (plist-get handout :lang)))
    (should (equal '("Reading" "Philological analysis") (bcat-handout-test--headings text 1)))
    (dolist (part (list part1 part2))
      (should (equal '("1 Verse" "2 Bhāṣya" "3 Sthiramati")
                     (mapcar (lambda (h) (car (split-string h " (")))
                             (bcat-handout-test--headings part 2)))))
    (should (bcat-handout-test--targets-resolve text))
    (should (bcat-dossier-test--links-resolve text))
    ;; from the Tibetan verse file and from the commentary document: the same handout
    (should (equal text (plist-get (bcat-handout-text (tibetan-sentence--filepath 64 tfolder tsrc)) :text)))
    (should (equal text (plist-get (bcat-handout-text (expand-file-name "comm-IX.16-savbh.org" cfolder)) :text)))))

(ert-deftest bcat-handout-reading-per-language ()
  "Part 1, the verse: the Sanskrit — Devanāgarī over IAST — and then
ONLY the translation of the Sanskrit; the Tibetan — Uchen over Wylie —
and then ONLY the translation of the Tibetan; after both, as an item of
its own, the reference translations (without the own translation, said
above) — in this order."
  (bcat-handout-test--with-msa-handout
    (let* ((verse (bcat-handout-test--between part1 "^\\*\\* 1 Verse" "^\\*\\* "))
           (skt (bcat-handout-test--between verse "^\\*\\*\\* Sanskrit$" "^\\*\\*\\* "))
           (tib (bcat-handout-test--between verse "^\\*\\*\\* Tibetan$" "^\\*\\*\\* "))
           (trans (bcat-handout-test--between verse "^\\*\\*\\* Translations$" "^\\*\\*\\* ")))
      (should (equal '("Sanskrit" "Tibetan" "Translations") (bcat-handout-test--headings verse 3)))
      (should (string-match-p
               (regexp-quote (concat "#+begin_verse\nयथोदभाजने भिन्ने चन्द्रबिम्बं न दृश्यते ।\n"
                                     "yathodabhājane bhinne candrabimbaṃ na dṛśyate /\n"))
               skt))
      (should (string-match-p "^\\*Translation of the Sanskrit:\\* t$" skt))
      (should-not (string-match-p "Tibetan\\|Thurman\\|ཇི་ལྟར" skt))
      (should (string-match-p
               (regexp-quote "#+begin_verse\nཇི་ལྟར་ཆུ་ཡི་སྣོད་ཆག་ན། ། ཟླ་བའི་གཟུགས་བརྙན་མི་སྣང་བ། །\nji ltar chu yi snod chag na/ /")
               tib))
      (should (string-match-p "^\\*Translation of the Tibetan:\\* t$" tib))
      (should-not (string-match-p "Sanskrit\\|Thurman\\|yathodabhājane" tib))
      ;; the references: an item of its own, after the languages
      (should (equal '("Reference translations") (bcat-handout-test--headings trans 4)))
      (should (string-match-p "^\\*Thurman 2004:\\* Just as the reflection of the moon cannot be seen" trans))
      (should-not (string-match-p "^\\*Translation:\\* t$" trans))
      ;; the jump into the analysis of the unit
      (should (string-match-p "^\\[\\[#ana-u1\\]\\[Analysis ↓\\]\\]$" verse)))))

(ert-deftest bcat-handout-reading-missing-witness ()
  "A witness that is missing leaves no placeholder: Sthiramati has no
Sanskrit — his unit has the Tibetan alone; the bhāṣya not translated yet
shows its text, no note that a translation is to come.

Carsten 3.12. (Runde 4): a commentary stands in Part 1 as a WHOLE, like
verse and bhāṣya — three running blocks, the Uchen (the words that take
up the verse in bold), the Wylie, the translation of the Tibetan —, no
heading and no jump per sentence; the sentences with their numbers are
Part 2's."
  (bcat-handout-test--with-msa-handout
    (let ((bhasya (bcat-handout-test--between part1 "^\\*\\* 2 Bhāṣya" "^\\*\\* "))
          (comm (bcat-handout-test--between part1 "^\\*\\* 3 Sthiramati" "^\\*\\* ")))
      (should (equal '("Sanskrit" "Tibetan") (bcat-handout-test--headings bhasya 3)))
      ;; prose runs on (Carsten 3.12., Runde 5: „Verse in Zeilen, Prosa am
      ;; Stück“): the Devanāgarī as one block, then the IAST, then the
      ;; Uchen, then the Wylie — no line per segment
      (should (string-match-p
               (regexp-quote (concat "*** Sanskrit\n#+begin_bcatnagari\n"
                                     "अथ पञ्चमः श्लोकः । अनेन पञ्चमेन सर्वगतत्वे ऽप्यभाजनभूतेषु सत्त्वेषु "
                                     "अबुद्धबिम्बदर्शनं दृष्टान्तेन साधयति ।\n#+end_bcatnagari\n\n"
                                     "atha pañcamaḥ ślokaḥ / anena pañcamena sarvagatatve 'pyabhājanabhūteṣu sattveṣu "
                                     "abuddhabimbadarśanaṃ dṛṣṭāntena sādhayati /\n\n"))
               bhasya))
      (should (string-match-p (regexp-quote "*** Tibetan\n#+begin_bcatuchen\nལྔ་པ་འདིས་ནི་ཐམས་ཅད་དུ་སོང་བ་ཡིན་ཡང་") bhasya))
      (should (string-match-p "^#\\+end_bcatuchen\n\nlnga pa 'dis ni thams cad du song ba" bhasya))
      (should-not (string-match-p "begin_verse" bhasya))
      ;; nothing in brackets but the jump into the unit's analysis (the hint)
      (should-not (string-match-p "Translation\\|\\["
                                  (replace-regexp-in-string
                                   (regexp-quote "[[#ana-u2][Analysis ↓]]") "" bhasya t t)))
      (should (equal '("Tibetan") (bcat-handout-test--headings comm 3)))
      ;; no heading per sentence, no verse block, no arrow
      (should-not (bcat-handout-test--headings comm 4))
      (should-not (string-match-p "begin_verse\\|^→" comm))
      ;; the Uchen as running text, the sentences one after the other — a
      ;; new paragraph with the sentence in which the commentary takes
      ;; up the verse anew (Runde 5; `bcat-handout-commentary-paragraphs')
      (should (string-match-p
               (regexp-quote (concat "*** Tibetan\n#+begin_bcatuchen\n"
                                     "དཔེ་བསྟན་པའི་ཕྱིར། *ཇི་ལྟར་ཆུ་ཡི་སྣོད་ཆག་ན། །* "
                                     "*ཟླ་བའི་གཟུགས་བརྙན་མི་སྣང་བཞིན། །*\n\nཞེས་བྱ་བ་སྨོས་ཏེ། "))
               comm))
      (should (string-match-p (regexp-quote "འདི་ནི་དཔེའོ། །*\n\nདོན་བསྟན་པའི་ཕྱིར། *དེ་བཞིན་སེམས་ཅན་ངན་པ་ལ། །* ") comm))
      ;; then the Wylie, in the same paragraphs
      (should (string-match-p
               (regexp-quote (concat "\n#+end_bcatuchen\n\n"
                                     "dpe bstan pa'i phyir/ ji ltar chu yi snod chag na/ / "
                                     "zla ba'i gzugs brnyan mi snang bzhin/ /\n\nzhes bya ba smos te/ "))
               comm))
      (should (string-match-p (regexp-quote "'di ni dpe'o/ /\n\ndon bstan pa'i phyir/ de bzhin sems can ngan pa la/ / ") comm))
      ;; then the translation of the Tibetan, under its label, in the
      ;; same paragraphs again
      (should (string-match-p
               (concat "^\\*Translation of the Tibetan:\\* "
                       (regexp-quote (concat "To show the example: „Just as, when a vessel of water is broken, "
                                             "the reflection of the moon does not appear“ —\n\n"
                                             "so he says; for example, in a vessel without water …\n\n"
                                             "To show the meaning: „likewise to bad beings "
                                             "the form of the Buddha does not appear“ — "
                                             "so he says; in the same way, beings whose mental continuum …"))
                       "$")
               comm))
      ;; the one jump of the unit: into its analysis
      (should (string-match-p (regexp-quote ":CUSTOM_ID: read-u3\n:END:\n[[#ana-u3][Analysis ↓]]") comm))
      (should-not (string-match-p "u3-[0-9]" comm))
      ;; the fixture's source names no folio: no mark
      (should-not (string-match-p "bcatfolio{" comm)))
    (should-not (string-match-p "noch nicht\\|not translated\\|C-c u G" text))))

(ert-deftest bcat-handout-analysis-snippets-at-the-segment ()
  "Part 2: per unit the segments as before — mark, original, table, →
translation —, and the reference snippets of a segment right at the
segment, not in a list after all of them; the bhāṣya with its hint;
the commentary sentence by sentence with its grammar and segments."
  (bcat-handout-test--with-msa-handout
    (let ((verse (bcat-handout-test--between part2 "^\\*\\* 1 Verse" "^\\*\\* "))
          (bhasya (bcat-handout-test--between part2 "^\\*\\* 2 Bhāṣya" "^\\*\\* "))
          (comm (bcat-handout-test--between part2 "^\\*\\* 3 Sthiramati" "^\\*\\* ")))
      (should (string-match-p
               (regexp-quote (concat "@@latex:\\bcattrans{@@→ Just as the image of the moon@@latex:}@@\n\n"
                                     "*Thurman 2004:* Just as the reflection of the moon \\\\\n"
                                     "*DharmaMitra:* Inexpressible\n"))
               verse))
      (should-not (string-match-p "⟦92⟧ \\*Translation:\\*\\|Translations per segment" verse))
      (should (string-match-p "^<<skt-92>>⟦92⟧ · \\[\\[tib-139\\]\\[Tib\\. 139–140\\]\\]$" verse))
      (should (string-match-p "^<<tib-139>>⟦139⟧ · \\[\\[skt-92\\]\\[Skt\\. 92\\]\\]$" verse))
      (should (string-match-p "^\\*Grammar:\\* g$" verse))
      (should (string-match-p "^\\[\\[#read-u1\\]\\[Text ↑\\]\\]$" verse))
      (should (string-match-p "^\\*Hint:\\* The bhāṣya reads the broken pot" bhasya))
      ;; a sentence of the commentary: a jump target.  The jump back to
      ;; the text is the unit's alone — it leads to the start of the unit
      ;; anyway, and under the heading of the unit and again under its
      ;; first sentence it stood twice on one page (3.12., IX.64 p. 15)
      (should (string-match-p (regexp-quote "*** Sentence 258\n:PROPERTIES:\n:CUSTOM_ID: ana-u3-258\n:END:\n*Grammar:* /dpe bstan pa'i phyir/") comm))
      (should (= 1 (with-temp-buffer (insert text)
                                     (how-many (regexp-quote "[[#read-u3][Text ↑]]") (point-min) (point-max)))))
      (should-not (string-match-p "read-u3-" text))
      (should (string-match-p "^\\*Grammar:\\* /dpe bstan pa'i phyir/ introduces the lemma\\.$" comm))
      (should (string-match-p "^\\*\\*\\*\\* Segment 627$" comm))
      (should (string-match-p "^⟦627⟧ \\*Translation:\\* „Just as, when a vessel of water is broken,$" comm)))))

(ert-deftest bcat-handout-analysis-per-language ()
  "Carsten 3.12. (Runde 7): in Part 2 the segments of both languages
followed each other without a heading, and after them stood one „The
sentence as a whole“ with the Tibetan as its sub-item — the verse seemed
to end with the Sanskrit, the Tibetan to be missing.  Mirrored on Part
1: a unit with both languages has the headings „Sanskrit“ and „Tibetan“;
under each first its segments, then what concerns its sentence as a
whole — the Tibetan rendering under the Tibetan."
  (bcat-handout-test--with-msa-handout
    (let* ((verse (bcat-handout-test--between part2 "^\\*\\* 1 Verse" "^\\*\\* "))
           (skt (bcat-handout-test--between verse "^\\*\\*\\* Sanskrit$" "^\\*\\*\\* "))
           (tib (bcat-handout-test--between verse "^\\*\\*\\* Tibetan$" "^\\*\\*\\* ")))
      (should (equal '("Sanskrit" "Tibetan") (bcat-handout-test--headings verse 3)))
      (should (equal '("The sentence as a whole" "The sentence as a whole")
                     (bcat-handout-test--headings verse 4)))
      ;; the Sanskrit: its segments, then its sentence as a whole
      (should (string-match-p
               (concat "\\`\\*\\*\\* Sanskrit\n<<skt-92>>\\(?:.\\|\n\\)*\n<<skt-93>>\\(?:.\\|\n\\)*\n"
                       "\\*\\*\\*\\* The sentence as a whole\n\\*Grammar:\\* g\n")
               skt))
      (should-not (string-match-p "<<tib-\\|Tibetan rendering" skt))
      ;; the Tibetan: its segments, then its sentence as a whole
      (should (string-match-p
               (concat "\\`\\*\\*\\* Tibetan\n<<tib-139>>\\(?:.\\|\n\\)*\n<<tib-142>>\\(?:.\\|\n\\)*\n"
                       "\\*\\*\\*\\* The sentence as a whole\n\\*Grammar:\\* g\n\n\\*Tibetan rendering:\\* r$")
               tib))
      (should-not (string-match-p "<<skt-" tib))
      (should (bcat-handout-test--targets-resolve text)))))

(ert-deftest bcat-handout-analysis-one-language-no-heading ()
  "A unit with one language has no heading of the language in Part 2 —
its segments, then „The sentence as a whole“ right under the unit."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--with-stubs bcat-sentence-test--answer
      (bcat-sentence-test--fetch src))
    (let* ((text (plist-get (bcat-handout-text (tibetan-sentence--filepath 9 folder src)) :text))
           (part2 (bcat-handout-test--between text "^\\* Philological analysis$" "^\\* ")))
      (should (string-match-p "^<<tib-38>>⟦38⟧" part2))
      (should-not (member "Tibetan" (bcat-handout-test--headings part2 3)))
      (should-not (member "Sanskrit" (bcat-handout-test--headings part2 3)))
      (should (equal '("The sentence as a whole") (bcat-handout-test--headings part2 3)))
      (should-not (bcat-handout-test--headings part2 4)))))

(ert-deftest bcat-handout-notes-once-per-place ()
  "Carsten 3.12. (Runde 7): „Differences“ stood at the Sanskrit segment
and, word for word, again at its Tibetan one; the reference into the
commentary at every segment of both languages.  A note that concerns a
place stands once: at the Tibetan segment — the differences compare the
translation with the original, the commentary is Tibetan —, of several
Tibetan segments with the same text at the last; at the Sanskrit segment
only what no Tibetan segment says."
  (let* ((line (lambda (dir n) (format "*Sthiramati:* lemmata in [[file:%scomm.org::*Sentence %d][%d]]" dir n n)))
         (sanskrit `(((num . 305) (differences . "D 305.") (commentary . ,(funcall line "../s/" 799)))
                     ((num . 306) (differences . "D 306.") (commentary . ,(funcall line "../s/" 799)))
                     ((num . 307) (differences . "Not rendered in the Tibetan."))))
         (tibetan `(((num . 495) (differences . "") (commentary . ,(funcall line "../t/" 799)))
                    ((num . 496) (differences . "D  305.") (commentary . ,(funcall line "../t/" 799)))
                    ((num . 497) (differences . "") (commentary . ,(funcall line "../t/" 799)))
                    ((num . 498) (differences . "D 306.") (commentary . ,(funcall line "../t/" 799)))))
         (once (bcat-handout--once-per-place sanskrit tibetan))
         (of (lambda (items field)
               (mapcar (lambda (i) (cons (alist-get 'num i) (bcat-dossier--filled (alist-get field i)))) items))))
    ;; the differences: at the Tibetan segments as they were; at the
    ;; Sanskrit ones only the one no Tibetan segment has
    (should (equal '((495) (496 . "D  305.") (497) (498 . "D 306."))
                   (funcall of (cdr once) 'differences)))
    (should (equal '((305) (306) (307 . "Not rendered in the Tibetan."))
                   (funcall of (car once) 'differences)))
    ;; the reference into the commentary: the same sentence for all four
    ;; pādas — once, at the last Tibetan segment; the Sanskrit segments
    ;; have none (the same reference, whatever the path of its link)
    (should (equal `((495) (496) (497) (498 . ,(funcall line "../t/" 799)))
                   (funcall of (cdr once) 'commentary)))
    (should (equal '((305) (306) (307)) (funcall of (car once) 'commentary)))
    ;; two places with a reference each: each at the last segment of its place
    (let ((two (bcat-handout--once-per-place
                nil
                `(((num . 1) (commentary . ,(funcall line "" 10)))
                  ((num . 2) (commentary . ,(funcall line "" 10)))
                  ((num . 3) (commentary . ,(funcall line "" 12)))))))
      (should (equal `((1) (2 . ,(funcall line "" 10)) (3 . ,(funcall line "" 12)))
                     (funcall of (cdr two) 'commentary))))
    ;; one language alone: at its own segment
    (let ((alone (bcat-handout--once-per-place
                  `(((num . 7) (differences . "D.") (commentary . ,(funcall line "" 10)))) nil)))
      (should (equal `((7 . ,(funcall line "" 10))) (funcall of (car alone) 'commentary)))
      (should (equal '((7 . "D.")) (funcall of (car alone) 'differences))))
    ;; nothing else of a segment changes
    (should (equal '(305 306 307) (mapcar (lambda (i) (alist-get 'num i)) (car once))))))

(ert-deftest bcat-handout-notes-once-in-the-handout ()
  "The same in the handout of a verse (MSA IX.16): the differences and
the reference into Sthiramati once each — at the last Tibetan segment
of the place, none at the Sanskrit segments."
  (bcat-commentary-test--with-msa
    (bcat-sentence-test--with-stubs
        (lambda (kind)
          (replace-regexp-in-string
           (regexp-quote "\"differences\": []")
           "\"differences\": [{\"sanskrit\": 92, \"text\": \"The Tibetan reads a locative.\"}]"
           (bcat-commentary-test--answers kind) t t))
      (bcat-sentence-test--fetch-n src 36))
    (let* ((text (plist-get (bcat-handout-text (tibetan-sentence--filepath 36 folder src)) :text))
           (part2 (bcat-handout-test--between text "^\\* Philological analysis$" "^\\* "))
           (verse (bcat-handout-test--between part2 "^\\*\\* 1 Verse" "^\\*\\* "))
           (skt (bcat-handout-test--between verse "^\\*\\*\\* Sanskrit$" "^\\*\\*\\* "))
           (count (lambda (re in) (with-temp-buffer (insert in) (how-many re (point-min) (point-max)))))
           (seg (lambda (n) (bcat-handout-test--between verse (format "^<<tib-%d>>" n) "^<<\\|^\\*\\*\\*"))))
      (should-not (string-match-p "Differences\\|lemmata in" skt))
      (should (= 1 (funcall count "^\\*Differences:\\* The Tibetan reads a locative\\.$" verse)))
      (should (string-match-p "^\\*Differences:\\* The Tibetan reads a locative\\.$" (funcall seg 140)))
      ;; pādas a–b are taken up in the sentences 258–260, c–d in 261–262
      (should (= 2 (funcall count "^\\*Sthiramati:\\* lemmata in " verse)))
      (should-not (string-match-p "lemmata in" (funcall seg 139)))
      (should (string-match-p "^\\*Sthiramati:\\* lemmata in \\[\\[#ana-u3-258\\]\\[258\\]\\], .*\\[260\\]\\]$" (funcall seg 140)))
      (should-not (string-match-p "lemmata in" (funcall seg 141)))
      (should (string-match-p "^\\*Sthiramati:\\* lemmata in \\[\\[#ana-u3-261\\]\\[261\\]\\], .*\\[262\\]\\]$" (funcall seg 142)))
      (should (bcat-handout-test--targets-resolve text)))))

(ert-deftest bcat-handout-english-has-no-german-labels ()
  "An English handout is English throughout: none of the fixed German
strings the old PDF carried („Satz 136“, „Analyse ↓“, „Analyse: …“,
„Prüfen“, „Meine Notizen“, „Vers“ as a heading)."
  (bcat-handout-test--with-msa-handout
    (let ((case-fold-search nil))
      (dolist (re bcat-handout-test--german)
        (should-not (string-match-p re text))))
    (should (string-match-p "· Sentence 36 ·" (plist-get handout :head)))))

(ert-deftest bcat-handout-german-is-german ()
  "A German handout is German throughout: parts, units, blocks, jumps
and the running head from the German words."
  (bcat-commentary-test--with-msa
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-sentence-test--fetch-n src 36))
    (let* ((bcat-handout-language "de")
           (handout (bcat-handout-text (tibetan-sentence--filepath 36 folder src)))
           (text (plist-get handout :text))
           (case-fold-search nil))
      (should (equal "de" (plist-get handout :lang)))
      (should (equal '("Lektüre" "Philologische Detailanalyse") (bcat-handout-test--headings text 1)))
      (should (string-match-p "^\\*\\* 1 Vers\\b" text))
      (should (string-match-p "^\\*\\*\\* Tibetisch$" text))
      (should (string-match-p "^\\*Übersetzung des Sanskrit:\\* t$" text))
      (should (string-match-p "^\\*Übersetzung des Tibetischen:\\* t$" text))
      (should (string-match-p "^\\*\\*\\*\\* Referenzübersetzungen$" text))
      (should (string-match-p "\\]\\[Analyse ↓\\]\\]" text))
      (should (string-match-p "^\\*\\*\\* Satz 258$" text))
      (should (string-match-p "^\\*Grammatik:\\* g$" text))
      (should (string-match-p "^\\*Hinweis:\\* The bhāṣya reads the broken pot" text))
      ;; Part 2: the languages of a unit under their German names
      (let ((part2 (bcat-handout-test--between text "^\\* Philologische Detailanalyse$" "^\\* ")))
        (should (equal '("Sanskrit" "Tibetisch")
                       (bcat-handout-test--headings
                        (bcat-handout-test--between part2 "^\\*\\* 1 Vers" "^\\*\\* ") 3)))
        (should (string-match-p "^\\*\\*\\*\\* Der Satz im Ganzen$" part2)))
      (should-not (string-match-p "^\\*+ \\(?:Reading\\|Translations\\|Tibetan\\)$\\|Translation of the\\|Analysis ↓\\|^\\*Grammar:\\*\\|^\\*Hint:\\*"
                                  text))
      (should (string-match-p "· Satz 36 ·" (plist-get handout :head)))
      (should (bcat-handout-test--targets-resolve text)))))

;; ----------------------------------------------------------------------------
;; The key concepts of a unit, in Part 1 (4.12.)
;; ----------------------------------------------------------------------------

(ert-deftest bcat-handout-key-concepts-once ()
  "Carsten 4.12. (after reading msa-IX.64.pdf): the concepts of a unit
stand once, as its „Key concepts“ — the same concept at several segments
or in both languages (the Sanskrit term, and the Tibetan one that names
it as its equivalent) is one entry: the first note, under the terms of
both.  A paragraph with two concepts is two entries; a text that names
no term stays as it is."
  (should (equal
           (concat "*[[denote:20250827T082230][nirmāṇakāya]]* · *sprul pa'i sku* ('emanation body'): the body in which a buddha appears.\n\n"
                   "*darśana* ('showing, display'): the public showings.\n\n"
                   "/rdo rje gdan/ (vajrāsana): The Vajra Seat at Bodhgayā.\n\n"
                   "/bdud/ (Māra): The figure of Māra.\n\n"
                   "A remark without a term.")
           (bcat-handout-key-concepts
            '("*[[denote:20250827T082230][nirmāṇakāya]]* ('emanation body'): the body in which a buddha appears."
              "*darśana* ('showing, display'): the public showings."
              nil ""
              "*sprul pa'i sku* (nirmāṇakāya): Sanskrit *nirmāṇakāya*, one of the three bodies."
              "*darśana* ('showing, display'): said once more."
              "/rdo rje gdan/ (vajrāsana): The Vajra Seat at Bodhgayā. /bdud/ (Māra): The figure of Māra."
              "/bdud/ (Māra): said again, at the next segment."
              "A remark without a term."
              "A remark without a term."))))
  ;; the Tibetan entry first: the Sanskrit term is its equivalent already
  (should (equal "*thabs* (upāya): means."
                 (bcat-handout-key-concepts '("*thabs* (upāya): means." "*upāya* ('means'): the same."))))
  ;; a gloss in quotes is no name: two terms glossed alike stay two
  (should (equal "*bodhi* ('awakening'): one.\n\n*buddhi* ('awakening'): another."
                 (bcat-handout-key-concepts '("*bodhi* ('awakening'): one." "*buddhi* ('awakening'): another."))))
  ;; a word in bold or italics inside a note opens no entry
  (should (equal "*byang chub* (bodhi): Sanskrit *mahābodhi*, the great awakening. /thabs chen/ = /mahopāya/, the great means."
                 (bcat-handout-key-concepts
                  '("*byang chub* (bodhi): Sanskrit *mahābodhi*, the great awakening. /thabs chen/ = /mahopāya/, the great means."))))
  ;; a remark in the parentheses is no name of the concept (IX.64:
  ;; „*māyā* (as in /mahāmāya/)“): two concepts with such a remark are two
  (should (equal (concat "*māyā* (as in /mahāmāya/): illusion.\n\n"
                         "*upāya* (as in /mahopāya/): means.")
                 (bcat-handout-key-concepts
                  '("*māyā* (as in /mahāmāya/): illusion."
                    "*upāya* (as in /mahopāya/): means."))))
  ;; … two equivalents with a slash between them are two names
  (should (equal "/rnam par grol ba/ · /thar pa/ (vimukti / mokṣa): liberation."
                 (bcat-handout-key-concepts
                  '("/rnam par grol ba/ (vimukti / mokṣa): liberation."
                    "/thar pa/ (mokṣa): the same."))))
  (should-not (bcat-handout-key-concepts '(nil "" "  ")))
  (should-not (bcat-handout-key-concepts nil)))

(ert-deftest bcat-handout-key-concepts-term-named-in-a-merged-entry ()
  "6.12.2026, key concepts of MSA IX.65: „*trikāya* (Skt. trikāya)“ stood
without /sku gsum/, though Sthiramati's commentary has „/sku gsum/
\(trikāya): …“.  Between the two a second note on trikāya — „(Skt.
trikāya; Tib. sku gsum)“ — had become one with the first, and with it
its parentheses counted as names of the entry: the Tibetan term seemed
named, and was printed nowhere, for an entry prints the parentheses of
its first note.  A term stands beside the first one's unless the entry
prints it — as one of its terms, or in the parentheses it prints."
  (should (equal "*trikāya* · /sku gsum/ (Skt. trikāya): the doctrine."
                 (bcat-handout-key-concepts
                  '("*trikāya* (Skt. trikāya): the doctrine."
                    "*trikāya* (Skt. trikāya; Tib. sku gsum): the same, at the bhāṣya."
                    "/sku gsum/ (trikāya): the three bodies."))))
  ;; what the entry prints in its parentheses is not set beside its term
  (should (equal "*trikāya* (Tib. sku gsum): the doctrine."
                 (bcat-handout-key-concepts
                  '("*trikāya* (Tib. sku gsum): the doctrine."
                    "/sku gsum/ (trikāya): the three bodies.")))))

(ert-deftest bcat-handout-key-concepts-head-of-several-terms ()
  "6.12.2026, condensed of MSA IX.65: three notes of Sthiramati's
commentary stood in the German list without their terms — „Grundlage,
Stütze oder Grund; hier …“ for „/gnas/ or /rten/ (āśraya): basis,
support, or ground; here …“.  A head that names several terms was no
head for the tool, so the note was an entry without a term; the request
\(bcat-concepts.el) read the head as one and left it out of its answer.
The head of a concept may name several terms — joined by „or“, „and“, a
comma, a slash, „·“ — and prints them joined by „·“.  Joined by „or“
they are names of one concept, and the entry is one with the entry of
either name; otherwise they are a group, which is a concept of its own —
a note on a pair is not the note on one of the two."
  (should (equal (concat "/gnas/ · /rten/ (āśraya): basis, support, or ground.\n\n"
                         "/bdag gi don/ · /gzhan gyi don/: svārtha and parārtha.\n\n"
                         "*atīta* · *pratyutpanna* · *anāgata* (past, present, future): the three times.\n\n"
                         "*bheda* · *abheda*: difference and non-difference.")
                 (bcat-handout-key-concepts
                  '("/gnas/ or /rten/ (āśraya): basis, support, or ground."
                    "/bdag gi don/ and /gzhan gyi don/: svārtha and parārtha."
                    "*atīta*, *pratyutpanna*, *anāgata* (past, present, future): the three times."
                    "*bheda* / *abheda*: difference and non-difference."))))
  ;; names of one concept: one entry with the entry of either name
  (should (equal "*āśraya* · /gnas/ · /rten/ ('basis'): the support."
                 (bcat-handout-key-concepts
                  '("*āśraya* ('basis'): the support."
                    "/gnas/ or /rten/ (āśraya): basis, support, or ground."))))
  ;; a group is a concept of its own, once — in whatever order it is named
  (should (equal (concat "*āśraya* ('basis'): the support.\n\n"
                         "/rten/ · /gnas/: support and abode.\n\n"
                         "/gnas/ ('abode'): the abode.")
                 (bcat-handout-key-concepts
                  '("*āśraya* ('basis'): the support."
                    "/rten/ and /gnas/: support and abode."
                    "/gnas/ ('abode'): the abode."
                    "/gnas/, /rten/: the pair again."))))
  ;; what only looks like it is none: no colon after the terms
  (should (equal "/thabs chen/ and /mahopāya/ are the same."
                 (bcat-handout-key-concepts '("/thabs chen/ and /mahopāya/ are the same.")))))

(defun bcat-handout-test--concept-answers ()
  "The answers of `bcat-handout-test--with-concepts', as a function of a
request's kind: the Sanskrit verse names *bimba*, the Tibetan verse
*gzugs brnyan* (bimba) and *sems can* (sattva), the commentary /zla ba/
\(candra) at two segments and /sems can/ (sattva) at one."
  (let ((sa (replace-regexp-in-string
             (regexp-quote "\"translation\": \"Just as the image of the moon\",")
             "\"translation\": \"Just as the image of the moon\", \"concepts\": \"*bimba* ('image'): the reflected image.\","
             bcat-commentary-test--verse-answer-sa t t))
        (bo (replace-regexp-in-string
             (regexp-quote "\"translation\": \"the moon\"}")
             "\"translation\": \"the moon\", \"concepts\": \"*gzugs brnyan* (bimba): Sanskrit *bimba*, the reflection.\"}"
             (replace-regexp-in-string
              (regexp-quote "\"translation\": \"likewise\"}")
              "\"translation\": \"likewise\", \"concepts\": \"*sems can* (sattva): sentient beings.\"}"
              bcat-commentary-test--verse-answer-bo t t)
             t t))
        (comm (replace-regexp-in-string
               "\\(\"num\": 6\\(?:27\\|30\\),[^}]*\"concepts\": \\)\"\""
               "\\1\"/zla ba/ (candra): the moon.\""
               (replace-regexp-in-string
                "\\(\"num\": 632,[^}]*\"concepts\": \\)\"\""
                "\\1\"/sems can/ (sattva): beings.\""
                bcat-commentary-test--answer-16 t)
               t)))
    (lambda (kind)
      (cond ((equal kind "bcat-tibetan") bo)
            ((string-prefix-p "bcat-commentary" kind) comm)
            (t sa)))))

(defmacro bcat-handout-test--with-concepts (&rest body)
  "Run BODY in the MSA fixture (`bcat-commentary-test--with-msa') with
sentence 36 fetched from answers that name concepts
\(`bcat-handout-test--concept-answers')."
  (declare (indent 0))
  `(bcat-commentary-test--with-msa
    (bcat-sentence-test--with-stubs (bcat-handout-test--concept-answers)
      (bcat-sentence-test--fetch-n src 36))
    ,@body))

(ert-deftest bcat-handout-key-concepts-leave-the-handout ()
  "Carsten 4.12., twice: in the morning the concepts left Part 2 — there
they stood at every segment, the same one again and again — for Part 1,
per unit once; at noon (the list of the commentary alone ran over a page
of the reading part): „die key concepts gehören … in condensed“ — lexicon
knowledge for the preparation, not what is read in class.  The handout
has them in neither part; it hands them on as ONE list for the passage
\(:concepts) — the verse's Sanskrit and Tibetan segments, the bhāṣya, the
commentary documents, each concept once whichever of them names it."
  (bcat-handout-test--with-concepts
    (let* ((file (tibetan-sentence--filepath 36 folder src))
           (handout (bcat-handout-text file))
           (text (plist-get handout :text)))
      ;; the files have them (the fixture is right)
      (should (string-match-p "bimba\\* ('image')" (bcat-sentence-test--text-of file)))
      (should (string-match-p (regexp-quote "*Concepts:* /zla ba/ (candra)")
                              (bcat-sentence-test--text-of (expand-file-name "comm-IX.16-savbh.org" cfolder))))
      ;; neither part of the handout
      (should (equal '("Sanskrit" "Tibetan" "Translations")
                     (bcat-handout-test--headings
                      (bcat-handout-test--between
                       (bcat-handout-test--between text "^\\* Reading$" "^\\* ")
                       "^\\*\\* 1 Verse" "^\\*\\* ")
                      3)))
      (should-not (string-match-p "Key concepts\\|Concepts:\\|bimba\\* ('image')\\|(candra)\\|(sattva)" text))
      (should (bcat-handout-test--targets-resolve text))
      ;; one list for the passage: *sems can* of the verse and /sems can/
      ;; of the commentary are one concept, /zla ba/ of two segments one
      (should (equal (concat "*bimba* · *gzugs brnyan* ('image'): the reflected image.\n\n"
                             "*sems can* (sattva): sentient beings.\n\n"
                             "/zla ba/ (candra): the moon.")
                     (plist-get handout :concepts)))
      (let ((bcat-handout-language "de"))
        (should-not (string-match-p "Schlüsselbegriffe\\|Begriffe:"
                                    (plist-get (bcat-handout-text file) :text))))))
  ;; a passage without concepts has no list
  (bcat-commentary-test--with-msa
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-sentence-test--fetch-n src 36))
    (should-not (plist-get (bcat-handout-text (tibetan-sentence--filepath 36 folder src)) :concepts))))

(ert-deftest bcat-handout-condensed-ends-with-key-concepts ()
  "Carsten 4.12.: the key concepts belong in the condensed.  With the
handout in two parts C-c u H sets the condensed of the passage with one
more part at its end — „Schlüsselbegriffe“, in the language the
condensed is written in, a part with a jump target like the others —:
the list of the handout (`bcat-handout-text', :concepts).  A passage
that has no „Worum es geht“ yet gets a condensed of this part alone, so
that the concepts stand somewhere.  Without the switch the PDFs are as
before: the concepts at their segments, the condensed without the part."
  (bcat-handout-test--with-concepts
    (let ((file (tibetan-sentence--filepath 36 folder src))
          (part (concat "* Schlüsselbegriffe\n:PROPERTIES:\n:CUSTOM_ID: condensed-concepts\n:END:\n"
                        "*bimba* · *gzugs brnyan* ('image'): the reflected image.\n\n"
                        "*sems can* (sattva): sentient beings.\n\n"
                        "/zla ba/ (candra): the moon.\n"))
          (condensed (lambda (exported)
                       (cdr (cl-find-if (lambda (e) (string-match-p "-condensed\\.org\\'" (car e))) exported)))))
      ;; no „Worum es geht“ yet: the part alone, under the title of a condensed
      (let ((bcat-handout-layout 'two-parts))
        (bcat-commentary-test--with-export-stubs
          (let ((bcat-export-upload nil))
            (bcat-export-file file)
            (let ((text (funcall condensed exported)))
              (should text)
              (should (string-prefix-p "#+TITLE: MSA IX.16 — condensed\n" text))
              (should (equal '("Schlüsselbegriffe") (bcat-handout-test--headings text 1)))
              (should (string-suffix-p part text))))))
      ;; with „Worum es geht“: its parts, then the concepts
      (bcat-sentence-test--put-overview file "* Philology")
      (let ((bcat-handout-layout 'two-parts))
        (bcat-commentary-test--with-export-stubs
          (let ((bcat-export-upload nil))
            (bcat-export-file file)
            (let ((text (funcall condensed exported)))
              (should text)
              (should (equal '("Vers" "Schlüsselbegriffe") (bcat-handout-test--headings text 1)))
              (should (string-suffix-p (concat "\n\n" part) text))))))
      ;; without the switch: as before
      (let ((bcat-handout-layout nil))
        (bcat-commentary-test--with-export-stubs
          (let ((bcat-export-upload nil))
            (bcat-export-file file)
            (let ((text (funcall condensed exported)))
              (should text)
              (should-not (string-match-p "Schlüsselbegriffe" text)))))))))

;; ----------------------------------------------------------------------------
;; The pages (3.12.)
;; ----------------------------------------------------------------------------

(defun bcat-handout-test--count (regexp text)
  "How often REGEXP matches in TEXT."
  (let ((n 0) (start 0))
    (while (string-match regexp text start)
      (setq n (1+ n) start (match-end 0)))
    n))

(ert-deftest bcat-handout-unit-starts-a-page ()
  "Carsten 4.12. (after reading msa-IX.64.pdf on the reMarkable): verse,
bhāṣya and commentary each begin on a new page, in Part 1 and in Part 2,
always — in place of the rule of 3.12. (a unit started a page only when
less than a third of the page was left, \\bcatunit).  Within a unit the
text runs on as before (3.12., Probe-PDF IX.64: a new page after every
block made 52 pages with much white): none before its second language,
its translations, the Tibetan segments of Part 2."
  (bcat-handout-test--with-msa-handout
    ;; the one before Part 2 closes Part 1
    (should (string-match-p (regexp-quote "#+LATEX: \\clearpage\n* Philological analysis\n") text))
    (should-not (string-match-p "bcatunit" text))
    (let ((part1 (replace-regexp-in-string "#\\+LATEX: \\\\clearpage\n\\'" "" part1)))
      (dolist (part (list part1 part2))
        ;; the first unit follows the heading of its part
        (should-not (string-match-p (regexp-quote "#+LATEX: \\clearpage\n** 1 Verse") part))
        (should (string-match-p (regexp-quote "#+LATEX: \\clearpage\n** 2 Bhāṣya") part))
        (should (string-match-p (regexp-quote "#+LATEX: \\clearpage\n** 3 Sthiramati") part))
        ;; and nowhere within a unit
        (should (= 2 (bcat-handout-test--count "clearpage" part)))))))

;; ----------------------------------------------------------------------------
;; A commentary as a whole, its folios in the line; the bar with names
;; (3.12., Runde 4)
;; ----------------------------------------------------------------------------

(defconst bcat-handout-test--running-items
  '(((head . "798 · D137b1") (doc . "/c/comm-IX.64-savbh.org")
     (parts . (((uchen . "དེའི་ཕྱིར།") (wylie . "de'i phyir/") (folio . "D137b1"))
               ((uchen . "བཟོ་དང་སྐྱེ། །") (wylie . "bzo dang skye/ /") (folio . "D137b1") (lemma-p . t))))
     (item-translation . "For that reason: „craft and birth,"))
    ((head . "802 · D137b1") (doc . "/c/comm-IX.64-savbh.org")
     (parts . (((uchen . "ཞེས་སྨོས་ཏེ།") (wylie . "zhes smos te/") (folio . "D137b1"))
               ((uchen . "སྐྱེ་བ་སྟོན་པ་དང་།") (wylie . "skye ba ston pa dang /") (folio . "D137b2"))))
     (item-translation . "so it is said; showing birth and"))
    ((head . "803 · D137b3") (doc . "/c/comm-IX.64-savbh.org")
     (parts . (((uchen . "དེ་ལ་བཟོ་སྟོན་པའོ། །") (wylie . "de la bzo ston pa'o/ /") (folio . "D137b3"))))
     (item-translation . "Of these, showing craft.")))
  "Three sentences of a commentary as `bcat-dossier-commentary-items'
gives them — the folio line changes inside the second.")

(ert-deftest bcat-handout-commentary-running-text ()
  "Carsten 3.12. (Runde 4): the sentences of a commentary as three running
blocks.  The place in the Derge stays — small, in the line, where the
folio line changes: in the Uchen and the Wylie at the segment, in the
translation before the sentence that begins on a new line (inside a
sentence the translation has no place for it).  The words that take up
the verse are bold in the Uchen."
  (let ((running (bcat-handout--running bcat-handout-test--running-items)))
    (should (equal (concat "@@latex:\\bcatfolio{D137b1}@@ དེའི་ཕྱིར། *བཟོ་དང་སྐྱེ། །* ཞེས་སྨོས་ཏེ། "
                           "@@latex:\\bcatfolio{D137b2}@@ སྐྱེ་བ་སྟོན་པ་དང་། "
                           "@@latex:\\bcatfolio{D137b3}@@ དེ་ལ་བཟོ་སྟོན་པའོ། །")
                   (alist-get 'running-uchen running)))
    (should (equal (concat "@@latex:\\bcatfolio{D137b1}@@ de'i phyir/ bzo dang skye/ / zhes smos te/ "
                           "@@latex:\\bcatfolio{D137b2}@@ skye ba ston pa dang / "
                           "@@latex:\\bcatfolio{D137b3}@@ de la bzo ston pa'o/ /")
                   (alist-get 'running-wylie running)))
    (should (equal (concat "@@latex:\\bcatfolio{D137b1}@@ For that reason: „craft and birth, "
                           "so it is said; showing birth and "
                           "@@latex:\\bcatfolio{D137b3}@@ Of these, showing craft.")
                   (alist-get 'tibetan-translation running)))))

(ert-deftest bcat-handout-commentary-running-text-edges ()
  "Without a folio no mark; a sentence not translated yet leaves no gap
and no mark of its own; a folio of a manuscript („Ms 82b4“, Phywa pa)
is a mark like any other; the sentences of another document (a
commentary in sections) start a paragraph; no sentences, no blocks."
  (should-not (bcat-handout--running nil))
  (let ((running (bcat-handout--running
                  '(((doc . "/c/a.org")
                     (parts . (((uchen . "ཀ།") (wylie . "ka/"))))
                     (item-translation . "A."))
                    ((doc . "/c/a.org")
                     (parts . (((uchen . "ཁ —།") (wylie . "kha —/") (folio . "Ms 82b4"))))
                     (item-translation . nil))
                    ((doc . "/c/b.org")
                     (parts . (((uchen . "ག།") (wylie . "ga/") (folio . "Ms 82b4"))))
                     (item-translation . "C."))))))
    (should (equal "ཀ། @@latex:\\bcatfolio{Ms 82b4}@@ ཁ —།\n\nག།" (alist-get 'running-uchen running)))
    (should (equal "ka/ @@latex:\\bcatfolio{Ms 82b4}@@ kha —/\n\nga/" (alist-get 'running-wylie running)))
    (should (equal "A.\n\n@@latex:\\bcatfolio{Ms 82b4}@@ C." (alist-get 'tibetan-translation running)))))

(ert-deftest bcat-handout-commentary-folios-inline ()
  "The whole way: a commentary source with :FOLIO: at its segments — the
handout carries the marks in all three blocks of the commentary's unit,
and the head defines them (\\bcatfolio; the block bcatuchen is the
export's, `bcat-export--font-lines')."
  (bcat-commentary-test--with-msa
    ;; the Derge places of Sthiramati's segments: a new line at 628 and
    ;; inside sentence 260 (at 630)
    (with-temp-buffer
      (insert-file-contents csrc)
      (insert "#+TIBETAN_SIGLUM: D4034\n")
      (dolist (place '((626 . "D120a7") (627 . "D120a7") (628 . "D120b1") (629 . "D120b1")
                       (630 . "D120b2") (631 . "D120b2") (632 . "D120b2") (633 . "D120b2")
                       (634 . "D120b2") (635 . "D120b2")))
        (goto-char (point-min))
        (re-search-forward (format "^\\*\\*\\*\\* Segment %d\n" (car place)))
        (insert (format ":PROPERTIES:\n:FOLIO: %s\n:END:\n" (cdr place))))
      (write-region nil nil csrc nil 'silent))
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-sentence-test--fetch-n src 36))
    (let* ((text (plist-get (bcat-handout-text (tibetan-sentence--filepath 36 folder src)) :text))
           (part1 (bcat-handout-test--between text "^\\* Reading$" "^\\* "))
           (comm (bcat-handout-test--between part1 "^\\*\\* 3 Sthiramati" "^\\*\\* ")))
      (should (string-match-p
               (regexp-quote (concat "#+begin_bcatuchen\n"
                                     "@@latex:\\bcatfolio{D120a7}@@ དཔེ་བསྟན་པའི་ཕྱིར། *ཇི་ལྟར་ཆུ་ཡི་སྣོད་ཆག་ན། །* "
                                     "@@latex:\\bcatfolio{D120b1}@@ *ཟླ་བའི་གཟུགས་བརྙན་མི་སྣང་བཞིན། །*\n\nཞེས་བྱ་བ་སྨོས་ཏེ། "
                                     "@@latex:\\bcatfolio{D120b2}@@ "))
               comm))
      (should (string-match-p
               (regexp-quote (concat "\n\n@@latex:\\bcatfolio{D120a7}@@ dpe bstan pa'i phyir/ ji ltar chu yi snod chag na/ / "
                                     "@@latex:\\bcatfolio{D120b1}@@ zla ba'i gzugs brnyan mi snang bzhin/ /\n\n"
                                     "zhes bya ba smos te/ @@latex:\\bcatfolio{D120b2}@@ dper na "))
               comm))
      ;; the translation: at the sentences — 258 (a7), 259 (b1), 261 (b2;
      ;; the line began inside 260)
      (should (string-match-p
               (regexp-quote (concat "*Translation of the Tibetan:* @@latex:\\bcatfolio{D120a7}@@ To show the example: "
                                     "„Just as, when a vessel of water is broken, "
                                     "@@latex:\\bcatfolio{D120b1}@@ the reflection of the moon does not appear“ —\n\n"
                                     "so he says; for example, in a vessel without water …\n\n"
                                     "@@latex:\\bcatfolio{D120b2}@@ To show the meaning: "))
               comm))
      (should (= 3 (with-temp-buffer
                     (insert (substring comm (string-match "^\\*Translation of the Tibetan:" comm)))
                     (how-many "bcatfolio{" (point-min) (point-max)))))
      (should (string-match-p "^#\\+LATEX_HEADER: \\\\newcommand{\\\\bcatfolio}\\[1\\]" text))
      ;; the siglum of his source stands in the heading of the unit — the
      ;; bar names him alone
      (should (string-match-p "^\\*\\* 3 Sthiramati (D4034)$" part1))
      (let ((bar (bcat-handout-test--between text "^#\\+LATEX_HEADER:.*\\\\newcommand{\\\\bcatbar}" "\n")))
        (should (string-match-p (regexp-quote "\\hyperref[read-u3]{Sthiramati}") bar))
        (should (string-match-p (regexp-quote "\\hyperref[ana-u3]{Sthiramati}") bar))
        (should-not (string-match-p "D4034" bar)))
      (should (bcat-handout-test--targets-resolve text)))))

(ert-deftest bcat-handout-commentary-sentence-jumps ()
  "A link into a sentence of a commentary document of the handout („lemmata
in 798“ at a segment of the verse) jumps to the sentence in Part 2 —
where it stands with its number; Part 1 has the commentary as a whole."
  (let ((dir (file-name-as-directory (make-temp-file "bcat-handout-" t))))
    (unwind-protect
        (let ((doc (expand-file-name "comm-IX.64-savbh.org" dir)))
          (with-temp-file doc (insert "x"))
          (should (equal "lemmata in [[#ana-u3-798][798]], [[file:other.org::*Sentence 5][5]]"
                         (bcat-handout--relink
                          "lemmata in [[file:comm-IX.64-savbh.org::*Sentence 798][798]], [[file:other.org::*Sentence 5][5]]"
                          dir nil (list (cons doc "u3"))))))
      (delete-directory dir t))))

(ert-deftest bcat-handout-bar-names-the-units ()
  "Carsten 3.12. (Runde 4): the bar at the foot names the units — „Reading:
Verse · Bhāṣya · Sthiramati | Philological analysis: Verse · Bhāṣya ·
Sthiramati“ —, each name a jump to its unit in that part, the names
from the units (the commentator's from his source); no digits.  When
that is wider than the line, „Analysis“ stands for „Philological
analysis“ — TeX measures it, and shrinks what still does not fit."
  (bcat-handout-test--with-msa-handout
    (let* ((bar (bcat-handout-test--between text "^#\\+LATEX_HEADER:.*\\\\newcommand{\\\\bcatbar}" "\n"))
           (reading (concat "\\hyperref[reading]{Reading}: \\hyperref[read-u1]{Verse} · "
                            "\\hyperref[read-u2]{Bhāṣya} · \\hyperref[read-u3]{Sthiramati}"))
           (units "\\hyperref[ana-u1]{Verse} · \\hyperref[ana-u2]{Bhāṣya} · \\hyperref[ana-u3]{Sthiramati}")
           (full (concat reading "\\quad|\\quad \\hyperref[analysis]{Philological analysis}: " units))
           (short (concat reading "\\quad|\\quad \\hyperref[analysis]{Analysis}: " units)))
      (should bar)
      (should-not (string-match-p "{[0-9]+}" (replace-regexp-in-string "\\[1\\]" "" bar)))
      ;; the full bar when it fits the line, else the short one, shrunk when even that is too wide
      (should (string-match-p
               (regexp-quote (concat "\\newcommand{\\bcatbar}{\\sbox{\\bcatbarbox}{" full "}"
                                     "\\ifdim\\wd\\bcatbarbox>\\linewidth\\sbox{\\bcatbarbox}{" short "}\\fi"
                                     "\\ifdim\\wd\\bcatbarbox>\\linewidth\\resizebox{\\linewidth}{!}{\\usebox{\\bcatbarbox}}"
                                     "\\else\\usebox{\\bcatbarbox}\\fi}"))
               bar))
      (should (string-match-p (regexp-quote "\\fancyfoot[C]{\\bcatbar}\\fancypagestyle{plain}{\\fancyhf{}\\fancyfoot[C]{\\bcatbar}}")
                              bar)))))

(ert-deftest bcat-handout-bar-in-german ()
  "The bar of a German handout: „Lektüre: Vers · …“, „Philologische
Detailanalyse“ and, short, „Analyse“; a unit without analysis is not
named in the second half; a name with a sign of LaTeX is escaped."
  (let ((bar (bcat-handout--bar '(((id . "u1") (title . "Vers") (analysis . "a"))
                                  ((id . "u2") (title . "Bhāṣya"))
                                  ((id . "u3") (title . "Phywa pa & Co") (analysis . "a")))
                                "de")))
    (should (string-match-p
             (regexp-quote (concat "\\hyperref[reading]{Lektüre}: \\hyperref[read-u1]{Vers} · "
                                   "\\hyperref[read-u2]{Bhāṣya} · \\hyperref[read-u3]{Phywa pa \\& Co}"
                                   "\\quad|\\quad \\hyperref[analysis]{Philologische Detailanalyse}: "
                                   "\\hyperref[ana-u1]{Vers} · \\hyperref[ana-u3]{Phywa pa \\& Co}}"))
             bar))
    (should (string-match-p
             (regexp-quote "\\quad|\\quad \\hyperref[analysis]{Analyse}: \\hyperref[ana-u1]{Vers} · \\hyperref[ana-u3]{Phywa pa \\& Co}}")
             bar))))

;; ----------------------------------------------------------------------------
;; Verses in lines, prose as a whole; a commentary in paragraphs; the
;; sigla of the document; particles in italics (3.12., Runde 5)
;; ----------------------------------------------------------------------------

(ert-deftest bcat-handout-verse-or-prose ()
  "Carsten 3.12. (Runde 5): „Verse in Zeilen, Prosa am Stück, für alle
Vorlagen“.  A text is a verse when its source says so (:VERSE: at the
sentence), else by its lines: the Sanskrit as the recitation knows a
verse (a metre, or closed by a double daṇḍa with no line longer than a
half-verse); without Sanskrit the Tibetan — two or more pādas of one
length."
  ;; said by the source
  (should (bcat-handout--verse-p "IX.64" nil nil))
  ;; a śloka not marked in its source (TĀ 1007, Jayaratha's verse)
  (should (bcat-handout--verse-p nil '("atra madvāgaśaktāpi yanniyantraṇamullaset /"
                                       "tatpārameśvaraṃ śrīmanmahānandavijṛmbhitam // 7")
                                 nil))
  ;; prose: daṇḍa units
  (should-not (bcat-handout--verse-p nil '("atha pañcamaḥ ślokaḥ /"
                                           "anena pañcamena sarvagatatve 'pyabhājanabhūteṣu sattveṣu abuddhabimbadarśanaṃ dṛṣṭāntena sādhayati /")
                                     '("ལྔ་པ་འདིས་ནི་ཐམས་ཅད་དུ་སོང་བ་ཡིན་ཡང་། །")))
  (should-not (bcat-handout--verse-p nil '("iha khalu śāstrādāv alaukikāśīrvādamukhena parāmṛśati") nil))
  ;; Tibetan alone: pādas of one length — in one line or in several
  (should (bcat-handout--verse-p nil nil '("བརྗོད་དུ་མེད་པ་བལྟར་མེད་པ། །" "འགྱུར་བ་མེད་པ་འདུས་མ་བྱས། །")))
  (should (bcat-handout--verse-p nil nil '("བཟོ་དང་སྐྱེ་དང་བྱང་ཆུབ་ཆེ། ། མྱ་ངན་འདས་པ་རྟག་སྟོན་པས། །")))
  ;; Tibetan prose: one clause, or clauses of different lengths
  (should-not (bcat-handout--verse-p nil nil '("ལྔ་པ་འདིས་ནི་ཐམས་ཅད་དུ་སོང་བ་ཡིན་ཡང་སྣོད་དུ་མ་གྱུར་པའི་སེམས་ཅན་རྣམས་ལ་སྒྲུབ་པར་བྱེད་དོ། །")))
  (should-not (bcat-handout--verse-p nil nil '("སྐྱེ་བ་དང་།" "མངོན་པར་རྫོགས་པར་བྱང་ཆུབ་པ་དང་།")))
  (should-not (bcat-handout--verse-p nil nil nil)))

(ert-deftest bcat-handout-prose-runs-on ()
  "The lines of a prose text as running text: the lines in their script
one after the other, then their transcriptions — a part without text
left out."
  (should (equal '((running-devanagari . "अथ पञ्चमः श्लोकः । अनेन साधयति ।")
                   (running-iast . "atha pañcamaḥ ślokaḥ / anena sādhayati /"))
                 (bcat-handout--prose '(("अथ पञ्चमः श्लोकः ।" . "atha pañcamaḥ ślokaḥ /")
                                        ("  अनेन साधयति ।\n" . "anena sādhayati /"))
                                      'running-devanagari 'running-iast)))
  (should (equal '((running-uchen . "ཀ།") (running-wylie))
                 (bcat-handout--prose '(("ཀ།" . nil) (nil . "")) 'running-uchen 'running-wylie)))
  (should (equal '((running-uchen) (running-wylie))
                 (bcat-handout--prose nil 'running-uchen 'running-wylie))))

(ert-deftest bcat-handout-prose-sentence-runs-on ()
  "A prose sentence of a Sanskrit source (TĀ 1008, the Viveka) in Part 1:
its Devanāgarī as a block of running text, then its IAST — no verse
block; the śloka beside it (1007, not marked in the source) keeps its
lines (`bcat-handout-single-language-sanskrit')."
  (bcat-sentence-test--with-sa-source
    (bcat-sentence-test--create-n src 1008)
    (let* ((text (plist-get (bcat-handout-text (tibetan-sentence--filepath 1008 folder src)) :text))
           (part1 (bcat-handout-test--between text "^\\* Reading$" "^\\* ")))
      (should (string-match-p
               (concat "^\\*\\*\\* Sanskrit\n#\\+begin_bcatnagari\n[ऀ-ॿ ]+\n#\\+end_bcatnagari\n\n"
                       "iha khalu śāstrādāv alaukikāśīrvādamukhena parāmṛśati\n")
               part1))
      (should-not (string-match-p "begin_verse" part1)))))

(defconst bcat-handout-test--lemma-items
  (let ((item (lambda (n &rest parts)
                `((head . ,(format "%d" n)) (doc . "/c/comm.org")
                  (parts . ,(mapcar (lambda (p)
                                      `((uchen . ,(upcase (car p))) (wylie . ,(car p)) (lemma-p . ,(cdr p))))
                                    parts))
                  (item-translation . ,(format "T%d." n))))))
    (list (funcall item 1 '("intro" . nil) '("pada-a" . t))
          (funcall item 2 '("pada-b" . t))
          (funcall item 3 '("so he says" . nil) '("explained" . nil))
          (funcall item 4 '("pada-c" . t))
          (funcall item 5 '("explained again" . nil))
          (funcall item 6 '("from a sutra" . nil) '("pada-d" . t))
          (funcall item 7 '("pada-e" . t))
          (funcall item 8 '("so he says too" . nil))))
  "Eight sentences of a commentary: the verse is taken up three times —
in 1–2 (after an introduction), in 4, in 6–7 (after an introduction).")

(ert-deftest bcat-handout-commentary-paragraphs ()
  "Carsten 3.12. (Runde 5): the running text of a commentary has a new
paragraph where the commentary takes up a line of the verse — at the
bold places.  The paragraphs are the same in Uchen, Wylie and
translation, so that a place is found across them: they begin with the
SENTENCE in which the verse is taken up anew (its translation is one
piece) — pādas quoted one after the other are one place."
  (let ((running (bcat-handout--running bcat-handout-test--lemma-items)))
    (should (equal (concat "intro pada-a pada-b so he says explained\n\n"
                           "pada-c explained again\n\n"
                           "from a sutra pada-d pada-e so he says too")
                   (alist-get 'running-wylie running)))
    (should (equal (concat "INTRO *PADA-A* *PADA-B* SO HE SAYS EXPLAINED\n\n"
                           "*PADA-C* EXPLAINED AGAIN\n\n"
                           "FROM A SUTRA *PADA-D* *PADA-E* SO HE SAYS TOO")
                   (alist-get 'running-uchen running)))
    (should (equal "T1. T2. T3.\n\nT4. T5.\n\nT6. T7. T8."
                   (alist-get 'tibetan-translation running))))
  ;; the place in the block print runs on over the paragraphs: a mark
  ;; where the line changes, none because a paragraph begins
  (let* ((items (mapcar (lambda (item)
                          (cons (cons 'parts
                                      (mapcar (lambda (p) (cons (cons 'folio "D1a1") p))
                                              (alist-get 'parts item)))
                                item))
                        bcat-handout-test--lemma-items))
         (running (bcat-handout--running items)))
    (should (equal (concat "@@latex:\\bcatfolio{D1a1}@@ intro pada-a pada-b so he says explained\n\n"
                           "pada-c explained again\n\n"
                           "from a sutra pada-d pada-e so he says too")
                   (alist-get 'running-wylie running)))))

(ert-deftest bcat-handout-sigla-of-the-document ()
  "3.12. (MSA IX.64, „Translations compared“: „L, Lé :: L: … / Lé: …“ —
L is the siglum of the edition in the heading of the unit, Lévi 1907;
Lévi 1911 is Lé in the course's sigla).  The sigla of a comparison are
the fetch's own, from the names of the references.  For print they are
the document's: the file its source names with #+TIBETAN_SIGLA: gives a
reference its siglum („#+CAT_SIGLUM: Lé = Lévi 1911“), and the sigla of
its list are taken."
  (let* ((dir (file-name-as-directory (make-temp-file "bcat-sigla-" t)))
         (src (expand-file-name "msa-cat.org" dir))
         (names '("Thurman 2004" "Lévi 1911" "Lévi 1911 (engl.)" "DharmaMitra"))
         (points (concat "***** <<point-1>>1. /mahāmāyo/ (⟦306⟧)\n"
                         "- L, Lé :: L: „a de grandes magies“ / Lé: „has great magics“\n"
                         "- T :: „is the great art“\n- C :: „is the great magic“\n\n"
                         "*L, Lé — doubtful:* the Tibetan reads /thabs chen/.")))
    (unwind-protect
        (progn
          (with-temp-file src (insert "#+TITLE: MSA\n#+TIBETAN_SIGLA: siglen.org\n\n* Text\n"))
          (with-temp-file (expand-file-name "siglen.org" dir)
            (insert "#+TITLE: Sigla\n#+CAT_SIGLUM: Lé = Lévi 1911\n#+CAT_SIGLUM: Lé-e = Lévi 1911 (engl.)\n\n"
                    "*Editions*\n- L :: Lévi, Sylvain (1907).\n- D4026 :: Derge.\n\n"
                    "*Translations*\n- Lé :: Lévi, Sylvain (1911).\n"))
          (should (equal (concat "***** <<point-1>>1. /mahāmāyo/ (⟦306⟧)\n"
                                 "- Lé, Lé-e :: Lé: „a de grandes magies“ / Lé-e: „has great magics“\n"
                                 "- T :: „is the great art“\n- C :: „is the great magic“\n\n"
                                 "*Lé, Lé-e — doubtful:* the Tibetan reads /thabs chen/.")
                         (bcat-handout--print-sigla points names nil src)))
          ;; a reference renamed since the fetch has the siglum of its name of now
          (should (equal "- Lé :: „a“"
                         (bcat-handout--print-sigla "- L :: „a“" '("Lévi 1911 (frz.)")
                                                    '(("Lévi 1911 (frz.)" . "Lévi 1911")) src)))
          ;; the readings have a siglum the names do not give (the
          ;; references are not those of the fetch): nothing is touched
          (should (equal "- L, X :: „a“" (bcat-handout--print-sigla "- L, X :: „a“" names nil src)))
          (should-not (bcat-handout--print-sigla nil names nil src))
          ;; a source without sigla of its own: as it is
          (with-temp-file src (insert "#+TITLE: MSA\n\n* Text\n"))
          (should (equal points (bcat-handout--print-sigla points names nil src))))
      (delete-directory dir t))))

(ert-deftest bcat-handout-comparison-in-the-sigla-of-the-document ()
  "The whole way: the points for the discussion of a sentence file stand
in the handout under the sigla of its document; the file keeps the
fetch's."
  (bcat-commentary-test--with-msa
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-sentence-test--fetch-n src 36))
    (let ((file (tibetan-sentence--filepath 36 folder src))
          (coding-system-for-write 'utf-8-unix))
      ;; the fetch left a point: Thurman as T
      (with-temp-buffer
        (insert-file-contents file)
        (goto-char (point-min))
        (re-search-forward "^\\*Thurman 2004:\\* .*\n")
        (insert "\n*** Discussion points\n**** <<point-1>>1. /candrabimbam/ (⟦92⟧)\n"
                "- T :: „the reflection of the moon“\n- C :: „the image of the moon“\n\n"
                "*T — doubtful:* /bimba/ is the disc.\n")
        (write-region nil nil file nil 'silent))
      ;; the document: Thurman is Th
      (with-temp-buffer
        (insert-file-contents src)
        (insert "#+TIBETAN_SIGLA: siglen.org\n")
        (write-region nil nil src nil 'silent))
      (with-temp-file (expand-file-name "siglen.org" (file-name-directory src))
        (insert "#+CAT_SIGLUM: Th = Thurman 2004\n- Th :: Thurman 2004\n"))
      (let ((text (plist-get (bcat-handout-text file) :text)))
        (should (string-match-p "^- Th :: „the reflection of the moon“$" text))
        (should (string-match-p "^\\*Th — doubtful:\\* /bimba/ is the disc\\.$" text))
        (should-not (string-match-p "^- T :: \\|^\\*T — " text)))
      (should (string-match-p "^- T :: " (with-temp-buffer (insert-file-contents file) (buffer-string)))))))

(ert-deftest bcat-handout-sigla-of-the-document-in-a-list-with-names ()
  "5.12., review of MSA IX.64 (the Tibetan verse, point 1): the answer
listed „C, D, P, Dharmachakra 2014 (verse), Padmakara 2018 (verse) ::“ —
sigla and, once more, two of their names.  The names were taken for
sigla the fetch does not have, so nothing in that file was exchanged:
its unit stood in the handout under T, L, Lé beside units under Th, Lé,
Lé-e (L the edition Lévi 1907 there, D the Derge print).  A name of the
references in a list of sigla is known; for print it is its siglum, and
a siglum stands once.  A name in running text stays a name."
  (let* ((dir (file-name-as-directory (make-temp-file "bcat-sigla-" t)))
         (src (expand-file-name "msa-cat.org" dir))
         (names '("Thurman 2004" "Dharmachakra 2014 (verse)" "Padmakara 2018 (verse)"
                  "Lévi 1911" "Lévi 1911 (engl.)" "DharmaMitra"))
         (points (concat "***** <<point-1>>1. /thabs chen/ (⟦498⟧)\n"
                         "- C, D, P, Dharmachakra 2014 (verse), Padmakara 2018 (verse) :: „great means for liberation“\n"
                         "- T :: „great art for the deliverance“\n"
                         "- L :: „a de grandes magies“ / „has great magics“\n"
                         "- Lé :: „has great magics“\n\n"
                         "*T, L — doubtful:* the Tibetan reads /thabs chen/."
                         " Better: „great means“ (Dharmachakra 2014 (verse), C).")))
    (unwind-protect
        (progn
          (with-temp-file src (insert "#+TITLE: MSA\n#+TIBETAN_SIGLA: siglen.org\n\n* Text\n"))
          (with-temp-file (expand-file-name "siglen.org" dir)
            (insert "#+TITLE: Sigla\n#+CAT_SIGLUM: Lé = Lévi 1911\n#+CAT_SIGLUM: Lé-e = Lévi 1911 (engl.)\n"
                    "#+CAT_SIGLUM: Th = Thurman 2004\n#+CAT_SIGLUM: Dh = Dharmachakra 2014 (verse)\n"
                    "#+CAT_SIGLUM: Pa = Padmakara 2018 (verse)\n\n"
                    "*Editions*\n- L :: Lévi, Sylvain (1907).\n- D4026 :: Derge.\n"))
          (should (equal (concat "***** <<point-1>>1. /thabs chen/ (⟦498⟧)\n"
                                 "- C, Dh, Pa :: „great means for liberation“\n"
                                 "- Th :: „great art for the deliverance“\n"
                                 "- Lé :: „a de grandes magies“ / „has great magics“\n"
                                 "- Lé-e :: „has great magics“\n\n"
                                 "*Th, Lé — doubtful:* the Tibetan reads /thabs chen/."
                                 " Better: „great means“ (Dharmachakra 2014 (verse), C).")
                         (bcat-handout--print-sigla points names nil src)))
          ;; a name without its qualifier is that reference; a list of a name alone
          (should (equal "- Dh :: „a“" (bcat-handout--print-sigla "- Dharmachakra 2014 :: „a“" names nil src)))
          ;; what is neither a siglum of the fetch nor a name of its references: nothing is touched
          (should (equal "- T, Nagao 2007 :: „a“"
                         (bcat-handout--print-sigla "- T, Nagao 2007 :: „a“" names nil src)))
          ;; a line that belongs to the points — „Discuss:“ at a segment,
          ;; the decisions — goes by their lists
          (should (equal "/thabs chen/ — Th: „great art“ · Lé: „a de grandes magies“; here: „great means“"
                         (bcat-handout--print-sigla
                          "/thabs chen/ — T: „great art“ · L: „a de grandes magies“; here: „great means“"
                          names nil src points)))
          (should (equal "/x/ — T: „a“"
                         (bcat-handout--print-sigla "/x/ — T: „a“" names nil src "- T, X :: „a“"))))
      (delete-directory dir t))))

(ert-deftest bcat-handout-discuss-and-decisions-in-the-sigla-of-the-document ()
  "5.12., review of MSA IX.64–65: the points for the discussion stood in
the handout under the sigla of the document (Th, Dh, Pa, Lé, Lé-e), the
lines that lead to them under the fetch's — „Discuss: … — T: … · L: …“
at the segment, „Decisions: … as in C, L, Lé, and P“ —, L being the
edition there and D the Derge print.  What names the readings of a
point is in the sigla of its points; the file keeps the fetch's."
  (bcat-commentary-test--with-msa
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-sentence-test--fetch-n src 36))
    (let ((file (tibetan-sentence--filepath 36 folder src))
          (coding-system-for-write 'utf-8-unix))
      (with-temp-buffer
        (insert-file-contents file)
        (goto-char (point-min))
        (re-search-forward "^→ Just as the image of the moon\n")
        (insert "\n*Discuss:* /candrabimbam/ — T: „the reflection of the moon“; here: „the image of the moon“"
                " (→ [[point-1][point 1]])\n")
        (re-search-forward "^\\*\\* Translation\n")
        (insert "*Decisions:* On point 1: T's „reflection“ is possible; the disc as in C.\n\n")
        (re-search-forward "^\\*Thurman 2004:\\* .*\n")
        (insert "\n*** Discussion points\n**** <<point-1>>1. /candrabimbam/ (⟦92⟧)\n"
                "- T :: „the reflection of the moon“\n- C :: „the image of the moon“\n\n"
                "*T — doubtful:* /bimba/ is the disc.\n")
        (write-region nil nil file nil 'silent))
      (with-temp-buffer
        (insert-file-contents src)
        (insert "#+TIBETAN_SIGLA: siglen.org\n")
        (write-region nil nil src nil 'silent))
      (with-temp-file (expand-file-name "siglen.org" (file-name-directory src))
        (insert "#+CAT_SIGLUM: Th = Thurman 2004\n- Th :: Thurman 2004\n"))
      (let ((text (plist-get (bcat-handout-text file) :text)))
        (should (string-match-p "/candrabimbam/ — Th: „the reflection of the moon“; here:" text))
        (should (string-match-p "On point 1: Th's „reflection“ is possible; the disc as in C\\." text))
        (should-not (string-match-p "— T: \\|T's " text)))
      (should (string-match-p "— T: „the reflection" (with-temp-buffer (insert-file-contents file) (buffer-string)))))))

(ert-deftest bcat-handout-condensed-in-the-sigla-of-the-document ()
  "5.12., review of MSA IX.64–65 (the sigla, what was left): the
questions of „Worum es geht“ name the translations by the sigla of the
fetch — IX.64: „die Übersetzungen T, D, P folgen der Konjektur, L und
Lé der überlieferten Lesart“ —, and the condensed printed them so,
beside a handout under the sigla of the document (L the edition Lévi
1907 there, D the Derge print).  The condensed is print like the
handout: what it says of the translations stands under the sigla of the
document, by the lists of the file's points
\(`bcat-handout-file-sigla'); so does „Worum es geht“ as a PDF of its
own.  The file keeps the fetch's."
  (bcat-commentary-test--with-msa
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-sentence-test--fetch-n src 36))
    (let ((file (tibetan-sentence--filepath 36 folder src))
          (coding-system-for-write 'utf-8-unix))
      (with-temp-buffer
        (insert-file-contents file)
        (goto-char (point-min))
        (re-search-forward "^\\*Thurman 2004:\\* .*\n")
        (insert "\n*** Discussion points\n**** <<point-1>>1. /candrabimbam/ (⟦92⟧)\n"
                "- T :: „the reflection of the moon“\n- C :: „the image of the moon“\n\n"
                "*T — doubtful:* /bimba/ is the disc.\n")
        (write-region nil nil file nil 'silent))
      (bcat-sentence-test--put-overview
       file "* Text"
       (concat "*Fragen:*\n- Scheibe oder Spiegelbild?"
               " (Die Übersetzungen divergieren: T sagt „reflection“, C „image“.)"))
      (with-temp-buffer
        (insert-file-contents src)
        (insert "#+TIBETAN_SIGLA: siglen.org\n")
        (write-region nil nil src nil 'silent))
      (with-temp-file (expand-file-name "siglen.org" (file-name-directory src))
        (insert "#+CAT_SIGLUM: Th = Thurman 2004\n- Th :: Thurman 2004\n"))
      (let ((text (bcat-export--condensed-text file)))
        (should (string-match-p "divergieren: Th sagt „reflection“, C „image“" text))
        (should-not (string-match-p "divergieren: T sagt" text)))
      (let ((text (plist-get (bcat-export-views file) :overview)))
        (should (string-match-p "divergieren: Th sagt „reflection“, C „image“" text))
        (should-not (string-match-p "divergieren: T sagt" text)))
      (should (string-match-p "divergieren: T sagt"
                              (with-temp-buffer (insert-file-contents file) (buffer-string)))))))

(ert-deftest bcat-handout-particles-in-italics ()
  "3.12. (IX.64 p. 15: =la=, ~she na~ in Structure stood in typewriter
type): the handout asks the export for italics — its particles like its
other Wylie words (#+CAT_VERBATIM: italic, `bcat-export-pdf')."
  (bcat-handout-test--with-msa-handout
    (should (string-match-p "^#\\+CAT_VERBATIM: italic$" text))))

;; ----------------------------------------------------------------------------
;; The list of sigla at the end (3.12., Runde 6)
;; ----------------------------------------------------------------------------

(ert-deftest bcat-handout-sigla-list ()
  "The list of sigla of a document, for the end of its handout: the body
of the file its source names with #+TIBETAN_SIGLA:, as the old handout
prints it — org as it was written, keyword and comment lines dropped
\(the #+CAT_SIGLUM: lines of the comparison among them).  A heading in
it stands one level down, under the handout's own; a bold line is no
heading.  nil without such a file, and when it has no text."
  (let* ((dir (file-name-as-directory (make-temp-file "bcat-sigla-" t)))
         (src (expand-file-name "Sanskrit/msa-cat.org" dir))
         (list (expand-file-name "Resources/siglen.org" dir))
         (coding-system-for-write 'utf-8-unix))
    (unwind-protect
        (progn
          (make-directory (expand-file-name "Sanskrit" dir) t)
          (make-directory (expand-file-name "Resources" dir) t)
          (with-temp-file src (insert "#+TITLE: MSA\n\n* Text\n"))
          (should-not (bcat-handout-sigla src))
          (with-temp-file src (insert "#+TITLE: MSA\n#+TIBETAN_SIGLA: ../Resources/siglen.org\n\n* Text\n"))
          ;; named, but not there
          (should-not (bcat-handout-sigla src))
          (with-temp-file list
            (insert "#+TITLE: Sigla\n# for the one who keeps the file\n#+CAT_SIGLUM: Th = Thurman 2004\n\n"
                    "*Editions*\n- L :: Lévi, Sylvain (1907).\n\n"
                    "* Further\n- Th :: Thurman, Robert (2004).\n"))
          (should (equal (concat "*Editions*\n- L :: Lévi, Sylvain (1907).\n\n"
                                 "** Further\n- Th :: Thurman, Robert (2004).")
                         (bcat-handout-sigla src)))
          ;; nothing but lines for the tool
          (with-temp-file list (insert "#+TITLE: Sigla\n#+CAT_SIGLUM: Th = Thurman 2004\n"))
          (should-not (bcat-handout-sigla src))
          (should-not (bcat-handout-sigla nil)))
      (delete-directory dir t))))

(ert-deftest bcat-handout-sigla-name-the-own-translation ()
  "6.12. (Prüfung MSA IX.64/65, Runde 2): „C“ stands throughout the
comparison of a handout — „Better: … (Dh, Pa, C)“, „C, Pa, Lé-e“ — for
the translation the handout itself gives, and the list of sigla at its
end did not have it (the sentence file says „Sigla: C = …“ above its
table; the handout prints the document's list instead).  For a handout
— a language is given — the list of a document that declares sigla for
the comparison names C too, in the handout's language, after its last
entry; a list that has C itself stays as written, and so does one
without sigla for the comparison."
  (let* ((dir (file-name-as-directory (make-temp-file "bcat-sigla-" t)))
         (src (expand-file-name "Sanskrit/msa-cat.org" dir))
         (list (expand-file-name "Resources/siglen.org" dir))
         (coding-system-for-write 'utf-8-unix))
    (unwind-protect
        (progn
          (make-directory (expand-file-name "Sanskrit" dir) t)
          (make-directory (expand-file-name "Resources" dir) t)
          (with-temp-file src (insert "#+TITLE: MSA\n#+TIBETAN_SIGLA: ../Resources/siglen.org\n\n* Text\n"))
          (with-temp-file list
            (insert "#+TITLE: Sigla\n#+CAT_SIGLUM: Th = Thurman 2004\n\n"
                    "*Editions*\n- L :: Lévi, Sylvain (1907).\n\n"
                    "*Translations*\n- Th :: Thurman, Robert (2004).\n"))
          (should (equal (concat "*Editions*\n- L :: Lévi, Sylvain (1907).\n\n"
                                 "*Translations*\n- Th :: Thurman, Robert (2004).\n"
                                 "- C :: The translation of this handout.")
                         (bcat-handout-sigla src "en")))
          (should (string-suffix-p "\n- C :: Die Übersetzung dieses Handouts." (bcat-handout-sigla src "de")))
          ;; the list as written, for who asks without a language
          (should (string-suffix-p "- Th :: Thurman, Robert (2004)." (bcat-handout-sigla src)))
          ;; after a paragraph: a list of its own
          (with-temp-file list
            (insert "#+CAT_SIGLUM: Th = Thurman 2004\n\n- Th :: Thurman, Robert (2004).\n\nAll else by name.\n"))
          (should (string-suffix-p "All else by name.\n\n- C :: The translation of this handout."
                                   (bcat-handout-sigla src "en")))
          ;; C in the list already: as written
          (with-temp-file list
            (insert "#+CAT_SIGLUM: Th = Thurman 2004\n\n- C :: Our class translation.\n- Th :: Thurman, Robert (2004).\n"))
          (should (equal "- C :: Our class translation.\n- Th :: Thurman, Robert (2004)."
                         (bcat-handout-sigla src "en")))
          ;; no sigla for the comparison: no C
          (with-temp-file list (insert "*Editions*\n- L :: Lévi, Sylvain (1907).\n"))
          (should (equal "*Editions*\n- L :: Lévi, Sylvain (1907)." (bcat-handout-sigla src "en"))))
      (delete-directory dir t))))

(ert-deftest bcat-handout-sigla-at-the-end ()
  "Carsten 3.12. (through the MSA session): the list of sigla stands at
the end of the handout in two parts — after Part 2 and, where there are
any, Further reading and Notes —, under the handout's word (en „Sigla“,
de „Siglen“); the bar at the foot jumps to it.  4.12., after reading
msa-IX.64.pdf: on a page of its own (on 3.12. it ran on after what
stood before it).  A document without a list: no part, no jump."
  (bcat-commentary-test--with-msa
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-sentence-test--fetch-n src 36))
    (let ((file (tibetan-sentence--filepath 36 folder src))
          (coding-system-for-write 'utf-8-unix))
      ;; a note of his own: the handout has its part Notes
      (with-temp-buffer
        (insert-file-contents file)
        (goto-char (point-min))
        (re-search-forward "^\\* My Notes\n")
        (insert "A note of mine.\n")
        (write-region nil nil file nil 'silent))
      (let ((text (plist-get (bcat-handout-text file) :text)))
        (should (equal '("Reading" "Philological analysis" "Notes") (bcat-handout-test--headings text 1)))
        (should-not (string-match-p (regexp-quote "\\hyperref[sigla]") text)))
      ;; the document gets its list
      (with-temp-buffer
        (insert-file-contents src)
        (insert "#+TIBETAN_SIGLA: ../Resources/siglen.org\n")
        (write-region nil nil src nil 'silent))
      (make-directory (expand-file-name "Resources" dir) t)
      (with-temp-file (expand-file-name "Resources/siglen.org" dir)
        (insert "#+TITLE: Sigla\n# for the one who keeps the file\n#+CAT_SIGLUM: Th = Thurman 2004\n\n"
                "*Editions*\n- L :: Lévi, Sylvain (1907).\n- D4026 :: sDe-dge, phi.\n\n"
                "*Translations*\n- Th :: Thurman, Robert (2004).\n"))
      (let* ((text (plist-get (bcat-handout-text file) :text))
             (sigla (bcat-handout-test--between text "^\\* Sigla$" "^\\* ")))
        (should (equal '("Reading" "Philological analysis" "Notes" "Sigla")
                       (bcat-handout-test--headings text 1)))
        (should (string-prefix-p
                 (concat "* Sigla\n:PROPERTIES:\n:CUSTOM_ID: sigla\n:END:\n"
                         "*Editions*\n- L :: Lévi, Sylvain (1907).\n- D4026 :: sDe-dge, phi.\n\n"
                         "*Translations*\n- Th :: Thurman, Robert (2004).\n")
                 sigla))
        ;; no line for the tool in it
        (should-not (string-match-p "CAT_SIGLUM\\|keeps the file" text))
        ;; on a page of its own
        (should (string-match-p (regexp-quote "\n#+LATEX: \\clearpage\n* Sigla\n") text))
        ;; the bar: the two parts, then the list
        (should (string-match-p
                 (regexp-quote "\\hyperref[ana-u3]{Sthiramati}\\quad|\\quad \\hyperref[sigla]{Sigla}}") text))
        (should (bcat-handout-test--targets-resolve text)))
      (let* ((bcat-handout-language "de")
             (text (plist-get (bcat-handout-text file) :text)))
        (should (equal "Siglen" (car (last (bcat-handout-test--headings text 1)))))
        (should (string-match-p (regexp-quote "\\hyperref[sigla]{Siglen}") text))))))

;; ----------------------------------------------------------------------------
;; The references when the handout is set: verse and bhāṣya apart (3.12.)
;; ----------------------------------------------------------------------------

(ert-deftest bcat-handout-references-verse-and-bhasya ()
  "Carsten 3.12. („alle angehen“): the handout reads the reference
translations when it is set, from the reference files — not the copy the
fetch left in the sentence file —, and parts each block at its marks:
the verse part under the verse, the bhāṣya part under the unit Bhāṣya,
in „Translations“ of its own; the marks are not printed.  A reference
added by hand to the sentence file stays (after those of the files), a
machine's is last."
  (bcat-commentary-test--with-msa
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-sentence-test--fetch-n src 36))
    (let ((file (tibetan-sentence--filepath 36 folder src))
          (coding-system-for-write 'utf-8-unix))
      (with-temp-file (expand-file-name "Sanskrit/refs.org" dir)
        (insert "#+TITLE: References\n\n** Sentence 36\n*** Thurman 2004\n"
                "Bhāṣya: [T IX.16] The fifth verse shows it by an example.\n\n"
                "Verse: [T IX.16] Just as the moon is not seen in a broken pot.\n\n"
                "Bhāṣya: The broken pot is the being who is no vessel.\n\n"
                "*** Padmakara 2018\nAs in a broken vessel no moon appears.\n"))
      (bcat-sentence--add-compared file "Nagao 1958" "Wie der Mond im zerbrochenen Gefäß.")
      (let* ((text (plist-get (bcat-handout-text file) :text))
             (part1 (bcat-handout-test--between text "^\\* Reading$" "^\\* "))
             (verse (bcat-handout-test--between part1 "^\\*\\* 1 Verse" "^\\*\\* "))
             (bhasya (bcat-handout-test--between part1 "^\\*\\* 2 Bhāṣya" "^\\*\\* ")))
        (should (string-match-p
                 (regexp-quote (concat "**** Reference translations\n"
                                       "*Thurman 2004:* [T IX.16] Just as the moon is not seen in a broken pot.\n\n"
                                       "*Padmakara 2018:* As in a broken vessel no moon appears.\n\n"
                                       "*Nagao 1958:* Wie der Mond im zerbrochenen Gefäß.\n\n"
                                       "*DharmaMitra:* Inexpressible"))
                 verse))
        ;; not the copy of the fetch, not the bhāṣya part, no mark
        (should-not (string-match-p "cannot be seen in a broken water pot" part1))
        (should-not (string-match-p "The fifth verse shows\\|no vessel\\.$" verse))
        (should-not (string-match-p "^\\(?:\\*[^*\n]+:\\* \\)?\\(?:Verse\\|Bhāṣya\\): " part1))
        ;; the bhāṣya: its two parts in their order, under its own Translations
        (should (equal '("Sanskrit" "Tibetan" "Translations") (bcat-handout-test--headings bhasya 3)))
        (should (equal '("Reference translations") (bcat-handout-test--headings bhasya 4)))
        (should (string-match-p
                 (regexp-quote (concat "*** Translations\n**** Reference translations\n"
                                       "*Thurman 2004:* [T IX.16] The fifth verse shows it by an example.\n\n"
                                       "The broken pot is the being who is no vessel.\n"))
                 bhasya))
        (should-not (string-match-p "Padmakara\\|Nagao\\|DharmaMitra" bhasya))
        (should (bcat-handout-test--targets-resolve text))))))

(ert-deftest bcat-handout-share-references ()
  "The reference translations of the text between its unit and the unit
of its bhāṣya: with a unit Bhāṣya the text keeps the verse part, the
bhāṣya part goes there — after the bhāṣya's own references, whole, when
it is a sentence file of its own (AS) —; without one, or with nothing
marked for it, the text has its blocks whole."
  (let ((first '((references . "V") (bhasya-references . "B") (references-whole . "W"))))
    (let ((shared (bcat-handout--share-references first '((heading . "2 Bhāṣya")))))
      (should (equal "V" (alist-get 'references (car shared))))
      (should (equal "B" (alist-get 'references (cdr shared)))))
    (let ((shared (bcat-handout--share-references
                   first '((references . "own verse") (bhasya-references . "own b") (references-whole . "OWN")))))
      (should (equal "V" (alist-get 'references (car shared))))
      (should (equal "OWN\n\nB" (alist-get 'references (cdr shared)))))
    (let ((shared (bcat-handout--share-references first nil)))
      (should (equal "W" (alist-get 'references (car shared))))
      (should-not (cdr shared))))
  (let ((shared (bcat-handout--share-references '((references . "V") (references-whole . "W"))
                                                '((heading . "2 Bhāṣya")))))
    (should (equal "W" (alist-get 'references (car shared))))
    (should (equal "2 Bhāṣya" (alist-get 'heading (cdr shared))))
    (should-not (alist-get 'references (cdr shared)))))

(ert-deftest bcat-handout-references-renamed-block ()
  "A block of the reference file renamed after the fetch, its text
unchanged („Dharmachakra 2014 (Vers)“ → „… (verse)“): once among the
references, under its new name — the copy in the sentence file is no
reference added by hand —, and the snippets of the fetch at the
segments carry the new name too."
  (bcat-commentary-test--with-msa
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-sentence-test--fetch-n src 36))
    (let ((file (tibetan-sentence--filepath 36 folder src))
          (coding-system-for-write 'utf-8-unix))
      (with-temp-file (expand-file-name "Sanskrit/refs.org" dir)
        (insert "#+TITLE: Thurman\n\n** Sentence 36\n*** Thurman 2004 (verse)\n"
                "Just as the reflection of the moon cannot be seen in a broken water pot, so the buddha's reflection is not seen in evil beings.\n"))
      (let* ((text (plist-get (bcat-handout-text file) :text))
             (case-fold-search nil))
        (should (string-match-p "^\\*Thurman 2004 (verse):\\* Just as the reflection of the moon cannot be seen" text))
        (should (string-match-p "^\\*Thurman 2004 (verse):\\* Just as the reflection of the moon \\\\\\\\$" text))
        (should-not (string-match-p "^\\*Thurman 2004:\\*" text))))))

(ert-deftest bcat-handout-references-without-bhasya-unit ()
  "A handout without a unit Bhāṣya keeps the whole block at its one
unit — every paragraph in the order of the file, without the marks; a
source without reference files shows what its sentence file has."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--with-stubs bcat-sentence-test--answer
      (bcat-sentence-test--fetch src))
    (let ((file (tibetan-sentence--filepath 9 folder src))
          (coding-system-for-write 'utf-8-unix))
      (with-temp-file (expand-file-name "refs.org" dir)
        (insert "#+TITLE: Lindtner\n\n** Sentence 9\n*** Lindtner 1981\n"
                "Verse: [It is also] inexpressible.\n\nBhāṣya: His note on it.\n"))
      (should (string-match-p
               (regexp-quote "*Lindtner 1981:* [It is also] inexpressible.\n\nHis note on it.\n")
               (plist-get (bcat-handout-text file) :text)))
      ;; no reference file any more: the copy of the sentence file
      (delete-file (expand-file-name "refs.org" dir))
      (should (string-match-p "^\\*Lindtner 1981:\\* \\[It is also\\] inexpressible (avācya)"
                              (plist-get (bcat-handout-text file) :text))))))

(defun bcat-handout-test--bhasya-unit (tibetan-answer)
  "Part 1 of the unit Bhāṣya of the MSA fixture's verse IX.16, fetched
with a Sanskrit answer that translates the bhāṣya and TIBETAN-ANSWER."
  (bcat-commentary-test--with-msa
    (let ((sa (replace-regexp-in-string
               "\"bhasya_hint\": "
               "\"bhasya_translation\": \"Now the fifth verse: by this fifth one …\", \"bhasya_hint\": "
               bcat-commentary-test--verse-answer-sa t t)))
      (bcat-sentence-test--with-stubs
          (lambda (kind)
            (cond ((equal kind "bcat-tibetan") tibetan-answer)
                  ((string-prefix-p "bcat-commentary" kind) bcat-commentary-test--answer-16)
                  (t sa)))
        (bcat-sentence-test--fetch-n src 36))
      (let ((text (plist-get (bcat-handout-text (tibetan-sentence--filepath 36 folder src)) :text)))
        (bcat-handout-test--between (bcat-handout-test--between text "^\\* Reading$" "^\\* ")
                                    "^\\*\\* 2 Bhāṣya" "^\\*\\* ")))))

(ert-deftest bcat-handout-bhasya-translation-of-the-tibetan ()
  "Carsten 3.12.: the bhāṣya's Tibetan with the translation of the
TIBETAN, once the Tibetan verse file has one of its own (a fetch since
3.12.); the copy of the Sanskrit translation an older file carries is
not shown a second time."
  ;; the Tibetan answer has none (a file of before): the translation of
  ;; the Sanskrit, at the Sanskrit only
  (let ((bhasya (bcat-handout-test--bhasya-unit bcat-commentary-test--verse-answer-bo)))
    (should (string-match-p "^\\*Translation of the Sanskrit:\\* Now the fifth verse" bhasya))
    (should-not (string-match-p "Translation of the Tibetan" bhasya))
    (should (= 1 (with-temp-buffer (insert bhasya) (how-many "Now the fifth verse" (point-min) (point-max))))))
  ;; a fetch since 3.12.: each language with its own
  (let* ((bhasya (bcat-handout-test--bhasya-unit
                  (replace-regexp-in-string
                   "\"rendering\": "
                   "\"bhasya_translation\": \"This fifth one establishes by an example …\", \"rendering\": "
                   bcat-commentary-test--verse-answer-bo t t)))
         (skt (bcat-handout-test--between bhasya "^\\*\\*\\* Sanskrit$" "^\\*\\*\\* "))
         (tib (bcat-handout-test--between bhasya "^\\*\\*\\* Tibetan$" "^\\*\\*\\* ")))
    (should (string-match-p "^\\*Translation of the Sanskrit:\\* Now the fifth verse: by this fifth one …$" skt))
    (should-not (string-match-p "This fifth one establishes" skt))
    (should (string-match-p "^\\*Translation of the Tibetan:\\* This fifth one establishes by an example …$" tib))
    (should-not (string-match-p "Now the fifth verse" tib))))

;; ----------------------------------------------------------------------------
;; Where Sanskrit and Tibetan differ in content (4.12.)
;; ----------------------------------------------------------------------------

(defun bcat-handout-test--differ-text (tibetan-answer &optional lang)
  "The handout text (in LANG) of the MSA fixture's verse IX.16, fetched
with a Sanskrit answer that translates the bhāṣya and TIBETAN-ANSWER."
  (bcat-commentary-test--with-msa
    (let ((sa (replace-regexp-in-string
               "\"bhasya_hint\": "
               "\"bhasya_translation\": \"Now the fifth verse: by this fifth one …\", \"bhasya_hint\": "
               bcat-commentary-test--verse-answer-sa t t)))
      (bcat-sentence-test--with-stubs
          (lambda (kind)
            (cond ((equal kind "bcat-tibetan") tibetan-answer)
                  ((string-prefix-p "bcat-commentary" kind) bcat-commentary-test--answer-16)
                  (t sa)))
        (bcat-sentence-test--fetch-n src 36))
      (let ((bcat-handout-language (or lang bcat-handout-language)))
        (plist-get (bcat-handout-text (tibetan-sentence--filepath 36 folder src)) :text)))))

(ert-deftest bcat-handout-says-where-sanskrit-and-tibetan-differ ()
  "Carsten 4.12. (after reading msa-IX.64.pdf): in Part 1, after the
translation of the Tibetan, a short hint where Sanskrit and Tibetan
differ in content (IX.64 /mahāmāya/ against /thabs chen/) — what the
fetch says in `substantive_difference', for the bhāṣya in
`bhasya_difference'; en „Sanskrit and Tibetan differ“, de „Sanskrit und
Tibetisch weichen ab“.  No hint where the fetch names none; none at a
commentary (it has no Sanskrit); none in Part 2 (the formal differences
stay there)."
  (let* ((verse-d "The Sanskrit speaks of the image (/bimba/) of the Buddha, the Tibetan of his body (/sku/).")
         (bhasya-d "The Tibetan bhāṣya leaves out /pañcamena/.")
         (bo (replace-regexp-in-string
              "\"rendering\": "
              (format (concat "\"bhasya_translation\": \"This fifth one establishes by an example …\", "
                              "\"substantive_difference\": \"%s\", \"bhasya_difference\": \"%s\", \"rendering\": ")
                      verse-d bhasya-d)
              bcat-commentary-test--verse-answer-bo t t))
         (text (bcat-handout-test--differ-text bo))
         (part1 (bcat-handout-test--between text "^\\* Reading$" "^\\* "))
         (part2 (bcat-handout-test--between text "^\\* Philological analysis$" "^\\* "))
         (verse (bcat-handout-test--between part1 "^\\*\\* 1 Verse" "^\\*\\* "))
         (bhasya (bcat-handout-test--between part1 "^\\*\\* 2 Bhāṣya" "^\\*\\* "))
         (comm (bcat-handout-test--between part1 "^\\*\\* 3 Sthiramati" "^\\*\\* ")))
    ;; the verse: in its Tibetan, right after the translation of the Tibetan
    (should (string-match-p
             (regexp-quote (concat "*Translation of the Tibetan:* t\n\n"
                                   "*Sanskrit and Tibetan differ:* " verse-d "\n\n"))
             (bcat-handout-test--between verse "^\\*\\*\\* Tibetan$" "^\\*\\*\\* ")))
    ;; the bhāṣya: likewise
    (should (string-match-p
             (regexp-quote (concat "*Translation of the Tibetan:* This fifth one establishes by an example …\n\n"
                                   "*Sanskrit and Tibetan differ:* " bhasya-d "\n\n"))
             (bcat-handout-test--between bhasya "^\\*\\*\\* Tibetan$" "^\\*\\*\\* ")))
    ;; each once, in Part 1 only
    (should (= 2 (bcat-handout-test--count "Sanskrit and Tibetan differ" text)))
    (should-not (string-match-p "differ:" comm))
    (should-not (string-match-p "differ:\\|of his body (/sku/)\\|leaves out /pañcamena/" part2))
    (should (bcat-handout-test--targets-resolve text))
    ;; German
    (let ((de (bcat-handout-test--differ-text bo "de")))
      (should (string-match-p (regexp-quote (concat "*Sanskrit und Tibetisch weichen ab:* " verse-d "\n")) de))
      (should (= 2 (bcat-handout-test--count "Sanskrit und Tibetisch weichen ab" de)))
      (should-not (string-match-p "Sanskrit and Tibetan differ" de))))
  ;; the fetch names none: no hint
  (should-not (string-match-p "differ"
                              (bcat-handout-test--differ-text bcat-commentary-test--verse-answer-bo))))

;; ----------------------------------------------------------------------------
;; Later commentaries on a verse (Shenga, Mipham)
;; ----------------------------------------------------------------------------

(ert-deftest bcat-handout-later-commentary ()
  "Carsten 3.12. (Zusatzauftrag, MSA IX): Shenga and Mipham comment on
the verse, they do not translate it — their blocks come whole from the
file the source names with #+TIBETAN_SECTION_COMMENTARY_REFS: (the §
of the verse's Section), as an item of its own „Later Tibetan
commentary“ after the reference translations of the VERSE: not among
the references, not at the bhāṣya, not in Part 2.  Without the header
there is no such item."
  (bcat-commentary-test--with-msa
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-sentence-test--fetch-n src 36))
    (let ((file (tibetan-sentence--filepath 36 folder src))
          (coding-system-for-write 'utf-8-unix))
      (should-not (string-match-p "Later Tibetan commentary" (plist-get (bcat-handout-text file) :text)))
      ;; the source names the file, the Section of the verse its § there
      (with-temp-file (expand-file-name "Sanskrit/later.org" dir)
        (insert "#+TITLE: Later commentaries on the verses\n\n* Commentaries\n"
                "** §16\n:PROPERTIES:\n:SECTION: 16\n:VERSE: MSA IX.16\n:END:\n"
                "*** Mipham (Padmakara 2018)\n[IX.16] Just as the moon is not seen in a broken vessel.\n\n"
                "*** Shenga\nThe vessel is the mind stream.\n\n"
                "** §17\n*** Shenga\nOf the next verse.\n"))
      (with-temp-buffer
        (insert-file-contents src)
        (goto-char (point-min))
        (insert "#+TIBETAN_SECTION_COMMENTARY_REFS: later.org\n")
        (re-search-forward "^\\*\\* Section IX\\.16\n")
        (insert ":PROPERTIES:\n:LOPEZ_SECTION: 16\n:END:\n")
        (write-region nil nil src nil 'silent))
      ;; the verse has them, the bhāṣya sentence of the same Section has not
      (should (bcat-handout-later-commentary src 36))
      (should-not (bcat-handout-later-commentary src 37))
      (let* ((text (plist-get (bcat-handout-text file) :text))
             (part1 (bcat-handout-test--between text "^\\* Reading$" "^\\* "))
             (part2 (bcat-handout-test--between text "^\\* Philological analysis$" "^\\* "))
             (verse (bcat-handout-test--between part1 "^\\*\\* 1 Verse" "^\\*\\* "))
             (bhasya (bcat-handout-test--between part1 "^\\*\\* 2 Bhāṣya" "^\\*\\* ")))
        (should (equal '("Reference translations" "Later Tibetan commentary")
                       (bcat-handout-test--headings verse 4)))
        ;; whole, each under its name, in the order of the file
        (should (string-match-p
                 (regexp-quote (concat "**** Later Tibetan commentary\n"
                                       "*Mipham (Padmakara 2018):* [IX.16] Just as the moon is not seen in a broken vessel.\n\n"
                                       "*Shenga:* The vessel is the mind stream.\n"))
                 verse))
        (should-not (string-match-p "Of the next verse" text))
        (should-not (string-match-p "Shenga\\|Mipham"
                                    (bcat-handout-test--between verse "^\\*\\*\\*\\* Reference translations$"
                                                                "^\\*\\*\\*\\* ")))
        (should-not (string-match-p "Shenga\\|Mipham" bhasya))
        (should-not (string-match-p "Shenga\\|Mipham" part2)))
      (let ((bcat-handout-language "de"))
        (should (string-match-p "^\\*\\*\\*\\* Spätere tibetische Kommentare$"
                                (plist-get (bcat-handout-text file) :text)))))))

;; ----------------------------------------------------------------------------
;; The same for every template
;; ----------------------------------------------------------------------------

(ert-deftest bcat-handout-single-language-tibetan ()
  "A Tibetan sentence file alone (Tibetisch V) is one unit: in Part 1
the Tibetan with the translation of the Tibetan — no Sanskrit block —
and the references (its key concepts stand in the condensed, 4.12.); in
Part 2 its segments with their snippets."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--with-stubs bcat-sentence-test--answer
      (bcat-sentence-test--fetch src))
    (let* ((text (plist-get (bcat-handout-text (tibetan-sentence--filepath 9 folder src)) :text))
           (part1 (bcat-handout-test--between text "^\\* Reading$" "^\\* ")))
      (should (equal '("Reading" "Philological analysis") (bcat-handout-test--headings text 1)))
      (should (equal '("1 Verse") (bcat-handout-test--headings part1 2)))
      (should (equal '("Tibetan" "Translations")
                     (bcat-handout-test--headings part1 3)))
      (should (string-match-p (regexp-quote "#+begin_verse\nབརྗོད་དུ་མེད་པ་བལྟར་མེད་པ། །\nbrjod du med pa bltar med pa/ /") part1))
      (should (string-match-p "^\\*Translation of the Tibetan:\\* Indescribable and invisible, immutable and uncompounded$" part1))
      (should (string-match-p "^\\*Lindtner 1981:\\* \\[It is also\\] inexpressible" part1))
      (should (string-match-p "^\\(?:<<tib-38>>\\)?⟦38⟧" text))
      (should (bcat-handout-test--targets-resolve text))
      (let ((case-fold-search nil))
        (dolist (re bcat-handout-test--german)
          (should-not (string-match-p re text)))))))

(ert-deftest bcat-handout-single-language-sanskrit ()
  "A Sanskrit sentence file alone (Tantrāloka) is one unit: the Sanskrit
— Devanāgarī over IAST — with the translation of the Sanskrit, no
Tibetan block."
  (bcat-sentence-test--with-sa-source
    (bcat-sentence-test--with-stubs (bcat-sentence-test--sa-answer)
      (bcat-sentence-test--fetch-n src 1007))
    (let* ((text (plist-get (bcat-handout-text (tibetan-sentence--filepath 1007 folder src)) :text))
           (part1 (bcat-handout-test--between text "^\\* Reading$" "^\\* ")))
      (should (equal '("Reading" "Philological analysis") (bcat-handout-test--headings text 1)))
      (should (equal 1 (length (bcat-handout-test--headings part1 2))))
      (should (member "Sanskrit" (bcat-handout-test--headings part1 3)))
      (should-not (member "Tibetan" (bcat-handout-test--headings part1 3)))
      ;; the lines as the Sanskrit files read them first: the recitation,
      ;; with its pauses (29.10.)
      (should (string-match-p
               (regexp-quote (concat "#+begin_verse\nअत्र मद्वागशक्तापि | यन्नियन्त्रणमुल्लसेत् ।\n"
                                     "atra madvāgaśaktāpi | yanniyantraṇamullaset /\n"))
               part1))
      (should (string-match-p "^\\*Translation of the Sanskrit:\\* " part1))
      (should (string-match-p "^\\*Dyczkowski 2023:\\* Although my speech is powerless" part1))
      (should (string-match-p "^\\(?:<<skt-685>>\\)?⟦685⟧" text))
      (should (bcat-handout-test--targets-resolve text)))))

;; ----------------------------------------------------------------------------
;; The switch
;; ----------------------------------------------------------------------------

(ert-deftest bcat-handout-off-by-default ()
  "Without the switch C-c u H sets the PDFs as before: the dossier of
the verse (Reading, Segments, Grammar …) and the commentary's own
document."
  (should-not bcat-handout-layout)
  (bcat-commentary-test--with-msa
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-sentence-test--fetch-n src 36))
    (bcat-commentary-test--with-export-stubs
      (let ((bcat-export-upload nil))
        (bcat-export-file (tibetan-sentence--filepath 36 folder src))
        (let ((view (cdr (car (last exported)))))
          (should (string-match-p "^\\* Reading$" view))
          (should (string-match-p "^\\* Segments$" view))
          (should-not (string-match-p "^\\* Philological analysis$" view)))))))

(ert-deftest bcat-handout-export-with-the-switch ()
  "With the switch C-c u H sets the handout in two parts, the running
head in its language; a commentary document has no PDF of its own any
more (Carsten 3.12.) — asked for it, the handout of its verse is set."
  (bcat-commentary-test--with-msa
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-sentence-test--fetch-n src 36))
    (let ((bcat-handout-layout 'two-parts)
          (heads '()))
      (bcat-commentary-test--with-export-stubs
        (let ((bcat-export-upload nil))
          (cl-letf* ((stub (symbol-function 'bcat-export-pdf))
                     ((symbol-function 'bcat-export-pdf)
                      (lambda (f &optional head) (push head heads) (funcall stub f head))))
            (bcat-export-file (tibetan-sentence--filepath 36 folder src))
            (let ((view (cdr (cl-find-if (lambda (e) (string-match-p "^\\* Reading$" (cdr e))) exported))))
              (should view)
              (should (equal '("Reading" "Philological analysis") (bcat-handout-test--headings view 1)))
              (should-not (string-match-p "^\\* Segments$" view)))
            (should (cl-some (lambda (h) (and h (string-match-p "· Sentence 36 ·" h))) heads))
            (should (file-exists-p (expand-file-name "Sanskrit/handouts/msa-IX.16.pdf" dir)))
            ;; the commentary document: the handout of its verse, no PDF of its own
            (setq exported nil)
            (bcat-export-file (expand-file-name "comm-IX.16-savbh.org" cfolder))
            (should (cl-some (lambda (e) (string-match-p "^\\* Philological analysis$" (cdr e))) exported))
            (should-not (file-exists-p (expand-file-name "Sanskrit/handouts/msa-IX.16-17-Sthiramati.pdf" dir)))))))))

(ert-deftest bcat-handout-disclaimer-in-its-language ()
  "Carsten 3.12.2026: the notice of the PDFs („For private study …“) —
the handout in two parts is set with it in the language of its own
labels (`bcat-handout-language', else the target language of the
source).  (4.12.: the condensed and the survey of the verse are German
texts and set as such — bcat-survey-and-condensed-all-german.)"
  (bcat-commentary-test--with-msa
    (bcat-sentence-test--with-stubs #'bcat-commentary-test--answers
      (bcat-sentence-test--fetch-n src 36))
    (dolist (lang '("de" "en"))
      (let ((bcat-handout-layout 'two-parts)
            (bcat-handout-language lang)
            (seen '()))
        (bcat-commentary-test--with-export-stubs
          (let ((bcat-export-upload nil))
            (cl-letf* ((stub (symbol-function 'bcat-export-pdf))
                       ((symbol-function 'bcat-export-pdf)
                        (lambda (f &optional head) (push bcat-export-language seen) (funcall stub f head))))
              (bcat-export-file (tibetan-sentence--filepath 36 folder src))
              (should seen)
              (should (equal (list lang) (delete-dups seen))))))))))

(defvar bcat-export--check-labels)

(ert-deftest bcat-handout-sub-headings-need-room ()
  "4.12. (the handout of MSA IX.64, p. 11: „Tibetan“ at the foot of the
page, its text on the next): a sub-heading of a unit — the language in
both parts, „Translations“, „The sentence as a whole“ — begins only
where the page has room for it and some lines under it.  Before each
stands „#+LATEX: \\bcatneed{N}“ (N lines, package needspace); the frame
defines \\bcatneed — nothing right after a heading, where LaTeX itself
allows no break and \\needspace would open one."
  (bcat-handout-test--with-msa-handout
    (let ((seen '()))
      (with-temp-buffer
        (insert text)
        (goto-char (point-min))
        (while (re-search-forward
                "^\\*\\*\\*\\*? \\(Sanskrit\\|Tibetan\\|Translations\\|The sentence as a whole\\)$" nil t)
          (push (match-string 1) seen)
          (save-excursion
            (forward-line -1)
            (should (looking-at "#\\+LATEX: \\\\bcatneed{[0-9]+}$")))))
      ;; the verse of the fixture: both languages in both parts, the
      ;; translations in Part 1, the sentence as a whole in Part 2
      (dolist (name '("Sanskrit" "Tibetan" "Translations" "The sentence as a whole"))
        (should (member name seen)))
      (should (<= 2 (cl-count "Sanskrit" seen :test #'equal)))
      (should (<= 2 (cl-count "Tibetan" seen :test #'equal))))
    (should (string-match-p (regexp-quote "#+LATEX_HEADER: \\usepackage{needspace}") text))
    (should (string-match-p
             (regexp-quote "\\newcommand{\\bcatneed}[1]{\\par\\if@nobreak\\else\\needspace{#1\\baselineskip}\\fi}")
             text)))
  ;; a unit with one language: „The sentence as a whole“ on level 3
  (bcat-sentence-test--with-source
    (bcat-sentence-test--with-stubs bcat-sentence-test--answer
      (bcat-sentence-test--fetch src))
    (let ((text (plist-get (bcat-handout-text (tibetan-sentence--filepath 9 folder src)) :text)))
      (should (string-match-p "^#\\+LATEX: \\\\bcatneed{[0-9]+}\n\\*\\*\\* The sentence as a whole$" text)))))

(ert-deftest bcat-handout-check-label-known-to-the-export ()
  "4.12.2026: the word the handout prints before what the padapāṭha
check found („Check:“, „Prüfen:“ — `bcat-handout--labels') is one the
export knows as the line between a mark ⟦N⟧ and its table
\(`bcat-export--check-labels') — in every language of the handout, so
that a new language cannot part the table of a segment from its mark
unnoticed."
  (should (boundp 'bcat-export--check-labels))
  (dolist (lang bcat-handout--labels)
    (should (member (alist-get 'check (cdr lang))
                    (and (boundp 'bcat-export--check-labels) bcat-export--check-labels)))))

(provide 'bcat-handout-test)
;;; bcat-handout-test.el ends here
