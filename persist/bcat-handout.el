;;; bcat-handout.el --- The reading handout in two parts -*- lexical-binding: t -*-

;; This file is not part of GNU Emacs.

;;; Commentary:
;; Carsten 3.12.2026 (through the MSA session; test case MSA IX.64/65):
;; the reading handout anew, the same for every template —
;;
;;   Part 1 „Reading“, per unit verse → bhāṣya → commentary:
;;     the Sanskrit, Devanāgarī over IAST, and then ONLY the translation
;;     of the Sanskrit; the Tibetan, Uchen over Wylie, and then ONLY the
;;     translation of the Tibetan; a witness that is missing (Sthiramati
;;     has no Sanskrit) leaves no placeholder.  Verses in lines, prose
;;     as a whole (3.12., Runde 5, for every template): a verse — its
;;     source says so, else its lines do (`bcat-handout--verse-p') —
;;     line by line, script over transcription; prose — a bhāṣya, a
;;     prose sentence — as running blocks, the script, then its
;;     transcription.  A commentary stands
;;     there as a whole too (3.12., Runde 4): three running blocks —
;;     Uchen, Wylie, translation of the Tibetan —, the place in the
;;     block print small in the line where the folio line changes
;;     („[D137b1]“); a new paragraph, the same in all three, where it
;;     takes up the verse (Runde 5, `bcat-handout--paragraph-starts');
;;     its sentences with their numbers are Part 2's.
;;     Only then, as an item of
;;     its own: the proposed translation, the reference translations,
;;     „Translations compared“ — and, for a verse, the later Tibetan
;;     commentaries (Shenga, Mipham; a file of their own named by the
;;     source with #+TIBETAN_SECTION_COMMENTARY_REFS:).  The reference
;;     translations are read when the handout is set, from the reference
;;     files (the sentence file's copy only where there are none), and a
;;     block marked „Verse:“ / „Bhāṣya:“ is parted: the bhāṣya part
;;     stands under the unit Bhāṣya, in „Translations“ of its own
;;     (3.12., „alle angehen“).  The points of „Translations compared“
;;     stand under the sigla of the document (its sigla file: Lé = Lévi
;;     1911, L the edition), not the fetch's — only in print
;;     (`bcat-handout--print-sigla').
;;     After the translation of the Tibetan (4.12.): a hint where
;;     Sanskrit and Tibetan differ in CONTENT — what the fetch says in
;;     `substantive_difference' (the bhāṣya: `bhasya_difference'); none
;;     where it names none.  What differs in form stays in Part 2.
;;     The concepts the files note at the segments stand in neither
;;     part (4.12., twice: in Part 2 the same concept stood at segment
;;     after segment, in both languages; as „Key concepts“ at the end of
;;     each unit of Part 1 the commentary's alone ran over a page of the
;;     reading part — „die key concepts gehören … in condensed“): the
;;     handout hands them on as one list for the passage, each concept
;;     once (:concepts, `bcat-handout-key-concepts'), and C-c u H sets it
;;     at the end of the condensed (`bcat-export--with-key-concepts').
;;   Part 2 „Philological analysis“, again per unit: the segments as
;;     before — mark, original, table, → translation —, the reference
;;     snippets of a segment right at the segment, then its grammar, the
;;     point to discuss; at the end of a unit what concerns the sentence
;;     as a whole.
;;   The language of the handout — the target language of the source, or
;;     `bcat-handout-language' — governs every fixed label
;;     (`bcat-handout--labels'): an English handout had „Satz 136“ and
;;     „Analyse ↓“.
;;   At the very end, after Part 2 and — where there are any — Further
;;     reading and Notes: the list of sigla of the document („Sigla“,
;;     3.12., Runde 6), the body of the file its source names with
;;     #+TIBETAN_SIGLA: as the old handout prints it (`bcat-handout-sigla');
;;     on a page of its own (4.12.), a jump in the bar at the foot.
;;
;; Written from the files that exist — no request, nothing changed in
;; them: `bcat-handout-text'.  Templates handout.org (the frame, Part 1),
;; handout-analysis.org and handout-segment.org (Part 2 of a sentence
;; file), cascade like any other.  C-c u H sets it when
;; `bcat-handout-layout' says so (default: the PDFs as before); a
;; commentary document then has no PDF of its own — its analysis is in
;; the handout of its verse.  Within a unit the pages run on (3.12.: a
;; new page after every block made 52 pages with much white); a new page
;; before Part 2 and the parts after it, and before every unit — verse,
;; bhāṣya, commentary — after the first of its part (Carsten 4.12.; on
;; 3.12. a unit started one only when little of the page was left).

;;; Code:

(require 'cl-lib)
(require 'subr-x)
(require 'bcat-sentence)
(require 'bcat-template)
(require 'bcat-dossier)
(require 'bcat-zettel)

(declare-function bcat-relayout-file-context "bcat-relayout" (file))
(declare-function bcat-relayout--comparison-parts "bcat-relayout" (comparison))
(declare-function bcat-export-info "bcat-export" (file))
(declare-function bcat-export-head-lines "bcat-export" (folder work sent-num verse &optional sentence-word))
(declare-function bcat-export--view-context "bcat-export" (context &optional template))
(declare-function bcat-export--title "bcat-export" (file))
(declare-function bcat-export--latex-escape "bcat-export" (s))
(declare-function bcat-analysis-with-padapatha-checks "bcat-analysis" (context &optional lang target))
(declare-function bcat-commentary-sources "bcat-commentary" (source-file))
(declare-function bcat-commentary-bhasya-p "bcat-commentary" (commentary-source))
(declare-function bcat-commentary-doc-text "bcat-commentary" (doc))
(declare-function bcat-commentary--l1-sections "bcat-commentary" (text))
(declare-function tibetan-sentence--source-file-from-analysis "tibetan-sentence-persist" (analysis-file))
(declare-function tibetan-sentence--sent-id-from-filename "tibetan-sentence-persist" (filename))
(declare-function tibetan-cascade--sentence-lopez-section "tibetan-cascade" (source-file sent-num))
(declare-function tibetan-cascade--section-ref-bodies "tibetan-cascade" (refs-file secnum))
(declare-function bcat-analysis-footnotes-last "bcat-analysis" (text))
(declare-function tibetan-handout--sigla-text "tibetan-handout" (source-file meta))
(defvar bcat-analysis-machine-references)

(defcustom bcat-handout-layout nil
  "How C-c u H sets the PDF of a sentence.
nil: as before — the view of the sentence file, the dossier of a verse
with several layers, a commentary document as a PDF of its own.
`two-parts': the reading handout in two parts (Carsten 3.12.2026) —
Part 1 Reading, Part 2 Philological analysis, each per unit verse →
bhāṣya → commentary; a commentary document has no PDF of its own."
  :type '(choice (const :tag "Wie bisher" nil)
                 (const :tag "Handout in zwei Teilen" two-parts))
  :group 'buddhist-cat)

(defcustom bcat-handout-language nil
  "The language of the handout's fixed labels: \"en\", \"de\", or nil for
the target language of the source (#+TIBETAN_TARGET_LANG)."
  :type '(choice (const :tag "Zielsprache des Dokuments" nil)
                 (const :tag "Deutsch" "de") (const :tag "English" "en"))
  :group 'buddhist-cat)

;; ----------------------------------------------------------------------------
;; The words of the handout
;; ----------------------------------------------------------------------------

(defconst bcat-handout--labels
  '(("en"
     (reading . "Reading") (analysis . "Philological analysis")
     (analysis-short . "Analysis")
     (verse . "Verse") (text . "Text") (bhasya . "Bhāṣya")
     (sanskrit . "Sanskrit") (tibetan . "Tibetan")
     (translation . "Translation")
     (translation-sanskrit . "Translation of the Sanskrit")
     (translation-tibetan . "Translation of the Tibetan")
     (differ . "Sanskrit and Tibetan differ")
     (translations . "Translations")
     (proposed . "Proposed translation")
     (references . "Reference translations")
     (compared . "Translations compared")
     (later-commentary . "Later Tibetan commentary")
     (to-analysis . "Analysis ↓") (to-text . "Text ↑")
     (sentence . "Sentence") (segment . "Segment")
     (check . "Check") (word-formation . "Word formation")
     (sandhi . "Sandhi") (forms . "Forms") (compounds . "Compounds")
     (structure . "Structure") (note . "Note") (concepts . "Concepts")
     (key-concepts . "Key concepts")
     (differences . "Differences") (grammar . "Grammar")
     (rendering . "Tibetan rendering") (hint . "Hint") (lemma . "Lemma")
     (metre . "Metre") (whole . "The sentence as a whole")
     (ambiguities . "Ambiguities") (second-opinion . "Second opinion")
     (further-reading . "Further reading")
     (lecture-note . "The passages cited above; the whole lecture on this sentence is a document of its own.")
     (notes . "Notes")
     (working-translation . "Working translation") (my-notes . "My notes")
     (sigla . "Sigla") (own-siglum . "The translation of this handout."))
    ("de"
     (reading . "Lektüre") (analysis . "Philologische Detailanalyse")
     (analysis-short . "Analyse")
     (verse . "Vers") (text . "Text") (bhasya . "Bhāṣya")
     (sanskrit . "Sanskrit") (tibetan . "Tibetisch")
     (translation . "Übersetzung")
     (translation-sanskrit . "Übersetzung des Sanskrit")
     (translation-tibetan . "Übersetzung des Tibetischen")
     (differ . "Sanskrit und Tibetisch weichen ab")
     (translations . "Übersetzungen")
     (proposed . "Übersetzungsvorschlag")
     (references . "Referenzübersetzungen")
     (compared . "Übersetzungen im Vergleich")
     (later-commentary . "Spätere tibetische Kommentare")
     (to-analysis . "Analyse ↓") (to-text . "Text ↑")
     (sentence . "Satz") (segment . "Segment")
     (check . "Prüfen") (word-formation . "Wortbildung")
     (sandhi . "Sandhi") (forms . "Formen") (compounds . "Komposita")
     (structure . "Struktur") (note . "Anmerkung") (concepts . "Begriffe")
     (key-concepts . "Schlüsselbegriffe")
     (differences . "Unterschiede") (grammar . "Grammatik")
     (rendering . "Tibetische Wiedergabe") (hint . "Hinweis") (lemma . "Lemma")
     (metre . "Metrum") (whole . "Der Satz im Ganzen")
     (ambiguities . "Mehrdeutigkeiten") (second-opinion . "Zweite Meinung")
     (further-reading . "Weiterführendes")
     (lecture-note . "Die oben zitierten Stellen; der ganze Vortrag zu diesem Satz ist ein eigenes Dokument.")
     (notes . "Notizen")
     (working-translation . "Arbeitsübersetzung") (my-notes . "Meine Notizen")
     (sigla . "Siglen") (own-siglum . "Die Übersetzung dieses Handouts.")))
  "Every fixed label of the handout, by language — the same keys in each.
A language without words of its own reads the English ones.")

(defconst bcat-handout--file-labels
  '(("Grammar" . grammar) ("Structure" . structure) ("Note" . note)
    ("Concepts" . concepts) ("Lemma" . lemma) ("Translation" . translation)
    ("Hint" . hint) ("Differences" . differences) ("Sandhi" . sandhi)
    ("Forms" . forms) ("Compounds" . compounds))
  "The labels the sentence files and commentary documents carry in
English whatever their language („*Grammar:*“ — the templates'), and the
word of the handout each stands for (`bcat-handout--localise').")

(defun bcat-handout-label (key lang)
  "The word for KEY in the language LANG (English when LANG has none)."
  (alist-get key (cdr (or (assoc lang bcat-handout--labels)
                          (assoc "en" bcat-handout--labels)))))

(defun bcat-handout--label-fields (lang)
  "The labels of LANG as fields for the templates: (l-KEY . WORD) …"
  (mapcar (lambda (cell) (cons (intern (format "l-%s" (car cell))) (bcat-handout-label (car cell) lang)))
          (cdr (assoc "en" bcat-handout--labels))))

(defun bcat-handout--localise (text lang)
  "TEXT taken from a file with its English labels (`*Grammar:*' at the
start of a line or after a ⟦N⟧ mark) in the words of LANG; TEXT itself
for English."
  (if (or (null text) (equal (bcat-handout-label 'grammar lang) "Grammar"))
      text
    (replace-regexp-in-string
     (concat "^\\(\\(?:⟦[0-9]+⟧ \\)?\\)\\*\\("
             (regexp-opt (mapcar #'car bcat-handout--file-labels))
             "\\):\\*")
     (lambda (m)
       (format "%s*%s:*" (match-string 1 m)
               (bcat-handout-label (cdr (assoc (match-string 2 m) bcat-handout--file-labels)) lang)))
     text t t)))

(defun bcat-handout-work-title (source lang)
  "The title of the work of SOURCE for the running head in LANG: its
#+CAT_TITLE_<LANG> (\"… IX (bodhi) with Bhāṣya\" beside a German #+TITLE),
else its #+TITLE up to „ — “, else its file name."
  (require 'bcat-export)
  (or (and source lang (file-readable-p source)
           (bcat-dossier--filled
            (bcat-sentence--header-value source (concat "CAT_TITLE_" (upcase lang)))))
      (and source (file-readable-p source) (bcat-export--title source))
      (and source (file-name-base source))))

;; ----------------------------------------------------------------------------
;; The translations of a sentence, apart from one another
;; ----------------------------------------------------------------------------

(defun bcat-handout--paragraphs (text)
  "The paragraphs of TEXT (parted by blank lines), trimmed, none empty."
  (cl-remove-if #'string-empty-p (mapcar #'string-trim (split-string (or text "") "\n[ \t]*\n" t))))

(defconst bcat-handout--own-labels '("Translation" "Übersetzung")
  "The labels of the tool's own translation among the translations.")

(defun bcat-handout--without-own (paragraphs)
  "PARAGRAPHS (of the translations under „Translations compared“) without
the tool's own translation: its labelled paragraph and what follows it
up to the next labelled one — footnote definitions stay."
  (let ((skip nil) (out '()))
    (dolist (p paragraphs)
      (cond ((string-match "\\`\\*\\([^*\n]+?\\):\\*" p)
             (setq skip (member (match-string 1 p) bcat-handout--own-labels))
             (unless skip (push p out)))
            ((string-prefix-p "[fn:" p) (push p out))
            ((not skip) (push p out))))
    (nreverse out)))

(defun bcat-handout--sections (text)
  "TEXT that starts with headings of level 3 as ((TITLE . BODY) …)."
  (let ((out '()) (start 0))
    (while (string-match "^\\*\\*\\* \\([^\n]*\\)\n?" text start)
      (let* ((title (string-trim (match-string 1 text)))
             (beg (match-end 0))
             (end (or (string-match "^\\*\\*\\* " text beg) (length text))))
        (push (cons title (string-trim (substring text beg end))) out)
        (setq start end)))
    (nreverse out)))

(declare-function bcat-second-opinion-brief "bcat-second-opinion" (body code))

(defun bcat-handout--points-title-p (title)
  "Non-nil when TITLE heads the points for the discussion."
  (member title '("Discussion points" "Diskussionspunkte")))

(defun bcat-handout--philology-label (title lang)
  "The handout's word in LANG for TITLE when it heads what is philology,
not a comparison of the translations — the ambiguities of the text, the
second opinion on them —, else nil.  „Second opinion“, neutral: what the
file's heading adds in parentheses (the model, that it answered blind)
is the file's (Carsten 3.12.)."
  (cond ((string-match-p "\\`\\(?:Ambiguities\\|Mehrdeutigkeiten\\)" title)
         (bcat-handout-label 'ambiguities lang))
        ((string-match-p "\\`\\(?:Second opinion\\|Zweite Meinung\\)" title)
         (bcat-handout-label 'second-opinion lang))))

(defun bcat-handout--labelled (paragraphs)
  "PARAGRAPHS as ((NAME . TEXT) …): a paragraph „*NAME:* …“ opens a
reference, the paragraphs up to the next one are its further ones."
  (let ((out '()))
    (dolist (p paragraphs)
      (if (string-match "\\`\\*\\([^*\n]+?\\):\\*[ \t\n]*" p)
          (push (cons (match-string 1 p) (substring p (match-end 0))) out)
        (when out (setcdr (car out) (concat (cdar out) "\n\n" p)))))
    (nreverse out)))

(defun bcat-handout-comparison (comparison lang)
  "The text under „Translations compared“ of a sentence file, COMPARISON,
in the parts the handout reads apart: (:references TEXT :stored REFS
:machine TEXT :names NAMES :compared TEXT :philology TEXT), each nil
when there is none.
:references — the reference translations as the file has them, without
the tool's own (it stands at its language), a machine's last
\(DharmaMitra: „nur der Vollständigkeit halber“); :stored the same as
\((NAME . TEXT) …) without the machine's, :machine the machine's alone
— a verse number it translated along („64“ as a paragraph, IX.64) is
not part of it.
:names — the names of the references in the order of the file, a
machine's last: what the sigla of its points were made from
\(`bcat-handout--print-sigla').
:compared — the points for the discussion, their headings two levels
down (under „**** Translations compared“ of a unit), without the
heading „Discussion points“; a part in the form of before 18.11.
under its title.
:philology — the ambiguities and the second opinion on them, each under
its title in bold, in the words of LANG; the second opinion in a line
where it agrees with the analysis (`bcat-second-opinion-brief')."
  (require 'bcat-relayout)
  (require 'bcat-second-opinion)
  (when (bcat-dossier--filled comparison)
    (pcase-let ((`(,top ,middle ,machines) (bcat-relayout--comparison-parts comparison)))
      (let* ((stored (bcat-handout--without-own (bcat-handout--paragraphs top)))
             (machine (cl-remove-if
                       (lambda (p) (string-match-p "\\`[0-9]+[.)]?\\'" p))
                       (bcat-handout--paragraphs
                        (replace-regexp-in-string "^\\*\\*\\* [^\n]*\n?" "" machines))))
             (references (append stored machine))
             (compared '()) (philology '()))
        (dolist (section (bcat-handout--sections middle))
          (let ((title (car section)) (body (cdr section)))
            (cond
             ((string-empty-p body))
             ((bcat-handout--philology-label title lang)
              (let* ((label (bcat-handout--philology-label title lang))
                     ;; 6.12.: where the second opinion agrees, a line says so
                     (text (if (equal label (bcat-handout-label 'second-opinion lang))
                               (bcat-second-opinion-brief body lang)
                             body)))
                (push (format "*%s:*%s%s" label
                              ;; every place agreeing: the words beside the title
                              (if (and (string-prefix-p "- " body) (not (string-prefix-p "- " text))) " " "\n")
                              text)
                      philology)))
             ((bcat-handout--points-title-p title)
              (push (replace-regexp-in-string "^\\*\\*\\*\\* " "***** " body t t) compared))
             (t
              (push (concat "***** " title "\n"
                            (replace-regexp-in-string "^\\*\\*\\*\\*+ \\([^\n]*\\)$" "*\\1*" body t))
                    compared)))))
        (list :references (and references (string-join references "\n\n"))
              :stored (bcat-handout--labelled stored)
              :machine (and machine (string-join machine "\n\n"))
              :names (mapcar #'car (append (bcat-handout--labelled stored)
                                           (bcat-handout--labelled machine)))
              :compared (and compared (string-join (nreverse compared) "\n\n"))
              :philology (and philology (string-join (nreverse philology) "\n\n")))))))

(defun bcat-handout-reference-parts (body)
  "(VERSE . BHASYA) of BODY, a block of a reference file: its paragraphs
by the marks at their start (`bcat-sentence--reference-mark') — „Verse:“
opens the verse part, „Bhāṣya:“ the bhāṣya part, the paragraphs after a
mark belong to its part; what stands before the first mark, and a block
without marks, is the verse.  A block with two bhāṣya parts (the uddeśa
before the verse, the commentary after it): joined in their order.  The
marks themselves are not part of the text; a part without text is nil."
  (let ((case-fold-search nil) (part 'verse) (verse '()) (bhasya '()))
    (dolist (p (bcat-handout--paragraphs body))
      (when (string-match bcat-sentence--reference-mark p)
        (setq part (if (equal (match-string 1 p) "Verse") 'verse 'bhasya)
              p (substring p (match-end 0))))
      (unless (string-empty-p p)
        (if (eq part 'verse) (push p verse) (push p bhasya))))
    (cons (and verse (string-join (nreverse verse) "\n\n"))
          (and bhasya (string-join (nreverse bhasya) "\n\n")))))

(defun bcat-handout--unmarked (body)
  "BODY, a block of a reference file, whole: every paragraph in its
order, without the marks of `bcat-handout-reference-parts'."
  (let ((case-fold-search nil))
    (string-join
     (cl-remove-if #'string-empty-p
                   (mapcar (lambda (p) (replace-regexp-in-string bcat-sentence--reference-mark "" p t t))
                           (bcat-handout--paragraphs body)))
     "\n\n")))

(defconst bcat-handout--sigla-list "^- \\([^\n]+?\\) ::"
  "A list of sigla in the points for the discussion: the term of a
reading, „- L, Lé :: …“.")

(defun bcat-handout--list-name (item names)
  "The one of NAMES — the names of the references of a sentence — that
ITEM of a list of sigla names: itself, or the reference meant by a name
without its qualifier (`bcat-analysis-reference-meant').  nil for a
siglum."
  (if (member item names) item (bcat-analysis-reference-meant item names)))

(defun bcat-handout--list-items (list)
  "The items of LIST, a list of sigla, „C, D, Dharmachakra 2014 (verse)“."
  (split-string list "[ \t]*,[ \t]*" t "[ \t]+"))

(defun bcat-handout--sigla-known-p (text known &optional names)
  "Non-nil when every siglum in the lists of sigla of TEXT — the terms
of its readings, „- L, Lé :: …“ — is one of KNOWN.  A name of NAMES in
such a list is known too (5.12., MSA IX.64: „C, D, P, Dharmachakra 2014
\(verse), Padmakara 2018 (verse) ::“ — the answer named two of its sigla
once more)."
  (let ((case-fold-search nil) (start 0) (ok t))
    (while (and ok (string-match bcat-handout--sigla-list text start))
      (setq start (match-end 0))
      (dolist (item (bcat-handout--list-items (match-string 1 text)))
        (unless (or (bcat-handout--list-name item names)
                    (cl-every (lambda (siglum) (member siglum known))
                              (split-string item "[ \t]+" t)))
          (setq ok nil))))
    ok))

(defun bcat-handout--list-sigla (text sigla names)
  "TEXT with every list of sigla (`bcat-handout--sigla-list') in sigla
alone: a name of NAMES in it is its siglum of SIGLA ((NAME . SIGLUM)
…), and a siglum stands once — „C, D, P, Dharmachakra 2014 (verse),
Padmakara 2018 (verse)“ is „C, D, P“.  Only the lists: a name in
running text stays.  TEXT itself when no list names a reference."
  (let ((case-fold-search nil) (start 0) (out '()) (changed nil))
    (while (string-match bcat-handout--sigla-list text start)
      (let* ((beg (match-beginning 1)) (end (match-end 1))
             (items (bcat-handout--list-items (match-string 1 text)))
             (new (delete-dups
                   (mapcar (lambda (item)
                             (let ((name (bcat-handout--list-name item names)))
                               (or (and name (cdr (assoc name sigla))) item)))
                           items))))
        (push (substring text start beg) out)
        (if (equal new items)
            (push (substring text beg end) out)
          (setq changed t)
          (push (string-join new ", ") out))
        (setq start end)))
    (if (not changed)
        text
      (push (substring text start) out)
      (apply #'concat (nreverse out)))))

(defun bcat-handout--print-sigla (text names renamed source &optional points)
  "TEXT — the points for the discussion of a sentence file — under the
sigla of its document (3.12., MSA IX.64: „L, Lé :: L: … / Lé: …“ under
a heading with L = Lévi 1907, the edition).  The sigla in TEXT are the
fetch's, made from the names of its references (`bcat-analysis-sigla'):
NAMES, as the sentence file has them, in its order.  The document of
SOURCE may have sigla of its own (`bcat-sentence-sigla': Lé = Lévi
1911, L taken) — then every siglum is exchanged for the one its
reference has there, under its name of now (RENAMED ((OLD . NEW) …));
a list of sigla that names a reference has its siglum
\(`bcat-handout--list-sigla').
Only for print: the file keeps the fetch's, and a fetch asks as before.
TEXT itself when the document has none — and when a list of sigla in
TEXT has one that NAMES does not give: the references are not those of
the fetch, and nothing is guessed.
With POINTS, TEXT is a line that names the readings of those points —
„Discuss:“ at a segment, the decisions of the sentence (5.12., MSA
IX.64–65: they stood under the fetch's sigla beside points under the
document's): the lists of POINTS say whether the sigla are the
fetch's."
  (let ((own (and text names (bcat-sentence-sigla source))))
    (if (not own)
        text
      (let* ((old (bcat-analysis-sigla names))
             (new (bcat-analysis-sigla
                   (mapcar (lambda (name) (or (cdr (assoc name renamed)) name)) names)
                   (plist-get own :declared) (plist-get own :reserved))))
        (if (bcat-handout--sigla-known-p (or points text) (cons "C" (mapcar #'cdr old)) names)
            (bcat-analysis-replace-sigla
             (bcat-handout--list-sigla text old names)
             (cl-mapcar (lambda (o n) (cons (cdr o) (cdr n))) old new))
          text)))))

(defun bcat-handout--references (current parts)
  "The reference translations of a sentence as the handout shows them:
\(:verse TEXT :bhasya TEXT :whole TEXT :renamed ((OLD . NEW) …)).
CURRENT ((NAME . BODY) …) is what the reference files have now
\(`bcat-sentence--references' — read when the handout is set, 3.12.: the
copy a fetch left in the sentence file kept „S. 87“ and the like), PARTS
the sentence file's own (`bcat-handout-comparison').
:verse — per block its verse part, then the references added by hand to
the sentence file, a machine's last; :bhasya — per block its bhāṣya
part (`bcat-handout-reference-parts'); :whole — the blocks unparted,
for a handout without a unit Bhāṣya; :renamed — the names the sentence
file still has for a block renamed since
\(`bcat-sentence--renamed-references').  Without reference files: what
the sentence file has, as :verse and :whole."
  (if (null current)
      (list :verse (plist-get parts :references) :whole (plist-get parts :references))
    (let* ((stored (plist-get parts :stored))
           (entry (lambda (name text) (and text (format "*%s:* %s" name text))))
           (tail (append (mapcar (lambda (e) (funcall entry (car e) (cdr e)))
                                 (bcat-sentence--extra-references current stored))
                         (and (plist-get parts :machine) (list (plist-get parts :machine)))))
           (join (lambda (entries)
                   (let ((entries (delq nil entries)))
                     (and entries (bcat-analysis-footnotes-last (string-join entries "\n\n"))))))
           (split (mapcar (lambda (c) (cons (car c) (bcat-handout-reference-parts (cdr c)))) current)))
      (list :verse (funcall join (append (mapcar (lambda (c) (funcall entry (car c) (cadr c))) split) tail))
            :bhasya (funcall join (mapcar (lambda (c) (funcall entry (car c) (cddr c))) split))
            :whole (funcall join (append (mapcar (lambda (c)
                                                   (funcall entry (car c)
                                                            (bcat-dossier--filled (bcat-handout--unmarked (cdr c)))))
                                                 current)
                                         tail))
            :renamed (bcat-sentence--renamed-references current stored)))))

(defun bcat-handout-snippets (translations &optional renamed)
  "The reference snippets of a segment for the place right at the
segment: TRANSLATIONS — its lines under „Translations per segment“,
„⟦N⟧ *Translation:* … \\\\“ and one line per reference — without the
tool's own translation (the → line above says it) and without the mark.
RENAMED ((OLD . NEW) …): a reference under its name of now
\(`bcat-sentence--renamed-references').  nil when no reference has a
snippet."
  (when (bcat-dossier--filled translations)
    (let ((lines (delq nil
                       (mapcar
                        (lambda (l)
                          (let ((l (replace-regexp-in-string "\\`⟦[0-9]+⟧ " "" (string-trim l))))
                            (cond ((string-empty-p l) nil)
                                  ((not (string-match "\\`\\*\\([^*\n]+?\\):\\*" l)) l)
                                  ((member (match-string 1 l) bcat-handout--own-labels) nil)
                                  ((assoc (match-string 1 l) renamed)
                                   (concat "*" (cdr (assoc (match-string 1 l) renamed)) ":*"
                                           (substring l (match-end 0))))
                                  (t l))))
                        (split-string translations "[ \t]*\\\\\\\\[ \t]*\n")))))
      (and lines (string-join lines " \\\\\n")))))

(defun bcat-handout--proposal (proposal)
  "PROPOSAL — the proposed translation(s) of a sentence file, each under
„*Proposed translation:*“ or „*Proposed translation — VARIANT:*“ — for
the place under the heading that says what it is: a lone label goes, a
variant keeps its name."
  (when (bcat-dossier--filled proposal)
    (string-trim
     (replace-regexp-in-string
      "^\\*\\(?:Proposed translation\\|Übersetzungsvorschlag\\)\\(?: — \\([^*\n]+?\\)\\)?:\\*[ \t]*\n"
      (lambda (m) (if (match-string 1 m) (format "*%s:*\n" (match-string 1 m)) ""))
      proposal t t))))

(defun bcat-handout-later-commentary (source sent-num)
  "The later Tibetan commentaries on the verse SENT-NUM of SOURCE, or
nil: the blocks of its Section in the file SOURCE names with
#+TIBETAN_SECTION_COMMENTARY_REFS: (MSA IX: Shenga, Mipham in two
translations) — whole, each under its name, in the order of the file.
A commentary on the verse, not a translation of it: not aligned by
segment, not among the translations compared; only for a sentence with
:VERSE:, never for a bhāṣya sentence."
  (require 'tibetan-cascade)
  (let* ((rel (and source (file-readable-p source)
                   (bcat-dossier--filled
                    (bcat-sentence--header-value source "TIBETAN_SECTION_COMMENTARY_REFS"))))
         (file (and rel (expand-file-name rel (file-name-directory source))))
         (verse (and file (file-readable-p file)
                     (plist-get (bcat-sentence--sentence sent-num source) :verse)))
         (secnum (and verse (ignore-errors (tibetan-cascade--sentence-lopez-section source sent-num))))
         (bodies (and secnum (tibetan-cascade--section-ref-bodies file secnum))))
    (and bodies
         (mapconcat (lambda (nb) (format "*%s:* %s" (car nb) (string-trim (cdr nb)))) bodies "\n\n"))))

;; ----------------------------------------------------------------------------
;; The key concepts of a passage
;; ----------------------------------------------------------------------------

(defun bcat-handout-concept-entry (terms paren rest &optional group)
  "The entry of a concept with TERMS at its head — each with its markup
\(and its link) —, PAREN in parentheses after them (or nil) and the note
REST: (:term TERM :more TERMS :paren PAREN :rest REST :keys NAMES), TERM
the first, TERMS the further ones, latest first.  Its names: each term
and its equivalents in PAREN (`bcat-zettel-concept-equivalents') — with
GROUP the group alone, in whatever order: a concept of its own."
  (list :term (car terms) :more (reverse (cdr terms)) :paren paren :rest rest
        :keys (let ((names (mapcar #'bcat-zettel-concept-plain terms)))
                (if group
                    (list (string-join (sort names #'string<) " · "))
                  (append names (bcat-zettel-concept-equivalents paren))))))

(defun bcat-handout--concept-entries (text)
  "TEXT, the concepts noted at one segment, as its entries — a paragraph
may have several („/rdo rje gdan/ (vajrāsana): … /bdud/ (Māra): …“) —,
each (:term TERM :more TERMS :paren PAREN :rest REST :keys NAMES): an
entry begins where `bcat-zettel-concept-starts' says a concept begins —
the term in bold or italics, at the start, at the start of a line or
after the end of a sentence; a word in bold inside a note opens none
\(5.12.2026: one definition with the linking to the zettels, which goes
by the same heads).  A head of several terms (6.12.2026): TERM the
first, TERMS the further ones, latest first; names of one concept
\(„/gnas/ or /rten/“) are each a name of the entry, a group („/rten/ and
/gnas/“) is one name, the group.  What names no term is an entry of its
own (:text; its key the text)."
  (let* ((text (string-trim (or text "")))
         (starts (bcat-zettel-concept-starts text)))
    (let ((out '())
          (lead (string-trim (substring text 0 (if starts (car (car starts)) (length text))))))
      (unless (string-empty-p lead)
        (push (list :text lead :keys (list (bcat-zettel-concept-plain lead))) out))
      (cl-loop for (start . rest) on starts
               do (pcase-let ((`(,_beg ,head-end ,term ,paren ,more ,group) start))
                    (push (bcat-handout-concept-entry
                           (cons term more) paren
                           (string-trim (substring text head-end (if rest (car (car rest)) (length text))))
                           group)
                          out)))
      (nreverse out))))

(defun bcat-handout--concept-text (entry)
  "ENTRY (`bcat-handout--concept-entries') as it is printed: its term —
with the terms of the entries merged into it (:more), „*nirmāṇakāya* ·
*sprul pa'i sku*“ —, what stood in parentheses, its note."
  (or (plist-get entry :text)
      (concat (string-join (cons (plist-get entry :term) (reverse (plist-get entry :more))) " · ")
              (let ((paren (plist-get entry :paren))) (if paren (format " (%s)" paren) ""))
              ":"
              (let ((rest (plist-get entry :rest))) (if (string-empty-p rest) "" (concat " " rest))))))

(defun bcat-handout-key-concept-entries (texts)
  "The „Key concepts“ of a passage (Carsten 4.12., after reading
msa-IX.64.pdf: in Part 2 the concepts stood at every segment, the same
one again and again; since noon of that day one list for the passage, at
the end of its condensed): TEXTS, the concepts noted at its segments in
the order of the text, as the entries of one list
\(`bcat-handout--concept-entries') — each concept once.  The same
concept at several segments or in both languages — two entries that
share a name, the term or its equivalent in parentheses
\(`bcat-zettel-concept-equivalents') — is one entry: the note of the
first, under the terms of both (:more).  nil when there is none."
  (bcat-handout-merged-concepts
   (cl-loop for text in texts append (bcat-handout--concept-entries text))))

(defun bcat-handout-merged-concepts (entries)
  "ENTRIES (`bcat-handout--concept-entries', in the order of the text)
with each concept once: entries that share a name are one — the note of
the first, under the terms of both (:more): a term of the later entry
stands beside the first one's unless the entry prints it already.
ENTRIES themselves stay as they are."
  (let ((kept '()))
    (dolist (entry entries)
      (let ((same (cl-find-if (lambda (k) (cl-intersection (plist-get k :keys) (plist-get entry :keys)
                                                           :test #'equal))
                              kept)))
        (if (not same)
            (push (copy-sequence entry) kept)
          ;; its terms beside the first one's, where the entry does not
          ;; print them — as a term, or in the parentheses it prints, its
          ;; first note's.  Not by its names: those hold the parentheses
          ;; of every note that became one with it (6.12.2026, IX.65:
          ;; /sku gsum/ seemed named and stood nowhere).
          (when (and (plist-get entry :term) (plist-get same :term))
            (dolist (term (cons (plist-get entry :term) (reverse (plist-get entry :more))))
              (unless (member (bcat-zettel-concept-plain term)
                              (append (mapcar #'bcat-zettel-concept-plain
                                              (cons (plist-get same :term) (plist-get same :more)))
                                      (bcat-zettel-concept-equivalents (plist-get same :paren))))
                (plist-put same :more (cons term (plist-get same :more))))))
          (plist-put same :keys (cl-union (plist-get same :keys) (plist-get entry :keys)
                                          :test #'equal)))))
    (nreverse kept)))

(defun bcat-handout-concepts-text (entries)
  "ENTRIES (`bcat-handout-key-concept-entries') as the list is printed: a
paragraph per concept (`bcat-handout--concept-text').  nil without any."
  (and entries (string-join (mapcar #'bcat-handout--concept-text entries) "\n\n")))

(defun bcat-handout-key-concepts (texts)
  "The key concepts TEXTS note (`bcat-handout-key-concept-entries'), as
the list is printed (`bcat-handout-concepts-text'); nil when there is
none."
  (bcat-handout-concepts-text (bcat-handout-key-concept-entries texts)))

;; ----------------------------------------------------------------------------
;; A unit of a sentence file
;; ----------------------------------------------------------------------------

(defun bcat-handout--file-context (file lang)
  "(:template T :source S :context C) of the sentence FILE as the handout
reads it — the fields C-c u L reads back, the view's
\(`bcat-export--view-context'), the padapāṭha checked in LANG —, or nil
when FILE is no sentence file of a template."
  (require 'bcat-relayout)
  (require 'bcat-export)
  (when (and file (file-exists-p file) (bcat-sentence-file-p file)
             (not (equal (bcat-sentence-file-p file) "commentary")))
    (let ((read (bcat-relayout-file-context file)))
      (unless (plist-get read :error)
        (let ((template (plist-get read :template)))
          (list :template template :source (plist-get read :source)
                :context (bcat-export--view-context
                          (bcat-analysis-with-padapatha-checks (plist-get read :context) lang lang)
                          template)))))))

(defun bcat-handout--sigla-printer (parts renamed source)
  "A function of a text that names the readings of a sentence's points
for the discussion — „Discuss:“ at a segment, the decisions, a question
of „Worum es geht“ —, giving it under the sigla of its document
\(`bcat-handout--print-sigla'): PARTS the comparison of the sentence
file (`bcat-handout-comparison'), whose lists say whether the sigla are
the fetch's; RENAMED and SOURCE as there."
  (lambda (text)
    (bcat-handout--print-sigla text (plist-get parts :names) renamed source
                               (plist-get parts :compared))))

(defun bcat-handout-file-sigla (file &optional lang)
  "A function of a text for the sentence FILE: the text — prose that
names the translations by the sigla of FILE's fetch — under the sigla of
its document, as the handout prints the points of FILE
\(`bcat-handout--sigla-printer').  5.12., review of MSA IX.64–65: the
questions of „Worum es geht“ stood in the condensed as „die
Übersetzungen T, D, P folgen der Konjektur, L und Lé der überlieferten
Lesart“ beside a handout under Th, Dh, Pa, Lé, Lé-e.  The text itself
where FILE is no sentence file of a template (a commentary document
compares no translations) — and wherever the handout leaves the sigla
\(no sigla of the document, lists that are not the fetch's)."
  (let* ((lang (or lang "en"))
         (read (bcat-handout--file-context file lang)))
    (if (not read)
        #'identity
      (let* ((source (plist-get read :source))
             (parts (bcat-handout-comparison (alist-get 'comparison (plist-get read :context)) lang))
             (refs (bcat-handout--references
                    (bcat-sentence--references (tibetan-sentence--sent-id-from-filename file) source)
                    parts)))
        (bcat-handout--sigla-printer parts (plist-get refs :renamed) source)))))

(defun bcat-handout--sanskrit-p (template)
  "Non-nil when a sentence file of TEMPLATE is led by its Sanskrit."
  (member template '("sanskrit" "bilingual")))

(defun bcat-handout--pairs (items first second)
  "((FIRST . SECOND) …) of the fields of ITEMS."
  (mapcar (lambda (s) (cons (alist-get first s) (alist-get second s))) items))

(defun bcat-handout--tibetan-verse-p (lines)
  "Non-nil when the Uchen LINES are a verse: two or more pādas — what
stands between shads — of one length, five syllables or more."
  (let* ((padas (cl-remove-if-not
                 (lambda (p) (string-match-p "[\u0F40-\u0F6C]" p))
                 (split-string (string-join (delq nil lines) " ") "[།༎༏༐༑༔]+" t)))
         (counts (mapcar (lambda (p) (length (split-string p "[་༌ \t\n]+" t))) padas)))
    (and (cdr counts)
         (>= (car counts) 5)
         (cl-every (lambda (c) (= c (car counts))) counts))))

(defun bcat-handout--verse-p (marker sanskrit tibetan)
  "Non-nil when a text is a verse (Carsten 3.12., Runde 5: „Verse in
Zeilen, Prosa am Stück, für alle Vorlagen“): its source says so (MARKER,
the :VERSE: of its sentence), else its lines do — the IAST lines
SANSKRIT as the recitation knows a verse (`tibetan-metre-recitation': a
metre, or closed by a double daṇḍa and no line longer than a
half-verse); without Sanskrit the Uchen lines TIBETAN
\(`bcat-handout--tibetan-verse-p')."
  (require 'tibetan-sanskrit-metre)
  (let ((sanskrit (delq nil (mapcar #'bcat-dossier--filled sanskrit))))
    (cond (marker t)
          (sanskrit (and (tibetan-metre-recitation sanskrit t) t))
          (t (bcat-handout--tibetan-verse-p tibetan)))))

(defun bcat-handout--prose (pairs script roman)
  "PAIRS ((LINE . TRANSCRIPTION) …), the lines of a prose text, as
running text: ((SCRIPT . the lines one after the other) (ROMAN . their
transcriptions)) — a part without text nil."
  (let ((run (lambda (part)
               (let ((pieces (delq nil (mapcar (lambda (p)
                                                 (let ((text (bcat-dossier--filled (funcall part p))))
                                                   (and text (string-trim text))))
                                               pairs))))
                 (and pieces (string-join pieces " "))))))
    (list (cons script (funcall run #'car)) (cons roman (funcall run #'cdr)))))

(defun bcat-handout--text-fields (pairs verse lines script roman &optional block)
  "The text of one language of a unit for Part 1, PAIRS ((LINE .
TRANSCRIPTION) …): a VERSE in its lines, script over transcription —
\((LINES . BLOCK, when given, else the block of PAIRS)) —, prose as a
whole (SCRIPT and ROMAN, `bcat-handout--prose')."
  (if verse
      (list (cons lines (or (bcat-dossier--filled block) (bcat-dossier--block pairs))))
    (bcat-handout--prose pairs script roman)))

(defun bcat-handout--sides (context template partner)
  "The two languages of a sentence file's CONTEXT (its TEMPLATE; PARTNER
the context of the other file of a pair, or nil): (:sanskrit PAIRS
:recitation BLOCK :sanskrit-translation TEXT :sanskrit-segments ITEMS
:tibetan PAIRS :tibetan-translation TEXT :tibetan-segments ITEMS) —
PAIRS the lines in script with their transliteration ((LINE .
TRANSCRIPTION) …), nil without that language; BLOCK the lines of the
Sanskrit as its file reads them first, with the pauses of a verse.  The
segments of the other language from PARTNER, its own file, when there
is one: there they have their full analysis."
  (let ((get (lambda (key) (alist-get key context))))
    (if (bcat-handout--sanskrit-p template)
        (list :sanskrit (bcat-handout--pairs (funcall get 'segments) 'devanagari 'samhita)
              :recitation (funcall get 'recitation)
              :sanskrit-translation (funcall get 'translation)
              :sanskrit-segments (funcall get 'segments)
              :tibetan (bcat-dossier--tibetan-pairs (funcall get 'tibetan-lines) 'line)
              :tibetan-translation (funcall get 'tibetan-translation)
              :tibetan-segments (or (alist-get 'segments partner) (funcall get 'tibetan-segments)))
      (list :tibetan (bcat-dossier--tibetan-pairs (funcall get 'segments) 'uchen)
            :tibetan-translation (funcall get 'translation)
            :tibetan-segments (funcall get 'segments)
            :sanskrit (bcat-handout--pairs (funcall get 'sanskrit) 'devanagari 'samhita)
            :sanskrit-translation (funcall get 'sanskrit-translation)
            :sanskrit-segments (or (alist-get 'segments partner) (funcall get 'sanskrit-segments))))))

(defconst bcat-handout--segment-fields
  '(gloss-table segment-translation snippets formation-tables sandhi forms compounds
                structure note differences discuss)
  "The fields of a segment that are something to read in Part 2: a
segment with none of them is not there.  Its concepts are not among
them — they stand in the condensed, once for the passage
\(`bcat-handout-key-concepts', 4.12.).")

(defun bcat-handout--prefix-points (text prefix)
  "TEXT with its points for the discussion — the targets <<point-N>> and
the jumps to them — named PREFIXpoint-N: two files of one handout each
count their points from 1."
  (if (or (null text) (string-empty-p prefix))
      text
    (replace-regexp-in-string "\\(<<\\|\\[\\[\\)point-\\([0-9]+\\)" (concat "\\1" prefix "point-\\2") text t)))

(defun bcat-handout--segments (items kind prefix &optional renamed sigla)
  "ITEMS, the segments of one language of a sentence file, as the
template handout-segment sets them: each with its jump `target'
\(KIND-N: skt-305, tib-495), the `original' line of a Sanskrit segment
\(the padapāṭha, else the transmitted line), the finding of the
padapāṭha check as `check', its reference `snippets'
\(`bcat-handout-snippets', RENAMED the names of its file to put right),
the jump of its „Discuss:“ line to the point of its file (PREFIX,
`bcat-handout--prefix-points') — the line under the sigla of that point
\(SIGLA, a function of the line: `bcat-handout--print-sigla' for its
file).  Only the segments with something to read."
  (delq nil
        (mapcar
         (lambda (s)
           (let* ((discuss (alist-get 'discuss s))
                  (item (append
                         `((target . ,(format "%s-%s" kind (alist-get 'num s)))
                           (snippets . ,(bcat-handout-snippets (alist-get 'translations s) renamed))
                           (check . ,(alist-get 'padapatha-check s))
                           (discuss . ,(bcat-handout--prefix-points
                                        (if (and sigla discuss) (funcall sigla discuss) discuss)
                                        prefix))
                           (original . ,(and (equal kind "skt")
                                             (or (bcat-dossier--filled (alist-get 'padapatha s))
                                                 (bcat-dossier--filled (alist-get 'samhita s))))))
                         s)))
             (and (cl-some (lambda (f) (bcat-dossier--filled (alist-get f item)))
                           bcat-handout--segment-fields)
                  item)))
         items)))

;; Notes of a segment that concern a place, not the segment alone
;; (Carsten 3.12., Runde 7).
(defconst bcat-handout--place-fields '(differences commentary)
  "The notes of a segment that concern a place of the text, not the
segment alone: how the Tibetan differs from the Sanskrit, where the
commentary takes the words up.  The sentence files carry them at every
segment of the place, in both languages; the handout says them once
\(`bcat-handout--once-per-place').")

(defun bcat-handout--note-key (text)
  "TEXT, a note at a segment, as two notes are compared: its links as
their labels (the same sentence of a commentary is another path from
another folder), its whitespace as one blank; nil for an empty note."
  (let ((text (bcat-dossier--filled text)))
    (and text
         (string-join
          (split-string (replace-regexp-in-string "\\[\\[[^]\n]*\\]\\[\\([^]\n]*\\)\\]\\]" "\\1" text t))
          " "))))

(defun bcat-handout--once (items field &optional elsewhere)
  "ITEMS, the segments of one language, with the note FIELD once per
text: at the last of the segments that carry the same one, and at none
whose note a segment of ELSEWHERE — the other language — carries.  A
segment that loses its note has FIELD as nil; nothing else changes."
  (let ((taken (delq nil (mapcar (lambda (i) (bcat-handout--note-key (alist-get field i))) elsewhere)))
        (out '()))
    ;; from the end: the first one met is the last of its text
    (dolist (item (reverse items))
      (let ((key (bcat-handout--note-key (alist-get field item))))
        (push (cond ((null key) item)
                    ((member key taken) (cons (cons field nil) item))
                    (t (push key taken) item))
              out)))
    out))

(defun bcat-handout--once-per-place (sanskrit tibetan)
  "(SANSKRIT . TIBETAN), the segments of the two languages of a unit,
with the notes of `bcat-handout--place-fields' once per place (Carsten
3.12., Runde 7: „Differences“ stood at the Sanskrit segment and word for
word again at its Tibetan one, the reference into Sthiramati at all six
segments of the verse): at the Tibetan segment — the differences compare
the translation with the original, the commentary is Tibetan —, of
several Tibetan segments with the same note at the last; at a Sanskrit
segment only what no Tibetan one says (a difference where the Tibetan
has nothing; the notes of a file of one language)."
  (dolist (field bcat-handout--place-fields)
    (setq tibetan (bcat-handout--once tibetan field)
          sanskrit (bcat-handout--once sanskrit field tibetan)))
  (cons sanskrit tibetan))

(defconst bcat-handout--whole-fields '(scansion grammar rendering proposal compared philology)
  "What Part 2 says of the sentence of one language as a whole, in the
order of the template handout-analysis.")

(defun bcat-handout--language-part (segments fields)
  "One language of a unit in Part 2: its SEGMENTS
\(`bcat-handout--segments') and, of FIELDS ((FIELD . TEXT) …), what
concerns its sentence as a whole — an alist for the template
handout-analysis with every field of `bcat-handout--whole-fields' (an
empty one as nil) and `whole-p'; nil when the language has neither."
  (let ((whole (mapcar (lambda (f) (cons f (bcat-dossier--filled (alist-get f fields))))
                       bcat-handout--whole-fields)))
    (when (or segments (cl-some #'cdr whole))
      `((segments . ,segments)
        (whole-p . ,(and (cl-some #'cdr whole) t))
        ,@whole))))

(defun bcat-handout--languages (lang sanskrit tibetan)
  "The languages of a unit in Part 2, Sanskrit first, as the template
handout-analysis sets them: SANSKRIT and TIBETAN
\(`bcat-handout--language-part', nil for a language the unit does not
have), each under its name in LANG as `language' — where the unit has
both (Carsten 3.12., Runde 7: without the headings the verse seemed to
end with the Sanskrit); one language alone stands without a heading."
  (let ((both (and sanskrit tibetan t)))
    (delq nil
          (list (and sanskrit
                     (cons (cons 'language (and both (bcat-handout-label 'sanskrit lang))) sanskrit))
                (and tibetan
                     (cons (cons 'language (and both (bcat-handout-label 'tibetan lang))) tibetan))))))

(defun bcat-handout--heading (no title sigla)
  "„NO TITLE (SIGLA joined by ·)“."
  (let ((sigla (delq nil sigla)))
    (format "%d %s%s" no title (if sigla (format " (%s)" (string-join sigla " · ")) ""))))

(defun bcat-handout--with-second (translation context)
  "TRANSLATION with the translation into a second language CONTEXT may
have (*Deutsch:* …) as a paragraph after it."
  (let ((second (bcat-dossier--filled (alist-get 'second-translation context))))
    (if (and second (bcat-dossier--filled translation))
        (format "%s\n\n*%s:* %s" translation (alist-get 'second-label context) second)
      translation)))

(defun bcat-handout--differ (key ctx pctx)
  "The hint of Part 1 where Sanskrit and Tibetan differ in content
\(Carsten 4.12., after reading msa-IX.64.pdf: „mahāmāya“ against „thabs
chen“ — the reader is told at the text, after the translation of the
Tibetan, not only in the analysis): what the Tibetan answer of the fetch
says under KEY (`substantive-difference' of the sentence,
`bhasya-difference' of the bhāṣya below a verse) in the fields of the
file, CTX, or of the other file of its pair, PCTX — both carry it.  nil
where the fetch names none, or the files are of before: no hint."
  (or (bcat-dossier--filled (alist-get key pctx))
      (bcat-dossier--filled (alist-get key ctx))))

(defun bcat-handout--sentence-unit (file lang no title prefix)
  "The unit NO of the sentence FILE — the Sanskrit file of a pair, or a
file of one language — in LANG, under TITLE; PREFIX before the names of
its points for the discussion.  An alist for the template handout:
heading, id (uNO), title (TITLE, for the bar), the blocks of Part 1
\(its text — a verse in its lines, sanskrit and tibetan; prose as a
whole, running-devanagari, running-iast, running-uchen, running-wylie:
`bcat-handout--verse-p' —, sanskrit-translation, tibetan-translation,
differ — where the two differ in content, `bcat-handout--differ' —,
proposal, references, compared — under the sigla of its document,
`bcat-handout--print-sigla' —,
later-commentary) and
`analysis', the text of Part 2 (template
handout-analysis); `files', what its analysis is read from ((FILE .
KIND) …, for the jumps); `concept-texts', the concepts noted at its
segments, Sanskrit then Tibetan, as the files have them — not in the
handout, for the list of the passage (`bcat-handout-text', :concepts).
`references' is the verse part of the
reference translations (`bcat-handout--references'); their bhāṣya part
and the blocks unparted come along as `bhasya-references' and
`references-whole', for `bcat-handout--share-references'.  nil when
FILE is no sentence file of a template."
  (let ((read (bcat-handout--file-context file lang)))
    (when read
      (let* ((template (plist-get read :template))
             (source (plist-get read :source))
             (ctx (plist-get read :context))
             (n (tibetan-sentence--sent-id-from-filename file))
             (partner-file (bcat-sentence-partner-file n source))
             (partner (bcat-handout--file-context partner-file lang))
             (pctx (plist-get partner :context))
             (lead-skt (bcat-handout--sanskrit-p template))
             (sides (bcat-handout--sides ctx template pctx))
             (verse (bcat-handout--verse-p (plist-get (bcat-sentence--sentence n source) :verse)
                                           (mapcar #'cdr (plist-get sides :sanskrit))
                                           (mapcar #'car (plist-get sides :tibetan))))
             (labels (bcat-handout--label-fields lang))
             (parts (bcat-handout-comparison (alist-get 'comparison ctx) lang))
             (pparts (bcat-handout-comparison (alist-get 'comparison pctx) lang))
             (pprefix (concat prefix (if lead-skt "tib-" "skt-")))
             (refs (bcat-handout--references (bcat-sentence--references n source) parts))
             ;; the snippets of the other file under the names of now
             (prenamed (and partner
                            (bcat-sentence--renamed-references
                             (bcat-sentence--references
                              (tibetan-sentence--sent-id-from-filename partner-file)
                              (plist-get partner :source))
                             (plist-get pparts :stored))))
             (renamed (plist-get refs :renamed))
             ;; what names the readings of a point — „Discuss:“ at a
             ;; segment, the decisions — under the sigla of its points:
             ;; this file's, the other file's
             (sigla (bcat-handout--sigla-printer parts renamed source))
             (psigla (bcat-handout--sigla-printer pparts prenamed (plist-get partner :source)))
             (decisions (funcall sigla (bcat-dossier--filled (alist-get 'decisions ctx))))
             (compared (string-join
                        (delq nil (list decisions
                                        (bcat-handout--print-sigla (plist-get parts :compared)
                                                                   (plist-get parts :names) renamed source)))
                        "\n\n"))
             (proposal (bcat-handout--proposal (alist-get 'proposal ctx)))
             (later (bcat-handout-later-commentary source n))
             (skt-translation (plist-get sides :sanskrit-translation))
             (tib-translation (plist-get sides :tibetan-translation))
             ;; what concerns a place stands once, at its Tibetan segment
             (placed (bcat-handout--once-per-place (plist-get sides :sanskrit-segments)
                                                   (plist-get sides :tibetan-segments)))
             ;; the segments of the other language are the other file's
             ;; when there is one: their „Discuss:“ jumps to its points
             (skt-segments (if (or lead-skt (not partner))
                               (bcat-handout--segments (car placed) "skt" prefix renamed sigla)
                             (bcat-handout--segments (car placed) "skt" pprefix prenamed psigla)))
             (tib-segments (if (and lead-skt partner)
                               (bcat-handout--segments (cdr placed) "tib" pprefix prenamed psigla)
                             (bcat-handout--segments (cdr placed) "tib" prefix renamed sigla)))
             ;; what the other file of the pair says of its sentence as
             ;; a whole: its grammar, its own proposal, its points
             (other-grammar (bcat-dossier--filled (alist-get 'grammar pctx)))
             (other-proposal (bcat-dossier--filled
                              (string-join (delq nil (list (bcat-dossier--filled (alist-get 'proposal pctx))
                                                           (funcall psigla
                                                                    (bcat-dossier--filled
                                                                     (alist-get 'decisions pctx)))))
                                           "\n\n")))
             (other-compared (bcat-handout--prefix-points
                              (bcat-handout--print-sigla (plist-get pparts :compared)
                                                         (plist-get pparts :names) prenamed
                                                         (plist-get partner :source))
                              pprefix))
             (other-philology (plist-get pparts :philology))
             (rendering (or (bcat-dossier--filled (alist-get 'rendering pctx))
                            (bcat-dossier--filled (alist-get 'rendering ctx))))
             (grammar (bcat-dossier--filled (alist-get 'grammar ctx)))
             (scansion (bcat-dossier--filled (alist-get 'scansion ctx)))
             (philology (plist-get parts :philology))
             ;; the sentence as a whole, per language: of the language of
             ;; FILE what Part 1 does not say, of the other one all its
             ;; own file says; how the Tibetan renders the Sanskrit
             ;; belongs to the Tibetan
             (own `((scansion . ,scansion) (grammar . ,grammar) (philology . ,philology)))
             (other `((grammar . ,other-grammar) (proposal . ,other-proposal)
                      (compared . ,other-compared) (philology . ,other-philology)))
             (analysis
              (bcat-template-render-named
               "handout-analysis"
               (append
                labels
                `((languages
                   . ,(bcat-handout--languages
                       lang
                       (bcat-handout--language-part skt-segments (if lead-skt own other))
                       (bcat-handout--language-part
                        tib-segments (cons (cons 'rendering rendering) (if lead-skt other own)))))))
               source)))
        `((id . ,(format "u%d" no))
          (title . ,title)
          (heading . ,(bcat-handout--heading
                       no title
                       (list (bcat-dossier--siglum source)
                             (bcat-dossier--siglum (bcat-sentence-parallel-source source)))))
          ,@(bcat-handout--text-fields (plist-get sides :sanskrit) verse
                                       'sanskrit 'running-devanagari 'running-iast
                                       (plist-get sides :recitation))
          (sanskrit-translation
           . ,(if lead-skt (bcat-handout--with-second skt-translation ctx) skt-translation))
          ,@(bcat-handout--text-fields (plist-get sides :tibetan) verse
                                       'tibetan 'running-uchen 'running-wylie)
          (tibetan-translation
           . ,(if lead-skt tib-translation (bcat-handout--with-second tib-translation ctx)))
          (differ . ,(bcat-handout--differ 'substantive-difference ctx pctx))
          (proposal . ,proposal)
          (references . ,(plist-get refs :verse))
          (bhasya-references . ,(plist-get refs :bhasya))
          (references-whole . ,(plist-get refs :whole))
          (compared . ,(bcat-handout--prefix-points (bcat-dossier--filled compared) prefix))
          (later-commentary . ,later)
          ;; 4.12.: the concepts of its segments, Sanskrit then Tibetan —
          ;; as noted, for the one list of the passage
          (concept-texts . ,(delq nil (mapcar (lambda (s) (alist-get 'concepts s))
                                              (append (plist-get sides :sanskrit-segments)
                                                      (plist-get sides :tibetan-segments)))))
          (analysis . ,(bcat-dossier--filled (string-trim analysis)))
          (files . ,(delq nil (list (cons file (if lead-skt "skt" "tib"))
                                    (and partner (cons partner-file (if lead-skt "tib" "skt"))))))
          (dir . ,(file-name-directory file)))))))

;; ----------------------------------------------------------------------------
;; A unit of commentary documents
;; ----------------------------------------------------------------------------

(defun bcat-handout--doc-sections (doc)
  "The level-1 sections of the commentary document DOC as (TITLE . BODY)
…, read as `bcat-export-commentary-views' reads them (a document still
in the old order gives the same)."
  (require 'bcat-commentary)
  (cdr (bcat-commentary--l1-sections (bcat-commentary-doc-text doc))))

(defun bcat-handout--doc-concepts (doc)
  "The concepts the commentary document DOC notes at its segments, in
order, as it has them — for `bcat-handout-key-concepts'."
  (let ((body (or (cdr (assoc "Philology" (bcat-handout--doc-sections doc))) ""))
        (out '()) (start 0))
    (while (string-match bcat-zettel-document-concepts-regexp body start)
      (push (match-string 1 body) out)
      (setq start (match-end 0)))
    (nreverse out)))

(defun bcat-handout--doc-analysis (doc uid lang)
  "Part 2 of the commentary document DOC in the unit UID, in LANG: its
„* Philology“ one level down — „*** Sentence N“ as a jump target
ana-UID-N, its segments below —, the labels in the words of LANG.  The
jump back to the text is the unit's (under its heading; the bar at the
foot has it on every page): at every sentence it led to the same place,
the start of the unit — Part 1 has the commentary as a whole — and
stood twice under the first one (3.12., IX.64 p. 15).  Without the
concepts of its segments: they stand in the condensed, once for the
passage (4.12., `bcat-handout--doc-concepts').  nil without the section."
  (let ((body (bcat-dossier--filled
               (replace-regexp-in-string
                bcat-zettel-document-concepts-regexp ""
                (or (cdr (assoc "Philology" (bcat-handout--doc-sections doc))) "") t t))))
    (when body
      (bcat-handout--localise
       (replace-regexp-in-string
        "^\\*\\*\\* Sentence \\([0-9]+\\)[ \t]*\n"
        (lambda (m)
          (let ((n (match-string 1 m)))
            (format "*** %s %s\n:PROPERTIES:\n:CUSTOM_ID: ana-%s-%s\n:END:\n"
                    (bcat-handout-label 'sentence lang) n uid n)))
        (bcat-dossier--demote
         ;; the file folds its segments; the handout is read, not folded
         (replace-regexp-in-string
          "^:PROPERTIES:\n:VISIBILITY:[^\n]*\n:END:\n" ""
          (concat (string-trim body) "\n") t t))
        t t)
       lang))))

(defun bcat-handout--folio-mark (folio)
  "The mark of the place FOLIO („D137b1“, „Ms 82b4“) in running text:
small, in brackets (\\bcatfolio, head of the template handout)."
  (require 'bcat-export)
  (format "@@latex:\\bcatfolio{%s}@@" (bcat-export--latex-escape folio)))

(defun bcat-handout--paragraph-starts (items)
  "For each of the sentences ITEMS of a commentary t when a paragraph
begins with it (Carsten 3.12., Runde 5): the first one, the first of a
document, and every sentence in which the commentary takes up the verse
anew — a segment that takes it up (`lemma-p') after one that does not.
Lines of the verse quoted one after the other are one place; the words
that lead to a quotation in its sentence („to show the example:“) open
the paragraph with it."
  (let ((doc nil) (in-lemma nil) (first t) (out '()))
    (dolist (item items (nreverse out))
      (let ((starts (or first (not (equal (alist-get 'doc item) doc)))))
        (dolist (part (alist-get 'parts item))
          (let ((lemma (and (alist-get 'lemma-p part) t)))
            (when (and lemma (not in-lemma)) (setq starts t))
            (setq in-lemma lemma)))
        (setq doc (alist-get 'doc item) first nil)
        (push starts out)))))

(defun bcat-handout--run (items pieces)
  "The sentences ITEMS of a commentary as running text.  PIECES gives
for an item what it adds, in order: ((FOLIO . TEXT) …).  A piece at
another place than the one before it starts with the mark of its place
\(`bcat-handout--folio-mark'; none without FOLIO) — so the place in the
block print can be found from the line; the places run on over the
paragraphs.  A paragraph begins where `bcat-handout--paragraph-starts'
says — the same in every block of the commentary, whatever PIECES
gives, so that a place is found across them.  nil when there is no
text."
  (let ((last nil) (words '()) (paragraphs '()))
    (cl-loop for item in items
             for starts in (bcat-handout--paragraph-starts items)
             do (when (and starts words)
                  (push (string-join (nreverse words) " ") paragraphs)
                  (setq words '()))
             (pcase-dolist (`(,folio . ,text) (funcall pieces item))
               (when (bcat-dossier--filled text)
                 (when (and folio (not (equal folio last)))
                   (push (bcat-handout--folio-mark folio) words)
                   (setq last folio))
                 (push (string-trim text) words))))
    (when words (push (string-join (nreverse words) " ") paragraphs))
    (and paragraphs (string-join (nreverse paragraphs) "\n\n"))))

(defun bcat-handout--running (items)
  "ITEMS, the sentences of a commentary (`bcat-dossier-commentary-items'),
for Part 1 as a whole (Carsten 3.12., Runde 4: like verse and bhāṣya,
not sentence by sentence) — three running blocks: (running-uchen . the
Uchen, the words that take up the verse in bold; set in the block
bcatuchen of the export), (running-wylie . the
Wylie), (tibetan-translation . the translations of the sentences) — each
in the same paragraphs, a new one where the commentary takes up the
verse (`bcat-handout--paragraph-starts').  The
place stays in the line where the folio line changes: in Uchen and
Wylie at the segment, in the translation before the sentence that
begins at a new place — inside a sentence its translation has no place
for the mark.  nil without sentences."
  (when items
    (let ((segments
           (lambda (text-of)
             (lambda (item)
               (mapcar (lambda (part) (cons (alist-get 'folio part) (funcall text-of part)))
                       (alist-get 'parts item))))))
      `((running-uchen
         . ,(bcat-handout--run
             items
             (funcall segments
                      (lambda (part)
                        (let ((uchen (bcat-dossier--filled (alist-get 'uchen part))))
                          (if (and uchen (alist-get 'lemma-p part))
                              (format "*%s*" (string-trim uchen))
                            uchen))))))
        (running-wylie
         . ,(bcat-handout--run items (funcall segments (lambda (part) (alist-get 'wylie part)))))
        (tibetan-translation
         . ,(bcat-handout--run
             items
             (lambda (item)
               (list (cons (alist-get 'folio (car (alist-get 'parts item)))
                           (alist-get 'item-translation item))))))))))

(defun bcat-handout--docs-unit (docs items lang no title sigla &optional extra)
  "The unit NO of the commentary documents DOCS — a commentator's, or the
analysed bhāṣya's — in LANG, under TITLE with SIGLA: ITEMS its sentences
for Part 1 — as a whole, three running blocks (`bcat-handout--running')
—, the documents' „* Philology“ Part 2, sentence by sentence, the
concepts of their segments its `concept-texts' (as noted, for the list
of the passage — `bcat-handout-text', :concepts).  EXTRA:
further fields (the Sanskrit of a bhāṣya, its hint as `before', set
before the analysis; its Tibetan as a whole, when it has no sentences of
its own)."
  (let* ((uid (format "u%d" no))
         (analysis (string-join
                    (delq nil (cons (bcat-dossier--filled (alist-get 'before extra))
                                    (mapcar (lambda (doc) (bcat-handout--doc-analysis doc uid lang))
                                            docs)))
                    "\n\n")))
    (append
     `((id . ,uid)
       (title . ,title)
       (heading . ,(bcat-handout--heading no title sigla))
       (analysis . ,(bcat-dossier--filled analysis))
       (concept-texts . ,(cl-loop for doc in docs append (bcat-handout--doc-concepts doc)))
       (docs . ,(mapcar (lambda (doc) (cons doc uid)) docs))
       (dir . ,(and docs (file-name-directory (car docs)))))
     ;; before EXTRA: with sentences the Tibetan of the unit is theirs
     (bcat-handout--running items)
     extra)))

;; ----------------------------------------------------------------------------
;; The jumps
;; ----------------------------------------------------------------------------

(defun bcat-handout--relink (text dir files docs)
  "TEXT of a file in the folder DIR with its links into the files of the
handout as jumps within it: a segment of a sentence file among FILES
\((FILE . KIND) …) → KIND-N; a sentence of a commentary document among
DOCS ((DOC . UID) …) → ana-UID-N, the sentence in Part 2 — Part 1 has a
commentary as a whole, without its sentence numbers (3.12.).  Any other
link stays."
  (if (not (and text dir))
      text
    (replace-regexp-in-string
     "\\[\\[file:\\([^]:\n]+\\)::\\*?\\(Segment\\|Sentence\\) \\([0-9]+\\)\\]\\[\\([^]\n]+\\)\\]\\]"
     (lambda (m)
       (let* ((path (expand-file-name (match-string 1 m) dir))
              (what (match-string 2 m))
              (n (match-string 3 m))
              (label (match-string 4 m))
              (kind (cdr (cl-assoc path files :test #'file-equal-p)))
              (uid (cdr (cl-assoc path docs :test #'file-equal-p))))
         (cond ((and kind (equal what "Segment")) (format "[[%s-%s][%s]]" kind n label))
               ((and uid (equal what "Sentence")) (format "[[#ana-%s-%s][%s]]" uid n label))
               (t m))))
     text t t)))

(defun bcat-handout--drop-dangling (text)
  "TEXT with every jump whose target it does not have as its plain
label: [[#ID][…]] without a :CUSTOM_ID: ID, [[name][…]] (a segment, a
point) without its <<name>> — a segment not analysed yet, a verse of
another handout.  org would stop at a link it cannot resolve."
  (replace-regexp-in-string
   "\\[\\[\\(#?\\)\\([^]:\n]+\\)\\]\\[\\([^]\n]+\\)\\]\\]"
   (lambda (m)
     (let ((id (match-string 2 m)) (label (match-string 3 m)))
       (if (if (equal (match-string 1 m) "#")
               (string-match-p (concat "^:CUSTOM_ID: " (regexp-quote id) "$") text)
             (string-match-p (regexp-quote (format "<<%s>>" id)) text))
           m
         label)))
   text t t))

(defun bcat-handout--bar (units lang &optional sigla)
  "The #+LATEX_HEADER line of the bar at the foot of every page: the two
parts, each with its UNITS by name — „Reading: Verse · Bhāṣya ·
Sthiramati | Philological analysis: Verse · Bhāṣya · Sthiramati“
\(Carsten 3.12., Runde 4; before: by number), the names the units' own
\(`title'; a commentator's from his source), in the second half those
with an analysis.  With SIGLA — the handout ends with the list of sigla
\(Runde 6) — a jump to it closes the bar: „… | Sigla“.  The reMarkable
follows the links.  TeX measures the bar: wider than the line, it names
the second part by its short word \(„Analysis“), and what is still too
wide is shrunk to the line."
  (require 'bcat-export)
  (let* ((row (lambda (part key prefix pred)
                (concat (format "\\hyperref[%s]{%s}: " part
                                (bcat-export--latex-escape (bcat-handout-label key lang)))
                        (mapconcat (lambda (u)
                                     (format "\\hyperref[%s-%s]{%s}" prefix (alist-get 'id u)
                                             (bcat-export--latex-escape (or (alist-get 'title u) ""))))
                                   (cl-remove-if-not pred units) " · "))))
         (bar (lambda (analysis-key)
                (concat (funcall row "reading" 'reading "read" #'identity)
                        "\\quad|\\quad "
                        (funcall row "analysis" analysis-key "ana" (lambda (u) (alist-get 'analysis u)))
                        (and sigla
                             (format "\\quad|\\quad \\hyperref[sigla]{%s}"
                                     (bcat-export--latex-escape (bcat-handout-label 'sigla lang))))))))
    (concat "#+LATEX_HEADER: \\newsavebox{\\bcatbarbox}\\newcommand{\\bcatbar}{"
            "\\sbox{\\bcatbarbox}{" (funcall bar 'analysis) "}"
            "\\ifdim\\wd\\bcatbarbox>\\linewidth\\sbox{\\bcatbarbox}{" (funcall bar 'analysis-short) "}\\fi"
            "\\ifdim\\wd\\bcatbarbox>\\linewidth\\resizebox{\\linewidth}{!}{\\usebox{\\bcatbarbox}}"
            "\\else\\usebox{\\bcatbarbox}\\fi}"
            "\\fancyfoot[C]{\\bcatbar}\\fancypagestyle{plain}{\\fancyhf{}\\fancyfoot[C]{\\bcatbar}}")))

;; ----------------------------------------------------------------------------
;; The list of sigla
;; ----------------------------------------------------------------------------

(defun bcat-handout-sigla (source &optional lang)
  "The list of sigla of the document of SOURCE for the end of its
handout, or nil: the body of the file SOURCE names with #+TIBETAN_SIGLA:
— org as it was written, keyword and comment lines dropped (the
#+CAT_SIGLUM: lines of the comparison among them) —, read as the old
handout reads it (`tibetan-handout--sigla-text'; Carsten 3.12., Runde
6).  A heading in it stands one level down, under the handout's own
„Sigla“.  nil when SOURCE names no such file, it is not there, or it
has no text.
With LANG — for a handout in that language —, the list of a document
that declares sigla for the comparison (#+CAT_SIGLUM:) names C too, the
translation the handout itself gives, after its last entry: the
comparison prints it with the others („Better: … (Dh, Pa, C)“), and
the list did not have it (6.12., Prüfung MSA IX.64/65, Runde 2).  A
list that has C stays as written."
  (require 'tibetan-handout)
  (let* ((rel (and source (bcat-sentence--header-value source "TIBETAN_SIGLA")))
         (body (and rel (tibetan-handout--sigla-text source (list :sigla rel))))
         (own (and body lang (bcat-sentence-sigla source))))
    (when (and (plist-get own :declared) (not (member "C" (plist-get own :reserved))))
      (setq body (concat body
                         ;; after an entry in its list, else a list of its own
                         (if (string-match-p "\\(?:\\`\\|\n\\)[ \t]*[-+][ \t].*\\'" body) "\n" "\n\n")
                         "- C :: " (bcat-handout-label 'own-siglum lang))))
    (and body (bcat-dossier--demote body))))

;; ----------------------------------------------------------------------------
;; The handout
;; ----------------------------------------------------------------------------

(defun bcat-handout--language (source)
  "The language of the handout of SOURCE: `bcat-handout-language', else
the target language of SOURCE, else English."
  (or bcat-handout-language
      (bcat-sentence-target-language source)
      "en"))

(defun bcat-handout--same-text-p (a b)
  "Non-nil when the texts A and B are the same but for their whitespace."
  (equal (split-string (or a "")) (split-string (or b ""))))

(defun bcat-handout--bhasya-unit (ctx pctx source lead dossier lang no sigla)
  "The unit NO of the bhāṣya that stands in the verse file (MSA) — CTX
the verse file's fields, PCTX those of the other file of its pair (or
nil), DOSSIER its `bcat-dossier-context' —, or nil without bhāṣya: its
Sanskrit — prose, as a whole (`bcat-handout--prose'; 3.12., Runde 5:
before, line by line like a verse) — with the translation of the
Sanskrit; its Tibetan — in three running blocks when it is analysed (the
documents `bhasya-docs'; `bcat-handout--running'), else as a whole too,
with the translation of the Tibetan,
once the Tibetan file has one of its own (a fetch since 3.12.; before,
it carried the translation of the Sanskrit word for word — not shown a
second time) —, and where the two bhāṣyas differ in content
\(`bcat-handout--differ', 4.12.); Part 2 the hint of the verse's
analysis and the documents' analysis."
  (when (alist-get 'bhasya-p ctx)
    (let* ((docs (alist-get 'bhasya-docs dossier))
           (translation (bcat-dossier--filled (alist-get 'bhasya-translation ctx)))
           (tibetan-translation (bcat-dossier--filled (alist-get 'bhasya-translation pctx)))
           (folios (and docs (bcat-dossier--folios
                              (cl-find-if #'bcat-commentary-bhasya-p (bcat-commentary-sources source)))))
           (items (cl-loop for doc in docs
                           append (bcat-dossier-commentary-items doc folios (file-name-directory lead) t)))
           (hint (bcat-dossier--filled (alist-get 'bhasya-hint ctx))))
      (bcat-handout--docs-unit
       docs items lang no (bcat-handout-label 'bhasya lang) sigla
       `(,@(bcat-handout--prose
            (bcat-handout--pairs (alist-get 'bhasya-sanskrit ctx) 'devanagari 'samhita)
            'running-devanagari 'running-iast)
         (sanskrit-translation . ,translation)
         ,@(and (not items)
                (bcat-handout--prose
                 (bcat-dossier--tibetan-pairs (alist-get 'bhasya-tibetan ctx) 'uchen)
                 'running-uchen 'running-wylie))
         (tibetan-translation
          . ,(and (not items) tibetan-translation
                  (not (bcat-handout--same-text-p tibetan-translation translation))
                  tibetan-translation))
         (differ . ,(bcat-handout--differ 'bhasya-difference ctx pctx))
         (before . ,(and hint (format "*%s:* %s" (bcat-handout-label 'hint lang) hint))))))))

(defun bcat-handout--of-the-verse (unit file ctx lang)
  "UNIT, the unit of the sentence FILE of a bhāṣya, as the bhāṣya of the
verse whose file has the fields CTX — when FILE is the bhāṣya of a verse
as a whole (4.12., a sentence pair of its own,
`bcat-sentence--fold-bhasya'): the hint of the verse's analysis on its
bhāṣya stays, before the analysis of the pair, and its reference
translations are the bhāṣya part of the verse's
\(`bcat-sentence--bhasya-references'; `references-of-verse' says so to
`bcat-handout--share-references').  Else — the bhāṣya sentence of AS —
UNIT as it is; nil without UNIT."
  (let ((source (tibetan-sentence--source-file-from-analysis file))
        (n (tibetan-sentence--sent-id-from-filename file)))
    (if (not (and unit source n (plist-get (bcat-sentence--sentence n source) :bhasya)))
        unit
      (let ((hint (bcat-dossier--filled (alist-get 'bhasya-hint ctx)))
            (analysis (alist-get 'analysis unit)))
        `((references-of-verse . t)
          (analysis . ,(if hint
                           (string-join (delq nil (list (format "*%s:* %s" (bcat-handout-label 'hint lang) hint)
                                                        analysis))
                                        "\n\n")
                         analysis))
          ,@unit)))))

(defun bcat-handout--share-references (first bhasya)
  "(FIRST . BHASYA), the unit of the text and the unit of its bhāṣya (or
nil), with the reference translations where they belong: with a unit
Bhāṣya the bhāṣya part of the text's references goes there — after the
bhāṣya's own, whole, when it is a sentence file of its own (AS) —, and
the text keeps its verse part; without one, or with nothing marked for
it, the text has its blocks whole."
  (let* ((part (and bhasya (alist-get 'bhasya-references first)))
         (own (and bhasya (if (assq 'references-whole bhasya)
                              (alist-get 'references-whole bhasya)
                            (alist-get 'references bhasya))))
         ;; `references-of-verse': its own ARE the bhāṣya part of the
         ;; text's (`bcat-handout--of-the-verse') — not a second time
         (theirs (delq nil (if (alist-get 'references-of-verse bhasya) (list own) (list own part)))))
    (cons (if part
              first
            (cons (cons 'references (alist-get 'references-whole first)) first))
          (and bhasya
               (cons (cons 'references (and theirs (string-join theirs "\n\n"))) bhasya)))))

(defun bcat-handout--units (lead lang)
  "The units of the handout of the lead sentence file LEAD in LANG: the
text (a verse: „Verse“), its bhāṣya — in the verse file (MSA) or a
sentence file of its own (AS) —, then each commentator
\(`bcat-dossier-context').  The reference translations of the text are
shared out between the first two (`bcat-handout--share-references').
nil when LEAD is no sentence file of a template."
  (require 'bcat-commentary)
  (let* ((files (bcat-dossier-files lead))
         (source (plist-get files :source))
         (n (plist-get files :sent-num))
         (verse (and source n (plist-get (bcat-sentence--sentence n source) :verse)))
         (first (bcat-handout--sentence-unit
                 lead lang 1 (bcat-handout-label (if verse 'verse 'text) lang) "")))
    (when first
      (let* ((dossier (ignore-errors (bcat-dossier-context lead t)))
             (ctx (plist-get (bcat-handout--file-context lead lang) :context))
             (pctx (plist-get (bcat-handout--file-context (bcat-sentence-partner-file n source) lang)
                              :context))
             (sigla (list (bcat-dossier--siglum source)
                          (bcat-dossier--siglum (bcat-sentence-parallel-source source))))
             (bh-file (plist-get files :bhasya))
             ;; 4.12.: a sentence file of the bhāṣya goes before the
             ;; block below the verse (MSA: the bhāṣya as a sentence
             ;; pair, once it is there; AS has no such block)
             (shared (bcat-handout--share-references
                      first
                      (or (and bh-file
                               (bcat-handout--of-the-verse
                                (bcat-handout--sentence-unit bh-file lang 2 (bcat-handout-label 'bhasya lang)
                                                             "u2-")
                                bh-file ctx lang))
                          (bcat-handout--bhasya-unit ctx pctx source lead dossier lang 2 sigla))))
             (bhasya (cdr shared))
             (units (list (car shared)))
             (layers (alist-get 'layers dossier))
             (groups (alist-get 'commentaries dossier)))
        (when bhasya (push bhasya units))
        ;; the commentators: the last layers of the dossier, one per group
        ;; — (AUTHOR . DOCS); the siglum of his source from the layer's
        ;; heading („03 Sthiramati (D4034)“), the name alone is his
        ;; unit's title (the bar)
        (cl-loop for group in groups
                 for layer in (last layers (length groups))
                 do (let* ((author (car group))
                           (heading (replace-regexp-in-string "\\`[0-9]+ " "" (alist-get 'heading layer)))
                           (siglum (and (string-prefix-p (concat author " (") heading)
                                        (string-suffix-p ")" heading)
                                        (substring heading (+ (length author) 2) -1))))
                      (push (bcat-handout--docs-unit
                             (cdr group) (alist-get 'items layer) lang (1+ (length units))
                             author (list siglum))
                            units)))
        (nreverse units)))))

(defconst bcat-handout--unit-break "#+LATEX: \\clearpage"
  "Before a unit after the first of its part — as a line of a template:
a new page, always (Carsten 4.12., after reading msa-IX.64.pdf: verse,
bhāṣya and commentary each begin on a page of their own, in Part 1 and
in Part 2; on 3.12. only when less than a third of the page was left).")

(defun bcat-handout--finish-units (units)
  "UNITS with the fields the frame asks for: `analysis-p', `sanskrit-p',
`tibetan-p', `translations-p', the breaks — within a unit the pages run
on (3.12.: a new page before the second language of a unit and its
translations made 52 pages with much white); a unit after the first of
its part starts a page (`bcat-handout--unit-break') —, and their texts
with the links into the files of the handout as jumps
\(`bcat-handout--relink')."
  (let ((files (cl-loop for u in units append (alist-get 'files u)))
        (docs (cl-loop for u in units append (alist-get 'docs u)))
        (first t) (first-analysis t))
    (mapcar
     (lambda (unit)
       (let* ((dir (alist-get 'dir unit))
              (link (lambda (key) (bcat-handout--relink (alist-get key unit) dir files docs)))
              (analysis (funcall link 'analysis))
              ;; its lines (a verse), or its running blocks (prose, a
              ;; commentary)
              (sanskrit (cl-some (lambda (k) (alist-get k unit))
                                 '(sanskrit running-devanagari running-iast)))
              (tibetan (cl-some (lambda (k) (alist-get k unit))
                                '(tibetan running-uchen running-wylie)))
              (translations (cl-some (lambda (k) (alist-get k unit))
                                     '(proposal references compared later-commentary)))
              (break (lambda (yes) (if yes bcat-handout--unit-break ""))))
         (prog1
             (append
              `((analysis . ,analysis)
                (analysis-p . ,(and analysis t))
                (compared . ,(funcall link 'compared))
                (sanskrit-p . ,(and sanskrit t))
                (tibetan-p . ,(and tibetan t))
                (translations-p . ,(and translations t))
                (unit-break . ,(funcall break (not first)))
                (analysis-break . ,(funcall break (and analysis (not first-analysis)))))
              unit)
           (setq first nil)
           (when analysis (setq first-analysis nil)))))
     units)))

(defun bcat-handout-text (file)
  "The reading handout the sentence FILE belongs to, or nil: (:lead
LEAD :lang LANG :head LINES :text ORG :concepts LIST) — LEAD the file
that leads it
\(the Sanskrit file of a pair, the verse of a commentary document, the
root sentence of an AS bhāṣya sentence), LINES the running head in the
language of the handout, ORG its text: Part 1 Reading, Part 2
Philological analysis, each per unit (`bcat-handout--units'), then
Further reading and Notes, at the very end the list of sigla of the
document (`bcat-handout-sigla'); a bar of jumps at the foot of every
page.  LIST — the key concepts of the passage, which the handout itself
does not print (Carsten 4.12.: „die key concepts gehören … in
condensed“): what its units note at their segments, verse → bhāṣya →
commentary, as one list, each concept once
\(`bcat-handout-key-concepts'), or nil — for the end of the condensed
\(`bcat-export--with-key-concepts').
Nothing is fetched, no file changed.  nil when FILE belongs to no
sentence file of a template."
  (require 'bcat-export)
  (require 'bcat-relayout)
  (let* ((lead (bcat-dossier--lead-of file))
         (lead (and lead (file-exists-p lead)
                    (plist-get (bcat-dossier-files lead) :lead)))
         (source (and lead (tibetan-sentence--source-file-from-analysis lead)))
         (lang (bcat-handout--language source))
         (units (and lead (file-exists-p lead) (bcat-handout--units lead lang))))
    (when units
      (let* ((info (bcat-export-info lead))
             (ctx (plist-get (bcat-handout--file-context lead lang) :context))
             (units (bcat-handout--finish-units units))
             (sentence-word (bcat-handout-label 'sentence lang))
             (n (plist-get info :sent-num))
             (title (or (plist-get info :verse) (format "%s %s" sentence-word n)))
             (lectures (and (alist-get 'lectures-p ctx) (alist-get 'lectures ctx)))
             (dossier-notes (bcat-dossier--filled
                             (ignore-errors (bcat-dossier--keep-notes (bcat-dossier-path lead)))))
             (my-notes (string-join (delq nil (list (bcat-dossier--filled (alist-get 'my-notes ctx))
                                                    dossier-notes))
                                    "\n\n"))
             (working (bcat-dossier--filled (alist-get 'working-translation ctx)))
             (sigla (bcat-handout-sigla source lang))
             ;; from what the units note, not from a list per unit: the
             ;; merged text of one does not merge again with another's
             (concept-entries (bcat-handout-key-concept-entries
                               (cl-loop for u in units append (alist-get 'concept-texts u))))
             (text (bcat-template-render-named
                    "handout"
                    (append
                     (bcat-handout--label-fields lang)
                     `((title . ,title)
                       (bar . ,(bcat-handout--bar units lang sigla))
                       (units . ,units)
                       (lectures . ,lectures)
                       (lectures-p . ,(and lectures t))
                       (working-translation . ,working)
                       (my-notes . ,(bcat-dossier--filled my-notes))
                       (notes-p . ,(and (or working (bcat-dossier--filled my-notes)) t))
                       (sigla . ,sigla)
                       (footnotes . ,(bcat-dossier--filled (alist-get 'footnotes ctx)))))
                    source)))
        (list :lead lead
              :lang lang
              :head (bcat-export-head-lines (plist-get info :folder)
                                            (bcat-handout-work-title source lang)
                                            n (plist-get info :verse) sentence-word)
              :text (bcat-handout--drop-dangling text)
              ;; 5.12.: … and its entries, for the list in the language of
              ;; the condensed (bcat-concepts.el)
              :concept-entries concept-entries
              :concepts (bcat-handout-concepts-text concept-entries))))))

(provide 'bcat-handout)
;;; bcat-handout.el ends here
