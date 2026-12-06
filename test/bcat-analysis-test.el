;;; bcat-analysis-test.el --- Tests for the C-c u G analysis (template files)  -*- lexical-binding: t; -*-

;;; Commentary:
;; §5.74 step 3a: prompts, the JSON answer, and the template fields
;; built from it.  The golden test feeds a canned answer for bDen
;; sentence 9 (test/fixtures/bcat-analysis-sent-009.json — drawn from
;; the reviewed sample) through the field builder and the tool's
;; Tibetan template: the result must BE the sample.  Pure; no network.

;;; Code:

(require 'ert)
(require 'cl-lib)

(let ((root (expand-file-name ".." (file-name-directory
                                    (or load-file-name buffer-file-name)))))
  (dolist (d '("persist" "analysis" "core" "test/fixtures"))
    (add-to-list 'load-path (expand-file-name d root))))

(require 'bcat-template)
(require 'bcat-analysis)
(require 'tibetan-gloss-table)
(require 'bcat-template-sent-009)
(require 'bcat-template-sent-1007)

(defconst bcat-analysis-test--root
  (expand-file-name ".." (file-name-directory (or load-file-name buffer-file-name))))

(defun bcat-analysis-test--answer ()
  "The canned Claude answer for bDen sentence 9 (JSON text)."
  (with-temp-buffer
    (insert-file-contents
     (expand-file-name "test/fixtures/bcat-analysis-sent-009.json" bcat-analysis-test--root))
    (buffer-string)))

(defun bcat-analysis-test--base ()
  "The rump fields of sentence 9: header, segments (num, wylie), user
slots — what C-c u A knows without AI."
  (let ((fix bcat-template-test--sent-009))
    (cons (cons 'segments (mapcar (lambda (s) (list (assq 'num s) (assq 'uchen s) (assq 'wylie s)))
                                  (alist-get 'segments fix)))
          (cl-remove-if (lambda (c) (memq (car c) '(segments grammar comparison glosses translation)))
                        fix))))

(defconst bcat-analysis-test--refs
  '(("Lindtner 1981" . "[It is also] inexpressible (avācya) and invisible (adraṣṭavya), unchangeable (avikāra) and uncompounded (asaṃskṛta). When a yogi understands it he abandons the obstructions of defilement and cognizable (kleśajñeyāvaraṇa).")
    ("DharmaMitra" . "Inexpressible and invisible, / Unchanging and unconditioned— / When a yogi realizes this, / The obscurations of afflictions and the knowable are abandoned."))
  "The reference translations of sentence 9 as given to the request —
the sentence-level paragraphs are these texts, marked from the parts.")

(ert-deftest bcat-analysis-golden-sentence-009 ()
  "Claude's answer for bDen 9 → template fields → the Tibetan template
= the reviewed sample, character for character: tables without \"?\"
\(particles without a dictionary link), the translation blocks with the
reference parts and the „→“ line, Note/Concepts only where given, the
sentence comparison."
  (let ((bcat-template-directory
         (expand-file-name "Templates/analysis" bcat-analysis-test--root))
        (expected (with-temp-buffer
                    (insert-file-contents
                     (expand-file-name "Templates/analysis/samples/Tibetan.org"
                                       bcat-analysis-test--root))
                    (buffer-string))))
    (should (equal expected
                   (bcat-template-render-named
                    "tibetan"
                    (bcat-analysis-context (bcat-analysis-test--base)
                                           (bcat-analysis-parse (bcat-analysis-test--answer))
                                           bcat-analysis-test--refs))))))

(defun bcat-analysis-test--answer-1007 ()
  "Claude's answer for TĀ sentence 1007 in the Sanskrit contract (drawn
from the reviewed sample, test/fixtures/bcat-analysis-sent-1007.json)."
  (with-temp-buffer
    (insert-file-contents
     (expand-file-name "test/fixtures/bcat-analysis-sent-1007.json" bcat-analysis-test--root))
    (buffer-string)))

(defun bcat-analysis-test--base-1007 ()
  "The rump fields of sentence 1007: header, recitation, segments with
num and samhita, user slots — what C-c u A knows without AI."
  (let ((fix bcat-template-test--sent-1007))
    (cons (cons 'segments (mapcar (lambda (s) (list (assq 'num s) (assq 'samhita s)))
                                  (alist-get 'segments fix)))
          (cl-remove-if (lambda (c) (memq (car c) '(segments grammar comparison glosses translation)))
                        fix))))

(defconst bcat-analysis-test--refs-1007
  '(("Dyczkowski 2023" . "Although my speech is powerless here (in this task), whatever restriction may arise (on one's understanding of the teachings is not my fault, rather) that is (all) the venerable expansion of the Supreme Lord's great bliss (which both hides and reveals the truth). (7)")
    ("DharmaMitra" . "In this matter, whatever unfettered expression may emerge, even though my own voice is powerless, that is the unfolding of the glorious Great Bliss of the Supreme Lord."))
  "The reference translations of sentence 1007 as sent with the request.")

(ert-deftest bcat-analysis-sanskrit-golden-1007 ()
  "Claude's answer for TĀ 1007 (Sanskrit contract) → template fields →
the Sanskrit template = the reviewed sample, character for character:
padapāṭha with vocabulary under * Text, the tables split by width,
Sandhi, Forms and Compounds per segment, a „→“ line per translator."
  (let ((bcat-template-directory
         (expand-file-name "Templates/analysis" bcat-analysis-test--root))
        (expected (with-temp-buffer
                    (insert-file-contents
                     (expand-file-name "Templates/analysis/samples/Sanskrit.org"
                                       bcat-analysis-test--root))
                    (buffer-string))))
    (should (equal expected
                   (bcat-template-render-named
                    "sanskrit"
                    (bcat-analysis-sanskrit-context (bcat-analysis-test--base-1007)
                                                    (bcat-analysis-parse (bcat-analysis-test--answer-1007))
                                                    bcat-analysis-test--refs-1007))))))

(ert-deftest bcat-analysis-sanskrit-prompts ()
  "Sanskrit system prompt: the JSON contract (padapāṭha words with
formation, parts, gloss, form; forms, compounds), the
Devavāṇīpraveśikā terminology (prathama puruṣa = 3rd person), the
escaping rule, the target language; user prompt: context, every
segment as transmitted, the references."
  (let ((sys (bcat-analysis-sanskrit-system-prompt "en"))
        (user (bcat-analysis-sanskrit-user-prompt
               1007 nil
               '((685 "atra madvāgaśaktāpi yanniyantraṇamullaset /")
                 (686 "tatpārameśvaraṃ śrīmanmahānandavijṛmbhitam // 7"))
               '(("Dyczkowski 2023" . "Although my speech"))
               '("Abhinavagupta, Tantrāloka"))))
    (dolist (key '("\"words\"" "\"lemma\"" "\"formation\"" "\"parts\"" "\"gloss\"" "\"form\""
                   "\"forms\"" "\"compounds\"" "\"shift\"" "\"structure\""
                   "\"grammar\"" "\"units\""))
      (should (string-match-p (regexp-quote key) sys)))
    (should (string-match-p "Devavāṇīpraveśikā" sys))
    (should (string-match-p "prathama puruṣa is the 3rd person" sys))
    (should (string-match-p "madvāgaśaktāpi = mad-vāk aśaktā api" sys))
    (should (string-match-p "never a backslash before an apostrophe" sys))
    (should (string-match-p "not its notes" sys))
    (should-not (string-match-p "in full" sys))
    ;; 29.10., TĀ 1007 (first real answer): glosses of 60 characters with
    ;; comments split a segment into five tables; a „Dyczkowski 2023: []“
    ;; line; a sandhi said to be written apart that the text joins.
    (should (string-match-p "at most 30 characters" sys))
    (should (string-match-p "never a line for a translator without marks" sys))
    ;; 5.12.: the sandhi is the tool's (`bcat-sandhi-line')
    (should-not (string-match-p "as it stands in the transmitted text" sys))
    (should (string-match-p "in English" sys))
    (should (string-match-p "in German" (bcat-analysis-sanskrit-system-prompt "de")))
    (should (string-match-p "\\`Abhinavagupta, Tantrāloka" user))
    (should (string-match-p (regexp-quote "[685] atra madvāgaśaktāpi yanniyantraṇamullaset /\n[686] tatpārameśvaraṃ") user))
    (should (string-match-p "=== Dyczkowski 2023 ===\nAlthough my speech" user))))

(ert-deftest bcat-analysis-sanskrit-prompt-tat-imperative ()
  "9.11., TĀ 1009 (Carsten bestätigt über die Tantrāloka-Session):
sphuratāt/vikasatāt kamen als „pres. ppl. + ablative as imperative“,
vācya-Fehler beiseite.  Der Prompt sagt für Analyse (forms, form) und
Wortbildung (formation, parts): Imperativ 2./3. sg. P auf -tāt, der
-tu/-hi im Segenswunsch ersetzt (āśiṣi, Pāṇini 7.1.35), zerlegt als
Präsensstamm + -tāt — kein Partizip, kein Ablativ, kein „vedischer
Optativ“, kein āśīrliṅ (-yāt)."
  (let ((sys (bcat-analysis-sanskrit-system-prompt "en")))
    (should (string-match-p "-tāt" sys))
    (should (string-match-p "sphuratāt" sys))
    (should (string-match-p "Pāṇini 7\\.1\\.35" sys))
    (should (string-match-p "tuhyos tātaṅ āśiṣy anyatarasyām" sys))
    (should (string-match-p "present stem \\+ -tāt" sys))
    (should (string-match-p "sphura- \\+ -tāt" sys))
    (should (string-match-p "never a participle" sys))
    (should (string-match-p "precative, -yāt" sys))
    ;; Analyse und Wortbildung: Regel in beiden Prompt-Varianten.
    (should (string-match-p "-tāt" (bcat-analysis-sanskrit-system-prompt "de" t t)))))

(defconst bcat-analysis-test--split-704
  (concat "{\"segments\": ["
          "{\"num\": 704, \"words\": [{\"word\": \"vigatā\", \"lemma\": \"vi-√gam\", \"gloss\": \"departed\", \"form\": \"ppp. f. nom. sg.\"},"
          " {\"word\": \"malāḥ\", \"lemma\": \"mala\", \"gloss\": \"impurities\", \"form\": \"m. nom. pl.\"}],"
          " \"translation\": \"The impurities have departed.\","
          " \"references\": [{\"name\": \"Dyczkowski 2023\", \"text\": \"Its Impurities have ceased.\"}],"
          " \"shift\": [], \"sandhi\": \"vigatā malāḥ: no change\","
          " \"forms\": [{\"word\": \"vigatā\", \"analysis\": \"ppp.\"}], \"compounds\": [],"
          " \"structure\": \"/vigatā/ [pred.]\", \"note\": \"\", \"concepts\": \"\"},"
          "{\"num\": 704, \"words\": [{\"word\": \"sā\", \"lemma\": \"tad\", \"gloss\": \"that\", \"form\": \"pron. f. nom. sg.\"},"
          " {\"word\": \"āśrayaḥ\", \"lemma\": \"āśraya\", \"gloss\": \"foundation\", \"form\": \"m. nom. sg.\"}],"
          " \"translation\": \"That is the foundation.\","
          " \"references\": [{\"name\": \"Dyczkowski 2023\", \"text\": \"That is Her foundation.\"}],"
          " \"shift\": [], \"sandhi\": \"sā āśraya: no change\","
          " \"forms\": [{\"word\": \"āśrayaḥ\", \"analysis\": \"m. nom. sg.\"}], \"compounds\": [],"
          " \"structure\": \"/sā/ [subject]\", \"note\": \"\", \"concepts\": \"\"}],"
          " \"grammar\": \"G\", \"translation\": \"T\"}")
  "TĀ 1016 (16.11.): Claude split segment 704 at the comma — two entries
with the same number, the second half lost under * Text.")

(ert-deftest bcat-analysis-read-merges-split-segment ()
  "16.11., TĀ 1016 (Tantrāloka-Session): Claude answered segment 704 in
two entries with the same number; the Word Analysis showed both, * Text
only the first (the lookup by number takes the first).  The reader
joins entries with the same number into one segment, in order: the
words, the forms, the compounds one after the other, the texts joined
(sandhi with „ · “), a reference's two parts under its one name."
  (let* ((parsed (car (bcat-analysis-read bcat-analysis-test--split-704)))
         (segs (alist-get 'segments parsed))
         (seg (car segs)))
    (should (= 1 (length segs)))
    (should (equal 704 (alist-get 'num seg)))
    (should (equal '("vigatā" "malāḥ" "sā" "āśrayaḥ")
                   (mapcar (lambda (w) (alist-get 'word w)) (alist-get 'words seg))))
    (should (equal "The impurities have departed. That is the foundation."
                   (alist-get 'translation seg)))
    (should (equal "vigatā malāḥ: no change · sā āśraya: no change" (alist-get 'sandhi seg)))
    (should (= 2 (length (alist-get 'forms seg))))
    (should (equal "/vigatā/ [pred.] /sā/ [subject]" (alist-get 'structure seg)))
    (should (equal "" (alist-get 'note seg)))
    (let ((refs (alist-get 'references seg)))
      (should (= 1 (length refs)))
      (should (equal "Its Impurities have ceased. That is Her foundation."
                     (alist-get 'text (car refs)))))
    ;; * Text gets the whole segment
    (let* ((base '((segments ((num . 704)
                              (samhita . "vigatā malā avacchedakā … sā āśraya ālambanaṃ … ityarthaḥ /")))))
           (ctx (bcat-analysis-sanskrit-context base parsed))
           (s (car (alist-get 'segments ctx))))
      (should (string-match-p "āśrayaḥ" (alist-get 'padapatha s)))
      (should (string-match-p "That is the foundation" (alist-get 'segment-translation s))))))

;; „Worum es geht“ (16.11.2026)

(defconst bcat-analysis-test--overview
  '((subject . "das Kompositum /anuttarāmṛtakulam/ aus Vers 1.1.")
    (steps "/anuttara/: das Höchste." "/amṛta/: gelesen als /a-mṛta/.")
    (move . "„tot“ bereitet das Wortspiel vor.")
    (questions "Warum „tot“ statt „vergänglich“? DM verliert das Wortspiel." "Wessen Körper?"))
  "Claude's `overview' as the JSON contract gives it.")

(ert-deftest bcat-analysis-prompts-ask-for-overview ()
  "16.11. (Carsten über die Tantrāloka-Session): every analysis asks for
„Worum es geht“ — a field of the answer it gives anyway, no request of
its own: the Tibetan, the Sanskrit and the commentary contract.  The
rules as decided: German whatever the rest, plain, only from the own
analysis and the neighbouring sentences, nothing invented, no
doxographical label, what is open said to be open; questions tied to a
place in the text.  The Tibetan request of a pair asks for none — one
per sentence number, in the file of the Sanskrit."
  (dolist (sys (list (bcat-analysis-system-prompt "en")
                     (bcat-analysis-sanskrit-system-prompt "en")
                     (bcat-analysis-sanskrit-system-prompt "en" t t)
                     (bcat-commentary-system-prompt "en")))
    (should (string-match-p
             (regexp-quote (concat "\"overview\": {\"context\": \"…\", \"subject\": \"…\", \"steps\": [\"…\"], "
                                   "\"terms\": [\"…\"], \"move\": \"…\", "
                                   "\"reading\": [{\"segment\": 0, \"text\": \"…\", \"unit\": 0}], "
                                   "\"questions\": [\"…\"]}}"))
             sys))
    ;; 19.11. (Carsten: „Worum es geht hätte ich gerne ausführlicher. Das
    ;; würde ich dann in der Vorbereitung als erstes lesen und dann an
    ;; den Text gehen“; prototype on TĀ 1012: „passt, super so“): read
    ;; first, half a page; where we are, the terms one must know, what
    ;; to watch when reading the original
    (should (string-match-p "reads first when preparing" sys))
    (should (string-match-p "about 25 to 35 lines" sys))
    (should-not (string-match-p "8 to 14 lines" sys))
    (should (string-match-p "context lines of the document" sys))
    (should (string-match-p "^  - context: " sys))
    (should (string-match-p "^  - terms: " sys))
    (should (string-match-p "^  - reading: " sys))
    (should (string-match-p "two or three sentences" sys))
    ;; in the order of the section
    (should (< (string-match "^  - context: " sys) (string-match "^  - subject: " sys)
               (string-match "^  - steps: " sys) (string-match "^  - terms: " sys)
               (string-match "^  - move: " sys) (string-match "^  - reading: " sys)
               (string-match "^  - questions: " sys)))
    (should (string-match-p "^- overview: " sys))
    (should (string-match-p "always in German" sys))
    (should (string-match-p "only on your own analysis" sys))
    (should (string-match-p "neighbouring sentences" sys))
    (should (string-match-p "Invent nothing" sys))
    (should (string-match-p "no school" sys))
    (should (string-match-p "say that it is open" sys))
    (should (string-match-p "^  - subject: " sys))
    (should (string-match-p "^  - steps: " sys))
    (should (string-match-p "^  - move: " sys))
    (should (string-match-p "^  - questions: " sys))
    ;; the last line names the language of the rest — and the exception
    (should (string-match-p "explanations in English; the overview in German\\. Never mention yourself\\.\\'" sys))
    ;; the overview after everything it draws on, the escaping rule last
    (should (< (string-match "^- corrections: \\|^- sentences: " sys)
               (string-match "^- overview: " sys)
               (string-match "^- JSON escaping\\|^- Write glosses" sys))))
  (should-not (string-match-p "\"overview\":\\|^- overview: " (bcat-analysis-tibetan-system-prompt "en"))))

(ert-deftest bcat-analysis-mixed-script-words ()
  "20.11.: the words of an answer that mix Latin letters with letters
of a look-alike script (Cyrillic, Greek) — „kalayет“ for kalayet, TĀ
1012 —, each once, anywhere in the answer.  Not: a word wholly in
another script (a Russian title, Japanese, Devanāgarī, Tibetan), Latin
with diacritics, the root sign."
  (should (equal '("kalayет" "αnanda")
                 (bcat-analysis-mixed-script-words
                  '((segments ((num . 697)
                               (words ((word . "kalayет") (gloss . "would measure") (formation . "√kal-aya-"))
                                      ((word . "ānanda-cit") (gloss . "bliss")))
                               (note . "Compare kalayет and αnanda; Введение is a title; 日本語; अनुत्तर; བདེན་པ།")))
                    (grammar . "√kal (10), ānanda — „so“.")))))
  (should-not (bcat-analysis-mixed-script-words '((grammar . "śrīmat-mahā-ānanda, λόγος, Введение"))))
  (should-not (bcat-analysis-mixed-script-words nil)))

(ert-deftest bcat-analysis-sanskrit-checklist ()
  "20.11. (Carsten über die Tantrāloka-Sitzung: „ja, beides so machen“):
the checklist for the Sanskrit analysis — 23 rules, each for a mistake
the fetch made more than once in TĀ 1.1 with the Viveka and that was
corrected by hand — goes into the system prompt of every Sanskrit
fetch: after the rules of the contract (the overview last of them),
before the two closing lines, under a sentence that says what it is;
the headings of its groups as lines, the rules word for word.  Without
a checklist the prompt is as before; the Tibetan prompts have none."
  (let* ((list "* Padapāṭha and sandhi\n1. The padapāṭha gives every word in its pausa form: /vigatāḥ malāḥ/,\n   not /vigatā malā/.\n\n* Compounds\n20. Spelling: bahuvrīhi, not bahuvīhi.\n")
         (with (bcat-analysis-sanskrit-system-prompt "en" nil t list))
         (without (bcat-analysis-sanskrit-system-prompt "en" nil t)))
    (should (string-match-p
             (regexp-quote (concat "\nChecklist — each rule stands for a mistake made in earlier analyses of this kind"
                                   " and corrected by hand. Check your answer against every one of them before you give it:\n"
                                   "Padapāṭha and sandhi:\n"
                                   "1. The padapāṭha gives every word in its pausa form: /vigatāḥ malāḥ/,\n"
                                   "   not /vigatā malā/.\n\n"
                                   "Compounds:\n"
                                   "20. Spelling: bahuvrīhi, not bahuvīhi.\n"
                                   "- JSON escaping: "))
             with))
    (should (< (string-match "^  - questions: " with) (string-match "^Checklist — " with)))
    (should (string-match-p "the overview in German\\. Never mention yourself\\.\\'" with))
    (should-not (string-match-p "Checklist" without))
    (should (equal without (bcat-analysis-sanskrit-system-prompt "en" nil t "")))
    (should (equal without (bcat-analysis-sanskrit-system-prompt "en" nil t " \n")))
    ;; nothing else changes
    (should (equal without
                   (replace-regexp-in-string "^Checklist — \\(?:.*\n\\)*?\\(- JSON escaping\\)" "\\1" with)))
    (should-not (string-match-p "Checklist" (bcat-analysis-system-prompt "en")))))

(ert-deftest bcat-analysis-overview-rendered ()
  "The answer's `overview' as the section's text, in the form of the
Tantrāloka files: *Erklärt wird:*, the train of thought (several steps
numbered, one a paragraph), *Der Kniff:*, the questions as a list.  A
part left empty is left out; a plain text is taken as it stands;
nothing → nil."
  (should (equal (concat "*Erklärt wird:* das Kompositum /anuttarāmṛtakulam/ aus Vers 1.1.\n\n"
                         "*Der Gedankengang:*\n1. /anuttara/: das Höchste.\n2. /amṛta/: gelesen als /a-mṛta/.\n\n"
                         "*Der Kniff:* „tot“ bereitet das Wortspiel vor.\n\n"
                         "*Fragen für die Diskussion:*\n"
                         "- Warum „tot“ statt „vergänglich“? DM verliert das Wortspiel.\n- Wessen Körper?")
                 (bcat-analysis-overview `((overview . ,bcat-analysis-test--overview)))))
  (should (equal (concat "*Erklärt wird:* kein Versglied, sondern ein Beleg zu 1012.\n\n"
                         "*Der Gedankengang:* Jayaratha schiebt ein Zitat nach. Es schließt mit /iti/.\n\n"
                         "*Fragen für die Diskussion:*\n- Woher stammt das Zitat?")
                 (bcat-analysis-overview
                  '((overview (subject . " kein Versglied, sondern ein Beleg zu 1012. ")
                              (steps "Jayaratha schiebt ein Zitat nach. Es schließt mit /iti/.")
                              (move . "")
                              (questions "Woher stammt das Zitat?"))))))
  ;; steps as one string, a question that brings its own dash
  (should (equal "*Erklärt wird:* X.\n\n*Der Gedankengang:* Ein Absatz.\n\n*Fragen für die Diskussion:*\n- Frage?"
                 (bcat-analysis-overview '((overview (subject . "X.") (steps . "Ein Absatz.")
                                                     (questions "- Frage?"))))))
  (should (equal "Schon fertiger Text." (bcat-analysis-overview '((overview . " Schon fertiger Text.\n")))))
  (should-not (bcat-analysis-overview '((overview (subject . "") (steps) (move . "") (questions)))))
  (should-not (bcat-analysis-overview '((translation . "x")))))

(ert-deftest bcat-analysis-overview-detailed ()
  "19.11. (Carsten: „Worum es geht“ more detailed, read first in the
preparation; prototype on TĀ 1012: „passt, super so“): the section in
seven parts, in this order — *Wo wir sind:* the context, *Erklärt
wird:*, *Der Gedankengang:* the steps, *Begriffe, die man kennen
muss:* the terms as a list, *Der Kniff:*, *Beim Lesen beachten:* the
places of the original by the number of their segment, *Fragen für die
Diskussion:*.  A place that is one of the points for the discussion
names it — by the number the point has under Translations compared, not
the unit's in the answer (the fourth unit is the first point); a unit
that is no point, or none, gives no reference.  A part left empty is
left out; a place given as plain text is taken as it stands."
  (let* ((overview '((context . " Tantrāloka 1.1. In 1011 das vorige Kompositum; 1013 bringt ein Zitat. ")
                     (subject . "das Kompositum /anuttarāmṛtakulam/.")
                     (steps "/anuttara/ „das Unübertreffliche“: Jayaratha gibt /utkṛṣṭa/. Der Grund steht im Ablativ."
                            "/amṛta/ „todlos“: worin es keinen Tod gibt.")
                     (terms "/anuttara/: im Trika ein Name des Absoluten." "- /kula/: hier „Körper“.")
                     (move . "„tot“ bereitet das Wortspiel vor.")
                     (reading ((segment . 1) (text . "das Kompositum von hinten lesen.") (unit . 0))
                              ((segment . 2) (text . "/amākhyakalāsvarūpam/ ist ein Bahuvrīhi.") (unit . 4))
                              ((segment . 2) (text . "/mṛtam/ ist Subjekt.") (unit . 3))
                              ((segment . "") (text . "Der ganze Satz ist ein Nominalsatz."))
                              "696–697 sind ein Zitat.")
                     (questions "Wessen Körper?")))
         (parsed (cons (cons 'overview overview) bcat-analysis-test--discussion-answer))
         (text (bcat-analysis-overview parsed bcat-analysis-test--discussion-refs
                                       bcat-analysis-test--discussion-base)))
    (should (equal (concat "*Wo wir sind:* Tantrāloka 1.1. In 1011 das vorige Kompositum; 1013 bringt ein Zitat.\n\n"
                           "*Erklärt wird:* das Kompositum /anuttarāmṛtakulam/.\n\n"
                           "*Der Gedankengang:*\n"
                           "1. /anuttara/ „das Unübertreffliche“: Jayaratha gibt /utkṛṣṭa/. Der Grund steht im Ablativ.\n"
                           "2. /amṛta/ „todlos“: worin es keinen Tod gibt.\n\n"
                           "*Begriffe, die man kennen muss:*\n"
                           "- /anuttara/: im Trika ein Name des Absoluten.\n- /kula/: hier „Körper“.\n\n"
                           "*Der Kniff:* „tot“ bereitet das Wortspiel vor.\n\n"
                           "*Beim Lesen beachten:*\n"
                           "- 1: das Kompositum von hinten lesen.\n"
                           "- 2: /amākhyakalāsvarūpam/ ist ein Bahuvrīhi. (→ Diskussionspunkt 1)\n"
                           "- 2: /mṛtam/ ist Subjekt.\n"
                           "- Der ganze Satz ist ein Nominalsatz.\n"
                           "- 696–697 sind ein Zitat.\n\n"
                           "*Fragen für die Diskussion:*\n- Wessen Körper?")
                   text))
    ;; without the references and the rump the points are found all the same
    (should (string-match-p "Bahuvrīhi\\. (→ Diskussionspunkt 1)$" (bcat-analysis-overview parsed)))
    ;; no comparison in the answer: no reference, whatever the unit says
    (should-not (string-match-p "Diskussionspunkt" (bcat-analysis-overview `((overview . ,overview)))))
    ;; through the fields of a file: the mark is the text's
    (let ((fields (bcat-analysis-overview-fields '((target-lang . "en")) parsed bcat-analysis-test--discussion-refs)))
      (should (string-match-p "(→ Diskussionspunkt 1)" (alist-get 'overview fields)))
      (should (equal (bcat-analysis-overview-hash (alist-get 'overview fields))
                     (alist-get 'overview-hash fields))))
    ;; only the new parts
    (should (equal "*Wo wir sind:* A.\n\n*Begriffe, die man kennen muss:*\n- /x/: y.\n\n*Beim Lesen beachten:*\n- 7: z."
                   (bcat-analysis-overview '((overview (context . "A.") (terms "/x/: y.")
                                                       (reading ((segment . 7) (text . "z."))))))))))

(ert-deftest bcat-analysis-overview-fields-protect-hand-text ()
  "16.11.: „Am Inhalt meiner Handtexte bitte nichts ändern“ — a section
written by hand (no hash) or changed by hand (the hash no longer fits)
stays, whatever the answer says; only a generated section nobody
touched is replaced by a new answer.  `overview-hash' marks the
generated text (:GENERATED_HASH: under the heading)."
  (let* ((parsed `((overview . ,bcat-analysis-test--overview)))
         (new (bcat-analysis-overview parsed))
         (old "*Erklärt wird:* alt.")
         (field (lambda (key base)
                  (alist-get key (append (bcat-analysis-overview-fields base parsed) base)))))
    (should (stringp new))
    (should (string-match-p "\\`[0-9a-f]\\{32\\}\\'" (bcat-analysis-overview-hash new)))
    (should (equal (bcat-analysis-overview-hash new) (bcat-analysis-overview-hash (concat "\n" new "\n\n"))))
    ;; nothing in the file: the answer's, marked as generated
    (should (equal new (funcall field 'overview '((sent-num . 9)))))
    (should (equal (bcat-analysis-overview-hash new) (funcall field 'overview-hash '((sent-num . 9)))))
    ;; written by hand: stays, without a mark
    (should (equal "Von Hand." (funcall field 'overview '((overview . "Von Hand.")))))
    (should-not (funcall field 'overview-hash '((overview . "Von Hand."))))
    ;; generated and untouched: the new answer replaces it
    (let ((base `((overview . ,old) (overview-hash . ,(bcat-analysis-overview-hash old)))))
      (should (equal new (funcall field 'overview base)))
      (should (equal (bcat-analysis-overview-hash new) (funcall field 'overview-hash base))))
    ;; generated, then changed by hand: stays, the mark goes
    (let ((base `((overview . "*Erklärt wird:* alt, von mir ergänzt.")
                  (overview-hash . ,(bcat-analysis-overview-hash old)))))
      (should (equal "*Erklärt wird:* alt, von mir ergänzt." (funcall field 'overview base)))
      (should-not (funcall field 'overview-hash base)))
    ;; an answer without one (a file fetched before): what is there stays
    (let ((base `((overview . ,old) (overview-hash . ,(bcat-analysis-overview-hash old)))))
      (should (equal old (alist-get 'overview (append (bcat-analysis-overview-fields base '((translation . "x"))) base))))
      (should (equal (bcat-analysis-overview-hash old)
                     (alist-get 'overview-hash (append (bcat-analysis-overview-fields base '((translation . "x"))) base)))))))

(ert-deftest bcat-analysis-sanskrit-prompt-faithful-padapatha ()
  "16.11. (Carsten über die Tantrāloka-Session, TĀ 1013–1020: yasya āḥ
für yasyāḥ, yā sā für yāsāv, abhinavā für abhinavāyām, vyatiriktena für
vyatiriktatvena, yat-vakṣyati als Kompositum): the padapāṭha renders the
segment complete and in order — only the sandhi undone, no word
changed, added or left out, endings as in the text, no compound of
independent words, no word split, avagraha and pronouns resolved
rightly."
  (let ((sys (bcat-analysis-sanskrit-system-prompt "en")))
    (should (string-match-p "complete and in the same order" sys))
    (should (string-match-p "never change, add or leave out a word" sys))
    (should (string-match-p "abhinavāyām stays abhinavāyām" sys))
    (should (string-match-p "vyatiriktatvena stays vyatiriktatvena" sys))
    (should (string-match-p "yat vakṣyati, not yat-vakṣyati" sys))
    (should (string-match-p "yasyāḥ, not yasya āḥ" sys))
    (should (string-match-p "yāsāv = yā asau, not yā sā" sys))))

(defun bcat-analysis-test--check (samhita padapatha)
  "`bcat-analysis-padapatha-check', \"\" for none (assertions, not type errors)."
  (or (bcat-analysis-padapatha-check samhita padapatha) ""))

(ert-deftest bcat-analysis-padapatha-check ()
  "16.11.: the padapāṭha against the transmitted segment — a skeleton
without spaces, hyphens and diacritics, tolerant of sandhi (vowels
fused, final consonants voiced, assimilated, visarga) — reports what is
missing or added beyond a few letters, with the text itself; editorial
brackets in the source do not count.  The real cases of TĀ 1013–1020."
  ;; missing: the ending of abhinavāyām, the -tva- of vyatiriktatvena,
  ;; the second half of 704
  (should (string-match-p "„yām“"
                          (bcat-analysis-test--check
                           "ata eva abhinavāyām ādyāyāṃ sṛṣṭau śuddhādhvamārge"
                           "atas eva abhinavā ādyāyām sṛṣṭau śuddha-adhva-mārge")))
  (should (string-match-p "tve"
                          (bcat-analysis-test--check
                           "svāvyatiriktamapi vyatiriktatveneva jagat ābhāsayati ityananyāpekṣiṇaḥ"
                           "sva-avyatiriktam api vyatiriktena iva jagat ābhāsayati iti ananya-apekṣiṇaḥ")))
  (let ((c (bcat-analysis-test--check
            "vigatā malā avacchedakā yasyāstādṛśī yā kalā paravimarśaikasvabhāvakartṛtālakṣaṇā, sā āśraya ālambanaṃ svarūpaṃ yasyāḥ sā śuddhasvātantryaśaktirūpā ityarthaḥ /"
            "vigatā malāḥ avacchedakāḥ yasya āḥ tādṛśī yā kalā para-vimarśa-eka-svabhāva-kartṛtā-lakṣaṇā /")))
    (should (string-match-p "im Text, nicht im Padapāṭha" c))
    (should (string-match-p "sā āśraya" c)))
  ;; added: an iti from the next segment
  (should (string-match-p "nur im Padapāṭha: „iti“"
                          (bcat-analysis-test--check
                           "ata eva visargo'yamavyaktaha-kalātmakaḥ /"
                           "ataḥ eva visargaḥ ayam avyakta-ha-kalā-ātmakaḥ iti /")))
  ;; right ones: sandhi only
  (dolist (pair '(("atra madvāgaśaktāpi yanniyantraṇamullaset /"
                   "atra mad-vāk aśaktā api yat niyantraṇam ullaset /")
                  ("tacca kīdṛk ? ityuktaṃ tadubhaya iti /"
                   "tat ca kīdṛk iti uktam tad-ubhaya iti /")
                  ("vimalakalāśrayābhinavasṛṣṭimahā jananī bharitatanuśca pañcamukhaguptarucirjanakaḥ /"
                   "vimala-kalā-āśrayā abhinava-sṛṣṭi-mahā jananī bharita-tanuḥ ca pañca-mukha-gupta-ruciḥ janakaḥ /")
                  ("samaḥ sūkṣmaśca tacchiṣṭaḥ[cchilaṣṭaḥ] kāyaḥ svābhāviko mataḥ /"
                   "samaḥ sūkṣmaḥ ca tat-śiṣṭaḥ kāyaḥ svābhāvikaḥ mataḥ /")))
    (should-not (bcat-analysis-padapatha-check (car pair) (cadr pair))))
  (should-not (bcat-analysis-padapatha-check "atra /" nil)))

(ert-deftest bcat-analysis-padapatha-check-bracket-in-padapatha ()
  "3.12., MSA IX.64 ⟦306⟧: the editor's bracket taken into the padapāṭha
with its brackets („mahā-māyaḥ [mahā-upāyaḥ]“ for mahāmāyo[mahopāyo]) is
no addition — „nur im Padapāṭha: „[mahā-upāyaḥ““ was a false alarm:
editorial brackets count on neither side.  The bracketed reading taken
into the padapāṭha as if it were text still is one."
  (should-not (bcat-analysis-padapatha-check
               "buddhanirmāṇakāyo 'yaṃ mahāmāyo[mahopāyo] vimocane // 64"
               "buddha-nirmāṇa-kāyaḥ ayam mahā-māyaḥ [mahā-upāyaḥ] vimocane // 64"))
  (should (string-match-p "nur im Padapāṭha: „mahā-upāyaḥ“"
                          (bcat-analysis-test--check
                           "buddhanirmāṇakāyo 'yaṃ mahāmāyo[mahopāyo] vimocane // 64"
                           "buddha-nirmāṇa-kāyaḥ ayam mahā-māyaḥ mahā-upāyaḥ vimocane // 64"))))

(ert-deftest bcat-analysis-padapatha-check-swapped-halves ()
  "16.11., TĀ 1001 (the first real fetch with the check): Claude gave
segment 669 the pādas a + c and 671 the pādas b + d.  The check said
only „yaiv“ / „pra“ / „sya eva“ — the plain common subsequence of two
unrelated half-lines is long (few sandhi classes), what is left over
are crumbs; a worse case would have passed.  Text and padapāṭha are
aligned at their long common stretches; a stretch between them that is
large and unlike on both sides is named whole.  Clusters of sandhi
between short words stay silent."
  (let ((c (bcat-analysis-test--check
            "yasmādeṣaṇavitkriyā yaduditā hyānandacidbhūmayo yasyaivoddhuraśaktivaibhavamidaṃ sarvaṃ yadevaṃvidham /"
            "yasmāt eṣaṇa vit kriyā yat uditā hi ānanda-cit-bhūmayaḥ tat dhāma trika-tattva-advaya-mayam svātantrya-pūrṇa-pratham /")))
    (should (string-match-p (regexp-quote "im Text, nicht im Padapāṭha: „yasyaivoddhuraśaktivaibhavamidaṃ sarvaṃ yadevaṃvidham“") c))
    (should (string-match-p (regexp-quote "nur im Padapāṭha: „tat dhāma trika-tattva-advaya-mayam svātantrya-pūrṇa-pratham“") c)))
  (let ((c (bcat-analysis-test--check
            "taddhāma trikatattvamadvayamayaṃ svātantryapūrṇaprathaṃ citte stācchivaśāsanāgamarahasyācchādanadhvaṃsi me // 1"
            "yasya eva uddhura-śakti-vaibhavam idam sarvam yat evaṃvidham citte stāt śiva-śāsana-āgama-rahasya-ācchādana-dhvaṃsi me // 1")))
    (should (string-match-p "im Text, nicht im Padapāṭha: „taddhāma trikatattvamadvayamayaṃ" c))
    (should (string-match-p "nur im Padapāṭha: „yasya eva uddhura-śakti-vaibhavam idam sarvam yat" c)))
  ;; sandhi between short words, three classes within a few letters: silent
  (dolist (pair '(("iti vakṣyamāṇanītyā śaktiśaktimatsāmarasyātmā saṃghaṭṭaḥ, tataḥ sphuritabhāvaḥ parānapekṣatvena svata evollasitasattāko yo'sau"
                   "iti vakṣyamāṇa-nītyā śakti-śaktimad-sāmarasya-ātmā saṃghaṭṭaḥ tataḥ sphurita-bhāvaḥ para-anapekṣatvena svataḥ eva ullasita-sattākaḥ yaḥ asau")
                  ("kena kāraṇena dhātava āyatanāni ca sopādānadharmā ity ucyante."
                   "kena kāraṇena dhātavaḥ āyatanāni ca sa-upādāna-dharmāḥ iti ucyante.")))
    (should-not (bcat-analysis-padapatha-check (car pair) (cadr pair)))))

(ert-deftest bcat-analysis-uchen-words ()
  "Carsten 31.10. abends, Tibetisch V: the Uchen of each word above its
Wylie in the tables — from the segment's Uchen, syllable by syllable
against Claude's Wylie (bDen 9–20: 216 words, all found).  A word that
does not match gets nil, the next ones still theirs."
  (should (equal '("དེ" "ལས" "བརྒྱུད་པའི" "མན་ངག" "གིས")
                 (bcat-analysis-uchen-words "དེ་ལས་བརྒྱུད་པའི་མན་ངག་གིས། །"
                                            '("de" "las" "brgyud pa'i" "man ngag" "gis"))))
  ;; A word spelled otherwise („lXX“): the next word is found further on
  ;; and the syllables skipped are the odd word's.
  (should (equal '("དེ" "ལས" "བརྒྱུད་པའི")
                 (bcat-analysis-uchen-words "དེ་ལས་བརྒྱུད་པའི། །" '("de" "lXX" "brgyud pa'i"))))
  (should (equal '("དེ" nil) (bcat-analysis-uchen-words "དེ་ལས། །" '("de" "foo"))))
  (should (equal '(nil) (bcat-analysis-uchen-words nil '("de")))))

(ert-deftest bcat-analysis-gloss-table-uchen ()
  "With the segment's Uchen the table has four rows: Uchen, Wylie (the
dictionary link), gloss, function; without, three as before."
  (let ((words '(((wylie . "de") (gloss . "that") (function . "DEM"))
                 ((wylie . "las") (gloss . "from") (function . "ABL")))))
    (should (equal '(("དེ" "ལས") ("[[steinert:de][de]]" "las") ("that" "from") ("DEM" "ABL"))
                   (mapcar (lambda (row) (mapcar #'string-trim (butlast (cdr (split-string row "|")))))
                           (split-string (bcat-analysis-gloss-table words "དེ་ལས། །") "\n"))))
    (should (= 3 (length (split-string (bcat-analysis-gloss-table words) "\n"))))))

(ert-deftest bcat-analysis-uchen-table-bands ()
  "An older table in bands (SDA 11: the fifth word under an hline, the
rest of its band empty) gets the Uchen row too: its columns read band
after band, the empty padding dropped, set again."
  (let* ((old (concat "| [[steinert:mu stegs][mu stegs]] | kyis |\n"
                      "| tirthika | ERG-by |\n"
                      "| N | ERG |\n"
                      "|----------+------|\n"
                      "| [[steinert:kyang][kyang]] |   |\n"
                      "| even | |\n"
                      "| CONJ | |"))
         (new (bcat-analysis-uchen-table old "མུ་སྟེགས་ཀྱིས་ཀྱང་། །"))
         (rows (mapcar (lambda (l) (mapcar #'string-trim (butlast (cdr (split-string l "|")))))
                       (cl-remove-if (lambda (l) (string-match-p "\\`|-" l)) (split-string new "\n")))))
    (should (equal '("མུ་སྟེགས" "ཀྱིས" "ཀྱང") (car rows)))
    (should (equal '("[[steinert:mu stegs][mu stegs]]" "kyis" "[[steinert:kyang][kyang]]") (nth 1 rows)))
    (should (equal '("N" "ERG" "CONJ") (nth 3 rows)))))

(ert-deftest bcat-analysis-comparison-footnotes-last ()
  "Carsten 1.11., SDA 10: „Dharma Mitra und Apple [sind] mit in die
Fußnote gewandert“ — Lindtner's note comes as an org footnote
definition inside his reference; a definition runs on to the next
heading, definition or two blank lines, so it swallowed Apple,
DharmaMitra and the comparison.  The definitions go to the end of
Translations compared, the marker stays in the text."
  (let* ((out (bcat-analysis-comparison
               '((translation . "Own.") (comparison . "All three agree.") (segments))
               '(("Lindtner 1981" . "Perception and inference. [fn:l10]\n\n[fn:l10] Lindtner 1981, Anm. 10: a note.")
                 ("Apple 2019" . "Direct perception and inference.")
                 ("DharmaMitra" . "Direct perception.")))))
    (should (equal (concat "*Translation:* Own.\n\n"
                           "*Lindtner 1981:* Perception and inference. [fn:l10]\n\n"
                           "*Apple 2019:* Direct perception and inference.\n\n"
                           "All three agree.\n\n"
                           "[fn:l10] Lindtner 1981, Anm. 10: a note.\n\n"
                           ;; 18.11.: the machine translation last, under its heading
                           "*** DharmaMitra (machine translation, for completeness)\n"
                           "*DharmaMitra:* Direct perception.")
                   out))
    (should (equal "A [fn:x]\n\nB\n\n[fn:x] n.\n\n[fn:y] m."
                   (bcat-analysis-footnotes-last "A [fn:x]\n\n[fn:x] n.\n\nB\n\n[fn:y] m.")))))

(ert-deftest bcat-analysis-second-language ()
  "Carsten 31.10. abends, TĀ 1006: the sentence translation in the
other language (*Deutsch:* for English, *English:* for German) „damit
ich mich leichter in die Konzepte rein denken kann“; 1.11.: „nicht als
default …, sondern nur als Option (wahrscheinlich sogar auf
Satzebene)“.  The system prompts no longer ask for it (they stay the
same per document — the cache); the user prompt of a sentence with the
option does (translation_de for English, translation_en for German) —
and asks the comparison to name each reading in that language too
\(1006: „Bei der Unterscheidung auch was das auf Deutsch heißen würde“;
1.11.: „ja, bitte auch nur auf Wunsch“), as does the small request for a
reference added by hand.  The field lands under the translation."
  (dolist (sys (list (bcat-analysis-sanskrit-system-prompt "en")
                     (bcat-analysis-system-prompt "en")
                     (bcat-analysis-tibetan-system-prompt "en")))
    (should-not (string-match-p "translation_de" sys))
    (should-not (string-match-p "what each reading would be" sys)))
  (dolist (sys (list (bcat-analysis-sanskrit-system-prompt "de")
                     (bcat-analysis-system-prompt "de")))
    (should-not (string-match-p "translation_en\\|what each reading would be" sys)))
  (should-not (string-match-p "what each reading would be" (bcat-analysis-align-system-prompt "en")))
  (should (string-match-p "what each reading would be in German"
                          (bcat-analysis-align-user-prompt 9 nil '((38 "ཀ" "ka" "t")) '(("R" . "r")) nil "en")))
  (should-not (string-match-p "what each reading would be"
                              (bcat-analysis-align-user-prompt 9 nil '((38 "ཀ" "ka" "t")) '(("R" . "r")))))
  (let ((segs '((685 "atra madvāgaśaktāpi yanniyantraṇamullaset /"))))
    (should-not (string-match-p "translation_de" (bcat-analysis-sanskrit-user-prompt 1007 nil segs nil)))
    (should (string-match-p "\"translation_de\": the sentence translation once more in German"
                            (bcat-analysis-sanskrit-user-prompt 1007 nil segs nil nil nil "en")))
    (should (string-match-p "\"translation_en\": the sentence translation once more in English"
                            (bcat-analysis-sanskrit-user-prompt 1007 nil segs nil nil nil "de")))
    (should (string-match-p "what each reading would be in German"
                            (bcat-analysis-sanskrit-user-prompt 1007 nil segs nil nil nil "en")))
    (should-not (string-match-p "what each reading would be"
                                (bcat-analysis-sanskrit-user-prompt 1007 nil segs nil)))
    (should (string-match-p "translation_de"
                            (bcat-analysis-user-prompt 9 nil '((38 "ཀ" "ka")) nil nil "en")))
    (should (string-match-p "translation_de"
                            (bcat-analysis-tibetan-user-prompt 3 nil '((22 "x" "t")) '((77 "ཀ" "ka")) nil nil "en")))
    (should (string-match-p "translation_de.*\n\nReturn the JSON object now\\.\\'"
                            (bcat-analysis-sanskrit-user-prompt 1007 nil segs nil nil nil "en"))))
  (let ((ctx (bcat-analysis-sanskrit-context
              (bcat-analysis-test--base-1007)
              (bcat-analysis-parse
               (replace-regexp-in-string
                "\"comparison\":" "\"translation_de\": \"Obwohl meine Rede hier unfähig ist …\", \"comparison\":"
                (bcat-analysis-test--answer-1007) t t))
              bcat-analysis-test--refs-1007))
        (bcat-template-directory (expand-file-name "Templates/analysis" bcat-analysis-test--root)))
    (should (equal "Deutsch" (alist-get 'second-label ctx)))
    (should (string-match-p
             ;; 9.11.: the translation and its German first, the Grammar
             ;; after; 18.11.: the translation closes * Text, its German
             ;; and the Grammar under ** Translation
             (regexp-quote "glorious great bliss (mahānanda).\n\n* Philology\n")
             (bcat-template-render-named "sanskrit" ctx)))
    (should (string-match-p
             (regexp-quote "\n** Translation\n*Deutsch:* Obwohl meine Rede hier unfähig ist …\n\n*Grammar:* Two clauses.")
             (bcat-template-render-named "sanskrit" ctx))))
  (let ((ctx (bcat-analysis-context (bcat-analysis-test--base)
                                    '((segments) (translation . "t") (translation_en . "In English.")))))
    (should (equal '("English" . "In English.")
                   (cons (alist-get 'second-label ctx) (alist-get 'second-translation ctx))))))

(ert-deftest bcat-analysis-shift-lines-skip-empty ()
  "29.10., TĀ 1007 (first real Sanskrit answer): Claude listed the
translator without marks as \"Dyczkowski 2023: []\" and the file showed
„→ Dyczkowski 2023: []“.  A shift line with nothing after the name
\(empty, [] or \"\") is dropped; real lines stay."
  (should (equal '("→ DharmaMitra: niyantraṇa reversed")
                 (bcat-analysis-shift-lines
                  '((shift "Dyczkowski 2023: []" "DharmaMitra: niyantraṇa reversed"
                           "Apple 2019:" "Lindtner 1981: \"\"" "")))))
  (should (equal '("→ Lindtner 1981: active, with the yogin as agent")
                 (bcat-analysis-shift-lines
                  '((shift . "Lindtner 1981: active, with the yogin as agent")))))
  (should-not (bcat-analysis-shift-lines '((shift . "")))))

(ert-deftest bcat-analysis-prose-recitation ()
  "31.10., TĀ Satz 1008 (Jayaratha's prose): „hat keine Rezitation“ — a
prose sentence has no metre, so the recitation was the text as one
long line.  Carsten chose sense units: for the Sanskrit template the
request asks for `recitation' — the transmitted text unchanged, in lines
of sense units, ¦ for a short breath pause —; the Recitation shows each
line in Devanāgarī over IAST under a short header.  Taken only when the
lines are the text (breaks at its spaces); a verse keeps its metre; the
prompt of the other templates stays as it was."
  (should (string-match-p "\"recitation\"" (bcat-analysis-sanskrit-system-prompt "en" nil t)))
  (should-not (string-match-p "recitation" (bcat-analysis-sanskrit-system-prompt "en")))
  (let* ((text "iha khalu śāstrādāvalaukikāśīrvādamukhena vakṣyamāṇaṣaḍardhaśāstrārthagarbhīkāreṇa samuciteṣṭadevatāṃ śāstrakāraḥ parāmṛśati")
         (base `((recitation . "PLAIN")
                 (segments ((num . 687) (samhita . ,text)))))
         (lines '("iha khalu ¦ śāstrādāvalaukikāśīrvādamukhena"
                  "vakṣyamāṇaṣaḍardhaśāstrārthagarbhīkāreṇa"
                  "samuciteṣṭadevatāṃ ¦ śāstrakāraḥ parāmṛśati"))
         (ctx (bcat-analysis-sanskrit-context base `((segments) (recitation . ,lines)))))
    (should (string-match-p (regexp-quote "\niha khalu ¦ śāstrādāvalaukikāśīrvādamukhena\n")
                            (alist-get 'recitation ctx)))
    (should (string-match-p (regexp-quote "इह खलु ¦ शास्त्रादावलौकिकाशीर्वादमुखेन")
                            (alist-get 'recitation ctx)))
    (should (= 6 (length (split-string (alist-get 'recitation ctx) "\n"))))
    (should (string-match-p "\\`Prosa" (alist-get 'metre ctx)))
    ;; Not the text (a word changed, or a break inside a word): as it was.
    (should (equal "PLAIN" (alist-get 'recitation
                                      (bcat-analysis-sanskrit-context
                                       base `((segments) (recitation "iha khalu" "śāstrādāv alaukika"))))))
    ;; A verse (the rump says so): the metre's recitation stays.
    (should (equal "PLAIN" (alist-get 'recitation
                                      (bcat-analysis-sanskrit-context
                                       (cons '(verse . t) base)
                                       `((segments) (recitation . ,lines))))))))

(ert-deftest bcat-analysis-prose-recitation-quoted-verse ()
  "16.11., TĀ 1012: prose with a quoted verse — Claude's sense units are
taken (the sentence is no verse, though it has a syllable table), and
the lines that are the quote get its metrical lines with the pāda
marks; the prose keeps Claude's breath pauses."
  (let* ((l695 "anuttaraṃ katipayakāladārḍhyakāryamṛtāntaravailakṣaṇyāt utkṛṣṭaṃ ca tat")
         (l696 "yatrāsti na bhayaṃ kiṃcinna jarā vyādhayo'pi vā /")
         (l697 "na vighnā na ca vai mṛtyurna kālaḥ kalayecca tam //")
         (base `((recitation . "PLAIN") (scansion . "| yat |")
                 (quotes (:lines (,l696 ,l697)
                          :verse ("yatrāsti na bhayaṃ kiṃcin|na jarā vyādhayo'pi vā /"
                                  "na vighnā na ca vai mṛtyur|na kālaḥ kalayecca tam //")))
                 (segments ((num . 695) (samhita . ,l695)) ((num . 696) (samhita . ,l696))
                           ((num . 697) (samhita . ,l697)))))
         (ctx (bcat-analysis-sanskrit-context
               base `((segments) (recitation "anuttaraṃ katipayakāladārḍhyakāryamṛtāntaravailakṣaṇyāt ¦ utkṛṣṭaṃ ca tat"
                                             "yatrāsti na bhayaṃ kiṃcinna ¦ jarā vyādhayo'pi vā /"
                                             "na vighnā na ca vai ¦ mṛtyurna kālaḥ kalayecca tam //"))))
         (rec (alist-get 'recitation ctx)))
    (should (string-match-p (regexp-quote "\nyatrāsti na bhayaṃ kiṃcin|na jarā vyādhayo'pi vā /\n") rec))
    (should (string-match-p (regexp-quote "\nna vighnā na ca vai mṛtyur|na kālaḥ kalayecca tam //") rec))
    (should (string-match-p (regexp-quote "katipayakāladārḍhyakāryamṛtāntaravailakṣaṇyāt ¦ utkṛṣṭaṃ") rec))
    (should (= 6 (length (split-string rec "\n"))))))

(ert-deftest bcat-analysis-sanskrit-tables-wrap-long-cell ()
  "31.10., TĀ Satz 1008: the parts of „vakṣyamāṇa-ṣaḍardha-śāstra-artha-
garbhīkāreṇa“ (160 characters) made a one-column table wider than the
page; split by columns there was nothing to split, and the PDF shrank
the table to an unreadable size (1f6da5b).  5.11.: the parts had a
table of their own, a column per member.  18.11.: they stand under the
compound in its column, a line per member — no line of the table wider
than the table width, every part's meaning there."
  (let* ((parts "√vac (2) speak · -ṣyamāṇa fut. pass. part. · ṣaḍ six · ardha half · śāstra treatise · artha meaning · garbhī- womb/containing · √kṛ (8) make · -a action noun")
         (words `(((word . "vakṣyamāṇa-ṣaḍardha-śāstra-artha-garbhīkāreṇa")
                   (formation . "√vac · ṣaḍ-ardha · śāstra · artha · garbhī-√kṛ-a")
                   (parts . ,parts)
                   (gloss . "by incorporating the meaning of the Ṣaḍardhaśāstra to be expounded")
                   (form . "m. inst. sg."))))
         (out (bcat-analysis-sanskrit-tables words))
         (column (car (bcat-analysis-band-columns out))))
    (dolist (line (split-string out "\n" t))
      (should (<= (string-width (bcat-analysis--strip-emphasis line)) bcat-analysis-table-width)))
    (should (equal '("vakṣyamāṇa" "ṣaḍardha" "śāstra" "artha" "garbhīkāreṇa")
                   (mapcar (lambda (line) (car (split-string line ": "))) (cdr column))))
    (dolist (part (split-string parts " · "))
      (should (string-search (cdr (bcat-analysis--part-item part)) out)))))

(ert-deftest bcat-analysis-sanskrit-tables ()
  "The tables of a Sanskrit segment (word / gloss / form — 5.11., the
formation and parts rows gone; 18.11.: the parts under a rule, in the
column of their word) are split into separate tables, none wider than
the table width (`bcat-analysis-table-width', 5.11. every language) — a
shared column grid made the long compound widen every column (29.10.);
nothing is cut."
  (let* ((bcat-analysis-table-width 30)
         (words '(((word . "atra") (formation . "—") (parts . "") (gloss . "here") (form . "ind."))
                  ((word . "ullaset") (formation . "ud-√las") (parts . "ud- up · √las (1) shine")
                   (gloss . "may shine forth") (form . "opt. 3 sg. P"))
                  ((word . "api") (formation . "—") (parts . "") (gloss . "although") (form . "ind."))))
         (out (bcat-analysis-sanskrit-tables words))
         (tables (split-string out "\n\n")))
    (should (= 2 (length tables)))
    (should (string-prefix-p "| atra | ullaset" (nth 0 tables)))
    (should (string-prefix-p "| api" (nth 1 tables)))
    ;; 18.11.: the parts of ullaset under it, below the rule; a table
    ;; none of whose words has parts has no rule.
    (should (equal '(("atra" "ullaset") ("here" "may shine forth") ("ind." "opt. 3 sg. P")
                     ("" "/ud-/ up") ("" "/√las/ (1) shine"))
                   (bcat-analysis-test--rows (nth 0 tables))))
    (should (string-match-p "\n|-[-+]*|\n|[ ]+| /ud-/ up" (nth 0 tables)))
    (should-not (string-match-p "^|-" (nth 1 tables)))
    (dolist (tb tables)
      (dolist (row (split-string tb "\n"))
        (should (<= (string-width (bcat-analysis--strip-emphasis row)) 30))))
    (should (equal "" (bcat-analysis-sanskrit-tables nil)))))

(ert-deftest bcat-analysis-sanskrit-table-width-default ()
  "Carsten 30.10.: the tables as in the reviewed preview of AS sentence
3 — compound and upādāya side by side.  Measured in its PDF: a table of
115 characters (segment 24) fits the page, one of 134 (segment 27) runs
into the margin.  5.11.: in the file (the width of every language, wide
cells broken) segments 23, 24 and 27 keep one table each; the PDF
chunks anew (`bcat-export-rechunk-gloss-tables')."
  (let ((segments (alist-get 'segments
                             (bcat-analysis-parse (bcat-analysis-test--answer-003 "asam")))))
    (cl-flet ((tables (n) (length (split-string
                                   (bcat-analysis-sanskrit-tables
                                    (alist-get 'words (cl-find n segments
                                                               :key (lambda (s) (alist-get 'num s)))))
                                   "\n\n"))))
      (should (= 1 (tables 23)))
      (should (= 1 (tables 24)))
      (should (= 1 (tables 27))))))

(ert-deftest bcat-analysis-padapatha-line ()
  "The padapāṭha line under * Text: each word with its gloss in
brackets, the daṇḍas of the transmitted line at the end (the verse
number stays with the transmitted line)."
  (should (equal "atra [here] mad-vāk [my speech] api /"
                 (bcat-analysis-padapatha-line
                  "atra madvāgapi /"
                  '(((word . "atra") (gloss . "here")) ((word . "mad-vāk") (gloss . "my speech"))
                    ((word . "api") (gloss . ""))))))
  (should (equal "tat [that] //"
                 (bcat-analysis-padapatha-line "tat // 7" '(((word . "tat") (gloss . "that"))))))
  (should (equal "iha [here]"
                 (bcat-analysis-padapatha-line "iha" '(((word . "iha") (gloss . "here"))))))
  ;; PLAIN (the Text in pure IAST, 29.10.): no glosses, daṇḍas AND verse number
  (should (equal "tat pārameśvaram // 7"
                 (bcat-analysis-padapatha-line
                  "tatpārameśvaraṃ // 7"
                  '(((word . "tat") (gloss . "that")) ((word . "pārameśvaram") (gloss . "the Lord's")))
                  t)))
  (should-not (bcat-analysis-padapatha-line "tat // 7" nil))
  ;; 30.10., AS sentence 3: the AS edition writes the daṇḍa as a full
  ;; stop; it closes the padapāṭha like `/' — set close, as in the text.
  (let ((words '(((word . "pañca") (gloss . "five")) ((word . "eva") (gloss . "only"))
                 ((word . "skandhāḥ") (gloss . "aggregates")))))
    (should (equal "pañca eva skandhāḥ."
                   (bcat-analysis-padapatha-line "pañcaiva skandhāḥ." words t)))
    (should (equal "pañca [five] eva [only] skandhāḥ [aggregates]."
                   (bcat-analysis-padapatha-line "pañcaiva skandhāḥ." words)))))

(ert-deftest bcat-analysis-parse-tolerant ()
  "The JSON object is found inside a code fence or prose; anything
without a parsable object with segments is nil."
  (let ((obj "{\"segments\": [{\"num\": 1, \"words\": []}], \"grammar\": \"g\"}"))
    (should (equal "g" (alist-get 'grammar (bcat-analysis-parse obj))))
    (should (equal 1 (alist-get 'num (car (alist-get 'segments
                                                     (bcat-analysis-parse
                                                      (concat "```json\n" obj "\n```")))))))
    (should (bcat-analysis-parse (concat "Here you go:\n" obj "\nHope this helps.")))
    (should-not (bcat-analysis-parse "no json here"))
    (should-not (bcat-analysis-parse "{\"grammar\": \"g\"}"))
    (should-not (bcat-analysis-parse "{\"segments\": [1, 2"))
    (should-not (bcat-analysis-parse nil))))

(ert-deftest bcat-analysis-parse-closes-german-quotes ()
  "19.11., first fetch with the longer „Worum es geht“ (TĀ 1001): the
answer opens a quotation with „ and closes it with the straight \" (in
JSON \\\") — 22 lines of the file, „aus dem Wille\" beside the hand
texts' „…“.  Read, every text of the answer closes what „ opened with
“: in the overview, the readings and findings of the comparison, a
translation.  What is closed already stays; straight quotes of their
own stay (an English \"…\"); a „ nothing closes in its line stays."
  (let* ((parsed (bcat-analysis-parse
                  (concat "{\"segments\": [{\"num\": 1, \"translation\": \"He said \\\"so\\\" and „thus\\\".\"}],"
                          " \"units\": [{\"passage\": \"/x/\", \"readings\": [{\"sigla\": \"D\","
                          " \"text\": \"„the possessor\\\"\"}], \"finding\": \"their „arising\\\" — „a“ and „b\\\"\"}],"
                          " \"overview\": {\"subject\": \"/anuttara/ „das Höchste\\\": so.\","
                          " \"steps\": [\"„eins\\\" und „zwei\\\"\", \"offen „ohne Ende\\nneue Zeile \\\"x\\\"\"]}}")))
         (unit (car (alist-get 'units parsed)))
         (overview (alist-get 'overview parsed)))
    (should (equal "He said \"so\" and „thus“." (alist-get 'translation (car (alist-get 'segments parsed)))))
    (should (equal "„the possessor“" (alist-get 'text (car (alist-get 'readings unit)))))
    (should (equal "their „arising“ — „a“ and „b“" (alist-get 'finding unit)))
    (should (equal "/anuttara/ „das Höchste“: so." (alist-get 'subject overview)))
    (should (equal '("„eins“ und „zwei“" "offen „ohne Ende\nneue Zeile \"x\"") (alist-get 'steps overview)))
    (should (eql 1 (alist-get 'num (car (alist-get 'segments parsed)))))))

(ert-deftest bcat-analysis-sandhi-from-the-text ()
  "5.12. (Prüfung der Handouts MSA IX.64/65, Ursache 2: „kāyaiḥ tu:
visarga before voiced stop → ḥ retained“ beside the text's kāyaistu): the
Sandhi line of a Sanskrit segment is worked out from its text and its
padapāṭha (`bcat-sandhi-line') wherever a file is set — whatever the
answer or the file said before; „—“ where the text changes nothing.  A
junction the text does not bear out stands in the check line under ⟦N⟧;
a segment without text or padapāṭha keeps what it has, and so does the
rump of C-c u A (no analysis yet: its padapāṭha is still the text)."
  (let* ((context
          `((segments
             ((num . 311) (samhita . "tribhiḥ kāyaistu vijñeyo buddhānāṃ kāyasaṃgrahaḥ /")
              (padapatha . "tribhiḥ kāyaiḥ tu vijñeyaḥ buddhānām kāya-saṃgrahaḥ /")
              (structure . "S") (sandhi . "kāyaiḥ tu: visarga before voiced stop → ḥ retained"))
             ((num . 312) (samhita . "tribhiḥ kāyaiḥ") (padapatha . "tribhiḥ kāyaiḥ")
              (structure . "S") (sandhi . "tribhiḥ kāyaiḥ: no change"))
             ((num . 313) (samhita . "svābhāviko 'tha sāṃbhogyaḥ")
              (padapatha . "svābhāvika atha sāṃbhogyaḥ") (structure . "S") (sandhi . "x"))
             ((num . 314) (structure . "S") (sandhi . "the answer's"))
             ;; a rump: the text alone, its padapāṭha still the text
             ((num . 315) (samhita . "kāyaistu") (padapatha . "kāyaistu") (sandhi . "")))))
         (segs (alist-get 'segments (bcat-analysis-with-padapatha-checks context nil "en")))
         (german (alist-get 'segments (bcat-analysis-with-padapatha-checks context nil "de"))))
    (should (equal (concat "kāyaiḥ + tu → kāyais tu (-ḥ before t → -s) · "
                           "vijñeyaḥ + buddhānām → vijñeyo buddhānām (-aḥ before a voiced consonant → -o) · "
                           "buddhānām + kāya → buddhānāṃ kāya (-m before a consonant → -ṃ)")
                   (alist-get 'sandhi (nth 0 segs))))
    (should (string-match-p (regexp-quote "(-ḥ vor t → -s)") (alist-get 'sandhi (nth 0 german))))
    (should-not (alist-get 'padapatha-check (nth 0 segs)))
    (should (equal "—" (alist-get 'sandhi (nth 1 segs))))
    ;; the padapāṭha left an ending out: no rule makes svābhāviko of it
    (should (string-match-p (regexp-quote "Fugen nicht am Text gefunden (Padapāṭha prüfen): svābhāvika + atha")
                            (alist-get 'padapatha-check (nth 2 segs))))
    (should (string-match-p
             (regexp-quote "Junctions not found in the text (check the padapāṭha): svābhāvika + atha")
             (alist-get 'padapatha-check
                        (nth 2 (alist-get 'segments (bcat-analysis-with-padapatha-checks context "en" "en"))))))
    (should (equal "the answer's" (alist-get 'sandhi (nth 3 segs))))
    (should (equal "" (alist-get 'sandhi (nth 4 segs))))
    ;; the context given is not changed
    (should (equal "x" (alist-get 'sandhi (nth 2 (alist-get 'segments context)))))))

(ert-deftest bcat-analysis-sanskrit-prompt-asks-for-no-sandhi ()
  "5.12.: the Sanskrit request no longer asks for the sandhi of a segment
— the tool works the junctions out from the text and the padapāṭha, and
says so where it asks for the padapāṭha."
  (let ((sys (bcat-analysis-sanskrit-system-prompt "en")))
    (should-not (string-match-p (regexp-quote "\"sandhi\"") sys))
    (should-not (string-match-p "^- sandhi:" sys))
    (should (string-match-p "works out the sandhi of every junction from the transmitted text and this padapāṭha" sys))))

(ert-deftest bcat-analysis-read-names-no-field ()
  "5.12. (Prüfung der Handouts MSA IX.64/65, Ursache 5): a note of the
Tibetan analysis of IX.64 ended „This is significant: see
substantive_difference.“ — the name of a field of the JSON contract in
print.  Read, an answer names the heading the reader sees instead: in
every text of the answer, whatever wraps the name (a code mark, quotation
marks, „the field“); a word that merely contains an underscore stays, and
so does the answer's structure."
  (let* ((parsed (bcat-analysis-parse
                  (concat "{\"segments\": [{\"num\": 1, \"note\": \"This is significant: see substantive_difference.\","
                          " \"structure\": \"as in the field `bhasya_difference` and in \\\"bhasya_hint\\\"\"}],"
                          " \"grammar\": \"snake_case stays; so does a_b\","
                          " \"substantive_difference\": \"/mahāmāya/ against /thabs chen/\","
                          " \"overview\": {\"steps\": [\"siehe =impact_note= und outline_note\"]}}")))
         (seg (car (alist-get 'segments parsed))))
    (should (equal "This is significant: see „Sanskrit and Tibetan differ“." (alist-get 'note seg)))
    (should (equal "as in the bhāṣya's „Difference“ and in the bhāṣya's „Hint“" (alist-get 'structure seg)))
    (should (equal "snake_case stays; so does a_b" (alist-get 'grammar parsed)))
    ;; the field itself is read as before
    (should (equal "/mahāmāya/ against /thabs chen/" (alist-get 'substantive_difference parsed)))
    (should (equal '("siehe impact note und outline note")
                   (alist-get 'steps (alist-get 'overview parsed))))
    (should (eql 1 (alist-get 'num seg)))))

(ert-deftest bcat-analysis-prompts-ask-for-no-field-names ()
  "5.12.: every analysis is told that its fields are printed under
headings of their own and that none of them may be named — the Tibetan,
the Sanskrit and the bilingual Tibetan request alike, in one wording."
  (let ((rule "Never name a field of this JSON"))
    (should (string-match-p rule (bcat-analysis--print-rules)))
    (dolist (prompt (list (bcat-analysis-system-prompt "en")
                          (bcat-analysis-sanskrit-system-prompt "en")
                          (bcat-analysis-tibetan-system-prompt "en" t)))
      (should (string-match-p rule prompt))
      ;; the closing line stays the last
      (should (string-match-p "Never mention yourself\\.\\'" prompt)))))

;; --- a statement taken back in the same breath (5.12.) ---

(ert-deftest bcat-analysis-self-corrections ()
  "5.12. (Prüfung der Handouts MSA IX.64/65, Ursache 5): „bhūte kṛdanta —
actually gdv.“ stood in print — a statement taken back in the same
breath.  Such places in the answer's own texts are found, each as the
clause it stands in; the wording of a reference translation is none,
nor is the word inside a clause."
  (let ((parsed '((segments . (((num . 305)
                                (note . "jñeya: bhūte kṛdanta — actually gdv. of √jñā, „to be known“.")
                                (references . (((name . "Thurman 2004")
                                                (text . "It is — actually — a great art.")))))
                               ((num . 306)
                                (note . "The reading is actually attested in both witnesses."))))
                  (grammar . "veditavyaḥ: finite predicate (or rather: gerundive as predicate)."))))
    (should (equal '("bhūte kṛdanta — actually gdv. of √jñā"
                     "finite predicate (or rather: gerundive as predicate)")
                   (bcat-analysis-self-corrections parsed)))
    (should (equal '("Selbstkorrektur im Text: „bhūte kṛdanta — actually gdv. of √jñā“, „finite predicate (or rather: gerundive as predicate)“")
                   (bcat-analysis-wording-findings parsed nil)))
    (should-not (bcat-analysis-self-corrections '((grammar . "A plain statement."))))
    (should-not (bcat-analysis-wording-findings '((grammar . "A plain statement."))))
    (should-not (bcat-analysis-self-corrections nil))))

(ert-deftest bcat-analysis-prompts-ask-for-no-self-correction ()
  "5.12.: every analysis is told to write its final judgement only — the
Tibetan, the Sanskrit, the bilingual Tibetan request and the commentary,
in one wording."
  (require 'bcat-commentary)
  (let ((rule "never correct yourself in the text"))
    (dolist (prompt (list (bcat-analysis-system-prompt "en")
                          (bcat-analysis-sanskrit-system-prompt "en")
                          (bcat-analysis-tibetan-system-prompt "en" t)
                          (bcat-commentary-system-prompt "en")))
      (should (string-match-p rule prompt)))))

(ert-deftest bcat-analysis-prompts-show-no-self-correction ()
  "6.12. (Neuabruf MSA IX.64/65): the rule against self-corrections quoted
one — „bhūte kṛdanta — actually gdv.“ — and three of the four Sanskrit
answers wrote exactly that at their gerundive (veditavyaḥ twice,
vijñeyaḥ; before the rule: one of four).  No prompt shows the model a
wording the tool reports in an answer
\(`bcat-analysis--self-correction-regexp')."
  (require 'bcat-commentary)
  (let ((case-fold-search t))
    (dolist (prompt (list (bcat-analysis-system-prompt "en")
                          (bcat-analysis-sanskrit-system-prompt "en")
                          (bcat-analysis-tibetan-system-prompt "en" t)
                          (bcat-commentary-system-prompt "en")))
      (should-not (bcat-analysis-self-corrections `((note . ,prompt)))))))

(ert-deftest bcat-analysis-sanskrit-prompt-names-the-gerundive ()
  "6.12. (Neuabruf MSA IX.64/65): of the participles the forms rule named
one, „bhūte kṛdanta (ppp., kta)“ — and the answers began the gerundives
veditavyaḥ and vijñeyaḥ with that name.  The rule gives the present
participle and the gerundive their names beside it."
  (let ((prompt (bcat-analysis-sanskrit-system-prompt "en")))
    (should (string-match-p (regexp-quote "\"bhūte kṛdanta (ppp., kta)\"") prompt))
    (should (string-match-p (regexp-quote "\"vartamāne kṛdanta (pres. p., śatṛ)\"") prompt))
    (should (string-match-p (regexp-quote "\"kṛtya (gerundive, tavya)\"") prompt))))

;; --- the stem of a verb by the table of verb stems (5.12.) ---

(defconst bcat-analysis-test--verb-rows
  '(("ston" "Present: {ston} CD.\nPast: {bstan} CD. {bstand} LZ.\nFuture: {bstan} CD.\nImperative: {ston} CD.")
    ("sdud" "Present: {sdud} CD.\nPast: {bsdus} CD.\nFuture: {bsdu} CD.\nImperative: {sdus} CD."))
  "Two verbs of Hill's lexicon as the Steinert database has them.")

(ert-deftest bcat-analysis-tables-check-verb-stems ()
  "5.12. (Prüfung MSA IX.64/65, Ursache 3): „V pf.“ stood at ston pa.
The last cell of a Tibetan word's column is set by the table of verb
stems (`bcat-verbs-check-function') — in the table a fetch builds from
the answer's words, and in the tables of a file written before (C-c u L
of a sentence file, of a commentary document).  What the table allows
stays; without a table nothing changes."
  (let* ((words '(((wylie . "bzo ston pa") (gloss . "displaying artistry") (function . "V pf. · verbal noun"))
                  ((wylie . "dang") (gloss . "and") (function . "COM"))
                  ((wylie . "bstan pa") (gloss . "shown") (function . "V pf."))))
         (uchen "བཟོ་སྟོན་པ་དང་བསྟན་པ")
         (bcat-verbs--index nil))
    (bcat-verbs-load nil)
    (let ((plain (bcat-analysis-gloss-table words uchen)))
      (should (string-match-p "V pf\\. · verbal noun" plain))
      (should (eq plain (bcat-analysis-tables-with-verb-stems plain)))
      (should (equal plain (car (bcat-analysis-compact-tables plain))))
      (bcat-verbs-load bcat-analysis-test--verb-rows)
      ;; a fetch: the table from the answer's words
      (let ((table (bcat-analysis-gloss-table words uchen)))
        (should (string-match-p "V pres\\. · verbal noun" table))
        (should-not (string-match-p "V pf\\. · verbal noun" table))
        ;; bstan pa is a perfect
        (should (string-match-p "| V pf\\. +|" table))
        ;; C-c u L: the tables of a file written before
        (let ((set (bcat-analysis-tables-with-verb-stems plain)))
          (should (equal table set))
          (should (eq set (bcat-analysis-tables-with-verb-stems set))))
        (should (equal table (car (bcat-analysis-compact-tables plain))))))))

(ert-deftest bcat-analysis-wording-findings-name-verb-stems ()
  "5.12.: what the table of verb stems sets right in an answer is said
after the fetch, word and reason — nothing is changed in silence."
  (let ((bcat-verbs--index nil)
        (parsed '((segments . (((num . 1888)
                                (words . (((wylie . "bzo ston pa") (gloss . "displaying artistry")
                                           (function . "V pf. · verbal noun"))
                                          ((wylie . "dang") (gloss . "and") (function . "COM"))))))))))
    (bcat-verbs-load bcat-analysis-test--verb-rows)
    (should (equal '("Verbstamm nach Hills Tabelle gesetzt: bzo ston pa: „V pf.“ → „V pres.“ (ston: Präsens/Imperativ von ston pa)")
                   (bcat-analysis-wording-findings parsed)))
    (bcat-verbs-load nil)
    (should-not (bcat-analysis-wording-findings parsed))))

(ert-deftest bcat-analysis-texts-check-verb-claims ()
  "6.12. (MSA IX.65 neu abgerufen): the note on the difference said
„/bstan/ (pf. of /'chad pa/)“ — the error the word tables are guarded
against, in the running text.  On the way to print the verb a text names
for a Tibetan form is set by the table of verb stems
\(`bcat-verbs-check-claims'), a fetch and C-c u L alike; the user's own
sections stay as they are, and what a fetch says names what was set —
not what the answer quotes from others.  Without a table nothing
changes."
  (let ((bcat-verbs--index nil)
        (context '((difference . "the verse (507) uses /bstan/ (pf. of /'chad pa/ / 'to show').")
                   (my-notes . "/bstan/ (pf. of /'chad pa/) — meine Frage")))
        (parsed '((substantive_difference . "the verse (507) uses /bstan/ (pf. of /'chad pa/ / 'to show').")
                  (references . (((name . "X") (text . "/bsdu ba/ (pf. of /sdud pa/)")))))))
    (bcat-verbs-load nil)
    (should (eq context (bcat-analysis-context-for-print context)))
    (should-not (bcat-analysis-wording-findings parsed))
    (bcat-verbs-load bcat-analysis-test--verb-rows)
    (let ((print (bcat-analysis-context-for-print context)))
      (should (equal "the verse (507) uses /bstan/ (pf. of /ston pa/ / 'to show')."
                     (cdr (assq 'difference print))))
      (should (equal "/bstan/ (pf. of /'chad pa/) — meine Frage" (cdr (assq 'my-notes print))))
      (should (eq print (bcat-analysis-context-for-print print))))
    (should (equal '("Verbstamm nach Hills Tabelle gesetzt: bstan: „pf. of /'chad pa/“ → „pf. of /ston pa/“ (bstan: Perfekt/Futur von ston pa)")
                   (bcat-analysis-wording-findings parsed)))
    (bcat-verbs-load nil)))

(ert-deftest bcat-analysis-requests-carry-verb-stems ()
  "5.12.: every Tibetan request lists the stems of the verbs of its text
from the table of verb stems — the Tibetan analysis, the Tibetan request
of a pair and the commentary —, so that the texts of the answer name
the stem the table then shows.  The words' rule says to label the stem
the form is, and its example cites the verb spangs is of: spong ba
\(„'pong ba“ is no verb of the lexicon)."
  (require 'bcat-commentary)
  (let ((bcat-verbs--index nil)
        (segs '((38 "བཟོ་སྟོན་པ་དང་།" "bzo ston pa dang /")))
        (block (concat "\n\nVerb stems (Hill's lexicon) of verbs in this text — label the stem a form is by them:\n"
                       "- ston: pres. ston · pf. bstan · fut. bstan · imp. ston\n\n")))
    (bcat-verbs-load bcat-analysis-test--verb-rows)
    (dolist (user (list (bcat-analysis-user-prompt 9 nil segs nil)
                        (bcat-analysis-tibetan-user-prompt 9 nil '((1 "kāyaḥ" nil)) segs nil)
                        (bcat-commentary-user-prompt '((1 . "ji ltar")) (list (cons 258 segs)) nil)))
      (should (string-match-p (regexp-quote block) user)))
    ;; no verb whose stems differ: no paragraph
    (should-not (string-match-p "Verb stems"
                                (bcat-analysis-user-prompt 9 nil '((38 "ཆོས་ཉིད།" "chos nyid/")) nil)))
    (bcat-verbs-load nil)
    (should-not (string-match-p "Verb stems" (bcat-analysis-user-prompt 9 nil segs nil))))
  (let ((rule (bcat-analysis--words-rule "English")))
    (should (string-match-p "which stem the form is" rule))
    (should (string-match-p "V pf\\. (spong ba)" rule))
    (should-not (string-match-p "'pong" rule))))

;; --- the own translation is not the machine's (5.12.) ---

(defun bcat-analysis-test--copy-segment (num own machine &optional scholar)
  "A segment NUM of an answer: its translation OWN, DharmaMitra's part
MACHINE, and SCHOLAR's (Thurman 2004) when given."
  `((num . ,num) (translation . ,own)
    (references . (((name . "DharmaMitra") (text . ,machine))
                   ,@(and scholar `(((name . "Thurman 2004") (text . ,scholar))))))))

(ert-deftest bcat-analysis-machine-copies ()
  "5.12. (Prüfung MSA IX.64/65, Ursache 8): from sentence 809 on the own
translation of the Sthiramati document was DharmaMitra's word for word,
with the key terms set in parentheses (24 of 41 segments).  The
segments whose translation is a machine translation's — but for what
stands in parentheses and brackets, marks and capitals — are found; a
few words alike are no copy (under five words nothing is compared, and
under three such segments nothing is said), nor is agreement with a
scholar's translation."
  (let* ((copied (list (bcat-analysis-test--copy-segment
                        1904 "the immeasurable enjoyment bodies (rdzogs par longs spyod pa'i sku: saṃbhogakāya) are also condensed into the enjoyment body, \\\\"
                        "the immeasurable enjoyment bodies are also condensed into the enjoyment body,")
                       (bcat-analysis-test--copy-segment
                        1914 "That which possesses the foundation for those [two bodies] is the dharma body (chos kyi sku),"
                        "That which possesses the foundation for those is the *dharma body*,")
                       (bcat-analysis-test--copy-segment
                        1923 "Because all Tathāgatas are equal and undifferentiated through the three bodies,"
                        "because all Tathāgatas are equal and undifferentiated through the three bodies,"
                        "Because all Tathāgatas are equal and undifferentiated through the three bodies,")))
         (own (list (bcat-analysis-test--copy-segment
                     1888 "Because this emanation body constantly displays artistry,"
                     "Because, by constantly displaying artistry,")
                    ;; three words: not compared
                    (bcat-analysis-test--copy-segment 1917 "In the sūtras," "In the sūtras,")))
         (parsed `((sentences . (((num . 809) (segments . ,(append own copied))))))))
    (should (equal '(:name "DharmaMitra" :copied (1904 1914 1923) :compared 4)
                   (bcat-analysis-machine-copies parsed)))
    (should (equal '("Übersetzung wortgleich mit DharmaMitra: 3 von 4 Segmenten (⟦1904⟧ ⟦1914⟧ ⟦1923⟧) — am Original prüfen oder neu abrufen")
                   (bcat-analysis-wording-findings parsed)))
    ;; two alike: nothing is said
    (should-not (bcat-analysis-machine-copies `((segments . ,(append own (cdr copied))))))
    ;; alike with a scholar's translation only: nothing
    (should-not (bcat-analysis-machine-copies
                 `((segments . ,(mapcar (lambda (s)
                                          (let ((text (alist-get 'translation s)))
                                            `((num . ,(alist-get 'num s)) (translation . ,text)
                                              (references . (((name . "Thurman 2004") (text . ,text)))))))
                                        copied)))))
    (should-not (bcat-analysis-machine-copies nil))))

(ert-deftest bcat-analysis-prompts-ask-for-an-own-translation ()
  "5.12.: every analysis is told that a machine translation among the
references is no source for its own, and a request that carries one
says so at the references."
  (require 'bcat-commentary)
  (dolist (prompt (list (bcat-analysis-system-prompt "en")
                        (bcat-analysis-sanskrit-system-prompt "en")
                        (bcat-analysis-tibetan-system-prompt "en" t)
                        (bcat-commentary-system-prompt "en")))
    (should (string-match-p "A machine translation among the reference translations is no source" prompt)))
  (let ((note "(DharmaMitra: a machine translation — quote its part for each segment, but translate from the original yourself.)"))
    (should (string-match-p (regexp-quote note)
                            (bcat-analysis--references-block '(("Lindtner 1981" . "x") ("DharmaMitra" . "y")))))
    (should-not (string-match-p "machine translation"
                                (bcat-analysis--references-block '(("Lindtner 1981" . "x")))))
    (should-not (string-match-p "machine translation" (bcat-analysis--references-block nil)))))

(ert-deftest bcat-analysis-prompts-ask-for-checked-decisions ()
  "5.12. (Prüfung MSA IX.64/65, Ursache 9): a „shift“ was built on bsten
te where the verse and the commentary have bstan, a difference on a
misread la sogs pa, translations from the Tibetan were called wrong by
the Sanskrit syntax, and the status of a bracketed reading changed from
note to note.  Every analysis is told: a difference of one syllable is
first a question about the transmitted text; a decision is checked
against all the request gives and says what it rests on; the state of
the text is described only as far as the request shows it."
  (require 'bcat-commentary)
  (dolist (prompt (list (bcat-analysis-system-prompt "en")
                        (bcat-analysis-sanskrit-system-prompt "en")
                        (bcat-analysis-tibetan-system-prompt "en" t)
                        (bcat-commentary-system-prompt "en")))
    (should (string-match-p "rests on a single syllable or letter" prompt))
    (should (string-match-p "check it against everything the request gives" prompt))
    (should (string-match-p "only as far as the request shows it" prompt))))

(ert-deftest bcat-analysis-prompts-translate-the-text-as-transmitted ()
  "Carsten 6.12.2026 (MSA IX.64/65, entscheidungen-IX.64-65.org): „wir
sollten als Regel den Text erstmal immer wörtlich nehmen“ — „Die
Übersetzung gibt den überlieferten Text wieder …, mit Zeichen an der
Stelle; Verdacht, Konjektur und Übersetzung unter der Konjektur stehen
in der Note.“  The analysis had translated /mahāmāyo/ as „a great means“
after the /mahopāyo/ in brackets, /bsten te/ as „is shown“ after
/bstan/, and read a sentence of Sthiramati with a gap as if it were
whole.  Every analysis — a commentary's too — is told: the translation
renders the text as transmitted, † at the place, and the note of the
segment has the suspicion, the conjecture and the translation under it;
the proposed translation decides such a point for the transmitted text."
  (require 'bcat-commentary)
  (should (string-match-p "Translate the text as it is transmitted" (bcat-analysis--print-rules)))
  (dolist (prompt (list (bcat-analysis-system-prompt "en")
                        (bcat-analysis-sanskrit-system-prompt "en")
                        (bcat-analysis-tibetan-system-prompt "en" t)
                        (bcat-commentary-system-prompt "en")))
    (should (string-match-p "Translate the text as it is transmitted" prompt))
    (should (string-match-p "Set † directly after the word" prompt))
    (should (string-match-p "begin the note of that segment with †" prompt))
    (should (string-match-p "the translation under that reading" prompt))
    (should (string-match-p "nothing is supplied to fill a gap" prompt)))
  ;; the proposal of the comparison follows the transmitted text too
  (dolist (prompt (list (bcat-analysis-system-prompt "en")
                        (bcat-analysis-sanskrit-system-prompt "en")
                        (bcat-analysis-tibetan-system-prompt "en" t)))
    (should (string-match-p "a point about the wording of the text is decided for the text as transmitted"
                            prompt))))

(ert-deftest bcat-analysis-prompts-ask-for-each-point-once ()
  "5.12. (Prüfung MSA IX.64/65, Ursache 10): the question mahāmāya or
mahopāya stood about seven times in the philology part of one verse,
and Structure retold Grammar.  Every analysis is told to argue a point
in one place and to name it elsewhere by its segment."
  (require 'bcat-commentary)
  (dolist (prompt (list (bcat-analysis-system-prompt "en")
                        (bcat-analysis-sanskrit-system-prompt "en")
                        (bcat-analysis-tibetan-system-prompt "en" t)
                        (bcat-commentary-system-prompt "en")))
    (should (string-match-p "Argue each point once" prompt))
    (should (string-match-p "does not retell" prompt))))

(ert-deftest bcat-analysis-prompts-ask-for-the-given-numbers ()
  "6.12. (MSA IX.64/65, Sthiramati 812–814): the second part of a
commentary in two parts gave its eight segments as 1–8 and pointed to
„3“, „6“ and „Segment 7“ in its notes — they are 1909–1916, so none of
them got its analysis.  Every analysis is told what the number of a
segment is — the one in square brackets before it, never a count of its
own — and to point to a segment by that number."
  (require 'bcat-commentary)
  (dolist (prompt (list (bcat-analysis-system-prompt "en")
                        (bcat-analysis-sanskrit-system-prompt "en")
                        (bcat-analysis-tibetan-system-prompt "en" t)
                        (bcat-commentary-system-prompt "en")))
    (should (string-match-p (regexp-quote "the number in square brackets before the segment") prompt))
    (should (string-match-p "never count the segments yourself" prompt))
    (should (string-match-p "point to it by this number" prompt))))

(ert-deftest bcat-analysis-prompts-keep-the-request-out-of-print ()
  "6.12. (Prüfung MSA IX.64/65, Runde 2): the print spoke of what only
the fetch knows — „das Material des Requests lässt die Frage offen“,
„the commentary continues in sentences 812–814 (not analysed here)“,
„(nicht Teil dieses Abschnitts)“ — and called segments pādas („pāda
305“ for a half-verse, „pāda 1884“ for a segment of the commentary).
Every analysis is told that the reader never sees the request and that
a number names a segment; the rules quote none of those wordings."
  (require 'bcat-commentary)
  (dolist (prompt (list (bcat-analysis-system-prompt "en")
                        (bcat-analysis-sanskrit-system-prompt "en")
                        (bcat-analysis-tibetan-system-prompt "en" t)
                        (bcat-commentary-system-prompt "en")))
    (should (string-match-p "The reader never sees this request" prompt))
    (should (string-match-p "name the source itself" prompt))
    (should (string-match-p "A number names a segment, never a pāda" prompt))
    (should-not (string-match-p "not analysed\\|not given, not shown\\|Material des" prompt))))

(ert-deftest bcat-analysis-read-reports-truncation ()
  "30.10., AS sentence 2: the answer ended after 41 283 characters in the
middle of „grammar“ — Claude had reached the output limit.  C-c u G
reported „JSON-Fehler bei Zeichen 40932“, which says nothing about the
cause.  An answer whose object never closes is reported as cut off at
the token limit; a complete but broken one keeps its JSON error."
  (let ((cut (concat "{\"segments\": [{\"num\": 15, \"words\": []},"
                     " {\"num\": 16, \"words\": [{\"word\": \"pañca\"}]}],"
                     " \"grammar\": \"Sentence 2 is a complete catechetical unit {sic} with")))
    (should-not (car (bcat-analysis-read cut)))
    (should (string-match-p "abgeschnitten" (cdr (bcat-analysis-read cut))))
    (should (string-match-p "tibetan-claude-max-tokens" (cdr (bcat-analysis-read cut)))))
  (should (string-match-p "JSON-Fehler"
                          (cdr (bcat-analysis-read "{\"segments\": [1 2], \"grammar\": \"g\"}")))))

(ert-deftest bcat-analysis-parse-repairs-missing-bracket ()
  "22.11., MSA XI.17 (kept answer of sent-036, 22 KB, complete): in the
list of compounds the last entry was not closed —
{\"word\": \"sat-kalpasya\", \"analysis\": \"…\" ], \"structure\": … —
and the whole answer was lost („nicht lesbar“; the verse had no analysis
and no PDF).  A `]' that comes while an object is open inside the array
closes that object first; likewise a `}' while an array is open inside
the object.  Valid JSON is left alone."
  (let* ((answer (concat "{\"segments\": [{\"num\": 160, \"compounds\": [\n"
                         "        {\"word\": \"āśraya-parāvṛttau\", \"analysis\": \"ṣaṣṭhī tatpuruṣa\"},\n"
                         "        {\"word\": \"sat-kalpasya\", \"analysis\": \"karmadhāraya (abhūtaparikalpa)\"\n"
                         "      ],\n      \"structure\": \"/tathā/ [adv.]\"}], \"grammar\": \"g\"}"))
         (parsed (bcat-analysis-parse answer))
         (seg (car (alist-get 'segments parsed))))
    (should parsed)
    (should (equal '("āśraya-parāvṛttau" "sat-kalpasya")
                   (mapcar (lambda (c) (alist-get 'word c)) (alist-get 'compounds seg))))
    (should (equal "karmadhāraya (abhūtaparikalpa)" (alist-get 'analysis (cadr (alist-get 'compounds seg)))))
    (should (equal "/tathā/ [adv.]" (alist-get 'structure seg)))
    (should (equal "g" (alist-get 'grammar parsed))))
  ;; the other way round: an array left open inside an object
  (let ((parsed (bcat-analysis-parse "{\"segments\": [{\"num\": 1, \"words\": [\"a\", \"b\"}], \"grammar\": \"g\"}")))
    (should (equal '("a" "b") (alist-get 'words (car (alist-get 'segments parsed)))))
    (should (equal "g" (alist-get 'grammar parsed))))
  ;; a bracket inside a string is text
  (let ((golden "{\"segments\": [{\"num\": 1, \"structure\": \"x ] y } z\"}]}"))
    (should (equal golden (bcat-analysis--repair-json golden)))))

(ert-deftest bcat-analysis-read-complete-answer-is-not-cut-off ()
  "22.11., MSA XI.17: the answer was complete — it ended with its last
brace and the closing fence — but one bracket inside did not match, and
C-c u G said „abgeschnitten — Grenze `tibetan-claude-max-tokens'
erreicht“.  That sends one looking for a limit that was not reached
\(22 KB of 32 000 tokens).  Cut off is only an answer that does not end
with the brace of its object; a complete one that cannot be read says
where its JSON breaks."
  ;; two closers missing — the list of segments and the object never
  ;; close; that is beyond mending
  (let* ((broken (concat "```json\n{\"segments\": [{\"num\": 1, \"x\": [{\"a\": 1 ],\n"
                         " \"grammar\": \"g\"}\n```"))
         (read (bcat-analysis-read broken)))
    (should-not (car read))
    (should-not (string-match-p "abgeschnitten" (cdr read)))
    (should (string-match-p "JSON-Fehler" (cdr read))))
  ;; really cut off: still said so
  (should (string-match-p "abgeschnitten"
                          (cdr (bcat-analysis-read
                                (concat "{\"segments\": [{\"num\": 15, \"words\": []},"
                                        " {\"num\": 16, \"words\": [{\"word\": \"pañ"))))))

(ert-deftest bcat-analysis-parse-repairs-copied-text ()
  "The prompt asks for the reference translations verbatim inside JSON
strings — Lindtner's verse 9 with its note (a paragraph break; Eimer
quoted as \"Um die Hemmnisse, nämlich die \"Befleckungen\", …\").  A raw
line break or tab, or an unescaped inner quote, must not cost the whole
answer (28.10., Satz 9 „nicht lesbar“).  Valid JSON is left alone."
  (let* ((lindtner (concat "When a yogi understands it he abandons the obstructions. [fn:9]\n\n"
                           "[fn:9] Eimer's translation \"Um die Hemmnisse, nämlich die "
                           "\"Befleckungen\", restlos aufzugeben, . . . \" is wrong."))
         (answer (concat "{\"segments\": [{\"num\": 41, \"note\": \"a\tb\"}], "
                         "\"references\": [{\"name\": \"Lindtner 1981\", \"text\": \""
                         lindtner "\"}], \"grammar\": \"g\"}"))
         (parsed (bcat-analysis-parse answer)))
    (should parsed)
    (should (equal lindtner (alist-get 'text (car (alist-get 'references parsed)))))
    (should (equal "a\tb" (alist-get 'note (car (alist-get 'segments parsed)))))
    (should (equal "g" (alist-get 'grammar parsed)))
    (let ((golden (bcat-analysis-test--answer)))
      (should (equal golden (bcat-analysis--repair-json golden))))))

(ert-deftest bcat-analysis-parse-repairs-invalid-escape ()
  "29.10., bDen 9 (kept answer): in the structure line Claude escaped the
apostrophe of the genitive — /shes bya/ =\\='i= [GEN] — and that is
no JSON escape, so the whole answer was lost.  A backslash before a
character JSON does not escape is dropped; valid escapes stay."
  (let ((parsed (bcat-analysis-parse
                 (concat "```json\n{\"segments\": [{\"num\": 41, \"structure\": "
                         "\"/shes bya/ =\\'i= [GEN] \\u00b7 \\\"x\\\" a\\nb\"}]}\n```"))))
    (should parsed)
    (should (equal "/shes bya/ ='i= [GEN] · \"x\" a\nb"
                   (alist-get 'structure (car (alist-get 'segments parsed)))))))

(ert-deftest bcat-analysis-parse-repairs-quote-before-bracket ()
  "30.10., bDen 16 (kept answer, „JSON-Fehler bei Zeichen 988“): in the
structure line Claude escaped the opening quote of a gloss but not the
closing one, and a bracket followed — =\\='gyur= [TERM + auxiliary,
\\\"come to realize\"].  A quote before `]' ended the string, though the
string is a value in an object, where `]' cannot close anything.
Whether a quote can end a string depends on where the string stands: a
key before `:', a value in an object before `}' or `,', an element of
an array before `]' or `,'."
  (let ((parsed (bcat-analysis-parse
                 (concat "{\"segments\": [{\"num\": 66, "
                         "\"shift\": \"Apple 2019: \"from them\" (plural) — singular.\", "
                         "\"structure\": \"/rtogs par/ ='gyur= [TERM + auxiliary → future, "
                         "\\\"come to realize\"] → main clause of 16ab\",\n"
                         "\"note\": \"n\", \"words\": [\"a\", \"b\"]}]}"))))
    (should parsed)
    (let ((seg (car (alist-get 'segments parsed))))
      (should (equal "/rtogs par/ ='gyur= [TERM + auxiliary → future, \"come to realize\"] → main clause of 16ab"
                     (alist-get 'structure seg)))
      (should (equal "Apple 2019: \"from them\" (plural) — singular." (alist-get 'shift seg)))
      (should (equal "n" (alist-get 'note seg)))
      (should (equal '("a" "b") (alist-get 'words seg))))))

(ert-deftest bcat-analysis-parse-repairs-missing-key ()
  "30.10., MSA IX.60 (Tibetan answer of sent-128, „JSON-Fehler bei
Zeichen 6210“): one reference came without its key —
{\"name\": \"DharmaMitra\", \"*The first is the support for the second.*\"}.
A string where a key belongs that is followed by `}' or `,' is a value
without key; in our answers the only bare text is a reference's, so it
becomes \"text\"."
  (let ((parsed (bcat-analysis-parse
                 (concat "{\"segments\": [{\"num\": 462, \"references\": ["
                         "{\"name\": \"Radich 2007\", \"text\": \"the first is the basis\"},\n"
                         "        {\"name\": \"DharmaMitra\", \"*The first is the support for the second.*\"}\n"
                         "      ], \"shift\": \"DharmaMitra: \\\"the second\\\"\"}], \"grammar\": \"g\"}"))))
    (should parsed)
    (let ((seg (car (alist-get 'segments parsed))))
      (should (equal '("the first is the basis" "*The first is the support for the second.*")
                     (mapcar (lambda (r) (alist-get 'text r)) (alist-get 'references seg))))
      (should (equal "DharmaMitra: \"the second\"" (alist-get 'shift seg))))
    (should (equal "g" (alist-get 'grammar parsed)))))

(ert-deftest bcat-analysis-mark-reference ()
  "The sentence-level paragraph of a reference is OUR text, note
included; its bold marks come from Claude's segment parts, in order: a
word marked in a later part is bolded where that part stands, not at an
earlier occurrence; whitespace may differ; a passage not found changes
nothing."
  (let ((text (concat "When it is so. When a yogi understands\nit he abandons the "
                      "obstructions (kleśajñeyāvaraṇa). [fn:9]\n\n"
                      "[fn:9] Eimer's \"Befleckungen\" is wrong.")))
    (should (equal (concat "When it is so. *When* a yogi understands\nit *he abandons* the "
                           "obstructions *(kleśajñeyāvaraṇa)*. [fn:9]\n\n"
                           "[fn:9] Eimer's \"Befleckungen\" is wrong.")
                   (bcat-analysis-mark-reference
                    text '("When it is so."
                           "*When* a yogi understands it"
                           "*he abandons* the obstructions *(kleśajñeyāvaraṇa)*."
                           "*nowhere*"))))
    (should (equal text (bcat-analysis-mark-reference text nil)))
    (should (equal text (bcat-analysis-mark-reference text '("no *such* part"))))))

(ert-deftest bcat-analysis-no-links-keeps-compound-brackets ()
  "30.10.: 8646ec1 made every doubled bracket single — and would have
flattened Claude's bracketing of Sanskrit compounds (TĀ sent-209, AS
sent-3, TĀ sent-1015), which org never reads as a link.  Only what org
takes for a link loses its doubled brackets."
  (dolist (s '("parsed as [[tad-upāsā]-antika]-dūrataḥ."
               "tatpuruṣa: [[[pañca-ākāra] ātmavastu] udbhāvanatā]-tām."
               "[[[[kula + akula] + ubhaya]-cchaṭā]-ātmaka] + [hakāra + [ardha + ardha]-rūpa]]"))
    (should (equal s (bcat-analysis-no-links s))))
  (should (equal "ni [topic] chos" (bcat-analysis-no-links "ni [[topic]] chos")))
  (should (equal "see [x][y] here" (bcat-analysis-no-links "see [[x][y]] here"))))

(ert-deftest bcat-analysis-answers-carry-no-links ()
  "Carsten 30.10.: „broken links sollten eigentlich nicht entstehen
können“.  No text from outside — Claude's answer, DharmaMitra's
translation — can form an org link in a file: every string of a parsed
answer that org would read as a link loses its doubled brackets (IX.60:
„[[topic]]“ aborted the export); single brackets stay."
  (let* ((parsed (bcat-analysis-parse
                  (concat "{\"segments\": [{\"num\": 1, \"words\": [{\"wylie\": \"ni\", \"gloss\": \"[[topic]]\"}],"
                          " \"note\": \"see [[x][y]] and [the other] two\","
                          " \"references\": [{\"name\": \"M\", \"text\": \"the [[other]] two.]]\"}]}],"
                          " \"grammar\": \"[[g]]\"}")))
         (strings '()))
    (should parsed)
    (cl-labels ((walk (x) (cond ((stringp x) (push x strings))
                                ((consp x) (walk (car x)) (walk (cdr x))))))
      (walk parsed))
    (should-not (cl-some (lambda (s) (string-match-p org-link-bracket-re s)) strings))
    (should (member "see [x][y] and [the other] two" strings))
    (should (member "[topic]" strings)))
  (should (equal "the [other] two." (bcat-analysis-no-links "the [[other]] two.")))
  (cl-letf (((symbol-function 'tibetan-dharmamitra-api-chat-translate)
             (lambda (&rest _) "The first [[body]] is the support."))
            ((symbol-function 'tibetan-dharmamitra-translation--target-lang) (lambda (&rest _) "english"))
            ((symbol-function 'tibetan-dharmamitra-translation--input-encoding) (lambda (&rest _) "auto")))
    (should (equal "The first [body] is the support."
                   (bcat-sentence--dharmamitra "/nonexistent/sent-001.org"
                                               '(:sent-num 1 :segs ((1 . "x"))))))))

(ert-deftest bcat-analysis-glossed-line-never-a-link ()
  "30.10., MSA IX.60 (Sthiramati 1783): Claude glossed the particle /ni/
as \"[topic]\" — brackets included — and the verse line read
„ni [[topic]]“, an org link; the export of the commentary aborted
(„Unable to resolve link: \"topic\"“) and no PDF came.  A gloss in
its own brackets loses them; brackets inside a gloss become
parentheses — in the Tibetan and in the Sanskrit line."
  (let ((line (bcat-analysis-glossed-line
               "rang bzhin ni chos/"
               '(((wylie . "rang bzhin") (gloss . "[nature]") (function . "N"))
                 ((wylie . "ni") (gloss . "[topic]") (function . "TOP"))
                 ((wylie . "chos") (gloss . "the [other] two") (function . "N"))))))
    (should (equal "rang bzhin [nature] ni [topic] chos [the (other) two] /" line))
    (should-not (string-match-p "\\[\\[\\|\\]\\]" line)))
  (should (equal "atra [here] /"
                 (bcat-analysis-padapatha-line "atra /" '(((word . "atra") (gloss . "[here]")))))))

(ert-deftest bcat-analysis-glossed-line ()
  "Carsten 29.10.: translating segment by segment meant scrolling (on
the reMarkable: turning pages) between the verse and the tables — „die
Vokabeln in Klammern beim Text“.  Each verse line carries its words'
glosses in brackets, a particle its function; a line the words do not
cover exactly stays plain Wylie (the text is never altered)."
  (let ((words '(((wylie . "rnal 'byor pa") (gloss . "yogin") (function . "N · agent"))
                 ((wylie . "yis") (gloss . "") (function . "ERG"))
                 ((wylie . "de") (gloss . "that (= paramārtha)") (function . "DEM · object"))
                 ((wylie . "rtogs") (gloss . "realizes") (function . "V pf. (rtogs pa) · main verb"))
                 ((wylie . "na") (gloss . "if") (function . "CONV · cond.")))))
    (should (equal (concat "rnal 'byor pa [yogin] yis [ERG] de [that (= paramārtha)] "
                           "rtogs [realizes] na [CONV · cond.] / /")
                   (bcat-analysis-glossed-line "rnal 'byor pa yis de rtogs na/ /" words)))
    (should (equal "rnal 'byor pa yis de rtogs na/ /"
                   (bcat-analysis-glossed-line "rnal 'byor pa yis de rtogs na/ /" (butlast words))))
    ;; „?“ = unknown (the rump before C-c u G): no bracket at all.
    (should (equal "ka kha [k] /"
                   (bcat-analysis-glossed-line
                    "ka kha/" '(((wylie . "ka") (gloss . "?") (function . "?"))
                                ((wylie . "kha") (gloss . "k") (function . "N"))))))
    (should (equal "ka/ /" (bcat-analysis-glossed-line "ka/ /" nil)))))

(ert-deftest bcat-analysis-prompts ()
  "System prompt: the JSON schema and the target language; user prompt:
the document context, every segment with Tibetan and Wylie, each
reference translation by name (or \"none\")."
  (let ((sys-en (bcat-analysis-system-prompt "en"))
        (sys-de (bcat-analysis-system-prompt "de"))
        (user (bcat-analysis-user-prompt
               9 "SDA 9"
               '((38 "བརྗོད་དུ་མེད་པ། །" "brjod du med pa/ /")
                 (39 "འགྱུར་བ་མེད་པ། །" "'gyur ba med pa/ /"))
               '(("Lindtner 1981" . "inexpressible") ("DharmaMitra" . "Inexpressible"))
               '("Atiśa, Satyadvayāvatāra"))))
    (dolist (key '("\"segments\"" "\"words\"" "\"gloss\"" "\"function\"" "\"shift\""
                   "\"structure\"" "\"note\"" "\"concepts\"" "\"grammar\"" "\"units\""))
      (should (string-match-p (regexp-quote key) sys-en)))
    ;; 29.10.: Claude no longer copies whole reference translations
    ;; (verbatim copies broke the JSON and dropped Lindtner's note) —
    ;; the sentence-level marks come from the segment parts.
    (should-not (string-match-p "in full" sys-en))
    (should-not (string-match-p "in full" (bcat-analysis-align-system-prompt "en")))
    (should (string-match-p "not its notes" sys-en))
    (should (string-match-p "not its notes" (bcat-analysis-align-system-prompt "en")))
    (should (string-match-p "in English" sys-en))
    (should (string-match-p "in German" sys-de))
    (should (string-match-p "\\`Atiśa, Satyadvayāvatāra" user))
    (should (string-match-p "Sentence 9 (SDA 9)" user))
    (should (string-match-p (regexp-quote "[38] Tibetan: བརྗོད་དུ་མེད་པ། །\n     Wylie: brjod du med pa/ /") user))
    (should (string-match-p "=== Lindtner 1981 ===\ninexpressible" user))
    (should (string-match-p "=== DharmaMitra ===\nInexpressible" user))
    (should (string-match-p "Reference translations:\nnone"
                            (bcat-analysis-user-prompt 1 nil '((1 "ཀ" "ka")) nil)))))

(ert-deftest bcat-analysis-word-with-case-function ()
  "29.10., bDen 9 seg. 41: Claude gave the word „shes bya'i“ (the
knowable + genitive clitic) the function „GEN · second member of
compound“.  It was taken for a particle: no dictionary link in the
table, and the verse showed the label instead of its gloss.  Only a
single syllable can be a particle; a word of several syllables keeps
its link and its gloss whatever its function begins with."
  (let ((words '(((wylie . "nyon mongs") (gloss . "afflictions") (function . "N · first member"))
                 ((wylie . "shes bya'i") (gloss . "of the knowable")
                  (function . "GEN · second member of compound"))
                 ((wylie . "sgrib pa") (gloss . "obscurations") (function . "N · object, ABS"))
                 ((wylie . "spangs") (gloss . "abandoned") (function . "V pf. (spong ba)")))))
    (should (string-match-p (regexp-quote "[[steinert:shes bya'i][shes bya'i]]")
                            (bcat-analysis-gloss-table words)))
    (should (equal (concat "nyon mongs [afflictions] shes bya'i [of the knowable] "
                           "sgrib pa [obscurations] spangs [abandoned] / /")
                   (bcat-analysis-glossed-line "nyon mongs shes bya'i sgrib pa spangs/ /" words)))))

(ert-deftest bcat-analysis-words-without-shad ()
  "5.12., MSA IX.64–65 (Sthiramati 1888–1934, the verse IX.65 in
Tibetan): the answer gave the last word of a line with its shad —
„dang /“, „phyir ro/ /“ — or the shad as a word of its own („/“,
glossed „line break“, PUNCT).  Such words did not cover their line, so
it kept the dictionaries' glosses (31 of 54 lines of the commentary:
„ro [(1) taste; flavor(2)…]“); the table linked „dang /“ and „/“ to
the dictionary, and the particle was no particle any more.  The shad is
no part of a word, and no word."
  (let* ((base '((segments ((num . 1) (uchen . "སྐྱེ་བ་སྟོན་པ་དང་།")
                            (wylie . "skye ba ston pa dang /")
                            (glossed . "skye ba [birth; production…] ston pa [verb: indicate; teach…] dang [COM] /"))
                           ((num . 2) (uchen . "ཡིན་པའི་ཕྱིར་རོ། །")
                            (wylie . "yin pa'i phyir ro/ /")
                            (glossed . "yin pa'i phyir [because it is…] ro [(1) taste; flavor(2)…] / /")))))
         (parsed '((segments ((num . 1)
                              (words ((wylie . "skye ba ston pa") (gloss . "displaying birth")
                                      (function . "V · verbal noun"))
                                     ((wylie . "dang /") (gloss . "and") (function . "COM"))))
                             ((num . 2)
                              (words ((wylie . "yin pa'i") (gloss . "being") (function . "COP"))
                                     ((wylie . "phyir ro/ /") (gloss . "because") (function . "PART · causal"))
                                     ((wylie . "/") (gloss . "line break") (function . "PUNCT")))))))
         (segs (alist-get 'segments (bcat-analysis-context base parsed))))
    ;; the lines carry the answer's glosses, the particle its label
    (should (equal "skye ba ston pa [displaying birth] dang [COM] /" (alist-get 'glossed (nth 0 segs))))
    (should (equal "yin pa'i [being] phyir ro [because] / /" (alist-get 'glossed (nth 1 segs))))
    ;; the tables: no shad in a word, no column for the shad, the particle without a link
    (dolist (seg segs)
      (should-not (string-match-p "/\\]\\|line break\\|PUNCT" (alist-get 'gloss-table seg))))
    (should (string-match-p "| dang +|" (alist-get 'gloss-table (nth 0 segs))))
    (should (string-match-p (regexp-quote "[[steinert:phyir ro][phyir ro]]")
                            (alist-get 'gloss-table (nth 1 segs))))
    ;; the Tibetan of a bilingual sentence (the answer of the Tibetan request)
    (let ((table (alist-get 'gloss-table
                            (car (bcat-analysis--tibetan-answered
                                  '(((num . 2) (uchen . "ཡིན་པའི་ཕྱིར་རོ། །") (wylie . "yin pa'i phyir ro/ /")))
                                  parsed)))))
      (should (string-match-p (regexp-quote "[[steinert:phyir ro][phyir ro]]") table))
      (should-not (string-match-p "/\\]\\|line break\\|PUNCT" table)))))

(ert-deftest bcat-analysis-glossed-after-fetch-never-the-dictionaries ()
  "5.12., review of MSA IX.64–65: a line the answer's words did not
cover kept what the rump had — the dictionaries' first senses („phan pa
[father]“, „par [1) to print, to publish.…]“) over a table of the
answer's words: two sources in one segment, and the raw one in the
line the reader translates from.  After a fetch a line shows the
answer's glosses or none — the line as transmitted.  A segment the
answer skipped keeps its rump: line and table are the dictionaries'
there."
  (let* ((dict "sems can la phan [benefit for sentient…] pa [father (01-Hopkins2015)] /")
         (base `((segments ((num . 1) (wylie . "sems can la phan pa/") (glossed . ,dict))
                           ((num . 2) (wylie . "sems can la phan pa/") (glossed . ,dict)
                            (gloss-table . "| RUMPF |")))))
         (parsed '((segments ((num . 1)
                              ;; „la“ left out: the words do not cover the line
                              (words ((wylie . "sems can") (gloss . "sentient beings") (function . "N"))
                                     ((wylie . "phan pa") (gloss . "benefit") (function . "N")))))))
         (segs (alist-get 'segments (bcat-analysis-context base parsed))))
    (should (equal "sems can la phan pa/" (alist-get 'glossed (nth 0 segs))))
    (should (equal dict (alist-get 'glossed (nth 1 segs))))
    (should (equal "| RUMPF |" (alist-get 'gloss-table (nth 1 segs))))))

(ert-deftest bcat-analysis-gloss-table-cells ()
  "Particles (function = a case or converb label) get no dictionary
link; a long gloss is cut to the table budget; a `|' in a cell is
escaped so the table holds."
  (let ((table (bcat-analysis-gloss-table
                '(((wylie . "rnal 'byor pa") (gloss . "yogin") (function . "N · agent"))
                  ((wylie . "yis") (gloss . "by") (function . "ERG"))
                  ((wylie . "na") (gloss . "if") (function . "CONV · cond."))
                  ((wylie . "de") (gloss . "a very long gloss that keeps on going and going")
                   (function . "DEM | object"))))))
    (should (string-match-p "\\[\\[steinert:rnal 'byor pa\\]\\[rnal 'byor pa\\]\\]" table))
    (should (string-match-p "| yis " table))
    (should-not (string-match-p "steinert:yis\\|steinert:na\\]" table))
    (should (string-match-p "\\[\\[steinert:de\\]" table))
    (should (string-match-p "…" table))
    (should (string-match-p "DEM \\\\vert object" table))
    (should (= 3 (length (split-string table "\n")))))
  (should (equal "" (bcat-analysis-gloss-table nil))))

(ert-deftest bcat-analysis-gloss-table-split ()
  "30.10., Sthiramati's prose: a segment of 23 words gave one table that
ran far into the margin of the PDF.  The words go into several tables,
in order, none wider than `bcat-analysis-tibetan-table-width' (since
4.11. as seen in the file: each column its widest cell + 3, up to 158;
the PDF chunks anew); a short segment stays one table."
  (let* ((words (cl-loop for i from 1 to 23
                         collect `((wylie . ,(format "rnam par shes %02d" i))
                                   (gloss . "consciousness")
                                   (function . "N · ABS"))))
         (table (bcat-analysis-gloss-table words))
         (tables (split-string table "\n\n")))
    ;; 3 + 16 = 19 per column: eight columns (153) fit in 158, nine (172) do not.
    (should (= 3 (length tables)))
    (should (equal '(8 8 7)
                   (mapcar (lambda (tb) (1- (length (split-string tb "steinert:")))) tables)))
    (should (equal (cl-loop for i from 1 to 23 collect (format "rnam par shes %02d" i))
                   (let ((pos 0) (out '()))
                     (while (string-match "\\]\\[\\([^]]+\\)\\]\\]" table pos)
                       (push (match-string 1 table) out)
                       (setq pos (match-end 0)))
                     (nreverse out))))
    (should (= 1 (length (split-string (bcat-analysis-gloss-table (last words 3)) "\n\n"))))))

(ert-deftest bcat-analysis-context-partial-answer ()
  "A segment Claude did not return keeps its rump table; empty fields
of a returned segment drop their lines; no references → no reference
lines and no „→“."
  (let* ((base '((segments ((num . 1) (wylie . "ka") (gloss-table . "| RUMPF |"))
                           ((num . 2) (wylie . "kha") (gloss-table . "| RUMPF2 |")))))
         (parsed '((segments ((num . 1)
                              (words ((wylie . "ka") (gloss . "k") (function . "N")))
                              (translation . "one") (references) (shift . "")
                              (structure . "s1") (note . "") (concepts . "")))
                   (grammar . "G") (translation . "one two") (references)
                   (comparison . "")))
         (ctx (bcat-analysis-context base parsed))
         (segs (alist-get 'segments ctx)))
    (should (string-match-p "steinert:ka" (alist-get 'gloss-table (nth 0 segs))))
    (should (equal "⟦1⟧ *Translation:* one" (alist-get 'translations (nth 0 segs))))
    (should (equal "| RUMPF2 |" (alist-get 'gloss-table (nth 1 segs))))
    (should-not (alist-get 'translations (nth 1 segs)))
    (should (equal "*Translation:* one two" (alist-get 'comparison ctx)))
    (should (equal "G" (alist-get 'grammar ctx)))))

;; ----------------------------------------------------------------------------
;; Bilingual — Sanskrit with the Tibetan translation (§5.74, Carsten 30.10.)
;; ----------------------------------------------------------------------------

(defun bcat-analysis-test--answer-003 (name)
  "Claude's answer NAME (\"asam\": the Sanskrit request, \"kunbtus\": the
Tibetan one) for AS sentence 3, drawn from the reviewed sample."
  (with-temp-buffer
    (insert-file-contents
     (expand-file-name (format "test/fixtures/bcat-analysis-sent-003-%s.json" name)
                       bcat-analysis-test--root))
    (buffer-string)))

(defun bcat-analysis-test--base-003 ()
  "The rump of AS sentence 3: header, the Sanskrit segments as
transmitted with their Devanāgarī, the Tibetan segments (Uchen, Wylie)."
  `((sent-num . "3")
    (source-link . "[[file:../asam-1-cat.org::*Sentence 3][asam-1-cat.org / Sentence 3]]")
    (parallel-link . "[[file:../../Tibetisch/analysis/sent-003-kunbtus.org][sent-003-kunbtus.org]]")
    (segment-list . "22, 23, 24, 25, 26, 27, 28")
    (parallel-segment-list . "77, 78, 79, 80, 81, 82, 83")
    (hash . "a845778a9a58bcb25a9de0b4f56596dd")
    (created . "2026-10-19")
    (last-analyzed . "2026-10-30")
    (tibetan-p . t)
    (segments
     . ,(cl-mapcar (lambda (n sa deva) `((num . ,n) (samhita . ,sa) (devanagari . ,deva)))
                   '(22 23 24 25 26 27 28)
                   '("kasmāt pañcaiva skandhāḥ."
                     "pañcākārātmavastūdbhāvanatām upādāya."
                     "saparigrahadehātmavastūdbhāvanatām upādāya."
                     "upabhogātmavastūdbhāvanatām upādāya."
                     "vyavahārātmavastūdbhāvanatām upādāya."
                     "dharmādharmābhisaṃskārātmavastūdbhāvanatām upādāya."
                     "tadāśrayātmavastūdbhāvanatām upādāya.")
                   '("कस्मात् पञ्चैव स्कन्धाः।"
                     "पञ्चाकारात्मवस्तूद्भावनताम् उपादाय।"
                     "सपरिग्रहदेहात्मवस्तूद्भावनताम् उपादाय।"
                     "उपभोगात्मवस्तूद्भावनताम् उपादाय।"
                     "व्यवहारात्मवस्तूद्भावनताम् उपादाय।"
                     "धर्माधर्माभिसंस्कारात्मवस्तूद्भावनताम् उपादाय।"
                     "तदाश्रयात्मवस्तूद्भावनताम् उपादाय।")))
    (tibetan
     . ,(cl-mapcar (lambda (n uchen wylie) `((num . ,n) (uchen . ,uchen) (wylie . ,wylie)))
                   '(77 78 79 80 81 82 83)
                   '("ཅིའི་ཕྱིར་ཕུང་པོ་རྣམས་ལྔ་ཁོ་ན་ཞེ་ན།"
                     "བདག་གི་གཞི་རྣམ་པ་ལྔ་བརྗོད་པའི་ཕྱིར་ཏེ།"
                     "བདག་གི་གཞི་ལུས་ཡོངས་སུ་གཟུང་བ་དང་བཅས་པ་བརྗོད་པ་དང་།"
                     "བདག་གི་གཞི་ལོངས་སྤྱོད་བརྗོད་པ་དང་།"
                     "བདག་གི་གཞི་ཐ་སྙད་བརྗོད་པ་དང་།"
                     "བདག་གི་གཞི་ཆོས་དང་ཆོས་མ་ཡིན་པ་མངོན་པར་འདུ་བྱེད་པ་བརྗོད་པ་དང་།"
                     "བདག་གི་གཞི་དེ་དག་གི་གནས་བརྗོད་པའི་ཕྱིར་རོ། །")
                   '("ci'i phyir phung po rnams lnga kho na zhe na/"
                     "bdag gi gzhi rnam pa lnga brjod pa'i phyir te/"
                     "bdag gi gzhi lus yongs su gzung ba dang bcas pa brjod pa dang /"
                     "bdag gi gzhi longs spyod brjod pa dang /"
                     "bdag gi gzhi tha snyad brjod pa dang /"
                     "bdag gi gzhi chos dang chos ma yin pa mngon par 'du byed pa brjod pa dang /"
                     "bdag gi gzhi de dag gi gnas brjod pa'i phyir ro/ /")))))

(defconst bcat-analysis-test--refs-003
  '(("Rahula/Boin-Webb 2001" . "Why are there only five aggregates? Because of the five methods by means of which [the idea] of self (ātman) makes its appearance: self as physical apprehension, self as experience, self as expression, self as the agent of all right and all wrong, and self as the basis of all that.")
    ("DharmaMitra" . "Why are there exactly five aggregates (skandhas)?
Because they serve to manifest the objective basis of the self (ātmavastu) in five ways:
1. By manifesting the objective basis of the self as the body together with its possessions;
2. By manifesting the objective basis of the self as the object of experience;
3. By manifesting the objective basis of the self as the ground for conventional designation (vyavahāra);
4. By manifesting the objective basis of the self as the formative activity (abhisaṃskāra) of merit and demerit (dharma-adharma);
5. By manifesting the objective basis of the self as the support (āśraya) for those [preceding aggregates]."))
  "The reference translations of AS sentence 3 as sent with the request.")

(ert-deftest bcat-analysis-bilingual-golden-003 ()
  "Carsten 30.10.: AS sentence 3 in both languages — the Sanskrit answer
and the Tibetan answer through the field builders into the bilingual
template = the reviewed sample, character for character: Devanāgarī
over IAST, padapāṭha, Uchen over Wylie under * Text; per Sanskrit
segment its Tibetan segment(s) in the heading and as Uchen over glossed
Wylie, the differences only where there are some, then the
translations; the Tibetan rendering of the whole sentence."
  (let ((bcat-template-directory
         (expand-file-name "Templates/analysis" bcat-analysis-test--root))
        (expected (with-temp-buffer
                    (insert-file-contents
                     (expand-file-name "Templates/analysis/samples/Bilingual.org"
                                       bcat-analysis-test--root))
                    (buffer-string))))
    (should (equal expected
                   (bcat-template-render-named
                    "bilingual"
                    (bcat-analysis-bilingual-context
                     (bcat-analysis-sanskrit-context
                      (bcat-analysis-test--base-003)
                      (bcat-analysis-parse (bcat-analysis-test--answer-003 "asam"))
                      bcat-analysis-test--refs-003)
                     (bcat-analysis-parse (bcat-analysis-test--answer-003 "kunbtus"))))))))

(defun bcat-analysis-test--bilingual-003 ()
  "AS sentence 3 rendered with the bilingual template from both answers."
  (let ((bcat-template-directory (expand-file-name "Templates/analysis" bcat-analysis-test--root)))
    (bcat-template-render-named
     "bilingual"
     (bcat-analysis-bilingual-context
      (bcat-analysis-sanskrit-context
       (bcat-analysis-test--base-003)
       (bcat-analysis-parse (bcat-analysis-test--answer-003 "asam"))
       bcat-analysis-test--refs-003)
      (bcat-analysis-parse (bcat-analysis-test--answer-003 "kunbtus"))))))

(ert-deftest bcat-analysis-bilingual-two-parts ()
  "Carsten 1.11.: both languages per segment (0269fe5) were „nicht gut
handelbar“ (AS 2: 41 Tibetan segments, 21 pages) — „Dann trennen wir
das bitte wieder. Erst Sanskrit, dann Tibetisch … so handeln, wie bei
den einsprachigen, nur dass zu den Tibetisch Übersetzungen noch die
Differenz zum Sanskrit ergänzt wird“, with jump marks.  * Text: the
Sanskrit as in a Sanskrit file — Devanāgarī over IAST, per segment its
mark with a link to its Tibetan segment(s), the tables, „→“; the
sentence translation.  * Tibetan: the Uchen, one line per Sanskrit
segment; per Tibetan segment its mark (link back), the tables, „→“;
after the last of a group the differences; the Tibetan translation of
the sentence."
  ;; 18.11., three parts: both originals under * Text (script over
  ;; transliteration); the Sanskrit segments open * Philology, the
  ;; Tibetan ones follow under ** Tibetan.
  (let* ((out (bcat-analysis-test--bilingual-003))
         (original (substring out (string-match "^\\* Text$" out) (string-match "^\\* Philology$" out)))
         (text (substring out (string-match "^\\* Philology$" out) (string-match "^\\*\\* Tibetan$" out)))
         (tib (substring out (string-match "^\\*\\* Tibetan$" out) (string-match "^\\*\\* Concepts$" out))))
    (should (string-match-p "\\`\\* Text\n#\\+begin_verse\nकस्मात्" original))
    (should (string-match-p
             (concat "#\\+end_verse\n\n#\\+begin_verse\nཅིའི་ཕྱིར་ཕུང་པོ་རྣམས་ལྔ་ཁོ་ན་ཞེ་ན།\n"
                     "ci'i phyir phung po rnams lnga kho na zhe na/\nབདག་གི་གཞི་རྣམ་པ")
             original))
    ;; 9.11.: the segment a heading, the original in bold under it;
    ;; 18.11.: the parts of the words under them in the table, below a
    ;; rule — no Word Formation.
    (should (string-match-p
             (concat "^\\*\\* <<skt-23>>⟦23⟧ · \\[\\[tib-78\\]\\[Tib\\. 78\\]\\]\n"
                     "\\*pañca-ākāra-ātma-vastu-udbhāvanatām upādāya\\.\\*\n\n"
                     "| pañca-ākāra-ātma-vastu-udbhāvanatām .*\n\\(?:|.*\n\\)*"
                     "|-[-+]*|\n| pañca: five .*\n\\(?:|.*\n\\)*"
                     "\n→ On account of their bringing to light .*\n\n"
                     "\\*\\* <<skt-24>>")
             text))
    (should-not (string-match-p "Word Formation" out))
    (should-not (string-match-p "བདག\\|Differences" text))
    ;; 18.11.: the translation of the sentence closes * Text
    (should (string-match-p "\n\\*Translation:\\* Why are there just five aggregates[^\n]*\n\n\\'" original))
    (should-not (string-match-p "^\\*Translation:\\*" text))
    (should (string-match-p "\\`\\*\\* Tibetan\n<<tib-77>>⟦77⟧ · " tib))
    (should (string-match-p
             (concat "^<<tib-78>>⟦78⟧ · \\[\\[skt-23\\]\\[Skt\\. 23\\]\\]\n| བདག་གི་གཞི .*\n| \\[\\[steinert:bdag gi gzhi\\].*\n\\(?:|.*\n\\)*"
                     "\n→ because they state the basis of self .*\n\n"
                     "\\*Differences:\\* /udbhāvanatā/.*\n\n<<tib-79>>")
             tib))
    (should (string-match-p "\n\\*Translation:\\* Why are the aggregates only five" tib))
    (should (< (string-match "^\\*\\* Tibetan$" out) (string-match "^\\*\\* Concepts$" out)
               (string-match "^\\*\\* Tibetan rendering$" out)
               (string-match "^\\*\\* Translations compared$" out) (string-match "^\\*\\* Segment 22" out)))))

(ert-deftest bcat-analysis-pair-lists-wylie ()
  "18.11. (Carsten: „Originaltext in Script und Wylie bzw. IAST“): the
Tibetan lines of the Sanskrit file of a pair carry their Wylie — one
line per Sanskrit segment, the Wylie of its Tibetan segments joined like
their Uchen; before the assignment one per Tibetan segment, with a table
or without.  31.10. to 18.11.: the Wylie only where a segment had no
table yet."
  (let* ((sanskrit '(((num . 1) (samhita . "a")) ((num . 2) (samhita . "b"))))
         (tibetan '(((num . 7) (uchen . "ཀ།") (wylie . "ka/") (gloss-table . "| ཀ |"))
                    ((num . 8) (uchen . "ཁ།") (wylie . "kha/"))
                    ((num . 9) (uchen . "ག།") (wylie . "ga/") (gloss-table . "| ག |")))))
    (should (equal '(((line . "ཀ།") (wylie . "ka/"))
                     ((line . "ཁ། ག།") (wylie . "kha/ ga/")))
                   (nth 2 (bcat-analysis-pair-lists sanskrit tibetan '((7 . 1) (8 . 2) (9 . 2)) nil))))
    (should (equal '(((line . "ཀ།") (wylie . "ka/"))
                     ((line . "ཁ།") (wylie . "kha/"))
                     ((line . "ག།") (wylie . "ga/")))
                   (nth 2 (bcat-analysis-pair-lists sanskrit tibetan nil nil))))))

(ert-deftest bcat-analysis-pair-lists-reordered ()
  "MSA IX.60: the Tibetan reorders the pādas — 459 renders Sanskrit 287,
460–461 286, 462 287 again.  The differences of a Sanskrit segment
stand once, after the last Tibetan segment that renders it; the
Sanskrit marks link the first."
  (let* ((lists (bcat-analysis-pair-lists
                 '(((num . 286)) ((num . 287)))
                 '(((num . 459) (uchen . "A")) ((num . 460) (uchen . "B"))
                   ((num . 461) (uchen . "C")) ((num . 462) (uchen . "D")))
                 '((459 . 287) (460 . 286) (461 . 286) (462 . 287))
                 '((286 . "D286") (287 . "D287"))))
         (tibs (nth 1 lists)))
    (should (equal '("" "" "D286" "D287") (mapcar (lambda (s) (alist-get 'differences s)) tibs)))
    (should (equal '(" · [[tib-460][Tib. 460–461]]" " · [[tib-459][Tib. 459, 462]]")
                   (mapcar (lambda (s) (alist-get 'mark s)) (nth 0 lists))))
    (should (equal '("B C" "A D") (mapcar (lambda (l) (alist-get 'line l)) (nth 2 lists))))))

(ert-deftest bcat-analysis-partner-two-parts ()
  "The Tibetan file of the pair mirrored (Carsten 1.11.: „Spiegeln:
Tibetisch zuerst“): * Text the Tibetan — Uchen, per segment mark (link
to the Sanskrit), tables, „→“, after the last of a group the
differences, the sentence translation —; * Sanskrit the Sanskrit —
Devanāgarī over IAST, per segment mark (link to the Tibetan), tables,
„→“, its sentence translation."
  (let* ((bcat-template-directory (expand-file-name "Templates/analysis" bcat-analysis-test--root))
         (tibetan (bcat-analysis-parse (bcat-analysis-test--answer-003 "kunbtus")))
         (out (bcat-template-render-named
               "bilingual-tibetan"
               (bcat-analysis-partner-context
                (bcat-analysis-context (bcat-analysis-test--base-tib-003) tibetan
                                       bcat-analysis-test--refs-tib-003)
                tibetan (bcat-analysis-test--sanskrit-003)
                "Why are there just five aggregates? — On account of …")))
         ;; 18.11., three parts: both originals under * Text; the
         ;; Tibetan segments open * Philology, the Sanskrit ones follow
         ;; under ** Sanskrit, their headings one level down
         (original (substring out (string-match "^\\* Text$" out) (string-match "^\\* Philology$" out)))
         (text (substring out (string-match "^\\* Philology$" out) (string-match "^\\*\\* Sanskrit$" out)))
         (skt (substring out (string-match "^\\*\\* Sanskrit$" out) (string-match "^\\*\\* Concepts$" out))))
    (should (string-match-p "\\`\\* Text\n#\\+begin_verse\nཅིའི་ཕྱིར" original))
    (should (string-match-p "#\\+end_verse\n\n#\\+begin_verse\nकस्मात्" original))
    (should (string-match-p
             (concat "^<<tib-78>>⟦78⟧ · \\[\\[skt-23\\]\\[Skt\\. 23\\]\\]\n| བདག་གི་གཞི .*\n\\(?:|.*\n\\)*"
                     "\n→ because they state the basis of self .*\n\n"
                     "\\*Differences:\\* /udbhāvanatā/")
             text))
    (should (string-match-p "\\`\\*\\* Sanskrit\n\\*\\*\\* <<skt-22>>⟦22⟧" skt))
    (should (string-match-p
             (concat "^\\*\\*\\* <<skt-23>>⟦23⟧ · \\[\\[tib-78\\]\\[Tib\\. 78\\]\\]\n"
                     "\\*pañca-ākāra-ātma-vastu-udbhāvanatām upādāya\\.\\*\n\n"
                     "| pañca-ākāra-ātma-vastu-udbhāvanatām .*\n\\(?:|.*\n\\)*"
                     "\n→ On account of their bringing to light ")
             skt))
    (should (string-match-p "\n\\*Translation:\\* Why are there just five aggregates\\? — On account of …" skt))
    (should-not (string-match-p "Differences" skt))))

(ert-deftest bcat-analysis-num-ranges ()
  "Segment numbers for a heading: runs as ranges, gaps by comma."
  (should (equal "77" (bcat-analysis--num-ranges '(77))))
  (should (equal "40–44" (bcat-analysis--num-ranges '(40 41 42 43 44))))
  (should (equal "77, 79–80" (bcat-analysis--num-ranges '(77 79 80))))
  (should (equal "" (bcat-analysis--num-ranges nil))))

(ert-deftest bcat-analysis-bilingual-assignment ()
  "AS sentence 2: Tibetan segments finer than the Sanskrit (7 against
41).  Each Sanskrit segment gets the Tibetan segments Claude assigns to
it — heading „ · Tib. 36–38“, its mark a link to the first; a Tibetan
segment without a valid assignment goes with the one before it; a
Sanskrit segment without Tibetan has none.  The Tibetan part (1.11.):
each segment its mark back, the last of a group the group's
differences (two of one segment joined); the Uchen one line per
Sanskrit segment."
  (let* ((base `((segments ((num . 15) (samhita . "kati skandhāḥ."))
                           ((num . 16) (samhita . "pañca skandhāḥ."))
                           ((num . 17) (samhita . "aṣṭādaśa dhātavaḥ.")))
                 (tibetan ((num . 36) (uchen . "U36") (wylie . "phung po rnams ni du/"))
                          ((num . 37) (uchen . "U37") (wylie . "khams rnams ni du/"))
                          ((num . 38) (uchen . "U38") (wylie . "skye mched rnams ni du zhe na/"))
                          ((num . 39) (uchen . "U39") (wylie . "phung po rnams ni lnga ste/")))))
         (parsed '((segments ((num . 36) (sanskrit . 15)
                              (words ((wylie . "phung po") (gloss . "aggregate") (function . "N"))
                                     ((wylie . "rnams") (gloss . "plural") (function . "PL"))
                                     ((wylie . "ni") (gloss . "") (function . "TOP"))
                                     ((wylie . "du") (gloss . "how many") (function . "INT"))))
                             ((num . 37) (sanskrit . 99))
                             ((num . 38))
                             ((num . 39) (sanskrit . "16")))
                   (differences ((sanskrit . 15) (text . "One question in Tibetan, three in Sanskrit."))
                                ((sanskrit . 15) (text . "/zhe na/ closes it.")))
                   (rendering . "Close.")))
         (ctx (bcat-analysis-bilingual-context base parsed))
         (segs (alist-get 'segments ctx)))
    (should (equal " · Tib. 36–38" (alist-get 'parallel (nth 0 segs))))
    (should (equal " · Tib. 39" (alist-get 'parallel (nth 1 segs))))
    (should (equal "" (alist-get 'parallel (nth 2 segs))))
    (should (equal '(" · [[tib-36][Tib. 36–38]]" " · [[tib-39][Tib. 39]]" "")
                   (mapcar (lambda (s) (alist-get 'mark s)) segs)))
    (let ((tibs (alist-get 'tibetan-segments ctx)))
      (should (equal '(" · [[skt-15][Skt. 15]]" " · [[skt-15][Skt. 15]]" " · [[skt-15][Skt. 15]]"
                       " · [[skt-16][Skt. 16]]")
                     (mapcar (lambda (s) (alist-get 'mark s)) tibs)))
      (should (equal '("" "" "One question in Tibetan, three in Sanskrit. /zhe na/ closes it." "")
                     (mapcar (lambda (s) (alist-get 'differences s)) tibs)))
      (should (string-match-p "phung po" (alist-get 'gloss-table (nth 0 tibs)))))
    (should (equal '("U36 U37 U38" "U39")
                   (mapcar (lambda (l) (alist-get 'line l)) (alist-get 'tibetan-lines ctx))))
    (should (equal "One question in Tibetan, three in Sanskrit. /zhe na/ closes it."
                   (alist-get 'differences (nth 0 segs))))
    (should (equal "" (alist-get 'differences (nth 1 segs))))
    (should (equal "Close." (alist-get 'rendering ctx)))))

(ert-deftest bcat-analysis-tibetan-prompts ()
  "The Tibetan request of a bilingual sentence — Carsten 30.10.: „das
volle Programm“, the Tibetan file of the pair gets the whole Tibetan
analysis: the fields of the Tibetan contract (same rules) and, per
Tibetan segment, the Sanskrit segment it translates (in order, never
decreasing); differences per Sanskrit segment only where the Tibetan
differs in substance („wenn nichts da ist bitte weg lassen“); the
rendering of the sentence.  User prompt: the Sanskrit segments as
transmitted with the translation of the Sanskrit answer, the Tibetan
with Wylie, the reference translations of the Tibetan."
  (let ((sys (bcat-analysis-tibetan-system-prompt "de"))
        (user (bcat-analysis-tibetan-user-prompt
               3 nil
               '((22 "kasmāt pañcaiva skandhāḥ." "Why are there just five aggregates? —"))
               '((77 "ཅིའི་ཕྱིར། །" "ci'i phyir/ /"))
               '(("Rahula/Boin-Webb 2001" . "Why are there only five aggregates?"))
               '("Asaṅga, Abhidharmasamuccaya"))))
    (dolist (key '("\"segments\"" "\"sanskrit\"" "\"words\"" "\"wylie\"" "\"gloss\""
                   "\"function\"" "\"translation\"" "\"references\"" "\"shift\"" "\"structure\""
                   "\"note\"" "\"concepts\"" "\"differences\"" "\"text\"" "\"grammar\""
                   "\"units\"" "\"rendering\""))
      (should (string-match-p (regexp-quote key) sys)))
    (should (string-match-p (regexp-quote (bcat-analysis--tibetan-rules "German")) sys))
    (should (string-match-p "never decrease" sys))
    (should (string-match-p "goes with the first" sys))
    (should (string-match-p "No entry where the Tibetan renders the Sanskrit faithfully" sys))
    (should (string-match-p "/italic/" sys))
    (should (string-match-p "never a backslash before an apostrophe" sys))
    (should (string-match-p "in German" sys))
    (should (string-match-p (regexp-quote "Asaṅga, Abhidharmasamuccaya\n\nSentence 3 — Sanskrit segments:\n[22] kasmāt pañcaiva skandhāḥ.\n     Translation: Why are there just five aggregates? —\n\nTibetan segments:\n[77] Tibetan: ཅིའི་ཕྱིར། །\n     Wylie: ci'i phyir/ /\n\nReference translations:\n=== Rahula/Boin-Webb 2001 ===\nWhy are there only five aggregates?\n\nSigla for the comparison: C = your translation, R = Rahula/Boin-Webb 2001 — only in the units (their readings); everywhere else, references and shift included, the full names.\n\nReturn the JSON object now.") user))))

(defun bcat-analysis-test--base-tib-003 ()
  "The rump of the Tibetan file of AS sentence 3 (the pair's partner):
header, the Tibetan segments (Uchen, Wylie)."
  `((sent-num . "3")
    (source-link . "[[file:../kunbtus-1-cat.org::*Sentence 3][kunbtus-1-cat.org / Sentence 3]]")
    (parallel-link . "[[file:../../Sanskrit/analysis/sent-003-asam.org][sent-003-asam.org]]")
    (segment-list . "77, 78, 79, 80, 81, 82, 83")
    (parallel-segment-list . "22, 23, 24, 25, 26, 27, 28")
    (hash . "6a0f1d0b7f6c2d3f0e5c9a8b7d6e5f4a")
    (created . "2026-10-19")
    (last-analyzed . "2026-10-30")
    (segments . ,(alist-get 'tibetan (bcat-analysis-test--base-003)))))

(defconst bcat-analysis-test--refs-tib-003
  '(("Rahula/Boin-Webb 2001" . "Why are there only five aggregates? Because of the five methods by means of which [the idea] of self (ātman) makes its appearance: self as physical apprehension, self as experience, self as expression, self as the agent of all right and all wrong, and self as the basis of all that."))
  "The reference translations of the Tibetan AS sentence 3 as sent.")

(defun bcat-analysis-test--sanskrit-003 ()
  "The Sanskrit segments of AS sentence 3 after the Sanskrit answer."
  (alist-get 'segments (bcat-analysis-sanskrit-context
                        (bcat-analysis-test--base-003)
                        (bcat-analysis-parse (bcat-analysis-test--answer-003 "asam"))
                        bcat-analysis-test--refs-003)))

(defun bcat-analysis-test--sanskrit-translation-003 ()
  "The Sanskrit sentence translation of AS sentence 3 (the Sanskrit answer)."
  (bcat-analysis--field (bcat-analysis-parse (bcat-analysis-test--answer-003 "asam")) 'translation))

(ert-deftest bcat-analysis-partner-golden-003 ()
  "Carsten 30.10.: the Tibetan file of the pair — the full Tibetan
analysis (tables, structure, concepts, translations of the Tibetan) and,
mirrored, the Sanskrit: Devanāgarī over IAST and the padapāṭha with
vocabulary under * Text; per Tibetan segment the Sanskrit segment it
translates (heading „ · Skt. 22“), at the first of a group the
Sanskrit lines and the differences; the rendering.  Both answers →
the bilingual-tibetan template = the sample, character for character."
  (let ((bcat-template-directory
         (expand-file-name "Templates/analysis" bcat-analysis-test--root))
        (tibetan (bcat-analysis-parse (bcat-analysis-test--answer-003 "kunbtus")))
        (expected (with-temp-buffer
                    (insert-file-contents
                     (expand-file-name "Templates/analysis/samples/Bilingual-Tibetan.org"
                                       bcat-analysis-test--root))
                    (buffer-string))))
    (should (equal expected
                   (bcat-template-render-named
                    "bilingual-tibetan"
                    (bcat-analysis-partner-context
                     (bcat-analysis-context (bcat-analysis-test--base-tib-003) tibetan
                                            bcat-analysis-test--refs-tib-003)
                     tibetan (bcat-analysis-test--sanskrit-003)
                     (bcat-analysis-test--sanskrit-translation-003)))))))

(ert-deftest bcat-analysis-partner-assignment ()
  "AS sentence 2 seen from the Tibetan: Tibetan 36–38 translate Sanskrit
15, 39 translates 16.  Each Tibetan segment names its Sanskrit one and
links it; the differences stand once, after the last segment of the
group (1.11.); a Tibetan segment without a valid assignment goes with
the one before; the Sanskrit part links back."
  (let* ((base '((segments ((num . 36)) ((num . 37)) ((num . 38)) ((num . 39)))))
         (sanskrit '(((num . 15) (devanagari . "D15") (samhita . "kati skandhāḥ.")
                      (glossed . "kati [how many] skandhāḥ [aggregates]."))
                     ((num . 16) (devanagari . "D16") (samhita . "pañca skandhāḥ."))))
         (parsed '((segments ((num . 36) (sanskrit . 15)) ((num . 37) (sanskrit . 99))
                             ((num . 38)) ((num . 39) (sanskrit . 16)))
                   (differences ((sanskrit . 15) (text . "Three questions in Sanskrit.")))
                   (rendering . "Close.")))
         (ctx (bcat-analysis-partner-context base parsed sanskrit))
         (segs (alist-get 'segments ctx)))
    (should (equal '(" · Skt. 15" " · Skt. 15" " · Skt. 15" " · Skt. 16")
                   (mapcar (lambda (s) (alist-get 'parallel s)) segs)))
    (should (equal '(" · [[skt-15][Skt. 15]]" " · [[skt-15][Skt. 15]]" " · [[skt-15][Skt. 15]]"
                     " · [[skt-16][Skt. 16]]")
                   (mapcar (lambda (s) (alist-get 'mark s)) segs)))
    (should (equal '("" "" "Three questions in Sanskrit." "")
                   (mapcar (lambda (s) (alist-get 'differences s)) segs)))
    (should (equal '(" · [[tib-36][Tib. 36–38]]" " · [[tib-39][Tib. 39]]")
                   (mapcar (lambda (s) (alist-get 'mark s)) (alist-get 'sanskrit-segments ctx))))
    (should (alist-get 'sanskrit-p ctx))
    (should (equal "Close." (alist-get 'rendering ctx)))))


;; ----------------------------------------------------------------------------
;; Translations compared: units, rating, proposal (Carsten 2.11.)
;; ----------------------------------------------------------------------------

(ert-deftest bcat-analysis-ambiguities-contract ()
  "Carsten 27.11. („Zweite Runde mit Mehrdeutigkeitsfeld“): every
sentence analysis — Sanskrit, Tibetan, the Tibetan request of a pair —
asks for the places where the original itself admits more than one
grammatical analysis, whether or not a translation differs there and
even where the choice was confident (TĀ 1012 ⟦695⟧: /kāryamṛta/ is
/kārya-mṛta/ or /kāri-amṛta/ — Opus followed Dyczkowski without a
word, Fable read it the other way).  A fact to name, not a feeling:
the trigger of the second opinion."
  (dolist (sys (list (bcat-analysis-sanskrit-system-prompt "en")
                     (bcat-analysis-system-prompt "en")
                     (bcat-analysis-tibetan-system-prompt "en")))
    (dolist (key '("\"ambiguities\"" "\"chosen\"" "\"why\""))
      (should (string-match-p (regexp-quote key) sys)))
    (should (string-match-p "^- ambiguities: every place where the original itself admits more than one" sys))))

(ert-deftest bcat-analysis-ambiguities-rule-is-tight ()
  "Carsten 27.11. („Blind fragen und Stelle straffen“): the place is the
word or compound, never the whole segment (Fable gave a whole segment as
its passage); the readings are stated without a judgement — the second
opinion sees them blind, and „(highly unlikely given context)“ after
/kāri-amṛta/ told Fable the analysis' choice; the choice is one of the
readings word for word, so the second opinion can say whether it agrees."
  (dolist (sys (list (bcat-analysis-sanskrit-system-prompt "en")
                     (bcat-analysis-system-prompt "en")
                     (bcat-analysis-tibetan-system-prompt "en")))
    (should (string-match-p "passage: only the word or compound concerned" sys))
    (should (string-match-p "never a whole segment or line" sys))
    (should (string-match-p "stated neutrally — no judgement" sys))
    (should (string-match-p "chosen: the reading your analysis follows, word for word as under readings" sys))))

(ert-deftest bcat-analysis-ambiguities-render ()
  "The ambiguities stand under Translations compared as *** Ambiguities
(German: Mehrdeutigkeiten), one line each: the passage with its
segment, the readings, which one the analysis chose and why — also
when there is no reference translation to compare with; none, no
block."
  (let* ((parsed '((translation . "T")
                   (ambiguities . [((passage . "/kāryamṛta/") (segment . 695)
                                    (readings . ["/kārya-mṛta/ ‘dead products’" "/kāri-amṛta/ ‘nectars that produce’"])
                                    (chosen . "/kārya-mṛta/")
                                    (why . "The commentary contrasts the lasting with the perishable."))])))
         (en (bcat-analysis-comparison-units parsed nil "en"))
         (de (bcat-analysis-comparison-units parsed nil "de")))
    (should (string-match-p "^\\*\\*\\* Ambiguities$" en))
    (should (string-match-p (regexp-quote "- /kāryamṛta/ (⟦695⟧): /kārya-mṛta/ ‘dead products’ · /kāri-amṛta/ ‘nectars that produce’ — chosen: /kārya-mṛta/. The commentary contrasts the lasting with the perishable.") en))
    (should (string-match-p "^\\*\\*\\* Mehrdeutigkeiten$" de))
    (should (string-match-p "— gewählt: /kārya-mṛta/" de))
    (should-not (string-match-p "Ambiguities" (bcat-analysis-comparison-units '((translation . "T") (ambiguities . [])) nil "en")))))

(ert-deftest bcat-analysis-comparison-units-contract ()
  "Carsten 2.11. (Muster Resources/vergleich-ta1-1.org of the Tantrāloka
reading, „das Muster passt“; „Immer“ — every C-c u G): Translations
compared becomes a comparison unit by unit.  Every sentence analysis —
Sanskrit, Tibetan and the Tibetan request of a bilingual pair — asks
for the units (passage, rating green/yellow/red, core, the readings by
siglum, finding, weight), the proposal (a double sense in two
versions), the decisions and the errors of its own analysis.  The
finding argues from the original, never from a translator's standing
\(„es gibt da keine Autorität, auf die man sich verlassen kann“);
lectures are cited with their time mark.  The short comparison
paragraph is gone; the reasoning is in German
\(`bcat-analysis-comparison-language'), the renderings in the target
language.  Since the same day the reasoning follows the target
language unless `bcat-analysis-comparison-language' is set (here: de).
18.11.: no rating, core and weight any more — the points for the
discussion only (`bcat-analysis-comparison-points-contract')."
  (dolist (sys (let ((bcat-analysis-comparison-language "de"))
                 (list (bcat-analysis-sanskrit-system-prompt "en")
                       (bcat-analysis-system-prompt "en")
                       (bcat-analysis-tibetan-system-prompt "en"))))
    (dolist (key '("\"units\"" "\"passage\"" "\"readings\""
                   "\"sigla\"" "\"finding\"" "\"proposal\"" "\"label\""
                   "\"decisions\"" "\"corrections\""))
      (should (string-match-p (regexp-quote key) sys)))
    (should-not (string-match-p (regexp-quote "\"comparison\"") sys))
    (should (string-match-p "never from a translator's standing" sys))
    (should (string-match-p (regexp-quote "(S, I 0:15:24)") sys))
    (should (string-match-p "double sense" sys))
    (should (string-match-p "finding, impact_note, minor, basis, decisions, corrections and why in German" sys))
    (should (string-match-p "renderings in proposal in English" sys)))
  (let ((bcat-analysis-comparison-language "en"))
    (should (string-match-p "decisions, corrections and why in English"
                            (bcat-analysis-sanskrit-system-prompt "de")))
    (should (string-match-p "renderings in proposal in German"
                            (bcat-analysis-sanskrit-system-prompt "de")))))

(ert-deftest bcat-analysis-comparison-points-contract ()
  "18.11. (Carsten: „der Vergleich sollte dann auf dem Punkt sein und
wirklich bloß enthalten was diskussionswürdig ist. das grün/gelb/rot
hilft mir dabei nicht wirklich weiter“ — „Dharma Mitra ist inzwischen
für mich keine Referenz mehr und sollte nur der Vollständigkeit halber
mit aufgeführt sein“; „Prompt-Änderung“: „ja“).  Every sentence analysis
— Sanskrit, Tibetan, the Tibetan request of a pair — asks for the
points for the discussion only: passages where the translations differ
in meaning and it matters (impact medium or high), each with the
segment it stands in; no rating, no core, no weight.  A machine
translation is no reference: never the reason for a point, never in
question; what differs only in wording or matters little goes in
`minor'.  The finding still argues from the original alone, lectures
with their time mark; proposal, decisions, corrections stay (6.12.: what
a rendering presupposes in place of the doubts).
The user prompt names the machine translation as such."
  (dolist (sys (list (bcat-analysis-sanskrit-system-prompt "en")
                     (bcat-analysis-system-prompt "en")
                     (bcat-analysis-tibetan-system-prompt "en")))
    (dolist (key '("\"units\"" "\"passage\"" "\"segment\"" "\"readings\"" "\"sigla\"" "\"finding\""
                   "\"impact\"" "\"impact_note\"" "\"presupposes\"" "\"minor\"" "\"proposal\"" "\"decisions\""
                   "\"corrections\""))
      (should (string-match-p (regexp-quote key) sys)))
    (dolist (gone '("\"rating\"" "\"core\"" "\"weight\"" "green|yellow|red" "\"green\":" "\"yellow\":" "\"red\":"))
      (should-not (string-match-p (regexp-quote gone) sys)))
    (should (string-match-p "only the points for the discussion" sys))
    (should (string-match-p "differ in meaning, not in wording" sys))
    (should (string-match-p "\"medium\" or \"high\"" sys))
    (should (string-match-p "machine translation (DharmaMitra, siglum DM) is no reference" sys))
    (should (string-match-p "never make a point because of it" sys))
    (should (string-match-p "never the machine translation's" sys))
    (should (string-match-p "never from a translator's standing" sys))
    (should (string-match-p (regexp-quote "(S, I 0:15:24)") sys))
    ;; 6.12.: no verdict on a rendering any more
    (should-not (string-match-p "\"wrong\": " sys))
    (should (string-match-p "basis: which reading of the text" sys))
    (should (string-match-p "double sense" sys))
    (should (string-match-p "- minor: " sys))
    (should (string-match-p "basis, decisions, corrections and why in English" sys))
    (should (string-match-p "renderings in proposal in English" sys)))
  (should (string-match-p
           (regexp-quote "Sigla for the comparison: C = your translation, D = Dyczkowski 2023, DM = DharmaMitra (a machine translation: no reference, for completeness only)")
           (bcat-analysis-sanskrit-user-prompt 1007 nil '((685 "atra")) '(("Dyczkowski 2023" . "d") ("DharmaMitra" . "m")))))
  (should-not (string-match-p "machine translation"
                              (bcat-analysis-sanskrit-user-prompt 1007 nil '((685 "atra")) '(("Dyczkowski 2023" . "d"))))))

(ert-deftest bcat-analysis-sigla ()
  "The sigla of the comparison from the reference names (Muster: D =
Dyczkowski 2023, W = Wallis 2015, S = Sanderson 2022, DM = DharmaMitra,
C = the own translation): the initial of the first word, its capitals
when it has several (DharmaMitra); C stays the own translation; a
collision takes the next letters (Sanderson 2022/2025 → S, Sa)."
  (should (equal '(("Dyczkowski 2023" . "D") ("Wallis 2015" . "W")
                   ("Sanderson 2022" . "S") ("DharmaMitra" . "DM"))
                 (bcat-analysis-sigla '("Dyczkowski 2023" "Wallis 2015" "Sanderson 2022" "DharmaMitra"))))
  (should (equal '(("Sanderson 2022" . "S") ("Sanderson 2025" . "Sa") ("Cox 2010" . "Co"))
                 (bcat-analysis-sigla '("Sanderson 2022" "Sanderson 2025" "Cox 2010"))))
  (should (equal '(("Rahula/Boin-Webb 2001" . "R") ("Lindtner 1981" . "L"))
                 (bcat-analysis-sigla '("Rahula/Boin-Webb 2001" "Lindtner 1981")))))

(ert-deftest bcat-analysis-reference-part-named-in-full ()
  "4.12., MSA IX.65: the references of the verse were „Dharmachakra 2014
\(verse)“ and „Padmakara 2018 (verse)“; the answer named their parts at
the segments „Dharmachakra 2014“ and „Padmakara 2018“.  A part named by
a reference's name without its qualifier in parentheses is that
reference's and gets its name — like a siglum used as a name (4.11.).
Only when no other reference could be meant: a name that is a
reference's own stays (Lévi 1911 beside Lévi 1911 (engl.)), one that
two references start with stays, and nothing is guessed from less than
the whole name before the parenthesis."
  (let* ((names (lambda (refs &rest given)
                  (mapcar (lambda (r) (alist-get 'name r))
                          (alist-get 'references
                                     (car (alist-get 'segments
                                                     (bcat-analysis--full-names
                                                      `((segments ((num . 309)
                                                                   (references ,@(mapcar (lambda (n) `((name . ,n) (text . "x")))
                                                                                         given)))))
                                                      refs))))))))
    (should (equal '("Dharmachakra 2014 (verse)" "Padmakara 2018 (verse)" "Thurman 2004")
                   (funcall names '(("Thurman 2004" . "t") ("Dharmachakra 2014 (verse)" . "d")
                                    ("Padmakara 2018 (verse)" . "p"))
                            "Dharmachakra 2014" "Padmakara 2018" "Thurman 2004")))
    ;; a reference's own name is that reference
    (should (equal '("Lévi 1911" "Lévi 1911 (engl.)")
                   (funcall names '(("Lévi 1911" . "l") ("Lévi 1911 (engl.)" . "e"))
                            "Lévi 1911" "Lévi 1911 (engl.)")))
    ;; two could be meant: as the answer has it
    (should (equal '("Thurman 2004")
                   (funcall names '(("Thurman 2004 (verse)" . "v") ("Thurman 2004 (bhāṣya)" . "b"))
                            "Thurman 2004")))
    ;; less than the name before the parenthesis: not guessed
    (should (equal '("Dharmachakra")
                   (funcall names '(("Dharmachakra 2014 (verse)" . "d")) "Dharmachakra")))))

(ert-deftest bcat-analysis-sigla-of-the-document ()
  "3.12. (MSA IX.64, „Translations compared“: „L, Lé :: L: … / Lé: …“ —
L is the siglum of the Sanskrit edition, Lévi 1907; the course's sigla
have Lé for Lévi 1911).  A document can have sigla of its own: DECLARED
gives a reference its siglum, RESERVED are sigla that are taken (its
editions).  A name without a declared siglum never gets one of them —
neither a reserved one nor another reference's."
  (let ((names '("Thurman 2004" "Lévi 1911" "Lévi 1911 (engl.)" "DharmaMitra")))
    ;; without a document's sigla: as before
    (should (equal '(("Thurman 2004" . "T") ("Lévi 1911" . "L") ("Lévi 1911 (engl.)" . "Lé") ("DharmaMitra" . "DM"))
                   (bcat-analysis-sigla names)))
    (should (equal '(("Thurman 2004" . "T") ("Lévi 1911" . "Lé") ("Lévi 1911 (engl.)" . "Lé-e") ("DharmaMitra" . "DM"))
                   (bcat-analysis-sigla names
                                        '(("Lévi 1911" . "Lé") ("Lévi 1911 (engl.)" . "Lé-e"))
                                        '("L" "N" "D4026" "Lé" "Lé-e"))))
    ;; reserved alone: the next letters
    (should (equal '(("Thurman 2004" . "T") ("Lévi 1911" . "Lév") ("Lévi 1911 (engl.)" . "Lévi") ("DharmaMitra" . "DM"))
                   (bcat-analysis-sigla names nil '("L" "Lé")))))
  ;; the declared siglum of a later reference is not given away before
  (should (equal '(("Lang 1986" . "La") ("Lévi 1911" . "L"))
                 (bcat-analysis-sigla '("Lang 1986" "Lévi 1911") '(("Lévi 1911" . "L")))))
  ;; C stays the own translation
  (should (equal '(("Cox 2010" . "Co"))
                 (bcat-analysis-sigla '("Cox 2010") nil '("L")))))

(ert-deftest bcat-analysis-replace-sigla ()
  "The sigla of a text exchanged for others, PAIRS ((OLD . NEW) …), in
ONE pass — L → Lé and Lé → Lé-e at once —: whole sigla only (Lévi,
D4034, L-shaped are words), never inside a quotation (the readings)."
  (let ((pairs '(("L" . "Lé") ("Lé" . "Lé-e") ("T" . "Th") ("D" . "Dh") ("DM" . "DM"))))
    (should (equal "- Lé, Lé-e :: Lé: „a de grandes magies“ / Lé-e: „has great magics“"
                   (bcat-analysis-replace-sigla
                    "- L, Lé :: L: „a de grandes magies“ / Lé: „has great magics“" pairs)))
    (should (equal "*Th — doubtful:* Th follows Lévi (D4034, DM); an L-shaped line. So Dh."
                   (bcat-analysis-replace-sigla
                    "*T — doubtful:* T follows Lévi (D4034, DM); an L-shaped line. So D." pairs)))
    ;; inside a quotation nothing is a siglum
    (should (equal "- Th :: „T is for L“; Lé: \"D\"; Dh: ‚L‘"
                   (bcat-analysis-replace-sigla "- T :: „T is for L“; L: \"D\"; D: ‚L‘" pairs)))
    ;; jump targets and marks are no sigla
    (should (equal "***** <<point-1>>1. /mahāmāyo/ (⟦306⟧) · [[tib-495][Tib. 495]] @@latex:\\bcatfolio{D137b1}@@"
                   (bcat-analysis-replace-sigla
                    "***** <<point-1>>1. /mahāmāyo/ (⟦306⟧) · [[tib-495][Tib. 495]] @@latex:\\bcatfolio{D137b1}@@" pairs))))
  ;; a siglum that is an English word: only where a siglum stands — in a
  ;; list of sigla, before the colon of its reading, in a verdict
  (let ((pairs '(("A" . "As") ("I" . "Iv"))))
    (should (equal "- As, Iv :: As: „x“ / Iv: „y“\n\n*As — doubtful:* A literal rendering; I take it so."
                   (bcat-analysis-replace-sigla
                    "- A, I :: A: „x“ / I: „y“\n\n*A — doubtful:* A literal rendering; I take it so." pairs)))
    ;; 6.12.: the label of a rendering described — its sigla alone
    (should (equal "*As:* A literal rendering; I take it so.\n\n*As, Iv:* A second one."
                   (bcat-analysis-replace-sigla
                    "*A:* A literal rendering; I take it so.\n\n*A, I:* A second one." pairs))))
  ;; nothing to exchange: the text itself
  (should (equal "- L :: „a“" (bcat-analysis-replace-sigla "- L :: „a“" '(("L" . "L")))))
  (should (equal "- L :: „a“" (bcat-analysis-replace-sigla "- L :: „a“" nil)))
  (should-not (bcat-analysis-replace-sigla nil '(("L" . "Lé")))))

(ert-deftest bcat-analysis-label-rule-generic ()
  "The last cell of a word — Tibetan function, Sanskrit form — has the
same limit in both prompts, the remarks elsewhere (5.11., generic: TĀ
1.1 had forms of 83 characters, „adj. nom. sg. (bahuvrīhi, agrees
with …)“, though the rule asked for a compact label)."
  (let ((sys (bcat-analysis-sanskrit-system-prompt "en")))
    (should (string-match-p (format "form: a compact label, at most %d characters" bcat-analysis--label-limit) sys))
    (should (string-match-p "no remarks in parentheses" sys))
    (should (string-match-p "belong in compounds or structure" sys)))
  (should (string-match-p (format "function: .*at most %d characters" bcat-analysis--label-limit)
                          (bcat-analysis--words-rule "English"))))

(ert-deftest bcat-analysis-sanskrit-metre-in-prompts ()
  "The metre the tool scans goes into the user prompt as a fact; the
system prompt lets Claude name only that one.  5.11., TĀ 1.1: the
grammar said „in the Śālinī metre“ — the verse has 17 syllables a pāda,
the tool scans Nardaṭaka; the prompt had said nothing about the metre."
  (let ((segs '((1 "vimalakalāśrayābhinavasṛṣṭimahā jananī bharitatanuśca pañcamukhaguptarucirjanakaḥ /"))))
    (should (string-match-p
             (regexp-quote "Metre (scanned by the tool from the syllable quantities): Nardaṭaka")
             (bcat-analysis-sanskrit-user-prompt 1 nil segs nil nil nil nil nil "Nardaṭaka")))
    (should-not (string-match-p "Metre (scanned" (bcat-analysis-sanskrit-user-prompt 1 nil segs nil)))
    (should (string-match-p "Name a metre only as given under Metre"
                            (bcat-analysis-sanskrit-system-prompt "en")))))

(ert-deftest bcat-analysis-comparison-prompt-sigla-lectures ()
  "The user prompt of every sentence analysis names the sigla of the
comparison; Sanderson's lectures on the sentence (#+CAT_LECTURES) go
with it — Carsten 2.11.: „Ja, nur beim Vergleich“ (before: never in a
prompt) — their YouTube links reduced to the time mark."
  (let* ((refs '(("Dyczkowski 2023" . "my speech") ("Sanderson 2022" . "Literal: my speech")
                 ("DharmaMitra" . "my words")))
         (lectures '(("Sanderson, Readings in the Tantrāloka I"
                      . "[[https://www.youtube.com/watch?v=x&t=924s][0:15:24]] /kula/ means body here.")))
         (segs '((685 "atra madvāgaśaktāpi yanniyantraṇamullaset /")))
         (user (bcat-analysis-sanskrit-user-prompt 1007 nil segs refs nil nil nil lectures)))
    (should (string-match-p
             (regexp-quote "Sigla for the comparison: C = your translation, D = Dyczkowski 2023, S = Sanderson 2022, DM = DharmaMitra")
             user))
    (should (string-match-p
             (regexp-quote "=== Sanderson, Readings in the Tantrāloka I ===\n[0:15:24] /kula/ means body here.")
             user))
    (should (string-match-p "only for the comparison" user))
    (should-not (string-match-p "youtube" user))
    (should (string-match-p "Return the JSON object now\\.\\'" user))
    (should-not (string-match-p "Lectures" (bcat-analysis-sanskrit-user-prompt 1007 nil segs refs)))
    (let ((tib (bcat-analysis-user-prompt 9 nil '((38 "ཀ" "ka")) '(("Lindtner 1981" . "x")) nil nil lectures)))
      (should (string-match-p (regexp-quote "Sigla for the comparison: C = your translation, L = Lindtner 1981") tib))
      (should (string-match-p (regexp-quote "=== Sanderson, Readings in the Tantrāloka I ===") tib)))
    (should (string-match-p
             (regexp-quote "Sigla for the comparison: C = your translation, R = Rahula/Boin-Webb 2001")
             (bcat-analysis-tibetan-user-prompt 3 nil '((22 "x" "t")) '((77 "ཀ" "ka"))
                                                '(("Rahula/Boin-Webb 2001" . "y")))))))

(defconst bcat-analysis-test--units-answer
  "{\"segments\": [], \"translation\": \"May my heart flash forth.\",
 \"units\": [{\"passage\": \"/abhinavasṛṣṭimahā/\", \"rating\": \"red\", \"core\": \"/mahas/ (Glanz) gegen /mahā/ „groß“\",
              \"readings\": [{\"sigla\": \"D\", \"text\": \"„the glory“\"}, {\"sigla\": \"DM, C\", \"text\": \"„the great Mother“\"}],
              \"finding\": \"Zwei Analysen.\", \"weight\": \"„whose radiance is ever-new creation“\"},
             {\"passage\": \"/jananī/, /janakaḥ/\", \"rating\": \"green\", \"core\": \"Mutter | Vater\",
              \"readings\": [], \"finding\": \"Alle: Mutter, Vater.\", \"weight\": \"\"}],
 \"proposal\": [{\"label\": \"Erster Sinn\", \"text\": \"May my Heart flash forth in full.\"},
                {\"label\": \"Zweiter Sinn\", \"text\": \"… my mother Vimalā …\"}],
 \"decisions\": \"/mahas/ statt /mahā/ (Nr. 1).\",
 \"corrections\": [\"Die Grammar nennt /saṃsphuratāt/ āśīrliṅ — falsch, -tāt-Imperativ.\"]}"
  "A Sanskrit answer with the comparison of Carsten's Muster (TĀ 1.1).")

(ert-deftest bcat-analysis-comparison-units-render ()
  "The rated comparison of 2.11.–18.11. (`bcat-analysis-comparison-units-rated'
— since 18.11. only to know such a part in a file again, C-c u L): as in
the Muster *** Übersicht — the sigla, the table Nr. | Stelle | Einstufung | Kern
with fixed column widths and the cell colour of the rating
\(@@latex:\\cellcolor{ok|mid|bad}@@grün/gelb/rot), a bar in a cell
escaped —, *** Die Stellen im Einzelnen (**** per unit: readings as a
description list, *Befund:*, *Gewicht:*; a green unit without readings
only its finding), *** Berichtigungen zur Analyse.  The proposal (a quote
per sense, *Entscheidungen:*) stands under the tables since 4.11.
\(`bcat-analysis-comparison-proposal')."
  (let* ((parsed (bcat-analysis-parse bcat-analysis-test--units-answer))
         (out (bcat-analysis-comparison-units-rated
               parsed '(("Dyczkowski 2023" . "the glory [fn:d1]\n\n[fn:d1] Dyczkowski's note.")
                        ("DharmaMitra" . "the great Mother"))
               "de"))
         (table (cl-remove-if-not (lambda (l) (string-prefix-p "|" l)) (split-string out "\n"))))
    (should (string-prefix-p
             (concat "*** Übersicht\n"
                     "Sigel: C = Translation, D = Dyczkowski 2023, DM = DharmaMitra\n\n"
                     "#+ATTR_LATEX: :align rp{4.3cm}p{1.6cm}p{8cm} :font \\small\n")
             out))
    (should (= 4 (length table)))
    (should (= 1 (length (delete-dups (mapcar #'string-width table)))))
    (should (string-match-p "\\`| Nr\\. | Stelle +| Einstufung +| Kern +|\\'" (nth 0 table)))
    (should (string-match-p "\\`|-----\\+-+\\+-+\\+-+|\\'" (nth 1 table)))
    (should (string-match-p (concat "\\`| +1 | /abhinavasṛṣṭimahā/ +| "
                                    (regexp-quote "@@latex:\\cellcolor{bad}@@rot")
                                    " +| /mahas/ (Glanz) gegen /mahā/ „groß“ +|\\'")
                            (nth 2 table)))
    (should (string-match-p (concat "\\`| +2 | /jananī/, /janakaḥ/ +| "
                                    (regexp-quote "@@latex:\\cellcolor{ok}@@grün")
                                    " +| Mutter \\\\vert{} Vater +|\\'")
                            (nth 3 table)))
    (should (string-suffix-p
             (concat "\n\n*** Die Stellen im Einzelnen\n"
                     "**** 1. /abhinavasṛṣṭimahā/ — rot\n"
                     "- D :: „the glory“\n"
                     "- DM, C :: „the great Mother“\n"
                     "*Befund:* Zwei Analysen.\n"
                     "*Gewicht:* „whose radiance is ever-new creation“\n\n"
                     "**** 2. /jananī/, /janakaḥ/ — grün\n"
                     "*Befund:* Alle: Mutter, Vater.\n\n"
                     "*** Berichtigungen zur Analyse\n"
                     "- Die Grammar nennt /saṃsphuratāt/ āśīrliṅ — falsch, -tāt-Imperativ.")
             out))
    ;; One sense: the quote without a label; no corrections: no heading.
    (let ((one (bcat-analysis-comparison-units-rated
                (append '((proposal ((label . "") (text . "One."))) (corrections))
                        parsed)
                nil "de")))
      (should (equal "*Übersetzungsvorschlag:*\n#+begin_quote\nOne.\n#+end_quote\n\n*Entscheidungen:* /mahas/ statt /mahā/ (Nr. 1)."
                     (bcat-analysis-comparison-proposal
                      (append '((proposal ((label . "") (text . "One."))) (corrections)) parsed)
                      "de")))
      (should (equal (concat "*Übersetzungsvorschlag — Erster Sinn:*\n#+begin_quote\nMay my Heart flash forth in full.\n#+end_quote\n\n"
                             "*Übersetzungsvorschlag — Zweiter Sinn:*\n#+begin_quote\n… my mother Vimalā …\n#+end_quote\n\n"
                             "*Entscheidungen:* /mahas/ statt /mahā/ (Nr. 1).")
                     (bcat-analysis-comparison-proposal parsed "de")))
      (should-not (string-match-p "Übersetzungsvorschlag" out))
      (should-not (string-match-p "Berichtigungen" one)))
    ;; English labels.
    (let ((en (bcat-analysis-comparison-units-rated parsed nil "en")))
      (dolist (s '("*** Overview\nSigla: C = Translation" "| No. | Passage" "| Rating" "| Point"
                   "@@latex:\\cellcolor{bad}@@red" "**** 1. /abhinavasṛṣṭimahā/ — red" "*Finding:* "
                   "*Weight:* " "*** Corrections to the analysis"))
        (should (string-match-p (regexp-quote s) en))))))

(ert-deftest bcat-analysis-comparison-describes-the-translations ()
  "Carsten 6.12.2026 (MSA IX.64/65, entscheidungen-IX.64-65.org): „Die
vorhandenen Übersetzungen werden wertfrei beschrieben. „wrong“,
„doubtful“, „Better:“ entfallen; es bleibt, welche Lesart oder
Konstruktion eine Übersetzung voraussetzt.“  The comparison asks per
rendering for what it presupposes — who, basis — and for no verdict and
no better rendering any more; every request is told in general that the
given translations are described, not judged.
Until then (Carsten 2.11.: „x übersetzt so und so, ich bin mir nicht
sicher, ob das richtig ist weil …“) every point named its doubts: who,
verdict doubtful / wrong, reason, better."
  (dolist (sys (list (bcat-analysis-sanskrit-system-prompt "en")
                     (bcat-analysis-system-prompt "en")
                     (bcat-analysis-tibetan-system-prompt "en")))
    (dolist (key '("\"presupposes\"" "\"who\"" "\"basis\""))
      (should (string-match-p (regexp-quote key) sys)))
    (dolist (gone '("\"doubts\"" "\"verdict\"" "\"better\"" "doubtful|wrong"
                    "I am not sure that is right" "or call a translation doubtful or wrong"))
      (should-not (string-match-p (regexp-quote gone) sys)))
    (should (string-match-p "which reading of the text, which construction" sys))
    (should (string-match-p "The given translations are described, not judged" sys)))
  ;; the rule of every request, a commentary's too — and of the small
  ;; request that places a translation added later (its „shift“ line)
  (should (string-match-p "The given translations are described, not judged" (bcat-analysis--print-rules)))
  (should (string-match-p "The given translations are described, not judged"
                          (bcat-analysis-align-system-prompt "en")))
  ;; a translation that follows another layer is said to follow it
  (should-not (string-match-p "call a published translation wrong" bcat-analysis--layers-rule))
  (should (string-match-p "say which layer it follows" bcat-analysis--layers-rule)))

(defconst bcat-analysis-test--doubts-answer
  "{\"segments\": [], \"translation\": \"May my heart flash forth.\",
 \"units\": [{\"passage\": \"/vimalakalāśrayā/\", \"rating\": \"yellow\", \"core\": \"kalā\",
              \"readings\": [], \"finding\": \"f1\", \"weight\": \"w1\",
              \"doubts\": [{\"who\": \"D „(of the Moon)“\", \"verdict\": \"doubtful\",
                           \"reason\": \"das im Kompositum nicht steht\", \"better\": \"\"}]},
             {\"passage\": \"/jananī/\", \"rating\": \"green\", \"core\": \"Mutter\",
              \"readings\": [], \"finding\": \"Alle: Mutter.\", \"weight\": \"\", \"doubts\": []},
             {\"passage\": \"/pañcamukhaguptarucir/\", \"rating\": \"red\", \"core\": \"gupta\",
              \"readings\": [], \"finding\": \"f5\", \"weight\": \"w5\",
              \"doubts\": [{\"who\": \"D „the hidden (protected) light“, DM „concealed within the five faces“\",
                           \"verdict\": \"wrong\",
                           \"reason\": \"gupta (√gup) zuerst ‚bewahrt, geschützt‘ heißt (S, I 0:21:33)\",
                           \"better\": \"„whose radiance is maintained through his five faces“ (W, S)\"}]}],
 \"proposal\": [], \"decisions\": \"\", \"corrections\": []}"
  "An answer with doubts in a yellow and a red unit.")

(ert-deftest bcat-analysis-comparison-doubts-render ()
  "„Für die Klasse“ directly under the colour table (Carsten 2.11.:
„Liste direkt unter der Tabelle“): per yellow or red unit with doubts,
red first, its number, passage and rating, then one line per doubt —
who and how, *abzulehnen*/*fraglich*, weil …, Besser: …; nothing for
units without doubts, no section without any."
  ;; (the rated form of 2.11.–18.11., `bcat-analysis-comparison-units-rated')
  (let* ((parsed (bcat-analysis-parse bcat-analysis-test--doubts-answer))
         (out (bcat-analysis-comparison-units-rated parsed nil "de")))
    (should (string-match-p
             (regexp-quote
              (concat "|   3 | /pañcamukhaguptarucir/ | @@latex:\\cellcolor{bad}@@rot  | gupta  |\n\n"
                      "*** Für die Klasse\n"
                      "- *3. /pañcamukhaguptarucir/ — rot*\n"
                      "  - D „the hidden (protected) light“, DM „concealed within the five faces“ — "
                      "*abzulehnen*, weil gupta (√gup) zuerst ‚bewahrt, geschützt‘ heißt (S, I 0:21:33). "
                      "Besser: „whose radiance is maintained through his five faces“ (W, S).\n"
                      "- *1. /vimalakalāśrayā/ — gelb*\n"
                      "  - D „(of the Moon)“ — *fraglich*, weil das im Kompositum nicht steht.\n\n"
                      "*** Die Stellen im Einzelnen\n"))
             out))
    (should-not (string-match-p "2\\. /jananī/ — grün\\*" out))
    (let ((en (bcat-analysis-comparison-units-rated parsed nil "en")))
      (should (string-match-p (regexp-quote "*** For the class\n- *3. /pañcamukhaguptarucir/ — red*") en))
      (should (string-match-p (regexp-quote "— *wrong*, because gupta") en))
      (should (string-match-p (regexp-quote "Better: „whose radiance") en)))
    (should-not (string-match-p "Für die Klasse"
                                (bcat-analysis-comparison-units-rated
                                 (bcat-analysis-parse bcat-analysis-test--units-answer) nil "de")))))

(ert-deftest bcat-analysis-class-reason-no-double-because ()
  "Bug (4.11., bDen 15): „*wrong*, because because the genitive /yi/ …“
— Claude began the reason with the conjunction although asked not to,
and the line put its own before it.  A leading because/since/as/weil/da
of the reason is dropped."
  (dolist (lang '("en" "de"))
    (let ((out (bcat-analysis-comparison
                (bcat-analysis-parse
                 (concat "{\"segments\": [], \"units\": [{\"passage\": \"/x/\", \"rating\": \"yellow\", \"core\": \"c\","
                         " \"readings\": [], \"finding\": \"f\", \"weight\": \"w\", \"doubts\": ["
                         "{\"who\": \"L „a“\", \"verdict\": \"doubtful\", \"reason\": \"Because the genitive points back\", \"better\": \"\"},"
                         "{\"who\": \"A „b“\", \"verdict\": \"doubtful\", \"reason\": \"weil der Genitiv zurückweist\", \"better\": \"\"}]}]}"))
                nil lang)))
      (should-not (string-match-p "\\(?:because\\|weil\\) \\(?:because\\|Because\\|weil\\)" out))
      (should (string-match-p "the genitive points back\\." out))
      (should (string-match-p "der Genitiv zurückweist\\." out)))))

(ert-deftest bcat-analysis-comparison-grammar-certainty-impact ()
  "Carsten 4.11. on bDen 15 (the teacher argued grammatically for
Lindtner's and Apple's reading): „Die Frage ist einfach nur, ob beide
Lesarten grammatikalisch möglich sind“ — and a marker „wie sicher die
letztliche Entscheidung ist und was für Auswirkungen sie haben könnte“
\(here none: Nāgārjuna counts as realized anyway).  Per unit: whether
all readings are grammatically possible, how certain the decision, its
impact; red only when grammar or lexicon excludes a reading.  For the
class shows every yellow and red unit with them."
  (dolist (sys (list (bcat-analysis-sanskrit-system-prompt "en")
                     (bcat-analysis-system-prompt "en")
                     (bcat-analysis-tibetan-system-prompt "en")))
    (dolist (key '("\"grammatical\"" "\"grammar_note\"" "\"certainty\"" "\"impact\"" "\"impact_note\""))
      (should (string-match-p (regexp-quote key) sys)))
    ;; 18.11.: no rating; the grammar decides the verdict and the certainty
    (should (string-match-p "\"one\" when the grammar or the lexicon excludes the others" sys))
    ;; 6.12.: no verdict on a rendering any more
    (should-not (string-match-p "\"wrong\": " sys)))
  (let* ((parsed (bcat-analysis-parse
                  (concat "{\"segments\": [], \"units\": ["
                          "{\"passage\": \"/klu sgrub slob ma zla grags yin/\", \"rating\": \"yellow\", \"core\": \"one or two persons\","
                          " \"readings\": [], \"finding\": \"f\", \"weight\": \"w\","
                          " \"grammatical\": \"all\", \"grammar_note\": \"/klu sgrub/ can stand as a second subject or as genitive to /slob ma/\","
                          " \"certainty\": \"open\", \"impact\": \"low\", \"impact_note\": \"Nāgārjuna counts as realized either way\", \"doubts\": []},"
                          "{\"passage\": \"/x/\", \"rating\": \"green\", \"core\": \"c\", \"readings\": [], \"finding\": \"f\", \"weight\": \"\"}]}")))
         ;; (the rated form of 2.11.–18.11.)
         (de (bcat-analysis-comparison-units-rated parsed nil "de"))
         (en (bcat-analysis-comparison-units-rated parsed nil "en")))
    (should (string-match-p
             (regexp-quote (concat "- *1. /klu sgrub slob ma zla grags yin/ — gelb*\n"
                                   "  - Grammatik: alle Lesarten möglich — /klu sgrub/ can stand as a second subject or as genitive to /slob ma/.\n"
                                   "  - Entscheidung: *offen* · Auswirkung: *gering* — Nāgārjuna counts as realized either way."))
             de))
    (should-not (string-match-p "2\\. /x/ — grün\\*" de))
    (should (string-match-p (regexp-quote "  - Grammar: all readings possible — ") en))
    (should (string-match-p (regexp-quote "  - Decision: *open* · Impact: *low* — ") en))))

(defconst bcat-analysis-test--discussion-answer
  '((translation . "Own translation.")
    (segments ((num . 1) (words ((word . "anuttaram")) ((word . "katipaya-kāla-mṛta-antara-vailakṣaṇyāt"))))
              ((num . 2) (words ((word . "amā-ākhya-kalā-svarūpam")) ((word . "iti")))))
    (units
     ((passage . "/anuttaram/") (rating . "green") (core . "anuttara glossed")
      (readings ((sigla . "C, D, DM") (text . "C: „most excellent“; D: „most excellent“; DM: „supreme“")))
      (finding . "All agree."))
     ((passage . "/katipaya-kāla-mṛta-antara-vailakṣaṇyāt/") (rating . "yellow") (core . "mṛta: dead or transient?")
      (readings ((sigla . "C") (text . "„other dead phenomena“")) ((sigla . "D") (text . "„other insentient phenomena“"))
                ((sigla . "DM") (text . "„transient states“")))
      (finding . "mṛta is literally dead.") (certainty . "likely") (impact . "medium")
      (impact_note . "The wordplay with amṛta is lost.")
      (doubts ((who . "DM") (verdict . "doubtful") (reason . "it loses the wordplay") (better . "„dead“ (C, D)"))))
     ((passage . "/avidyamānaṃ mṛtam/") (rating . "yellow") (core . "misprint")
      (readings ((sigla . "C") (text . "„death (mṛta)“")) ((sigla . "D") (text . "„death (nṛta)“")))
      (finding . "A misprint.") (certainty . "certain") (impact . "low") (impact_note . "None.")
      (doubts ((who . "D „death (nṛta)“") (verdict . "doubtful") (reason . "the text reads mṛtam") (better . "„mṛta“ (C)"))))
     ((passage . "/amākhyakalāsvarūpam/") (rating . "yellow") (core . "svarūpa or possessor?")
      (readings ((sigla . "C") (text . "„whose essential nature is the digit called amā“"))
                ((sigla . "D") (text . "„the possessor of which is the energy of the New Moon“"))
                ((sigla . "DM") (text . "„whose true essence is the sixteenth digit“")))
      (finding . "A bahuvrīhi with svarūpa as its head.") (certainty . "likely") (impact . "medium")
      (impact_note . "Whether the body is the nature or merely has it.")
      (doubts ((who . "D „the possessor of which …“, DM „the sixteenth digit“") (verdict . "doubtful")
               (reason . "because the head of the compound is /svarūpa/, not a possessor.")
               (better . "„whose essential nature is the digit called amā“ (C)")))))
    (corrections "The form of /mṛtam/ was misidentified."))
  "An answer of the form of 2.11. (TĀ 1012, shortened): eight units rated
there, four here — one agreed, one where only DharmaMitra differs, one
of low impact, one worth discussing.")

(defconst bcat-analysis-test--discussion-refs
  '(("Dyczkowski 2023" . "The Absolute is what is most excellent.")
    ("DharmaMitra" . "It is supreme.\n\nSuch is the meaning."))
  "The references sent with `bcat-analysis-test--discussion-answer'.")

(defconst bcat-analysis-test--discussion-base
  '((target-lang . "en")
    (segments ((num . 1) (samhita . "anuttaraṃ katipayakālamṛtāntaravailakṣaṇyāt"))
              ((num . 2) (samhita . "amākhyakalāsvarūpam iti /"))))
  "The rump of the sentence of `bcat-analysis-test--discussion-answer'.")

(ert-deftest bcat-analysis-discussion-points ()
  "18.11. (Carsten: „Vergleich der Übersetzungen stört mich im Moment am
meisten … Dharma Mitra ist inzwischen für mich keine Referenz mehr und
sollte nur der Vollständigkeit halber mit aufgeführt sein. Und der
Vergleich sollte dann auf dem Punkt sein und wirklich bloß enthalten
was diskussionswürdig ist. das grün/gelb/rot hilft mir dabei nicht
wirklich weiter“; the prototype on TĀ 1012: „passt“).  A unit of the
comparison is a point for the discussion when it is not agreed (green),
its impact is not low, and the rendering of a translator other than the
machine (DharmaMitra) is in question — or, without a verdict, two such
renderings stand apart.  Each point with its number, its unit and the
segment its passage stands in (the unit's own `segment', else found in
the text of the segments, as transmitted or divided)."
  (let ((points (bcat-analysis-discussion-points bcat-analysis-test--discussion-answer
                                                 bcat-analysis-test--discussion-refs
                                                 bcat-analysis-test--discussion-base)))
    (should (equal '((1 "/amākhyakalāsvarūpam/" 2))
                   (mapcar (lambda (p) (list (plist-get p :k) (alist-get 'passage (plist-get p :unit))
                                             (plist-get p :segment)))
                           points))))
  (let* ((unit (lambda (&rest fields) (append fields '((passage . "/x/") (impact . "high")))))
         (points (lambda (&rest units)
                   (mapcar (lambda (p) (plist-get p :segment))
                           (bcat-analysis-discussion-points
                            `((units ,@units)) '(("Dyczkowski 2023" . "d") ("Sanderson 2022" . "s") ("DharmaMitra" . "m"))
                            '((segments ((num . 7) (wylie . "a b x c")) ((num . 8) (wylie . "y"))))))))
         (one (lambda (u) (length (funcall points u)))))
    ;; an answer of the new form has no rating: open between two translators
    (should (= 1 (funcall one (funcall unit '(readings ((sigla . "C") (text . "a")) ((sigla . "D") (text . "b")))))))
    ;; two entries, but the second is the machine's alone
    (should (= 0 (funcall one (funcall unit '(readings ((sigla . "C, D") (text . "a")) ((sigla . "DM") (text . "b")))))))
    ;; the own translation in question
    (should (= 1 (funcall one (funcall unit '(doubts ((who . "C „a“") (verdict . "wrong") (reason . "r") (better . "")))))))
    ;; a translator and the machine in one verdict
    (should (= 1 (funcall one (funcall unit '(doubts ((who . "S „a“, DM „b“") (verdict . "doubtful") (reason . "r")))))))
    (should (= 0 (funcall one (funcall unit '(rating . "green") '(doubts ((who . "D") (verdict . "wrong") (reason . "r")))))))
    (should (= 0 (funcall one (append '((impact . "low") (doubts ((who . "D") (verdict . "wrong") (reason . "r"))))
                                      '((passage . "/x/"))))))
    ;; the segment: the unit's own, else where its passage stands, else none
    (should (equal '(8) (funcall points (funcall unit '(segment . 8) '(doubts ((who . "D") (reason . "r")))))))
    (should (equal '(7) (funcall points (funcall unit '(doubts ((who . "D") (reason . "r")))))))
    (should (equal '(nil) (funcall points (append '((passage . "/zzz/") (doubts ((who . "D") (reason . "r"))))))))
    ;; the whole verse: no segment
    (should (equal '(nil) (funcall points (append '((passage . "Whole verse") (doubts ((who . "D") (reason . "r")))))))))
  ;; Trial run over the answers kept until 18.11. (points without their
  ;; segment): the number the passage names, „(segment 694)“, „(seg. 47)“;
  ;; the only segment of the sentence; the first word in its final sandhi
  ;; — „sopādānāḥ“ in „sopādānā dharmā“, „āyadvāramātratvāt“ in
  ;; „āyadvāramātratvād“, „sākūtam uktam anyaiḥ“ in „sākūtamuktamanyair“.
  (let* ((base '((segments ((num . 59) (samhita . "kena kāraṇena dhātava āyatanāni ca"))
                           ((num . 60) (samhita . "sopādānā dharmā ity ucyante."))
                           ((num . 683) (samhita . "anākarṇya gūḍhārtham"))
                           ((num . 684) (samhita . "sākūtamuktamanyairyat|tena dolāyate manaḥ // 6")))))
         (seg (lambda (passage &optional b)
                (plist-get (car (bcat-analysis-discussion-points
                                 `((units ((passage . ,passage) (impact . "high")
                                           (doubts ((who . "D") (reason . "r"))))))
                                 '(("Dyczkowski 2023" . "d")) (or b base)))
                           :segment))))
    (should (eql 60 (funcall seg "/sopādānāḥ dharmāḥ/ /iti/ /ucyante/")))
    (should (eql 684 (funcall seg "/sākūtam uktam anyaiḥ/")))
    (should (eql 683 (funcall seg "/gūḍha-artham/ (segment 683)")))
    (should (eql 59 (funcall seg "/x/ (seg. 59)")))
    (should (eql 59 (funcall seg "/x/ ⟦59⟧")))
    (should-not (funcall seg "/x/ (segment 12)"))
    (should (eql 43 (funcall seg "/āyadvāramātratvāt/"
                             '((segments ((num . 43) (samhita . "ganz anders")))))))))

(ert-deftest bcat-analysis-comparison-on-the-point ()
  "18.11. („auf dem Punkt … wirklich bloß enthalten was diskussionswürdig
ist“): Translations compared holds the own translation and the
translators' in full; then „Discussion points“ — only the points, each
with the renderings in question, why, and what depends on it, no
ratings, no table; one line „Not at issue“ for the rest; the
corrections; the machine translation last, under a heading that says
what it is.  Without a point: „None“.  An answer without units (before
2.11.) has no such part."
  (let ((out (bcat-analysis-comparison bcat-analysis-test--discussion-answer
                                       bcat-analysis-test--discussion-refs "en"
                                       bcat-analysis-test--discussion-base)))
    (should (equal (concat
                    "*Translation:* Own translation.\n\n"
                    "*Dyczkowski 2023:* The Absolute is what is most excellent.\n\n"
                    "*** Discussion points\n"
                    "**** <<point-1>>1. /amākhyakalāsvarūpam/ (⟦2⟧)\n"
                    "- C :: „whose essential nature is the digit called amā“\n"
                    "- D :: „the possessor of which is the energy of the New Moon“\n\n"
                    ;; 6.12.: an answer of before — its verdict and its
                    ;; „Better:“ are printed no more
                    "*D:* the head of the compound is /svarūpa/, not a possessor.\n\n"
                    "*What depends on it:* Whether the body is the nature or merely has it.\n\n"
                    "*Not at issue:* 1 passage(s) on which all agree · only DharmaMitra differs: "
                    "/katipaya-kāla-mṛta-antara-vailakṣaṇyāt/ · minor: /avidyamānaṃ mṛtam/.\n\n"
                    "*** Corrections to the analysis\n- The form of /mṛtam/ was misidentified.\n\n"
                    "*** DharmaMitra (machine translation, for completeness)\n"
                    "*DharmaMitra:* It is supreme.\n\nSuch is the meaning.")
                   out))
    (should-not (string-match-p "cellcolor\\|yellow\\|green\\|Overview\\|For the class" out))
    (should-not (string-match-p "doubtful\\|wrong\\|Better" out)))
  ;; 6.12. (Carsten: „wertfrei beschrieben“): what a rendering
  ;; presupposes, under its siglum — and that alone makes the point
  (let* ((answer '((translation . "Own translation.")
                   (segments ((num . 2) (words ((word . "amā-ākhya-kalā-svarūpam")))))
                   (units
                    ((passage . "/amākhyakalāsvarūpam/")
                     (readings ((sigla . "C") (text . "„whose essential nature is the digit called amā“"))
                               ((sigla . "D") (text . "„the possessor of which is the energy of the New Moon“"))
                               ((sigla . "DM") (text . "„whose true essence is the sixteenth digit“")))
                     (finding . "A compound with /svarūpa/ as its last member.") (impact . "medium")
                     (impact_note . "Whether the body is the nature or merely has it.")
                     (presupposes ((who . "D „the possessor of which …“")
                                   (basis . "takes the compound as a bahuvrīhi of possession, /svarūpa/ as what is possessed."))
                                  ((who . "DM „the sixteenth digit“") (basis . "a machine's")))))))
         (out (bcat-analysis-comparison answer bcat-analysis-test--discussion-refs "en"
                                        bcat-analysis-test--discussion-base)))
    (should (string-match-p
             (regexp-quote (concat "- D :: „the possessor of which is the energy of the New Moon“\n\n"
                                   "*D:* takes the compound as a bahuvrīhi of possession, /svarūpa/ as what is possessed.\n\n"
                                   "*What depends on it:* Whether the body is the nature or merely has it."))
             out))
    (should-not (string-match-p "\\*DM:\\*\\|a machine's" out))
    (should (equal '((2 . "*Discuss:* /amākhyakalāsvarūpam/ — D: „the possessor of which is the energy of the New Moon“; here: „whose essential nature is the digit called amā“ (→ [[point-1][point 1]])"))
                   (bcat-analysis-discuss-lines answer bcat-analysis-test--discussion-refs
                                                bcat-analysis-test--discussion-base))))
  ;; German
  (let* ((bcat-analysis-comparison-language "de")
         (out (bcat-analysis-comparison bcat-analysis-test--discussion-answer
                                        bcat-analysis-test--discussion-refs "en"
                                        bcat-analysis-test--discussion-base)))
    (should (string-match-p
             (regexp-quote (concat "*** Diskussionspunkte\n**** <<point-1>>1. /amākhyakalāsvarūpam/ (⟦2⟧)\n"))
             out))
    (should (string-match-p (regexp-quote "\n\n*D:* the head of the compound") out))
    (should-not (string-match-p "fraglich\\|abzulehnen\\|Besser" out))
    (should (string-match-p (regexp-quote "*Was daran hängt:* ") out))
    (should (string-match-p (regexp-quote "*Unstrittig:* 1 Stelle(n), an denen alle übereinstimmen · nur DharmaMitra weicht ab: ") out))
    (should (string-match-p (regexp-quote "*** DharmaMitra (maschinelle Übersetzung, der Vollständigkeit halber)\n*DharmaMitra:* ") out)))
  ;; no point: said so; an answer of the new form names the rest itself
  (should (string-match-p
           (regexp-quote "*** Discussion points\nNone: the translations agree in substance.\n\n*Not at issue:* A misprint in D.")
           (bcat-analysis-comparison '((translation . "T") (units) (minor . "A misprint in D."))
                                     '(("Dyczkowski 2023" . "d")) "en")))
  ;; only the machine to compare with: no points to speak of
  (should (equal "*Translation:* T\n\n*** DharmaMitra (machine translation, for completeness)\n*DharmaMitra:* m"
                 (bcat-analysis-comparison '((translation . "T") (units)) '(("DharmaMitra" . "m")) "en")))
  ;; before 2.11.: a paragraph, no units
  (should (equal "*Translation:* T\n\n*Dyczkowski 2023:* d\n\nThey differ in one word."
                 (bcat-analysis-comparison '((translation . "T") (comparison . "They differ in one word."))
                                           '(("Dyczkowski 2023" . "d")) "en"))))

(ert-deftest bcat-analysis-discuss-at-the-segment ()
  "18.11. (Carsten: „Schon bei den Segmenten hätte ich gerne schon
*wesentliche* Unterschiede bzw. Diskussionspunkte markiert“): the
segment a point belongs to gets a line „Discuss:“ — the passage, the
rendering in question, the own one, a link to the point under
Translations compared; a segment without a point gets none.  The
template sets it after the „→“ translation of the segment."
  (let ((lines (bcat-analysis-discuss-lines bcat-analysis-test--discussion-answer
                                            bcat-analysis-test--discussion-refs
                                            bcat-analysis-test--discussion-base)))
    (should (equal `((2 . ,(concat "*Discuss:* /amākhyakalāsvarūpam/ — "
                                   "D: „the possessor of which is the energy of the New Moon“; "
                                   "here: „whose essential nature is the digit called amā“ "
                                   "(→ [[point-1][point 1]])")))
                   lines)))
  (let ((bcat-analysis-comparison-language "de"))
    (should (string-match-p
             "\\`\\*Zu besprechen:\\* .*; hier: „whose essential nature .* (→ \\[\\[point-1\\]\\[Punkt 1\\]\\])\\'"
             (cdr (car (bcat-analysis-discuss-lines bcat-analysis-test--discussion-answer
                                                    bcat-analysis-test--discussion-refs
                                                    bcat-analysis-test--discussion-base))))))
  ;; in the fields of the sentence
  (let* ((ctx (bcat-analysis-sanskrit-context bcat-analysis-test--discussion-base
                                              bcat-analysis-test--discussion-answer
                                              bcat-analysis-test--discussion-refs))
         (segs (alist-get 'segments ctx)))
    (should (string-empty-p (or (alist-get 'discuss (nth 0 segs)) "")))
    (should (string-prefix-p "*Discuss:* /amākhyakalāsvarūpam/ — D: " (alist-get 'discuss (nth 1 segs))))
    (should (string-match-p "^\\*\\*\\* Discussion points\n\\*\\*\\*\\* <<point-1>>1\\. " (alist-get 'comparison ctx)))))

(ert-deftest bcat-analysis-reading-fields ()
  "18.11. (Carsten: „die proposed Translation sollte als letzter Teil im
Text Abschnitt kommen“): what closes * Text is the translation of the
sentence alone — the proposed translation(s) with their labels, without
the decisions (as the reading page of the PDF has it since 5.11.: „die
Entscheidungen gehören zur Diskussion“); without a proposal the own
translation, „*Translation:* …“; nothing for a sentence not analysed.
The decisions are a field of their own for * Philology."
  (let ((proposal (concat "*Proposed translation — First sense:*\n#+begin_quote\nOne.\n#+end_quote\n\n"
                          "*Proposed translation:*\n#+begin_quote\nTwo.\n#+end_quote\n\n"
                          "*Decisions:* Unit 1: kept.")))
    (should (equal `((reading-translation
                      . ,(concat "*Proposed translation — First sense:*\n#+begin_quote\nOne.\n#+end_quote\n\n"
                                 "*Proposed translation:*\n#+begin_quote\nTwo.\n#+end_quote"))
                     (decisions . "*Decisions:* Unit 1: kept."))
                   (bcat-analysis-reading-fields proposal "Own.")))
    (should (equal '((reading-translation . "*Übersetzungsvorschlag:*\n#+begin_quote\nEins.\n#+end_quote")
                     (decisions . "*Entscheidungen:* Nr. 1."))
                   (bcat-analysis-reading-fields
                    "*Übersetzungsvorschlag:*\n#+begin_quote\nEins.\n#+end_quote\n\n*Entscheidungen:* Nr. 1." "Eigen.")))
    (should (equal '((reading-translation . "*Translation:* Own.") (decisions . ""))
                   (bcat-analysis-reading-fields "" " Own. ")))
    (should (equal '((reading-translation . "*Translation:* Own.") (decisions . ""))
                   (bcat-analysis-reading-fields nil "Own.")))
    (should (equal '((reading-translation . "") (decisions . ""))
                   (bcat-analysis-reading-fields nil "")))
    (should (equal '((reading-translation . "") (decisions . ""))
                   (bcat-analysis-reading-fields nil nil)))))

(ert-deftest bcat-analysis-proposal-under-the-tables ()
  "Carsten 4.11.: „Darunter könnte ja dann die Grammar stehen und
danach die proposed translation und die decisions. Die ursprüngliche
\(Claude) translation dann nur in der Comparison.“  * Text: the tables,
then *Grammar:*, the proposal (a quote per sense) and *Decisions:*; the
own translation opens Translations compared (C); * Sentence has no
Grammar any more.  Without a proposal (no reference translation) the
own translation stays under the tables."
  (let* ((bcat-template-directory (expand-file-name "Templates/analysis" bcat-analysis-test--root))
         (answer (concat "{\"segments\": [{\"num\": 38, \"words\": [], \"translation\": \"Inexpressible\"}],"
                         " \"grammar\": \"Two predicate pādas.\", \"translation\": \"Own translation.\","
                         " \"units\": [{\"passage\": \"/x/\", \"rating\": \"yellow\", \"core\": \"c\", \"readings\": [],"
                         " \"finding\": \"f\", \"weight\": \"w\"}],"
                         " \"proposal\": [{\"label\": \"First sense\", \"text\": \"Proposed one.\"},"
                         " {\"label\": \"Second sense\", \"text\": \"Proposed two.\"}],"
                         " \"decisions\": \"Unit 1: kept.\", \"corrections\": []}"))
         (base (cons '(target-lang . "en") (bcat-analysis-test--base)))
         (out (bcat-template-render-named
               "tibetan" (bcat-analysis-context base (bcat-analysis-parse answer) bcat-analysis-test--refs)))
         (text (substring out (string-match "^\\* Philology$" out) (string-match "^\\*\\* Concepts$" out))))
    ;; 9.11.: the proposal before the Grammar (Carsten, TĀ 1009).
    ;; 18.11.: the proposal closes * Text; the decisions and the grammar
    ;; stay after the segments
    (should (string-match-p
             (regexp-quote (concat "#+end_verse\n\n"
                                   "*Proposed translation — First sense:*\n#+begin_quote\nProposed one.\n#+end_quote\n\n"
                                   "*Proposed translation — Second sense:*\n#+begin_quote\nProposed two.\n#+end_quote\n\n"
                                   "* Philology\n"))
             out))
    (should (string-match-p
             (regexp-quote "*Decisions:* Unit 1: kept.\n\n*Grammar:* Two predicate pādas.\n\n** Concepts\n")
             out))
    (should-not (string-match-p "Proposed translation" text))
    (should-not (string-match-p "^\\*Translation:\\*" text))
    (should-not (string-match-p "^\\*\\* Grammar$" out))
    (should (string-match-p "^\\*\\* Translations compared\n\\*Translation:\\* Own translation\\." out))
    ;; 18.11.: no table of ratings — the unit of this answer has no
    ;; rendering in question, so no point
    (should (string-match-p "^\\*\\*\\* Discussion points\nNone: " out))
    (should-not (string-match-p "^Sigla: \\|cellcolor" out))
    (should-not (string-match-p "^\\*\\*\\* Proposed translation" out))
    ;; no proposal: the own translation under the tables
    (let* ((plain (bcat-template-render-named
                   "tibetan" (bcat-analysis-context base (bcat-analysis-parse (bcat-analysis-test--answer))
                                                    bcat-analysis-test--refs))))
      (should (string-match-p "#\\+end_verse\n\n\\*Translation:\\* Indescribable.*\n\n\\* Philology\n" plain))
      (should (string-match-p "^→ .*\n\n\\(?:\\*[A-Z][a-z]+:\\* .*\n\n\\)?\\*Grammar:\\* " plain)))))

(ert-deftest bcat-analysis-proposal-reads-aloud ()
  "Carsten 4.11. on the proposal of bDen 15 — „If one asks, \"By whom is
emptiness realized?\" — [it is Candrakīrti, disciple of] Nāgārjuna,
who … — it is Candrakīrti, disciple of Nāgārjuna.“ —: „ziemlich
holprig, oder?“  The decisions were put into the sentence (a bracket
to show the referent, the main clause twice).  The proposal is a
finished translation to read aloud; the reasons go to the decisions."
  (dolist (sys (list (bcat-analysis-sanskrit-system-prompt "en")
                     (bcat-analysis-system-prompt "de")
                     (bcat-analysis-tibetan-system-prompt "en")))
    (should (string-match-p "finished translation to be read aloud" sys))
    (should (string-match-p "every statement once" sys))
    (should (string-match-p "never to show a construction or to repeat" sys))))

(ert-deftest bcat-analysis-comparison-target-language ()
  "Carsten 2.11.: „bitte im Handout auch immer alles in der
Zielsprache“ — the comparison's reasoning and its words (headings,
table, verdicts) follow the document's target language; German only
when `bcat-analysis-comparison-language' says so (default nil).  The
target comes with the rump (`target-lang') into the context."
  (should (null (eval (car (get 'bcat-analysis-comparison-language 'standard-value)))))
  (let ((bcat-analysis-comparison-language nil))
    (should (string-match-p "basis, decisions, corrections and why in English"
                            (bcat-analysis-sanskrit-system-prompt "en")))
    (should (string-match-p "basis, decisions, corrections and why in German"
                            (bcat-analysis-sanskrit-system-prompt "de")))
    (let ((parsed (bcat-analysis-parse bcat-analysis-test--units-answer)))
      (should (string-match-p "^\\*\\*\\* Discussion points$" (bcat-analysis-comparison parsed nil "en")))
      (should (string-match-p "^\\*\\*\\* Diskussionspunkte$" (bcat-analysis-comparison parsed nil "de")))
      (should (string-match-p "^\\*\\*\\* Overview$" (bcat-analysis-comparison-units-rated parsed nil "en")))
      (should (string-match-p "^\\*\\*\\* Übersicht$" (bcat-analysis-comparison-units-rated parsed nil "de")))
      (should (string-match-p "^\\*\\*\\* Discussion points$"
                              (alist-get 'comparison
                                         (bcat-analysis-sanskrit-context
                                          (cons '(target-lang . "en") (bcat-analysis-test--base-1007))
                                          parsed nil))))
      (should (string-match-p "^\\*\\*\\* Discussion points$"
                              (alist-get 'comparison
                                         (bcat-analysis-context
                                          (cons '(target-lang . "en") (bcat-analysis-test--base))
                                          parsed nil))))))
  (let ((bcat-analysis-comparison-language "de"))
    (should (string-match-p "basis, decisions, corrections and why in German"
                            (bcat-analysis-sanskrit-system-prompt "en")))
    (should (string-match-p "^\\*\\*\\* Diskussionspunkte$"
                            (bcat-analysis-comparison
                             (bcat-analysis-parse bcat-analysis-test--units-answer) nil "en")))))

(ert-deftest bcat-analysis-mark-right-above-table ()
  "Carsten 4.11., reading on the MacBook: „ziemlich viel verschenkter
Platz“ — the ⟦N⟧ mark stands right above its table, no blank line
between (the PDF gets it from the export, `bcat-export--marks-apart').
A mark shown without a table (bilingual: translation or differences
only) keeps its blank line — „→ …“ right under it would be read as the
segment's table by C-c u L."
  (let* ((bcat-template-directory (expand-file-name "Templates/analysis" bcat-analysis-test--root))
         (tib (bcat-template-render-named
               "tibetan" (bcat-analysis-context (bcat-analysis-test--base)
                                                (bcat-analysis-parse (bcat-analysis-test--answer))
                                                bcat-analysis-test--refs)))
         (bil (bcat-analysis-test--bilingual-003)))
    (dolist (out (list tib bil))
      (should (string-match-p "^\\(?:<<[^>\n]*>>\\)?⟦[0-9]+⟧[^\n]*\n| " out))
      (should-not (string-match-p "^\\(?:<<[^>\n]*>>\\)?⟦[0-9]+⟧[^\n]*\n\n| " out)))
    (let ((bcat-template-directory bcat-template-directory))
      (should (string-match-p
               (regexp-quote "<<tib-77>>⟦77⟧ · [[skt-22][Skt. 22]]\n\n→ ")
               (bcat-template-render-named
                "bilingual"
                '((tibetan-p . t)
                  (tibetan-segments ((num . 77) (shown . t) (mark . " · [[skt-22][Skt. 22]]")
                                     (segment-translation . "Why?"))))))))))

(ert-deftest bcat-analysis-compact-function ()
  "Carsten 4.11. (bDen 16 on the MacBook, „ziemlich viel verschenkter
Platz“): a function cell like „V pf. (brgyud pa) · relative clause, GEN
attributive to man ngag“ (64 characters) widened its column, the table
broke at 130 and left „gis“ alone in a second table.  The prompt asks
for at most 25 characters; the table cuts a longer function at its „·“
\(`bcat-analysis-function-width', 30) and the rest goes to the
segment's Structure as a line of its own."
  (should (string-match-p "function: .*at most 25 characters" (bcat-analysis--words-rule "English")))
  (should (string-match-p "belongs in structure" (bcat-analysis--words-rule "English")))
  (should (equal '("V pf. (brgyud pa)" . "relative clause, GEN attributive to man ngag")
                 (bcat-analysis--function-split "V pf. (brgyud pa) · relative clause, GEN attributive to man ngag")))
  (should (equal '("V pf. ('pong ba) · main verb") (bcat-analysis--function-split "V pf. ('pong ba) · main verb")))
  (should (equal '("N" . "appositive or compound complement")
                 (bcat-analysis--function-split "N · appositive or compound complement")))
  (let* ((parsed (bcat-analysis-parse
                  (concat "{\"segments\": [{\"num\": 66, \"words\": ["
                          "{\"wylie\": \"de\", \"gloss\": \"that\", \"function\": \"DEM · oblique base\"},"
                          "{\"wylie\": \"brgyud pa'i\", \"gloss\": \"transmitted\", \"function\": \"V pf. (brgyud pa) · relative clause, GEN attributive to man ngag\"}],"
                          " \"translation\": \"t\", \"structure\": \"de [source] · brgyud pa'i [attr.]\"}],"
                          " \"translation\": \"t\", \"grammar\": \"g\"}")))
         (seg (car (alist-get 'segments (bcat-analysis-context '((segments ((num . 66) (wylie . "de brgyud pa'i")))) parsed)))))
    (should (string-match-p "| V pf\\. +|" (alist-get 'gloss-table seg)))
    (should-not (string-match-p "relative clause" (alist-get 'gloss-table seg)))
    (should (equal "de [source] · brgyud pa'i [attr.] \\\\\n/brgyud pa'i/: relative clause, GEN attributive to man ngag"
                   (alist-get 'structure seg)))))

(ert-deftest bcat-analysis-function-lemma-only-when-other-stem ()
  "Carsten 4.11.: „V pf. (brgyud pa) z.B. ist die Wiederholung des
Verbs nicht redundant?“ — under brgyud pa'i the dictionary form only
repeats the stem (54 of 99 verbs in the files).  It stays where the
text has another stem: spangs (spong ba), gzung ('dzin pa), byas pa
\(byed pa), 'gyur (gyur pa).  The prompt says so; the table drops a
repeating one."
  (should (string-match-p "dictionary form .*only when" (bcat-analysis--words-rule "English")))
  (dolist (case '(("brgyud pa'i" "V pf. (brgyud pa)" "V pf.")
                  ("rtogs par" "V inf. (rtogs pa)" "V inf.")
                  ("mi shes" "NEG + V pres. (shes pa)" "NEG + V pres.")
                  ("smra" "V pres. (smra ba) · main verb" "V pres. · main verb")
                  ("'bab" "V pres. ('bab pa) · main verb" "V pres. · main verb")
                  ("spangs" "V pf. (spong ba) · main verb" "V pf. (spong ba) · main verb")
                  ("byas pa" "V pf. (byed pa)" "V pf. (byed pa)")
                  ("bslus par" "V pf. (bslu ba)" "V pf. (bslu ba)")
                  ("'gyur" "V pres./fut. (gyur pa)" "V pres./fut. (gyur pa)")
                  ("rtogs par" "V inf. (rtogs pa) · TERM (purposive)" "V inf. · TERM (purposive)")))
    (should (equal (nth 2 case) (bcat-analysis--trim-lemma (nth 1 case) (nth 0 case)))))
  (let ((table (bcat-analysis-gloss-table
                '(((wylie . "brgyud pa'i") (gloss . "transmitted") (function . "V pf. (brgyud pa)"))
                  ((wylie . "spangs") (gloss . "abandoned") (function . "V pf. (spong ba)"))))))
    (should (string-match-p "| V pf\\. +| V pf\\. (spong ba) |" table)))
  (let ((out (bcat-analysis-compact-tables "| [[steinert:rtogs par][rtogs par]] |\n| to realise |\n| V inf. (rtogs pa) |")))
    (should (string-match-p "| V inf\\. +|" (car out)))
    (should-not (cdr out))))

(ert-deftest bcat-analysis-function-split-generic ()
  "The last row of every table — Tibetan function, Sanskrit form — is cut
at `bcat-analysis-function-width' the same way (Carsten 5.11.: „alles
erstmal generisch“): at its „·“ parts, else without the remarks in
parentheses, else at a comma; the rest for Structure.  TĀ 1.1:
„adj. nom. sg. (bahuvrīhi, agrees with janakaḥ; by kākākṣi-nyāya also
with jananī)“ (83 characters) made its column the widest of the table."
  (should (equal '("adj. nom. sg." . "bahuvrīhi, agrees with janakaḥ; by kākākṣi-nyāya also with jananī")
                 (bcat-analysis--function-split
                  "adj. nom. sg. (bahuvrīhi, agrees with janakaḥ; by kākākṣi-nyāya also with jananī)")))
  (should (equal '("āśiṣi 3 sg. P" . "precative/benedictive; prathamapuruṣa ekavacana; 3rd sg.")
                 (bcat-analysis--function-split
                  "āśiṣi (precative/benedictive) 3 sg. P, prathamapuruṣa ekavacana (3rd sg.)")))
  (should (equal '("pron. gen. sg." . "ṣaṣṭhī vibhakti")
                 (bcat-analysis--function-split "pron. gen. sg. (ṣaṣṭhī vibhakti)")))
  (should (equal '("adj. f. nom. sg. (bahuvrīhi)") (bcat-analysis--function-split "adj. f. nom. sg. (bahuvrīhi)")))
  ;; Tibetan as before: the „·“ parts first.
  (should (equal '("V pf. (brgyud pa)" . "relative clause, GEN attributive to man ngag")
                 (bcat-analysis--function-split "V pf. (brgyud pa) · relative clause, GEN attributive to man ngag"))))

(ert-deftest bcat-analysis-wrap-cell-members ()
  "A cell wider than the limit breaks between the members of a compound
(„;“) — a member wider still at its „ · “ —, whole members kept on a
line; the separator stays at the end of the line (5.11., TĀ 1.1: the
parts row of pañca-mukha-gupta-ruciḥ).  A cell with a link is never
broken."
  (should (equal '("pañca five; mukha face, power;" "√gup (1) protect, maintain · -ta ppp;" "ruci light, radiance")
                 (bcat-analysis--wrap-cell
                  "pañca five; mukha face, power; √gup (1) protect, maintain · -ta ppp; ruci light, radiance" 45)))
  (should (equal '("vi- apart · √mal (1) be impure · -a adj;" "kalā part, power;"
                   "ā- unto · √śri (1) resort · -a whose basis")
                 (bcat-analysis--wrap-cell
                  "vi- apart · √mal (1) be impure · -a adj; kalā part, power; ā- unto · √śri (1) resort · -a whose basis" 45)))
  (should (equal '("an- not · uttara higher, surpassed ·" "(comparative);" "kula body")
                 (bcat-analysis--wrap-cell "an- not · uttara higher, surpassed · (comparative); kula body" 38)))
  (should (equal '("short") (bcat-analysis--wrap-cell "short" 45)))
  (let ((link "[[steinert:a b c][a b c]] · d · e · f · g · h · i · j · k · l · m · n"))
    (should (equal (list link) (bcat-analysis--wrap-cell link 20)))))

(ert-deftest bcat-analysis-wrap-cell-room-for-the-mark ()
  "A broken line is never wider than the limit — its separator („ ·“,
„;“) included.  The mark was added after the line had been measured:
„aaaa · bbbb ·“ at 11 has 13 characters (5.11., found with the width
60 of `bcat-analysis-layout-overrides': a line of 61)."
  (dolist (case '(("aaaa · bbbb · cccc" 11) ("aaaa; bbbb; cccc" 10)
                  ("an- not · uttara higher, surpassed · (comparative); kula body" 38)))
    (dolist (line (bcat-analysis--wrap-cell (car case) (cadr case)))
      (should (<= (string-width line) (cadr case))))))

(ert-deftest bcat-analysis-table-columns-continuations ()
  "Reading a table back joins the lines a wide cell was broken into:
a line ending in „ ·“ or „;“ goes on in the row below where that row
has nothing else — the cells as they were before the break (C-c u L,
the export)."
  (let* ((rows '(("tad-ubhaya" "hṛdayam")
                 ("tad · ubhaya · yāmala · vi-√sphur-ita · bhāva · maya" "hṛd-aya")
                 ("tad those; ubhaya both; yāmala pair, union; vi- forth · √sphur (6) flash · -ita ppp; bhāva state" "hṛd heart · -aya m. noun")
                 ("consisting of the emission" "heart")
                 ("adj. n. nom. sg." "n. nom. sg.")))
         (table (tibetan-gloss-table--format-rows (bcat-analysis-wrap-rows rows 45))))
    (should (> (length (split-string table "\n" t)) 5))
    (should (equal (list (mapcar #'car rows) (mapcar #'cadr rows))
                   (bcat-analysis--table-columns table)))))

(ert-deftest bcat-analysis-table-columns-keeps-the-rows-of-words ()
  "18.11. (trial run of C-c u L over all 313 sentence files, Kadam 2067):
a gloss from the dictionary that ends in „;“ („understand;
opportunity;“) looked like the first line of a broken cell — set anew a
second time, the table of that one word lost its function row
\(„understand; opportunity; ?“).  Joining never leaves a band with fewer
rows than its words have: four with the Uchen in the first row, three
without.  A cell really broken is joined as before."
  (should (equal '(("གོ" "[[steinert:go][go]]" "understand; opportunity;" "?"))
                 (bcat-analysis--table-columns
                  "| གོ |\n| [[steinert:go][go]] |\n| understand; opportunity; |\n| ? |")))
  (should (equal '(("go" "understand; opportunity;" "V"))
                 (bcat-analysis--table-columns "| go |\n| understand; opportunity; |\n| V |")))
  ;; really broken: five rows, the gloss in two
  (should (equal '(("གོ" "go" "understand; opportunity; armour" "N"))
                 (bcat-analysis--table-columns
                  "| གོ |\n| go |\n| understand; opportunity; |\n| armour |\n| N |")))
  ;; set anew twice, the table stays
  (let* ((table (concat "| གོ                       |\n| [[steinert:go][go]]      |\n"
                        "| understand; opportunity; |\n| ?                        |"))
         (once (car (bcat-analysis-compact-tables table)))
         (twice (car (bcat-analysis-compact-tables once))))
    (should (= 4 (length (split-string once "\n" t))))
    (should (equal once twice))))

(defconst bcat-analysis-test--ta-1-1-words
  '(((word . "vimala-kalā-āśrayā") (lemma . "vimala-kalā-āśraya") (formation . "vi-mala · kalā · ā-√śri-a")
     (parts . "vi- apart · √mal (1) be impure · -a adj; kalā part, power; ā- unto · √śri (1) resort · -a whose basis")
     (gloss . "whose basis is pure kalā") (form . "adj. f. nom. sg. (bahuvrīhi, agrees with jananī)"))
    ((word . "abhinava-sṛṣṭi-mahāḥ") (lemma . "abhinava-sṛṣṭi-mahas") (formation . "abhi-nava · sṛṣṭi · mahas")
     (parts . "abhi- toward · nava new, ever-new; sṛṣṭi creation (√sṛj); mahas radiance, glory")
     (gloss . "whose radiance is ever-new creation") (form . "adj. f. nom. sg. (bahuvrīhi, agrees with jananī)"))
    ((word . "jananī") (lemma . "jananī") (formation . "√jan-anī") (parts . "√jan (1) be born · -anī f. agent")
     (gloss . "mother") (form . "f. nom. sg."))
    ((word . "bharita-tanuḥ") (lemma . "bharita-tanu") (formation . "√bhṛ-ita · tanu")
     (parts . "√bhṛ (1) bear, be full · -ita ppp; tanu body, nature") (gloss . "whose nature is fullness")
     (form . "adj. nom. sg. (bahuvrīhi, agrees with janakaḥ; by kākākṣi-nyāya also with jananī)"))
    ((word . "ca") (lemma . "ca") (formation . "—") (parts . "") (gloss . "and") (form . "ind."))
    ((word . "pañca-mukha-gupta-ruciḥ") (lemma . "pañca-mukha-gupta-ruci") (formation . "pañca · mukha · √gup-ta · ruci")
     (parts . "pañca five; mukha face, power; √gup (1) protect, maintain · -ta ppp; ruci light, radiance")
     (gloss . "whose light is maintained through five faces") (form . "adj. m. nom. sg. (bahuvrīhi, agrees with janakaḥ)"))
    ((word . "janakaḥ") (lemma . "janaka") (formation . "√jan-aka") (parts . "√jan (1) beget · -aka m. agent")
     (gloss . "father") (form . "m. nom. sg.")))
  "The padapāṭha of TĀ 1.1, segment 1, as Claude gave it on 2.11.")

(ert-deftest bcat-analysis-sanskrit-tables-generic ()
  "Carsten 5.11. on the MacBook (TĀ 1.1): the Tibetan tables of 4.11.
fill the window, the Sanskrit ones stood five on top of each other —
„so prinzipiell anwendbare Pattern … generisch machen und mit
anwenden“.  The Sanskrit tables go through the same layout: the width
of the file (`bcat-analysis-table-width'), the form cut like a Tibetan
function, a wide cell broken at its members (`bcat-analysis-cell-width')
— segment 1 in two tables instead of five, nothing lost."
  (let* ((out (bcat-analysis-sanskrit-tables bcat-analysis-test--ta-1-1-words))
         (tables (split-string out "\n\n")))
    (should (= 2 (length tables)))
    (should (string-prefix-p "| vimala-kalā-āśrayā" (car tables)))
    (dolist (line (split-string out "\n" t))
      (should (<= (string-width line) bcat-analysis-table-width)))
    (should (string-match-p "| adj\\. nom\\. sg\\. +|" out))
    (should-not (string-match-p "kākākṣi" out))))

(ert-deftest bcat-analysis-sanskrit-form-overflow ()
  "What the form cell leaves out goes to the segment's Structure, a line
per word — as for a Tibetan function (4.11.)."
  (should (equal '("/vimala-kalā-āśrayā/: bahuvrīhi, agrees with jananī"
                   "/abhinava-sṛṣṭi-mahāḥ/: bahuvrīhi, agrees with jananī"
                   "/bharita-tanuḥ/: bahuvrīhi, agrees with janakaḥ; by kākākṣi-nyāya also with jananī"
                   "/pañca-mukha-gupta-ruciḥ/: bahuvrīhi, agrees with janakaḥ")
                 (bcat-analysis--function-overflow bcat-analysis-test--ta-1-1-words)))
  (let* ((base '((segments ((num . 1) (samhita . "vimalakalāśrayābhinavasṛṣṭimahā jananī /")))))
         (parsed `((segments ((num . 1) (words . ,(seq-take bcat-analysis-test--ta-1-1-words 4))
                              (structure . "/jananī/ [subject 1]") (translation . "t")))
                   (translation . "t") (grammar . "g")))
         (seg (car (alist-get 'segments (bcat-analysis-sanskrit-context base parsed)))))
    (should (string-prefix-p "/jananī/ [subject 1] \\\\\n/vimala-kalā-āśrayā/: bahuvrīhi"
                             (alist-get 'structure seg)))))

(defun bcat-analysis-test--rows (table)
  "The rows of the org TABLE as lists of trimmed cells, hlines skipped."
  (cl-loop for line in (split-string table "\n" t)
           unless (string-match-p "\\`|-" line)
           collect (mapcar #'string-trim (butlast (cdr (split-string line "|"))))))

(defun bcat-analysis-test--old-sanskrit-tables (words)
  "WORDS in the tables of five rows (word, formation, parts, gloss, form)
the sentence files held before 5.11."
  (bcat-analysis--layout-tables
   (mapcar (lambda (w)
             (append (mapcar (lambda (k) (tibetan-gloss-table--cell (bcat-analysis--field w k)))
                             '(word formation parts gloss))
                     (list (tibetan-gloss-table--cell
                            (car (bcat-analysis--function-split (bcat-analysis--word-function w) "sa"))))))
           words)
   "sa"))

(ert-deftest bcat-analysis-overflow-line-once ()
  "5.12., review of MSA IX.65 (sent-139-msa.org, segment 313): /dvayoḥ/
stands twice in the segment, the form of both cut alike — „/dvayoḥ/: or
gen. sg. of dvaya“ stood twice under Structure, one below the other.
The same line once; the same word with another rest keeps its line; a
line that Structure has already is not added again, and a Structure
that holds one twice (a file written before) has it once."
  (let ((twice '(((word . "dvayoḥ") (form . "num. m. gen. du. (or gen. sg. of dvaya)"))
                 ((word . "ca") (form . "ind."))
                 ((word . "dvayoḥ") (form . "num. m. gen. du. (or gen. sg. of dvaya)")))))
    (should (equal '("/dvayoḥ/: or gen. sg. of dvaya")
                   (bcat-analysis--function-overflow twice "sa")))
    (should (equal '("/dvayoḥ/: or gen. sg. of dvaya" "/dvayoḥ/: or loc. du. of dvi")
                   (bcat-analysis--function-overflow
                    (append (seq-take twice 2)
                            '(((word . "dvayoḥ") (form . "num. m. gen. du. (or loc. du. of dvi)"))))
                    "sa"))))
  (should (equal "s \\\\\n/dvayoḥ/: or gen. sg. of dvaya"
                 (bcat-analysis--with-overflow
                  "s \\\\\n/dvayoḥ/: or gen. sg. of dvaya \\\\\n/dvayoḥ/: or gen. sg. of dvaya" nil)))
  (should (equal "s \\\\\n/a/: b \\\\\n/c/: d"
                 (bcat-analysis--with-overflow "s \\\\\n/a/: b" '("/a/: b" "/c/: d"))))
  (let ((structure "s \\\\\n/a/: b"))
    (should (eq structure (bcat-analysis--with-overflow structure nil))))
  (should-not (bcat-analysis--with-overflow nil nil)))

(ert-deftest bcat-analysis-sanskrit-overview ()
  "Carsten 5.11. (draft B): the overview of a Sanskrit segment has three
rows — word, gloss, form (cut as before) —; the formation and parts rows
are gone.  18.11.: under them, below a rule, what explains each word
\(`bcat-analysis--sub-cells')."
  (let* ((out (bcat-analysis-sanskrit-tables bcat-analysis-test--ta-1-1-words))
         (cols (bcat-analysis-band-columns out)))
    (should (equal (mapcar (lambda (w) (list (alist-get 'word w) (alist-get 'gloss w)
                                             (car (bcat-analysis--function-split (alist-get 'form w) "sa"))))
                           bcat-analysis-test--ta-1-1-words)
                   (mapcar #'car cols)))
    (should (equal (mapcar #'bcat-analysis--sub-cells bcat-analysis-test--ta-1-1-words)
                   (mapcar #'cdr cols)))
    (should (equal '("vimala: /vi-/ apart · /√mal/ (1) be impure · /-a/ adj" "kalā: part, power"
                     "āśrayā: /ā-/ unto · /√śri/ (1) resort · /-a/ whose basis")
                   (cdr (nth 0 cols))))
    (should (equal '("/√jan/ (1) be born" "/-anī/ f. agent") (cdr (nth 2 cols))))
    (should-not (cdr (nth 4 cols)))))

(ert-deftest bcat-analysis-sanskrit-context-formation ()
  "C-c u G: each Sanskrit segment has the parts of its words under them
in its tables (18.11.) — no `formation-tables' of their own any more
\(5.11. to 18.11.)."
  (let* ((base '((segments ((num . 1) (samhita . "vimalakalāśrayābhinavasṛṣṭimahā jananī /")))))
         (parsed `((segments ((num . 1) (words . ,(seq-take bcat-analysis-test--ta-1-1-words 3))
                              (translation . "t")))
                   (translation . "t") (grammar . "g")))
         (seg (car (alist-get 'segments (bcat-analysis-sanskrit-context base parsed)))))
    (should-not (alist-get 'formation-tables seg))
    (should (equal (bcat-analysis-sanskrit-tables (seq-take bcat-analysis-test--ta-1-1-words 3))
                   (alist-get 'gloss-table seg)))
    (should (string-match-p "| /√jan/ (1) be born" (alist-get 'gloss-table seg)))))

(ert-deftest bcat-analysis-split-word-tables ()
  "C-c u L on a file written before 5.11.: the tables of five rows are
read back into words and set anew — since 18.11. with the parts under
the words in the tables themselves, nothing for Word Formation —, what
a form cell left out for Structure; other tables (Tibetan, the tables
of today) are not touched (nil)."
  (let* ((words bcat-analysis-test--ta-1-1-words)
         (old (bcat-analysis-test--old-sanskrit-tables words))
         (split (bcat-analysis-split-word-tables old)))
    (should (equal (bcat-analysis-sanskrit-tables words) (nth 0 split)))
    (should-not (nth 1 split))
    (should-not (bcat-analysis-split-word-tables (bcat-analysis-sanskrit-tables words)))
    (should-not (bcat-analysis-split-word-tables
                 (bcat-analysis-gloss-table '(((wylie . "chos") (gloss . "dharma") (function . "N"))))))
    (should-not (bcat-analysis-split-word-tables nil))))

(ert-deftest bcat-analysis-sub-cells-ta-1-1 ()
  "Carsten 5.11. on TĀ 1.1 („So wie es jetzt ist ist es für mich schwer
nachvollziehbar“; of three drafts: „B … einzeilig, kursiv“): each part
with its Sanskrit form in italics before its meaning; a member that is
one bare stem shows only its meaning (kalā: part, power), a stem other
than the member stays (mahāḥ: /mahas/); a word without parts (ca)
nothing.  Until 18.11. midday a table of its own per compound and one
of the simple words under Word Formation, a column per member — the
same cells, now a line per member under the word („Subtable im
Table“).  Expected text drawn up apart from the code, from the agreed
draft."
  (should (equal '(
                   ("vimala-kalā-āśrayā" "vimala: /vi-/ apart · /√mal/ (1) be impure · /-a/ adj" "kalā: part, power" "āśrayā: /ā-/ unto · /√śri/ (1) resort · /-a/ whose basis")
                   ("abhinava-sṛṣṭi-mahāḥ" "abhinava: /abhi-/ toward · /nava/ new, ever-new" "sṛṣṭi: creation (√sṛj)" "mahāḥ: /mahas/ radiance, glory")
                   ("jananī" "/√jan/ (1) be born" "/-anī/ f. agent")
                   ("bharita-tanuḥ" "bharita: /√bhṛ/ (1) bear, be full · /-ita/ ppp" "tanuḥ: /tanu/ body, nature")
                   ("ca")
                   ("pañca-mukha-gupta-ruciḥ" "pañca: five" "mukha: face, power" "gupta: /√gup/ (1) protect, maintain · /-ta/ ppp" "ruciḥ: /ruci/ light, radiance")
                   ("janakaḥ" "/√jan/ (1) beget" "/-aka/ m. agent"))
                 (mapcar (lambda (w) (cons (alist-get 'word w) (bcat-analysis--sub-cells w)))
                         bcat-analysis-test--ta-1-1-words))))

(ert-deftest bcat-analysis-sub-cells-members-from-the-word ()
  "Most answers separate every part by „ · “ — the members of a compound
cannot be read from the parts (395 words in the files on 5.11.: 6 with
„;“ between the members, 82 whose parts match the formation's pieces,
37 that match neither).  The members come from the word as written
\(„śrotra-dhātuḥ“), each part goes to the member its form is a piece of,
in order; a suffix stays with the part before it, a prefix with the one
after.  Parts that are only meanings („my · speech“, TĀ 1007) stand as
they are.  Forms are found without their diacritics (tantra in
tantrālokaḥ, sva in svātantrya); a root is never the bare member
\(√cit).  On a tie the part before the boundary decides: a suffix stays
with what precedes it, a prefix or a bare meaning goes with what
follows (AS 3: „not“ opens adharma)."
  (let ((lines (lambda (word formation parts)
                 (bcat-analysis--sub-cells
                  `((word . ,word) (formation . ,formation) (parts . ,parts) (gloss . "g") (form . "f"))))))
    (should (equal '("śrotra: /√śru/ (5) hear · /-tra/ n.instr." "dhātuḥ: /dhātu/ element")
                   (funcall lines "śrotra-dhātuḥ" "śrotra · dhātu"
                            "√śru (5) hear · -tra n.instr. · dhātu element")))
    (should (equal '("uddhura: /ud-/ up/forth · /√dhur/ (1) uphold, overflow · /-a/ adj." "śakti: power" "vaibhavam: /vi-bhu/ greatness · /-a/ action noun")
                   (funcall lines "uddhura-śakti-vaibhavam" "ud-√dhur · śakti · vai-√bhav-a"
                            "ud- up/forth · √dhur (1) uphold, overflow · -a adj. · śakti power · vi-bhu greatness · -a action noun")))
    (should (equal '("śrīmat: /śrī-/ fortune · /-mat/ possessing" "mahā: great" "māheśvara: /māha-/ of Maheśvara · /-īśvara/ lord · /-a/ adj." "ācārya: teacher" "varya: best" "śrīmat: /śrī-/ fortune · /-mat/ possessing" "abhinavagupta: /abhinava/ new · /gupta/ protected" "viracitaḥ: /vi-/ · /√rac/ (10) compose · /-ita/ ppp.")
                   (funcall lines "śrīmat-mahā-māheśvara-ācārya-varya-śrīmat-abhinavagupta-viracitaḥ" "śrī-mat · mahā · māha-īśvara · ācārya · varya · śrī-mat · abhinava-gupta · vi-√rac-ita"
                            "śrī- fortune · -mat possessing · mahā- great · māha- of Maheśvara · -īśvara lord · -a adj. · ācārya teacher · varya best · śrī- fortune · -mat possessing · abhinava new · gupta protected · vi- · √rac (10) compose · -ita ppp.")))
    (should (equal '("mad: my" "vāk: speech")
                   (funcall lines "mad-vāk" "mad · vāc"
                            "my · speech")))
    (should (equal '("śrī: auspicious" "tantrālokaḥ: /tantra/ tantra · /ā-/ toward · /√lok/ (1) see · /-a/ action noun")
                   (funcall lines "śrī-tantrālokaḥ" "śrī · tantra · ā-√lok-a"
                            "śrī- auspicious · tantra tantra · ā- toward · √lok (1) see · -a action noun")))
    (should (equal '("ānanda: /ā-/ toward · /√nand/ (1) rejoice · /-a/ action noun" "cit: /√cit/ (1) consciousness" "bhūmayaḥ: /bhūmi/ ground/plane")
                   (funcall lines "ānanda-cit-bhūmayaḥ" "ā-√nand-a · √cit · bhūmi"
                            "ā- toward · √nand (1) rejoice · -a action noun · √cit (1) consciousness · bhūmi ground/plane")))
    (should (equal '("advaya: /a-/ not · /dva/ two · /-ya/ abstract" "mayam: /-maya/ made of/full of")
                   (funcall lines "advaya-mayam" "a-dvaya · maya"
                            "a- not · dva two · -ya abstract · -maya made of/full of")))
    (should (equal '("dharma: merit" "adharma: not · merit" "abhisaṃskāra: /abhi-/ toward · /sam-/ together · /√kṛ/ (8) make" "ātma: self" "vastu: thing" "udbhāvanatām: bringing")
                   (funcall lines "dharma-adharma-abhisaṃskāra-ātma-vastu-udbhāvanatām" "dharma · a-dharma · abhi-sam-√kṛ-a · ātman · √vas-tu · ud-√bhū-ana-tā"
                            "merit · not · merit · abhi- toward · sam- together · √kṛ (8) make · self · thing · bringing")))
    (should (equal '("alaukika: /a-/ not · /laukika/ worldly" "āśīrvāda: /āśīs/ blessing · /√vad/ (1) speak" "mukhena: /mukha/ face/means")
                   (funcall lines "alaukika-āśīrvāda-mukhena" "a-laukika · āśīr-vāda · mukha"
                            "a- not · laukika worldly · āśīs blessing · √vad (1) speak · mukha face/means")))
    (should (equal '("svātantrya: /sva/ own · /tantra/ system/self · /-ya/ abstract noun" "pūrṇa: full" "pratham: /√prath/ (1) spread/expand · /-a/ action noun")
                   (funcall lines "svātantrya-pūrṇa-pratham" "sva-tantra-ya · pūrṇa · √prath-a"
                            "sva own · tantra system/self · -ya abstract noun · pūrṇa full · √prath (1) spread/expand · -a action noun")))))

(ert-deftest bcat-analysis-sub-cells-nothing-to-add ()
  "Nothing under a word where it would only repeat the overview: no
parts (ca), one part that is the word itself (kalā) or only a meaning
\(kāya: „body“).  A stem other than the word stays (mahaḥ ← mahas)."
  (let ((cells (lambda (word parts)
                 (bcat-analysis--sub-cells
                  `((word . ,word) (formation . "—") (parts . ,parts) (gloss . "g") (form . "f"))))))
    (should-not (funcall cells "ca" ""))
    (should-not (funcall cells "kalā" "kalā part, power"))
    (should-not (funcall cells "kāya" "body"))
    (should (equal '("/mahas/ radiance") (funcall cells "mahaḥ" "mahas radiance")))
    (should (equal "" (bcat-analysis-sanskrit-tables nil)))))

(defconst bcat-analysis-test--ta-1016-simple
  '(((word . "vigatā") (formation . "vi-√gam-ta") (parts . "vi- away · √gam (1) go · -ta ppp") (gloss . "departed") (form . "ppp. f. nom. pl."))
    ((word . "malā") (formation . "√mal-a") (parts . "√mal (1) hold · -a action noun") (gloss . "impurities") (form . "n. nom. pl."))
    ((word . "avacchedakā") (formation . "ava-√chid-a-ka") (parts . "ava-√chid (7) cut off · -a action noun · -ka adjectival suffix") (gloss . "limiting") (form . "adj. nom. pl."))
    ((word . "yasyāḥ") (formation . "—") (parts . "") (gloss . "of which") (form . "pron. f. gen. sg."))
    ((word . "kalā") (formation . "√kal-ā") (parts . "√kal (10) count, impel · -ā action/agent noun") (gloss . "power") (form . "f. nom. sg."))
    ((word . "śuddha-rūpā") (formation . "√śudh-ta · rūpa") (parts . "√śudh (4) be pure · -dha ppp; rūpa form") (gloss . "whose form is pure") (form . "adj. f. nom. sg."))
    ((word . "āśrayaḥ") (formation . "ā-√śri-a") (parts . "ā- towards · √śri (1) resort to · -a action noun") (gloss . "foundation") (form . "m. nom. sg."))
    ((word . "ālambanam") (formation . "ā-√lamb-ana") (parts . "ā- towards · √lamb (1) hang, depend · -ana action noun") (gloss . "support") (form . "n. nom. sg."))
    ((word . "svarūpam") (formation . "sva-rūpa") (parts . "sva own · rūpa form") (gloss . "essential nature") (form . "n. nom. sg."))
    ((word . "arthaḥ") (formation . "√arth-a") (parts . "√arth (10) aim at · -a action noun") (gloss . "meaning") (form . "m. nom. sg.")))
  "Words of TĀ 1016 ⟦704⟧ (Viveka): seven of one member with parts, a
pronoun without, one compound.")

(defconst bcat-analysis-test--ta-1016-compound
  '((word . "para-vimarśa-eka-svabhāva-kartṛtā-lakṣaṇā")
    (lemma . "para-vimarśa-eka-svabhāva-kartṛtā-lakṣaṇa")
    (formation . "para · vi-√mṛś-a · eka · sva-bhāva · √kṛ-tṛ-tā · √lakṣ-aṇa")
    (parts . "para supreme; vi-√mṛś (6) reflect · -a action noun; eka sole; sva own · bhāva being; √kṛ (8) do · -tṛ agent suffix · -tā abstract suffix; √lakṣ (10) mark · -aṇa action noun")
    (members . "supreme · reflective awareness · sole · nature · agency · mark")
    (layers . (((part . "…-lakṣaṇā") (role . "bahuvrīhi, of kalā") (phrase . "whose mark is"))
               ((part . "…-kartṛtā-") (role . "head") (phrase . "agency,"))
               ((part . "…-eka-svabhāva-") (role . "[bahuvrīhi, of kartṛtā]") (phrase . "the sole nature of which is"))
               ((part . "para-vimarśa-") (role . "karmadhāraya") (phrase . "supreme reflective awareness"))))
    (gloss . "whose mark is agency …") (form . "adj. f. nom. sg."))
  "The compound of TĀ 1016 ⟦704⟧ with the meanings of its members and
the layers of its resolution (18.11.).")

(defconst bcat-analysis-test--old-block-1016
  (concat "| para    | vimarśa               | lakṣaṇā           |\n"
          "|---------+-----------------------+-------------------|\n"
          "| supreme | reflective awareness  | mark              |\n"
          "|         | /vi-√mṛś/ (6) reflect | /√lakṣ/ (10) mark |\n\n"
          "| …-lakṣaṇā     | [bahuvrīhi, of kalā] | whose mark is                |\n"
          "| para-vimarśa- | [karmadhāraya]       | supreme reflective awareness |\n\n"
          "| vigatā        | āśrayaḥ              |\n"
          "|---------------+----------------------|\n"
          "| /vi-/ away    | /ā-/ towards         |\n"
          "| /√gam/ (1) go | /√śri/ (1) resort to |")
  "A Word Formation block as files held it on 18.11. in the morning:
the compound with its row of meanings, its resolution, the words of one
member together.")

(ert-deftest bcat-analysis-sub-cells ()
  "18.11. (Carsten, TĀ 1016: „dass die Word Formation näher am Text ist,
also als Subtable im Table“; of two prototypes: „B, bau es so ein“):
what stands under a word in the table of its segment.  A word of one
member: its parts, one a cell; a compound: a line per member —
„member: meaning ← roots and suffixes“ with the meanings of the answer,
„member: roots and suffixes“ without, a bare stem only its meaning —,
then the steps of its resolution, „members [relation] words“; nothing
where the parts only repeat the word."
  (let ((cells (lambda (&rest fields) (bcat-analysis--sub-cells fields)))
        (plain (cl-remove-if (lambda (c) (memq (car c) '(members layers)))
                             bcat-analysis-test--ta-1016-compound)))
    (should (equal '("/vi-/ away" "/√gam/ (1) go" "/-ta/ ppp")
                   (funcall cells '(word . "vigatā") '(formation . "vi-√gam-ta")
                            '(parts . "vi- away · √gam (1) go · -ta ppp"))))
    (should-not (funcall cells '(word . "yasyāḥ") '(formation . "—") '(parts . "")))
    (should-not (funcall cells '(word . "kalā") '(formation . "—") '(parts . "kalā part, power")))
    (should (equal '("mad: my" "vāk: speech")
                   (funcall cells '(word . "mad-vāk") '(formation . "mad · vāc") '(parts . "my · speech"))))
    (should (equal '("para: supreme"
                     "vimarśa: /vi-√mṛś/ (6) reflect · /-a/ action noun"
                     "eka: sole"
                     "svabhāva: /sva/ own · /bhāva/ being"
                     "kartṛtā: /√kṛ/ (8) do · /-tṛ/ agent suffix · /-tā/ abstract suffix"
                     "lakṣaṇā: /√lakṣ/ (10) mark · /-aṇa/ action noun")
                   (bcat-analysis--sub-cells plain)))
    (should (equal '("para: supreme"
                     "vimarśa: reflective awareness ← /vi-√mṛś/ (6) reflect · /-a/ action noun"
                     "eka: sole"
                     "svabhāva: nature ← /sva/ own · /bhāva/ being"
                     "kartṛtā: agency ← /√kṛ/ (8) do · /-tṛ/ agent suffix · /-tā/ abstract suffix"
                     "lakṣaṇā: mark ← /√lakṣ/ (10) mark · /-aṇa/ action noun"
                     "…-lakṣaṇā [bahuvrīhi, of kalā] whose mark is"
                     "…-kartṛtā- [head] agency,"
                     "…-eka-svabhāva- [bahuvrīhi, of kartṛtā] the sole nature of which is"
                     "para-vimarśa- [karmadhāraya] supreme reflective awareness")
                   (bcat-analysis--sub-cells bcat-analysis-test--ta-1016-compound)))
    ;; one step is no resolution
    (should (= 6 (length (bcat-analysis--sub-cells
                          (cons '(layers . (((part . "a-") (role . "x") (phrase . "y")))) plain)))))
    ;; not as many meanings as members: the lines without meanings
    (should (equal (bcat-analysis--sub-cells plain)
                   (bcat-analysis--sub-cells (cons '(members . "supreme · awareness") plain))))
    ;; a step without its words is left out
    (should (equal '("…-lakṣaṇā [bahuvrīhi, of kalā] whose mark is"
                     "para-vimarśa- [karmadhāraya] supreme reflective awareness")
                   (last (bcat-analysis--sub-cells
                          (cons '(layers . (((part . "…-lakṣaṇā") (role . "bahuvrīhi, of kalā") (phrase . "whose mark is"))
                                            ((part . "…-kartṛtā-") (role . "head") (phrase . ""))
                                            ((part . "para-vimarśa-") (role . "karmadhāraya")
                                             (phrase . "supreme reflective awareness"))))
                                plain))
                         2)))))

(ert-deftest bcat-analysis-sanskrit-tables-parts-under-the-words ()
  "18.11. („Subtable im Table“): the table of a Sanskrit segment has under
word, gloss and form a rule and below it what is under each word
\(`bcat-analysis--sub-cells'), in the column of its word — no rule in a
table none of whose words has parts.  The columns are set for hidden
emphasis markers (`bcat-analysis-emphasis-hidden': Carsten reads with
them hidden — the bars stand in line on the screen); without, for the
raw text."
  (let ((words '(((word . "vigatā") (formation . "vi-√gam-ta") (parts . "vi- away · √gam (1) go · -ta ppp")
                  (gloss . "departed") (form . "ppp. f. nom. pl."))
                 ((word . "yā") (formation . "—") (parts . "") (gloss . "which") (form . "pron. f. nom. sg.")))))
    (let ((bcat-analysis-emphasis-hidden nil))
      (should (equal (concat "| vigatā           | yā                |\n"
                             "| departed         | which             |\n"
                             "| ppp. f. nom. pl. | pron. f. nom. sg. |\n"
                             "|------------------+-------------------|\n"
                             "| /vi-/ away       |                   |\n"
                             "| /√gam/ (1) go    |                   |\n"
                             "| /-ta/ ppp        |                   |")
                     (bcat-analysis-sanskrit-tables words))))
    (let ((bcat-analysis-emphasis-hidden t))
      (should (equal (concat "| vigatā           | yā                |\n"
                             "| departed         | which             |\n"
                             "| ppp. f. nom. pl. | pron. f. nom. sg. |\n"
                             "|------------------+-------------------|\n"
                             "| /vi-/ away         |                   |\n"
                             "| /√gam/ (1) go      |                   |\n"
                             "| /-ta/ ppp          |                   |")
                     (bcat-analysis-sanskrit-tables words))))
    (should (eq t (eval (car (get 'bcat-analysis-emphasis-hidden 'standard-value)))))
    ;; no parts, no rule
    (should (equal (concat "| yā                |\n| which             |\n| pron. f. nom. sg. |")
                   (bcat-analysis-sanskrit-tables (cdr words)))))
  ;; A compound: its lines in its column, the others' parts beside them;
  ;; read back, every column has its three cells and what is under it.
  (let* ((words (list (nth 0 bcat-analysis-test--ta-1016-simple)
                      bcat-analysis-test--ta-1016-compound
                      (nth 3 bcat-analysis-test--ta-1016-simple)))
         (columns (bcat-analysis-band-columns (bcat-analysis-sanskrit-tables words))))
    (should (equal '("vigatā" "para-vimarśa-eka-svabhāva-kartṛtā-lakṣaṇā" "yasyāḥ")
                   (mapcar #'caar columns)))
    (should (equal '("/vi-/ away" "/√gam/ (1) go" "/-ta/ ppp") (cdr (nth 0 columns))))
    (should (equal (bcat-analysis--sub-cells bcat-analysis-test--ta-1016-compound) (cdr (nth 1 columns))))
    (should-not (cdr (nth 2 columns))))
  ;; The tables are split for the width of the file with the lines under
  ;; the words counted in; a table whose words have no parts gets no rule.
  (let* ((bcat-analysis-layout-overrides '(("sa" (table-width . 90))))
         (tables (split-string (bcat-analysis-sanskrit-tables bcat-analysis-test--ta-1016-simple) "\n\n")))
    (should (> (length tables) 1))
    (dolist (tb tables)
      (dolist (line (split-string tb "\n"))
        (should (<= (string-width (bcat-analysis--strip-emphasis line)) 90))))
    (should (equal (mapcar (lambda (w) (alist-get 'word w)) bcat-analysis-test--ta-1016-simple)
                   (mapcar #'caar (bcat-analysis-band-columns (string-join tables "\n\n")))))))

(ert-deftest bcat-analysis-band-columns ()
  "The tables of a Sanskrit segment read back (C-c u L): per word its
three cells of the overview — the lines of a broken cell joined — and
what stands under the rule in its column, as it stands (a hand
correction stays; no joining there: a line may end in „;“).  A table of
five rows (before 5.11.) is no such table: its bands are further words."
  (should (equal '((("vigatā" "departed" "ppp. f. nom. pl.") "/vi-/ away" "/√gam/ (1) go;" "/-ta/ ppp")
                   (("yā" "which" "pron. f. nom. sg."))
                   (("a-b; c-d" "g" "f") "x: y"))
                 (bcat-analysis-band-columns
                  (concat "| vigatā           | yā                |\n"
                          "| departed         | which             |\n"
                          "| ppp. f. nom. pl. | pron. f. nom. sg. |\n"
                          "|------------------+-------------------|\n"
                          "| /vi-/ away       |                   |\n"
                          "| /√gam/ (1) go;   |                   |\n"
                          "| /-ta/ ppp        |                   |\n\n"
                          "| a-b; |\n| c-d  |\n| g    |\n| f    |\n|------|\n| x: y |"))))
  (should (equal '((("a" "f1" "p1" "g1" "x1")) (("b" "f2" "p2" "g2" "x2")))
                 (bcat-analysis-band-columns
                  "| a  |\n| f1 |\n| p1 |\n| g1 |\n| x1 |\n|----|\n| b  |\n| f2 |\n| p2 |\n| g2 |\n| x2 |")))
  (should-not (bcat-analysis-band-columns ""))
  (should-not (bcat-analysis-band-columns nil)))

(ert-deftest bcat-analysis-sanskrit-relayout-tables ()
  "C-c u L on a Sanskrit file written before 18.11. midday: what stood
under Word Formation goes under its word in the table of the segment —
the words of one member (their own table, or a column of the common
one) with their parts, a compound a line per member („member: meaning ←
parts“ from its row of meanings, „member: parts“ without), then the
steps of its resolution; the cells as the file has them.  Returns
\(TABLES LEFTOVER OVERFLOW): a table that belongs to no word stays
\(LEFTOVER — under Word Formation); a file already in the new form
comes back as it is."
  (let* ((overview (concat "| vigatā   | para-vimarśa-lakṣaṇā | āśrayaḥ |\n"
                           "| departed | whose mark …         | support |\n"
                           "| ppp.     | adj.                 | m.      |"))
         (new (bcat-analysis-sanskrit-relayout-tables overview bcat-analysis-test--old-block-1016)))
    (should (equal '((("vigatā" "departed" "ppp.") "/vi-/ away" "/√gam/ (1) go")
                     (("para-vimarśa-lakṣaṇā" "whose mark …" "adj.")
                      "para: supreme"
                      "vimarśa: reflective awareness ← /vi-√mṛś/ (6) reflect"
                      "lakṣaṇā: mark ← /√lakṣ/ (10) mark"
                      "…-lakṣaṇā [bahuvrīhi, of kalā] whose mark is"
                      "para-vimarśa- [karmadhāraya] supreme reflective awareness")
                     (("āśrayaḥ" "support" "m.") "/ā-/ towards" "/√śri/ (1) resort to"))
                   (bcat-analysis-band-columns (nth 0 new))))
    (should-not (nth 1 new))
    (should-not (nth 2 new))
    ;; again, nothing left under Word Formation: the same tables
    (should (equal (list (nth 0 new) nil nil)
                   (bcat-analysis-sanskrit-relayout-tables (nth 0 new) nil))))
  ;; As on 9.11.: a table per word, the compound without meanings, split
  ;; for the width; a table of no word of the segment stays.
  (let* ((overview "| x | para-vimarśa-lakṣaṇā | x |\n| g | whose mark …         | g |\n| f | adj.                 | f |")
         (block (concat "| x        |\n|----------|\n| /√x/ (1) |\n\n"
                        "| para    | vimarśa               |\n|---------+-----------------------|\n"
                        "| supreme | /vi-√mṛś/ (6) reflect |\n|         | /-a/ action noun      |\n\n"
                        "| lakṣaṇā           |\n|-------------------|\n| /√lakṣ/ (10) mark |\n\n"
                        "| p | q |\n|---+---|\n| r | s |\n\n"
                        "| x        |\n|----------|\n| /√x/ (2) |"))
         (new (bcat-analysis-sanskrit-relayout-tables overview block)))
    (should (equal '((("x" "g" "f") "/√x/ (1)")
                     (("para-vimarśa-lakṣaṇā" "whose mark …" "adj.")
                      "para: supreme"
                      "vimarśa: /vi-√mṛś/ (6) reflect · /-a/ action noun"
                      "lakṣaṇā: /√lakṣ/ (10) mark")
                     (("x" "g" "f") "/√x/ (2)"))
                   (bcat-analysis-band-columns (nth 0 new))))
    (should (equal "| p | q |\n|---+---|\n| r | s |" (nth 1 new))))
  ;; What the table already shows under a word wins over the block.
  (let ((new (bcat-analysis-sanskrit-relayout-tables
              "| x |\n| g |\n| f |\n|---|\n| mine |" "| x        |\n|----------|\n| /√x/ (1) |")))
    (should (equal '((("x" "g" "f") "mine")) (bcat-analysis-band-columns (nth 0 new))))
    (should (equal "| x        |\n|----------|\n| /√x/ (1) |" (nth 1 new))))
  ;; A long form is cut as in every table, its rest a line for Structure.
  (let ((new (bcat-analysis-sanskrit-relayout-tables
              "| x |\n| g |\n| adj. f. nom. sg. (bahuvrīhi, agrees with jananī) |" nil)))
    (should (nth 2 new))
    (should (< (string-width (nth 2 (caar (bcat-analysis-band-columns (nth 0 new))))) 40)))
  (should (equal '(nil nil nil) (bcat-analysis-sanskrit-relayout-tables nil nil))))

(ert-deftest bcat-analysis-block-sub-cells-other-names ()
  "C-c u L on a file of the first weeks (trial run over the 60 Sanskrit
sentence files, 18.11.: TĀ 1031, 1035, 1038, 1040 kept a block): a table
under Word Formation that names its word differently than the overview
still goes under it — without the hyphens of the padapāṭha
\(„bharitatanuḥ“), as the stem („mahas“ for „mahaḥ“), in its sandhi, at
most two letters apart and only when no other word is as near
\(„tattadbhāva…“ for „tat-tat-bhāva-…“), the members of a compound
split differently („svabhāva | tvāt“ for „…-svabhāvatvāt“); a table of
one member of a compound is a line of that compound („ādi: …“).  A
short name, or one as near to two words, stays under Word Formation."
  (let* ((table (lambda (head &rest cells)
                  (concat "| " head " |\n|---|\n" (mapconcat (lambda (c) (concat "| " c " |")) cells "\n"))))
         (words '("iti-ādi-nītyā" "mahaḥ" "tat-tat-bhāva-saṃcarvaṇena" "bharita-tanuḥ"
                  "śuddha-bodha-mātra-svabhāvatvāt" "sadā"))
         (block (string-join
                 (list (funcall table "ādi" "/ā-/ toward" "/√dā/ (3) take")
                       (funcall table "nītyā" "/√nī/ (1) lead" "/-ti/ action noun")
                       (funcall table "mahas" "/√mah/ (1) be great" "/-as/ neuter action noun")
                       (funcall table "tattadbhāvasaṃcarvaṇena" "/tat/ that" "/bhāva/ state" "/√carv/ (1) chew")
                       (funcall table "bharitatanuḥ" "/√bhṛ/ (1) bear" "/tanu/ body")
                       (concat "| śuddha | bodha     | mātra | svabhāva       | tvāt                 |\n"
                               "|--------+-----------+-------+----------------+----------------------|\n"
                               "| pure   | awareness | alone | /sva/ own      | /-tva/ abstr. suffix |\n"
                               "|        |           |       | /bhāva/ nature |                      |")
                       (funcall table "sat" "/√as/ (2) be"))
                 "\n\n"))
         (got (bcat-analysis--block-sub-cells block words)))
    (should (equal '(("ādi: /ā-/ toward · /√dā/ (3) take" "nītyā: /√nī/ (1) lead · /-ti/ action noun")
                     ("/√mah/ (1) be great" "/-as/ neuter action noun")
                     ("/tat/ that" "/bhāva/ state" "/√carv/ (1) chew")
                     ("/√bhṛ/ (1) bear" "/tanu/ body")
                     ("śuddha: pure" "bodha: awareness" "mātra: alone"
                      "svabhāva: /sva/ own · /bhāva/ nature" "tvāt: /-tva/ abstr. suffix")
                     nil)
                   (car got)))
    ;; „sat“ is three letters: not „sadā“ by its nearness
    (should (equal (list (funcall table "sat" "/√as/ (2) be")) (cdr got))))
  ;; as near to two words: no one's
  (let* ((block "| dyotamānāyai |\n|---|\n| /√dyut/ (1) shine |")
         (got (bcat-analysis--block-sub-cells block '("dyotamānāyām" "dyotamānāyāḥ"))))
    (should (equal '(nil nil) (car got)))
    (should (equal (list block) (cdr got))))
  ;; the same word comes first: the table of „tejas“ is not that of „tejaḥ“
  ;; when a word „tejas“ stands there too
  (let ((got (bcat-analysis--block-sub-cells "| tejas |\n|---|\n| /√tij/ (1) be sharp |" '("tejaḥ" "tejas"))))
    (should (equal '(nil ("/√tij/ (1) be sharp")) (car got))))
  ;; a member that two compounds have: no one's
  (let* ((block "| ādi |\n|---|\n| /ā-√dā/ (3) take |")
         (got (bcat-analysis--block-sub-cells block '("iti-ādi" "ādi-śabdaḥ"))))
    (should (equal '(nil nil) (car got)))
    (should (equal (list block) (cdr got)))))

(ert-deftest bcat-analysis-sanskrit-prompt-members-and-layers ()
  "18.11. (Carsten: „Prompt-Änderung ist ok“): the Sanskrit request asks
for the meanings of a compound's members (`members') and for the layers
of its resolution (`layers') — in the schema of a word and with a rule
each; the Tibetan requests do not."
  (let ((sa (bcat-analysis-sanskrit-system-prompt "en")))
    (should (string-match-p (regexp-quote "\"parts\": \"…\", \"members\": \"…\", \"layers\": [{\"part\": \"…\", \"role\": \"…\", \"phrase\": \"…\"}], \"gloss\": \"…\"") sa))
    (should (string-match-p "^- members: " sa))
    (should (string-match-p "^- layers: " sa))
    (should (string-match-p "supreme · reflective awareness · sole · nature · agency · mark" sa))
    ;; before the rule of the gloss, in the order of the schema
    (should (< (string-match "^- parts: " sa) (string-match "^- members: " sa)
               (string-match "^- layers: " sa) (string-match "^- gloss: " sa))))
  (dolist (other (list (bcat-analysis-system-prompt "en") (bcat-analysis-tibetan-system-prompt "en")))
    (should-not (string-match-p "\"members\"\\|\"layers\"\\|^- members: \\|^- layers: " other))))

(ert-deftest bcat-analysis-parts-line-table ()
  "C-c u L on a file of 5.11. (draft B): the line of a word of one
member, „/hṛdayam/: /hṛd/ heart · /-aya/ suffix“, becomes its table of
one column, the parts as the line has them (a hand correction stays);
anything else is no such line (nil)."
  (should (equal "| hṛdayam          |\n|------------------|\n| /hṛd/ heart      |\n| /-aya/ my suffix |"
                 (bcat-analysis-parts-line-table "/hṛdayam/: /hṛd/ heart · /-aya/ my suffix")))
  (should (equal "| pārameśvaram               |\n|----------------------------|\n| supreme                    |\n| lord                       |\n| /vṛddhi/ + -a belonging to |"
                 (bcat-analysis-parts-line-table "/pārameśvaram/: supreme · lord · /vṛddhi/ + -a belonging to")))
  (should-not (bcat-analysis-parts-line-table "| a |\n|---|\n| b |"))
  (should-not (bcat-analysis-parts-line-table "*Grammar:* g")))

(ert-deftest bcat-analysis-layout-generic-with-exceptions ()
  "One width for every language, an exception per source language over
it (`bcat-analysis-layout-overrides') — Carsten 5.11.: „alles erstmal
generisch und dann durch Ausnahmen überschrieben“."
  (should (= 158 (eval (car (get 'bcat-analysis-table-width 'standard-value)))))
  (should (= 45 (eval (car (get 'bcat-analysis-cell-width 'standard-value)))))
  (should (eq 'bcat-analysis-table-width (indirect-variable 'bcat-analysis-tibetan-table-width)))
  (let ((bcat-analysis-layout-overrides '(("sa" (table-width . 60)))))
    (should (= 60 (bcat-analysis--layout 'table-width "sa")))
    (should (= 158 (bcat-analysis--layout 'table-width "bo")))
    (dolist (line (split-string (bcat-analysis-sanskrit-tables bcat-analysis-test--ta-1-1-words) "\n" t))
      (should (<= (string-width line) 60)))
    (should (= 1 (length (split-string
                          (bcat-analysis-gloss-table
                           '(((wylie . "chos nyid") (gloss . "nature of phenomena") (function . "N · goal/locus"))
                             ((wylie . "'di") (gloss . "this") (function . "DEM · specifying"))
                             ((wylie . "la") (gloss . "toward / into") (function . "DAT/LOC"))))
                          "\n\n"))))))

(ert-deftest bcat-analysis-tables-fill-the-window ()
  "Carsten 4.11. (bDen 16, Segment 70): „müsste eigentlich nicht
umbrechen, oder?“ — six columns, 119 characters as the table stands,
in a window of 162; it broke because the width was the PDF's (6 per
column, limit 130: 137).  In the file a table is as wide as it is seen
\(cells + 3 per column), up to `bcat-analysis-table-width'
\(158, the MacBook window; 5.11. every language); the PDF chunks anew in the export
\(`bcat-export--rechunk-gloss-tables')."
  (should (= 158 (eval (car (get 'bcat-analysis-table-width 'standard-value)))))
  (let* ((cols '(("ཆོས་ཉིད" "chos nyid" "nature of phenomena" "N · goal/locus")
                 ("འདི" "'di" "this" "DEM · specifying")
                 ("ལ" "la" "toward / into" "DAT/LOC")
                 ("གཞོལ" "gzhol" "incline toward" "V pres.")
                 ("ཞིང" "zhing" "and" "CONV · coordinative")
                 ("འབབ" "'bab" "flow into / lead to" "V pres. · main verb"))))
    (should (= 1 (length (bcat-analysis--chunk-columns cols))))
    (should (= 2 (length (bcat-analysis--chunk-columns cols 130 6))))))

(ert-deftest bcat-analysis-compact-tables ()
  "C-c u L on a file written before 4.11.: the long function cells are
cut, the rest comes back for Structure, and the columns are chunked
anew — „gis“ joins the first table (bDen 16).  Tables without a long
cell stay as they are."
  (let* ((old (concat "| དེ                  | ལས   | བརྒྱུད་པའི                                                           | མན་ངག               |\n"
                      "| [[steinert:de][de]]                 | las  | [[steinert:brgyud pa'i][brgyud pa'i]]                                                      | [[steinert:man ngag][man ngag]]            |\n"
                      "| that/him           | from | transmitted/lineage of                                           | pith instructions   |\n"
                      "| DEM · oblique base | ABL  | V pf. (brgyud pa) · relative clause, GEN attributive to man ngag | N · instrument base |\n\n"
                      "| གིས          |\n| gis         |\n| by means of |\n| INST        |"))
         (out (bcat-analysis-compact-tables old)))
    (should (equal '("/brgyud pa'i/: relative clause, GEN attributive to man ngag") (cdr out)))
    (should-not (string-match-p "\n[ \t]*\n" (car out)))
    (should (string-match-p "\\`| དེ +| ལས +| བརྒྱུད་པའི +| མན་ངག +| གིས +|\n" (car out)))
    (should (string-match-p "| V pf\\. +| N · instrument base +| INST +|" (car out)))
    (let ((plain "| བརྗོད     |\n| brjod     |\n| say       |\n| V         |"))
      (should (equal (cons plain nil) (bcat-analysis-compact-tables plain))))))

(ert-deftest bcat-analysis-tables-without-shad ()
  "C-c u L on a file fetched before 5.12. (MSA IX.64–65): its tables
hold the answer's words with their shad — „[[steinert:dang /][dang /]]“,
„[[steinert:phyir ro/ /][phyir ro/ /]]“ — and a column for the shad
itself („/“, „line break“, PUNCT).  Set anew, a word has no shad, the
particle no link, the shad no column; tables without such a word stay
the very text they are.  The words a segment's tables show are read
back for its glossed line (`bcat-analysis-table-words')."
  (let* ((old (concat "| སྐྱེ་བ་སྟོན་པ | དང | ཕྱིར་རོ |  |\n"
                      "| [[steinert:skye ba ston pa][skye ba ston pa]] | [[steinert:dang /][dang /]]"
                      " | [[steinert:phyir ro/ /][phyir ro/ /]] | [[steinert:/][/]] |\n"
                      "| displaying birth | and | because | line break |\n"
                      "| V · verbal noun | COM | PART · causal | PUNCT |"))
         (new (bcat-analysis-tables-without-shad old)))
    (should (string-match-p "\\`| སྐྱེ་བ་སྟོན་པ +| དང +| ཕྱིར་རོ +|\n" new))
    (should (string-match-p "| dang +|" new))
    (should (string-match-p (regexp-quote "[[steinert:phyir ro][phyir ro]]") new))
    (should-not (string-match-p "/\\]\\|line break\\|PUNCT" new))
    ;; the same where the tables of a sentence file are set anew
    (should (equal new (car (bcat-analysis-compact-tables old))))
    (should (equal '(((wylie . "skye ba ston pa") (gloss . "displaying birth") (function . "V · verbal noun"))
                     ((wylie . "dang") (gloss . "and") (function . "COM"))
                     ((wylie . "phyir ro") (gloss . "because") (function . "PART · causal")))
                   (bcat-analysis-table-words new)))
    (let ((plain "| བརྗོད     |\n| [[steinert:brjod][brjod]] |\n| say       |\n| V         |"))
      (should (eq plain (bcat-analysis-tables-without-shad plain))))))

(ert-deftest bcat-analysis-sigla-only-in-units ()
  "Bug (4.11., found in bDen 16 after C-c u L): since the user prompt
names the sigla of the comparison (5905615), Claude names the segment
parts of the references by siglum — „*L:* All of them …“, „→ L: …“ — and
the marks of Translations compared were lost: the parts are looked up
by the full name („Lindtner 1981“).  9 files since 2.11.  The prompt
keeps the sigla to the units; the answer's sigla are named again."
  (let ((user (bcat-analysis-user-prompt 9 nil '((38 "ཀ" "ka")) '(("Lindtner 1981" . "x")))))
    (should (string-match-p "only in the units" user)))
  (should (string-match-p "name: the full name as given" (bcat-analysis--tibetan-segment-rules "English")))
  (let* ((refs '(("Lindtner 1981" . "It is inexpressible. When a yogi understands it he abandons.")
                 ("DharmaMitra" . "Inexpressible. When a yogi realizes this.")))
         (parsed (bcat-analysis-parse
                  (concat "{\"segments\": [{\"num\": 38, \"words\": [], \"translation\": \"t\","
                          " \"references\": [{\"name\": \"L\", \"text\": \"*When* a yogi understands it\"},"
                          " {\"name\": \"DM\", \"text\": \"*When* a yogi realizes this.\"}],"
                          " \"shift\": \"L, DM: temporal for conditional\"}], \"translation\": \"t\", \"grammar\": \"g\"}")))
         (ctx (bcat-analysis-context '((segments ((num . 38) (wylie . "ka")))) parsed refs))
         (block (alist-get 'translations (car (alist-get 'segments ctx)))))
    (should (string-match-p (regexp-quote "*Lindtner 1981:* *When* a yogi understands it") block))
    (should (string-match-p (regexp-quote "*DharmaMitra:* *When* a yogi realizes this.") block))
    (should (string-match-p (regexp-quote "→ Lindtner 1981, DharmaMitra: temporal for conditional") block))
    (should (string-match-p (regexp-quote "*Lindtner 1981:* It is inexpressible. *When* a yogi understands it")
                            (alist-get 'comparison ctx)))))

(ert-deftest bcat-analysis-footnotes-last-before-headings ()
  "The footnote definitions of the references go to the end of the text
before the first heading — the units of the comparison (*** Übersicht …)
stay where they are; C-c u L reads the whole section with them."
  (should (equal "A [fn:x]\n\nB\n\n[fn:x] n.\n\n*** Übersicht\nT\n\nU"
                 (bcat-analysis-footnotes-last "A [fn:x]\n\n[fn:x] n.\n\nB\n\n*** Übersicht\nT\n\nU")))
  (should (equal "A\n\n*** Übersicht\nT"
                 (bcat-analysis-footnotes-last "A\n\n*** Übersicht\nT"))))

(provide 'bcat-analysis-test)
;;; bcat-analysis-test.el ends here
