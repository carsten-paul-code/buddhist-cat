;;; bcat-quotation.el --- Sentence boundaries at the quotations of a commentary -*- lexical-binding: t -*-

;; This file is not part of GNU Emacs.

;;; Commentary:
;; Carsten 3.12.2026 (through the MSA session; found in Sthiramati on MSA
;; IX, savbh-9-cat.org): a commentary cascade made by a script ends a
;; sentence at every „། །“.  So every quoted pāda was a sentence of its
;; own, and the formula that closes the quotation („zhes smos te /“) the
;; beginning of the next one — 427 of 1009 sentences a single pāda, the
;; fetch translated fragments („Thus it is said;“).
;;
;; The rule, for every commentary cascade:
;;   1. Quoted lines that follow one another („… / /“) and the formula
;;      after them („zhes …“ / „ces …“, through its verb: „zhes smos te
;;      /“, „zhes bya ba la /“, „zhes gsungs so / /“) are ONE sentence.
;;   2. What leads to the quotation is a sentence of its own where it
;;      ends a question or a sentence („… zhe na /“); what follows that
;;      („de'i phyir /“), and a lead-in without such an end („ji skad du
;;      /“, „mdo sde las /“), belongs to the sentence of the quotation.
;;   3. The explanation after the formula begins a new sentence.
;;   4. Lines of a verse with no formula after them stay together.
;;
;; Carsten 3.12. (evening, on the list of the first run):
;;   A. Formula and explanation in one shad unit („zhes bya bas … bstan te
;;      /“, „zhes bya ba ni … ste /“): the whole unit belongs to the
;;      sentence of the quotation, the next sentence begins after it.
;;   B. A formula that does not close but leads on („zhes bya ba'i don
;;      dang /“, „… bstan pa'i phyir /“, „zhes bya bas /“) is ONE sentence
;;      with what follows, up to the next closing mark („… smos te /“,
;;      „… smos so / /“, „… bstan te /“).
;;   C. A Section that begins in the middle of a quotation begins where
;;      the sentence of that quotation begins: its heading moves there.
;; Nothing is guessed: a unit of formula and explanation that ends neither
;; a clause nor a sentence, a formula that leads on with no closing mark
;; after it, a Section that would leave the one before it without a
;; sentence, lines that are not clearly a verse, a sentence end as long
;; as the line right before the quotation — each such place is a CASE,
;; named in the report for him to decide.
;;
;; Carsten 3.12. (on the list of the second run):
;;   D. A line of another length right before the quotation is a line of
;;      it when it cannot end a sentence — it ends in a converb or a case
;;      particle („… 'od btang bas / /“ before „… smin par byed / / ces
;;      bya ba la /“) — and a formula closes the lines after it.  One that
;;      ends a sentence, or in neither, stays a case.
;;   E. What he has decided by hand is his: a line „#+CAT_SENTENCE_DECIDED:
;;      563 — why“ in the head of the cascade (the sentences of one
;;      decision on one line) holds these sentences as they are, also
;;      where the rule alone would divide otherwise, and their places are
;;      not named again: the report lists them apart, with his words.
;;
;; Only the sentences are grouped anew (and a Section heading moved, C).
;; The segments — the shad units
;; with their numbers, folios and text — stay as they are, and so do the
;; numbers of the sentences: a sentence keeps the number of the first
;; old sentence it has a part of that is still free (798 the question,
;; 799 the quotation, 802 the explanation; 800 and 801 are gone).  Where
;; there are more sentences than numbers, the new one gets a number
;; above all others.  A Section whose commentary document is analysed is
;; not divided anew unless it is named — its analysis goes by the
;; sentences as they were, and has to be fetched again.
;;
;; `bcat-quotation-divide' is the rule (pure), `bcat-quotation-plan' the
;; plan for a cascade file, `bcat-quotation-report' the report with the
;; list to check, `bcat-quotation-resentence-file' writes — after a copy
;; to archiv/ beside the file, and only when the new text reads as
;; planned; M-x bcat-quotation-resentence shows the report and asks.

;;; Code:

(require 'cl-lib)
(require 'subr-x)
(require 'bcat-sentence)

(declare-function bcat-commentary-file "bcat-commentary" (section commentary-source))
(declare-function tibetan-cascade--collect-sentences "tibetan-cascade" ())

;; ----------------------------------------------------------------------------
;; The words
;; ----------------------------------------------------------------------------

(defconst bcat-quotation--formula-regexp
  "\\`\\(?:ཞེས\\|ཅེས\\)་\\|\\`ཤེས་\\(?:བྱ་བ\\|སྨོས\\|གསུངས\\)"
  "The beginning of a formula that closes a quotation: zhes / ces, and
shes before „bya ba“, „smos“, „gsungs“ (after a final s; „shes bya'i
sgrib pa“, the knowable, is none).")

(defconst bcat-quotation-formula-words
  '("ཞེས" "ཅེས" "ཤེས" "བྱ" "བ" "བའི" "བས" "བར" "བའོ" "བྱའོ" "བྱས"
    "སྨོས" "གསུངས" "བཤད" "བསྟན" "བརྗོད"
    "ཏེ" "སྟེ" "དེ" "སོ" "དོ" "ཏོ" "ནོ" "ངོ"
    "ལ" "ནི" "དང" "འམ" "ཀྱང" "ཡང" "ན" "ནས" "མི" "ཡིན"
    "པ" "པའི" "པས" "པར" "པའོ" "ཀྱི" "གི" "གྱི" "ཀྱིས" "གིས" "གྱིས"
    "སོགས" "ཚིགས" "ཚིག" "སུ" "བཅད" "གཅིག" "གཉིས" "གསུམ" "བཞི" "ལྔ" "འདི"
    "དོན" "རྒྱ" "ཆེར" "རྒྱས" "ཕྱིར" "ཉིད" "ལྟར")
  "The syllables a formula is made of: „zhes bya ba la sogs pa tshigs su
bcad pa gnyis smos te“, „zhes bya ba'i don rgya cher bshad pa'i phyir“.
A shad unit that begins like a formula and has nothing but these is one
\(`bcat-quotation--clear-formula-p'); one with other words has the
explanation with it — a case.")

(defun bcat-quotation--syllables (text)
  "The syllables of the Tibetan TEXT (shad and space at its end dropped)."
  (split-string (replace-regexp-in-string "[།༎ \t\n]+" "་" text) "[་༌]+" t))

(defun bcat-quotation--lengths (text)
  "The lengths the shad unit TEXT can have as a line of verse: its
syllables — and, where it ends in a syllable that carries the final
particle („ston pa'o“), one more as well: such a line is found both
ways („rtag tu thogs pa med pa'o“ beside lines of seven, „rnam par rig
pa ma rig pa'o“ too).  „la'ang“ and „pa'am“ within a line are one."
  (let* ((syllables (bcat-quotation--syllables text))
         (count (length syllables))
         (last (car (last syllables))))
    (if (and last (> (length last) 2) (string-suffix-p "འོ" last))
        (list count (1+ count))
      (list count))))

(defun bcat-quotation--line-end-p (text)
  "Non-nil when the shad unit TEXT ends as a line of verse and a sentence
do: „། །“ — after ག (ཀ, ཤ) the first shad is not written: „རྟོག །“."
  (string-match-p "\\(?:།\\|[གཀཤ]\\)[ \t]+།[། \t]*\\'" text))

(defun bcat-quotation--formula-p (text)
  "Non-nil when the shad unit TEXT begins as a formula that closes a
quotation does."
  (let ((case-fold-search nil))
    (string-match-p bcat-quotation--formula-regexp text)))

(defun bcat-quotation--clear-formula-p (text)
  "Non-nil when the shad unit TEXT is a formula and nothing else: every
syllable one of `bcat-quotation-formula-words'."
  (and (bcat-quotation--formula-p text)
       (cl-every (lambda (syllable) (member syllable bcat-quotation-formula-words))
                 (bcat-quotation--syllables text))))

(defun bcat-quotation--closing-p (text)
  "Non-nil when the formula TEXT closes its quotation: it ends in the
converb or the final particle of its verb („zhes smos te“, „zhes gsungs
so“, „zhes bya'o“) or marks the quotation as what is explained („zhes
bya ba la“, „ces bya ba ni“).  One that ends otherwise („… don dang“,
„… bstan pa'i phyir“, „zhes bya bas“, „… ltar na“) leads on to what
follows."
  (let ((last (car (last (bcat-quotation--syllables text)))))
    (or (member last '("ཏེ" "སྟེ" "དེ" "ལ" "ནི"))
        (bcat-quotation--final-p text))))

(defconst bcat-quotation-closing-verbs
  '("སྨོས" "བསྟན" "སྟོན" "གསུངས" "བཤད" "བརྗོད" "སྦྱར")
  "The verbs of saying and showing that close what a formula leads on to:
„zhes bya bas / … bstan te /“, „… zhes smos te /“, „… zhes bya ba smos so
/ /“ (`bcat-quotation--closing-mark-p').")

(defun bcat-quotation--closing-mark-p (text)
  "Non-nil when the shad unit TEXT ends in a closing mark: a verb of
saying or showing (`bcat-quotation-closing-verbs') in the converb or
with the final particle, after what is said or shown („dge ba'i tshogs ji
snyed pa bstan te /“, „zhes gsungs so / /“; „smos te /“ alone is none)."
  (let* ((syllables (bcat-quotation--syllables text))
         (tail (last syllables 2)))
    (and (cddr syllables)
         (member (car tail) bcat-quotation-closing-verbs)
         (member (cadr tail) '("ཏེ" "སྟེ" "དེ" "ཏོ" "སོ" "དོ" "ནོ" "རོ"))
         t)))

(defun bcat-quotation--clause-end-p (text)
  "Non-nil when the shad unit TEXT ends a clause or a sentence: in the
converb „te / ste / de“ — „de“ only after a final d, elsewhere it is the
pronoun — or in the final particle."
  (let* ((syllables (bcat-quotation--syllables text))
         (last (car (last syllables)))
         (before (car (last syllables 2))))
    (and last
         (or (member last '("ཏེ" "སྟེ"))
             (and (equal last "དེ") (cdr syllables) (string-suffix-p "ད" before))
             (bcat-quotation--final-p text))
         t)))

(defun bcat-quotation--closes-p (text)
  "Non-nil when the sentence of the quotation ends with the formula TEXT:
a formula and nothing else that closes (`bcat-quotation--closing-p'), or
a formula with its explanation in the same shad unit that ends a clause
or a sentence („zhes bya bas … bstan te /“, „zhes bya ba ni ri'i dbang po
ni ri rab ste /“)."
  (if (bcat-quotation--clear-formula-p text)
      (and (bcat-quotation--closing-p text) t)
    (bcat-quotation--clause-end-p text)))

(defun bcat-quotation--question-p (text)
  "Non-nil when the shad unit TEXT ends a question: „… zhe na /“."
  (string-match-p "\\(?:ཞེ\\|ཅེ\\|ཤེ\\)་ན[།༎ \t]*\\'" text))

(defun bcat-quotation--final-p (text)
  "Non-nil when the shad unit TEXT ends a sentence: its last syllable the
final particle („… yin no“, „… bya'o“)."
  (let ((last (car (last (bcat-quotation--syllables text)))))
    (and last
         (or (member last '("གོ" "ངོ" "དོ" "ནོ" "བོ" "མོ" "འོ" "རོ" "ལོ" "སོ" "ཏོ"))
             (string-suffix-p "འོ" last)))))

(defconst bcat-quotation-open-ends
  '("པས" "བས" "ཏེ" "སྟེ" "ན" "ནས")
  "The syllables at the end of a line that cannot end a sentence: the
converbs and case particles „pas / bas“, „te / ste“, „na“, „nas“
\(`bcat-quotation--open-end-p'; „de“ after a final d is one more).")

(defun bcat-quotation--open-end-p (text)
  "Non-nil when the line TEXT cannot end a sentence: its last syllable is
a converb or a case particle (`bcat-quotation-open-ends'; „de“ only
after a final d, elsewhere it is the pronoun) — what it says goes on in
the next line („… \\='od btang bas / /“)."
  (let* ((syllables (bcat-quotation--syllables text))
         (last (car (last syllables)))
         (before (car (last syllables 2))))
    (and last
         (or (member last bcat-quotation-open-ends)
             (and (equal last "དེ") (cdr syllables) (string-suffix-p "ད" before)))
         t)))

(defun bcat-quotation--verse-length-p (lengths)
  "Non-nil when one of LENGTHS is the length of a line of verse: an odd
number of syllables from 5 to 21."
  (cl-some (lambda (count) (and (cl-oddp count) (<= 5 count 21))) lengths))

;; ----------------------------------------------------------------------------
;; The rule
;; ----------------------------------------------------------------------------

(defun bcat-quotation--flat (sentences protected &optional decided)
  "The segments of SENTENCES in a row, as a vector of plists (:seg NUM
:text TEXT :old SENT-NUM :section LABEL :first :last :lengths LENGTHS
:fixed — `protected' for a sentence of PROTECTED, `decided' for one of
DECIDED, `verse' for a root verse)."
  (vconcat
   (cl-loop for sentence in sentences
            for num = (plist-get sentence :sent-num)
            for pairs = (plist-get sentence :segs)
            append (cl-loop for pair in pairs
                            for i from 0
                            collect (list :seg (car pair) :text (cdr pair) :old num
                                          :section (plist-get sentence :section-label)
                                          :first (= i 0) :last (= i (1- (length pairs)))
                                          :lengths (bcat-quotation--lengths (cdr pair))
                                          :fixed (cond ((memql num protected) 'protected)
                                                       ((memql num decided) 'decided)
                                                       ((plist-get sentence :verse) 'verse)))))))

(defun bcat-quotation--line-p (segment)
  "Non-nil when SEGMENT (of `bcat-quotation--flat') can be a quoted line."
  (and (bcat-quotation--line-end-p (plist-get segment :text))
       (not (bcat-quotation--formula-p (plist-get segment :text)))))

(defun bcat-quotation--run (flat end)
  "The lines of the quotation that ends with segment END of FLAT: the
indices, from the first — END and what stands before it as long as it
is a line of the same length.  A Section may begin inside the quotation
\(the script took a later line for the beginning of the verse): the run
goes on across ONE such beginning when the line before it does not end a
sentence and is as long as the line after it, or a syllable longer or
shorter („… \\='gyur ro“ beside lines of seven); the lengths count anew
there.  nil when END is no line."
  (when (bcat-quotation--line-p (aref flat end))
    (let ((lengths (plist-get (aref flat end) :lengths))
          (run (list end))
          (k (1- end))
          (crossed nil)
          (on t))
      (while (and on (>= k 0) (bcat-quotation--line-p (aref flat k)))
        (let* ((line (aref flat k))
               (after (aref flat (1+ k)))
               (same (equal (plist-get line :section) (plist-get after :section)))
               (common (cl-intersection lengths (plist-get line :lengths))))
          (cond
           ((and same common)
            (push k run)
            (setq lengths common
                  k (1- k)))
           ((and (not same) (not crossed)
                 (not (bcat-quotation--final-p (plist-get line :text)))
                 (<= (bcat-quotation--distance (plist-get line :lengths)
                                               (plist-get after :lengths))
                     1))
            (push k run)
            (setq crossed t
                  lengths (plist-get line :lengths)
                  k (1- k)))
           (t (setq on nil)))))
      run)))

(defun bcat-quotation--quotation (flat end)
  "The quotation that ends with segment END of FLAT, as (RUN . ENDED):
RUN the lines of `bcat-quotation--run' without those at its beginning
that end a sentence — a sentence of prose that ends right before the
quotation and happens to be as long as its line („'dis ni shes rab dang
ldan par bstan to / /“ before a line of nine) is none of its lines —,
ENDED the last line left out so, or nil.  A line of another length right
before these lines (`bcat-quotation--uneven') that cannot end a sentence
\(`bcat-quotation--open-end-p': „… \\='od btang bas / /“, eleven syllables
before nine) is the first line of RUN.  nil when END is no line."
  (let ((run (bcat-quotation--run flat end))
        (ended nil))
    (while (and (cdr run)
                (bcat-quotation--final-p (plist-get (aref flat (car run)) :text)))
      (setq ended (car run)
            run (cdr run)))
    (when (and run (not ended))
      (let ((uneven (bcat-quotation--uneven flat run)))
        (when (and uneven (bcat-quotation--open-end-p (plist-get uneven :text)))
          (push (1- (car run)) run))))
    (and run (cons run ended))))

(defun bcat-quotation--common (flat run)
  "The lengths the lines RUN (indices into FLAT) have in common."
  (let ((lengths (plist-get (aref flat (car run)) :lengths)))
    (dolist (k (cdr run))
      (setq lengths (cl-intersection lengths (plist-get (aref flat k) :lengths))))
    (sort (copy-sequence lengths) #'<)))

(defun bcat-quotation--sentence-start (flat index)
  "The index of the first segment of the old sentence of segment INDEX."
  (let ((k index))
    (while (not (plist-get (aref flat k) :first)) (setq k (1- k)))
    k))

(defun bcat-quotation--sentence-end (flat index)
  "The index of the last segment of the old sentence of segment INDEX."
  (let ((k index))
    (while (not (plist-get (aref flat k) :last)) (setq k (1+ k)))
    k))

(defun bcat-quotation--fixed (flat from to)
  "What holds the old sentences of the segments FROM … TO of FLAT in
place: `protected', `decided', `verse', or nil."
  (let ((found nil))
    (cl-loop for k from (bcat-quotation--sentence-start flat from)
             to (bcat-quotation--sentence-end flat to)
             for fixed = (plist-get (aref flat k) :fixed)
             do (when (and fixed (not (eq found 'protected))) (setq found fixed)))
    found))

(defun bcat-quotation--case (kind segment &rest more)
  "A case of KIND at SEGMENT (of `bcat-quotation--flat'), with MORE."
  (append (list :kind kind :sent-num (plist-get segment :old) :segment (plist-get segment :seg)
                :section-label (plist-get segment :section) :text (plist-get segment :text))
          more))

(defun bcat-quotation--lead (flat ends run)
  "Where the sentence of the quotation RUN (indices into FLAT) begins, as
\(START CUT FINAL), by ENDS — the vector that says after which segment a
sentence ends now.  What leads to the first line belongs to the
quotation, back to the last question or sentence end before the line in
its sentence: CUT is that segment — the sentence before the quotation
ends after it — or nil, START the first segment of the quotation's
sentence.  A single line is not cut off at a mere sentence end (a
quotation in prose may begin before it): the sentence begins where it
began, and FINAL is the segment of that end — a case."
  (let* ((first (car run))
         (begin (let ((k first))
                  (while (and (> k 0) (not (aref ends (1- k)))) (setq k (1- k)))
                  k))
         (cut (cl-loop for k downfrom (1- first) to begin
                       for text = (plist-get (aref flat k) :text)
                       when (or (bcat-quotation--question-p text) (bcat-quotation--final-p text))
                       return k)))
    (cond
     ((null cut) (list begin nil nil))
     ((or (cdr run) (bcat-quotation--question-p (plist-get (aref flat cut) :text)))
      (list (1+ cut) cut nil))
     (t (list begin nil (aref flat cut))))))

(defun bcat-quotation--bind (ends start cut end)
  "Make the segments START … END one sentence in ENDS; the sentence
before it ends after segment CUT (nil: where it ended)."
  (cl-loop for k from start below end do (aset ends k nil))
  (when cut (aset ends cut t))
  (aset ends end t))

(defun bcat-quotation--sections (flat from to)
  "The Section labels of the segments FROM … TO of FLAT in order, each
once per stretch."
  (let ((labels '())
        (any nil))
    (cl-loop for k from from to to
             for label = (plist-get (aref flat k) :section)
             do (unless (and any (equal label (car labels)))
                  (push label labels)
                  (setq any t)))
    (nreverse labels)))

(defun bcat-quotation--try (flat ends run end)
  "Whether the lines RUN (indices into FLAT), what leads to them and what
follows them up to segment END can be one sentence.  (ok START CUT FINAL
BOUNDARY) when they can — START, CUT, FINAL of `bcat-quotation--lead',
BOUNDARY the first segment of a Section that begins inside the sentence
and is to begin with START instead, or nil.  Else what is in the way:
\(protected) or (verse) — a sentence that is held in place —, (empties
BOUNDARY) — the Section the sentence begins in would be left without a
sentence —, (sections) — more than one Section begins inside it."
  (pcase-let* ((`(,start ,cut ,final) (bcat-quotation--lead flat ends run))
               (fixed (bcat-quotation--fixed flat start end))
               (labels (bcat-quotation--sections flat start end)))
    (cond
     (fixed (list fixed))
     ((null (cdr labels)) (list 'ok start cut final nil))
     ((cddr labels) (list 'sections))
     (t
      (let ((boundary (cl-loop for k from (1+ start) to end
                               unless (equal (plist-get (aref flat k) :section)
                                             (plist-get (aref flat start) :section))
                               return k)))
        (if (and (> start 0)
                 (equal (plist-get (aref flat (1- start)) :section)
                        (plist-get (aref flat start) :section)))
            (list 'ok start cut final boundary)
          (list 'empties boundary)))))))

(defun bcat-quotation--chain (flat i)
  "The segment (index into FLAT) of the mark that closes what the
formula at I leads on to, or nil.  A formula that does not close („zhes
bya ba'i don dang /“, „… bstan pa'i phyir /“, „zhes bya bas /“) is one
sentence with what follows, up to the next closing mark: the formula
that closes the next quotation — its lines follow at once, and a formula
after them that leads on again leads further —, or a verb of saying or
showing at the end of a shad unit (`bcat-quotation--closing-mark-p').
Nothing is guessed: a question, the end of a sentence, a formula with no
line before it, prose in the next Section or a sentence held in place
before such a mark — nil."
  (let ((n (length flat))
        (j (1+ i))
        (found nil)
        (on t))
    (while (and on (not found) (< j n))
      (let* ((segment (aref flat j))
             (text (plist-get segment :text))
             (new-section (not (equal (plist-get segment :section)
                                      (plist-get (aref flat (1- j)) :section)))))
        (cond
         ((plist-get segment :fixed) (setq on nil))
         ((bcat-quotation--formula-p text) (setq on nil))
         ((bcat-quotation--line-p segment)
          ;; the next quotation: its lines, up to its formula
          (let ((f j))
            (while (and (< f n) (bcat-quotation--line-p (aref flat f))) (setq f (1+ f)))
            (cond
             ((and (< f n)
                   (not (plist-get (aref flat f) :fixed))
                   (bcat-quotation--formula-p (plist-get (aref flat f) :text))
                   (eql j (car (car (bcat-quotation--quotation flat (1- f))))))
              (let ((formula (plist-get (aref flat f) :text)))
                (cond
                 ((bcat-quotation--closes-p formula) (setq found f))
                 ((bcat-quotation--clear-formula-p formula) (setq j (1+ f)))
                 (t (setq on nil)))))
             ((and (not new-section) (bcat-quotation--closing-mark-p text))
              (setq found j))
             (t (setq on nil)))))
         (new-section (setq on nil))
         ((bcat-quotation--closing-mark-p text) (setq found j))
         ((or (bcat-quotation--question-p text) (bcat-quotation--final-p text))
          (setq on nil))
         (t (setq j (1+ j))))))
    found))

(defun bcat-quotation--distance (lengths others)
  "How far the lengths LENGTHS and OTHERS of two lines are apart at the
least, in syllables."
  (cl-loop for a in lengths
           minimize (cl-loop for b in others minimize (abs (- a b)))))

(defun bcat-quotation--uneven (flat run)
  "The segment before the quotation RUN that may be a line of it of
another length — a sentence of one shad unit, ending as a line does, one
or two syllables longer or shorter —, or nil.  Lines that have no length
in common (one of another length is among them already) have none."
  (let* ((first (car run))
         (k (1- first))
         (common (bcat-quotation--common flat run)))
    (when (and common (plist-get (aref flat first) :first) (>= k 0))
      (let ((before (aref flat k)))
        (and (plist-get before :first) (plist-get before :last)
             (bcat-quotation--line-p before)
             (equal (plist-get before :section) (plist-get (aref flat first) :section))
             (<= 1 (bcat-quotation--distance (plist-get before :lengths) common) 2)
             before)))))

(defun bcat-quotation-divide (sentences &optional protected decided)
  "SENTENCES of a commentary cascade divided at its quotations (see the
commentary of this file): (:sentences NEW :cases CASES :changed N
:removed NUMBERS :moved MOVED).  SENTENCES as
`tibetan-cascade--collect-sentences' gives them (:sent-num
:section-label :segs ((NUM . TEXT) …) :verse); NEW the same, each with
:from, the old sentences it has parts of.  PROTECTED: numbers of
sentences that stay as they are.  DECIDED: numbers of sentences he has
decided by hand — they stay as they are too, and no case is named in
them.  CASES: the places where nothing was
done or something is to be known — plists (:kind :sent-num :segment
:section-label :text …), :kind one of `fused' (formula and explanation
one shad unit that ends neither a clause nor a sentence: the sentence
of the quotation runs on to its old end; :lines, the lines before it),
`leads-on' (a formula that does not close, and no closing mark follows:
:next, what follows), `section' (a Section begins inside a quotation and
stays where it is — :empties, the Section that would be left without a
sentence, :before, the segment before its beginning —, or more than one
does), `no-line' (no line before the formula), `lines' (lines of one
length without a formula, not clearly a verse), `uneven' (a line of
another length before the quotation), `ended' (a sentence end as long as
the line, right before the quotation), `final' (a single line after a
sentence end in its sentence), `protected', `number' (a sentence with a
new number).  CHANGED: how many of NEW are not as they were; REMOVED:
the numbers that are gone; MOVED: the Sections that begin elsewhere now
— each (LABEL SEGMENT-BEFORE SEGMENT-NOW), the first segment of the
Section as it was and as it is: where a Section began inside a
quotation, it begins with the sentence of that quotation, and NEW has
the labels so."
  (let* ((flat (bcat-quotation--flat sentences protected decided))
         (n (length flat))
         (ends (make-vector n nil))
         (handled (make-vector n nil))
         (reported (make-vector n nil))
         (cases '())
         (moved '()))
    (dotimes (i n) (aset ends i (plist-get (aref flat i) :last)))
    ;; 1–3: a formula after the lines of a quotation — at the beginning
    ;; of a sentence, or inside one (after „… rig །“ the cascade saw no
    ;; end of a sentence)
    (cl-loop
     for i from 1 below n
     for segment = (aref flat i)
     for text = (plist-get segment :text)
     do (when (and (not (aref handled i)) (bcat-quotation--formula-p text))
          (let* ((quotation (bcat-quotation--quotation flat (1- i)))
                 (run (car quotation))
                 (ended (cdr quotation)))
            (if (null run)
                ;; inside a sentence a formula with no line before it is
                ;; that sentence's own („… min pa / zhes bya ba la /“)
                (when (plist-get segment :first)
                  (push (bcat-quotation--case 'no-line segment) cases))
              (let* ((clear (bcat-quotation--clear-formula-p text))
                     (closes (bcat-quotation--closes-p text))
                     ;; a formula that leads on: up to the closing mark
                     (chain (and clear (not closes) (bcat-quotation--chain flat i)))
                     ;; without one the sentence ends with the formula —
                     ;; a unit of formula and explanation that does not
                     ;; close has nothing to cut at: to its old end
                     (stay (if (or clear closes)
                               i
                             (let ((k i)) (while (not (aref ends k)) (setq k (1+ k))) k)))
                     ;; the lines in the formula's own Section
                     (own (cl-remove-if-not
                           (lambda (k) (equal (plist-get (aref flat k) :section)
                                              (plist-get segment :section)))
                           run))
                     (part (and own (not (equal own run)) own))
                     (tries (delq nil (list (and chain (list run chain))
                                            (list run stay)
                                            (and part chain (list part chain))
                                            (and part (list part stay)))))
                     (done nil)
                     (held '()))
                (while (and tries (not done))
                  (let* ((try (pop tries))
                         (result (bcat-quotation--try flat ends (car try) (cadr try))))
                    (if (eq 'ok (car result))
                        (setq done (append try (cdr result)))
                      (push (cons (car try) result) held))))
                (when done
                  (pcase-let ((`(,lines ,end ,start ,cut ,final ,boundary) done))
                    (when boundary
                      ;; the Section begins where the sentence begins
                      (let ((label (plist-get (aref flat boundary) :section)))
                        (push (list label (plist-get (aref flat boundary) :seg)
                                    (plist-get (aref flat start) :seg))
                              moved)
                        (cl-loop for k from start below boundary
                                 do (aset flat k (plist-put (copy-sequence (aref flat k))
                                                            :section label)))))
                    (bcat-quotation--bind ends start cut end)
                    ;; the formulas and lines of a chain are done with it;
                    ;; what follows a formula that stays is looked at
                    (cl-loop for k from start to (if (eq end stay) i end)
                             do (aset handled k t))
                    (when (eq lines run)
                      (when ended
                        (push (bcat-quotation--case 'ended (aref flat ended)) cases))
                      (let ((uneven (bcat-quotation--uneven flat run)))
                        (when uneven
                          (push (bcat-quotation--case 'uneven uneven
                                                      :syllables (car (plist-get uneven :lengths))
                                                      :others (car (bcat-quotation--common flat run)))
                                cases))))
                    (when final
                      (push (bcat-quotation--case 'final final) cases))
                    (cond
                     ((and clear (not closes) (eq end i))
                      (push (bcat-quotation--case
                             'leads-on segment
                             :next (and (< (1+ i) n) (plist-get (aref flat (1+ i)) :text)))
                            cases))
                     ((and (not clear) (not closes))
                      (push (bcat-quotation--case 'fused segment :lines (length lines)) cases)))))
                ;; what was in the way of the whole quotation
                (unless (and done (eq (car done) run))
                  (let* ((whole (cl-remove-if-not (lambda (h) (eq (car h) run)) held))
                         (kind (lambda (k) (cl-find k whole :key #'cadr)))
                         (empties (funcall kind 'empties)))
                    (cond
                     (empties
                      (let ((boundary (nth 2 empties)))
                        (aset reported boundary t)
                        (push (bcat-quotation--case
                               'section (aref flat boundary)
                               :empties (plist-get (aref flat (1- boundary)) :section)
                               :before (plist-get (aref flat (1- boundary)) :text))
                              cases)))
                     ((funcall kind 'sections)
                      (push (bcat-quotation--case 'section segment) cases))
                     ((and (not done) (funcall kind 'protected))
                      (push (bcat-quotation--case 'protected segment) cases))))))))))
    ;; 4: lines of one length with no formula after them — wherever they
    ;; stand in the old sentences (the first one after what leads to
    ;; them, the last one, on „… rig །“, before the explanation)
    (let ((i 0))
      (while (< i n)
        (let ((segment (aref flat i)))
          (if (or (aref handled i) (not (bcat-quotation--line-p segment)))
              (setq i (1+ i))
            (let ((j i)
                  (lengths (plist-get segment :lengths))
                  (common nil))
              (while (let ((next (and (< (1+ j) n) (aref flat (1+ j)))))
                       (and next (bcat-quotation--line-p next) (not (aref handled (1+ j)))
                            (equal (plist-get next :section) (plist-get segment :section))
                            (setq common (cl-intersection lengths (plist-get next :lengths)))))
                (setq lengths common
                      j (1+ j)))
              (when (and (> j i)
                         ;; lines before a formula are that formula's
                         (not (and (< (1+ j) n)
                                   (bcat-quotation--formula-p (plist-get (aref flat (1+ j)) :text)))))
                (let ((run (number-sequence i j)))
                  (cond
                   ((bcat-quotation--fixed flat i j)
                    (when (eq 'protected (bcat-quotation--fixed flat i j))
                      (push (bcat-quotation--case 'protected segment) cases)))
                   ((and (bcat-quotation--verse-length-p lengths)
                         (cl-notany (lambda (k) (bcat-quotation--final-p (plist-get (aref flat k) :text)))
                                    (butlast run)))
                    (pcase-let ((`(,start ,cut ,final) (bcat-quotation--lead flat ends run)))
                      (bcat-quotation--bind ends start cut j)
                      (when final (push (bcat-quotation--case 'final final) cases))))
                   ;; not clearly a verse: named where each line is a
                   ;; sentence (the end of a sentence of prose and the
                   ;; next one have the same length often enough) — a
                   ;; sentence as it is NOW, so that a second division
                   ;; names what the first one named
                   ((cl-every (lambda (k) (and (aref ends k)
                                               (or (= k 0) (aref ends (1- k)))))
                              run)
                    (push (bcat-quotation--case 'lines segment :lines (1+ (- j i))
                                                :syllables (car (sort (copy-sequence lengths) #'<)))
                          cases)))))
              (setq i (1+ j)))))))
    ;; a Section that still begins between two lines (no formula after
    ;; them, or sentences held in place): the lines stay on their sides,
    ;; the place is named
    (cl-loop for i from 1 below n
             for segment = (aref flat i)
             for before = (aref flat (1- i))
             do (when (and (not (aref reported i))
                           (not (equal (plist-get segment :section) (plist-get before :section)))
                           (bcat-quotation--line-p segment) (bcat-quotation--line-p before)
                           (not (bcat-quotation--final-p (plist-get before :text)))
                           (<= (bcat-quotation--distance (plist-get before :lengths)
                                                         (plist-get segment :lengths))
                               1))
                  (push (bcat-quotation--case 'section segment :before (plist-get before :text))
                        cases)))
    ;; the sentences, each with a number
    (let* ((old (mapcar (lambda (s) (cons (plist-get s :sent-num) (mapcar #'car (plist-get s :segs))))
                        sentences))
           (top (apply #'max 0 (mapcar #'car old)))
           (used (make-hash-table))
           (new '())
           (current '())
           (changed 0))
      (dotimes (i n)
        (push (aref flat i) current)
        (when (aref ends i)
          (let* ((segments (nreverse current))
                 (from (delete-dups (mapcar (lambda (s) (plist-get s :old)) segments)))
                 (free (cl-find-if-not (lambda (num) (gethash num used)) from))
                 (num (or free (setq top (1+ top))))
                 (pairs (mapcar (lambda (s) (cons (plist-get s :seg) (plist-get s :text))) segments)))
            (puthash num t used)
            (unless free
              (push (list :kind 'number :sent-num num :segment (plist-get (car segments) :seg)
                          :section-label (plist-get (car segments) :section)
                          :text (plist-get (car segments) :text)
                          :after (plist-get (car new) :sent-num))
                    cases))
            (unless (equal (cdr (assq num old)) (mapcar #'car pairs))
              (setq changed (1+ changed)))
            (push (list :sent-num num
                        :section-label (plist-get (car segments) :section)
                        :segs pairs :from from)
                  new)
            (setq current '()))))
      (setq new (nreverse new))
      (list :sentences new
            ;; a place in a sentence he has decided is not named again
            :cases (sort (cl-remove-if (lambda (c) (memql (plist-get c :sent-num) decided))
                                       (nreverse cases))
                         (lambda (a b) (< (plist-get a :segment) (plist-get b :segment))))
            :changed changed
            :removed (cl-remove-if (lambda (num) (gethash num used)) (mapcar #'car old))
            :moved (nreverse moved)))))

;; ----------------------------------------------------------------------------
;; A cascade file
;; ----------------------------------------------------------------------------

(defun bcat-quotation--bare (label)
  "The Section LABEL without the word: „Section IX.64“ → „IX.64“."
  (replace-regexp-in-string "\\`Section[ \t]+" "" (or label "")))

(defun bcat-quotation--analysed-sections (file sentences)
  "The Section labels of the cascade FILE (its SENTENCES) whose
commentary document is analysed: it has the translation of one of the
Section's segments („⟦1881⟧ If one asks …“).  A document that is only
the rump holds no sentence in place."
  (when (require 'bcat-commentary nil t)
    (let ((labels (delete-dups (delq nil (mapcar (lambda (s) (plist-get s :section-label))
                                                 sentences)))))
      (cl-remove-if-not
       (lambda (label)
         (let ((doc (ignore-errors (bcat-commentary-file label file))))
           (and doc (file-readable-p doc)
                (with-temp-buffer
                  (insert-file-contents doc)
                  (cl-loop for s in sentences
                           thereis (and (equal label (plist-get s :section-label))
                                        (cl-loop for pair in (plist-get s :segs)
                                                 thereis (progn
                                                           (goto-char (point-min))
                                                           (re-search-forward
                                                            (format "^⟦%d⟧[ \t]+[^ \t\n]" (car pair))
                                                            nil t)))))))))
       labels))))

(defun bcat-quotation-decided (file)
  "What he has decided by hand in the cascade FILE, in order: ((NUMBERS .
NOTE) …) — one entry for every line „#+CAT_SENTENCE_DECIDED: 355 356
1018 — why“ in the head of the file (before its first heading): NUMBERS
the sentences of the decision, NOTE his words after the dash, or nil."
  (when (and file (file-readable-p file))
    (with-temp-buffer
      (insert-file-contents file)
      (goto-char (point-min))
      (let ((end (save-excursion (if (re-search-forward "^\\*+ " nil t) (match-beginning 0) (point-max))))
            (out '()))
        (while (re-search-forward
                "^#\\+CAT_SENTENCE_DECIDED:[ \t]*\\([0-9][0-9 ,\t]*\\)\\(?:[—–:-]+[ \t]*\\(.*?\\)\\)?[ \t]*$"
                end t)
          (let ((note (match-string 2)))
            (push (cons (mapcar #'string-to-number (split-string (match-string 1) "[ ,\t]+" t))
                        (and note (not (string-blank-p note)) note))
                  out)))
        (nreverse out)))))

(defun bcat-quotation-plan (file &optional redo)
  "The plan for dividing the cascade FILE at its quotations — nothing is
written: the result of `bcat-quotation-divide' and :file FILE, :old its
sentences as they are, :protected the Sections (bare labels: \"IX.64\")
in which a change was held back because their commentary document is
analysed, :refetch the analysed Sections that change, :decided what he
has decided by hand (`bcat-quotation-decided' — these sentences are
held).  REDO: the
analysed Sections to divide anew all the same — a list of labels, or t
for all."
  (let* ((sentences (bcat-sentence--sentences file))
         (analysed (bcat-quotation--analysed-sections file sentences))
         (redo (if (listp redo) (mapcar #'bcat-quotation--bare redo) redo))
         (kept (cond ((eq redo t) nil)
                     (t (cl-remove-if (lambda (label) (member (bcat-quotation--bare label) redo))
                                      analysed))))
         (protected (cl-loop for s in sentences
                             when (member (plist-get s :section-label) kept)
                             collect (plist-get s :sent-num)))
         (decided (bcat-quotation-decided file))
         (result (bcat-quotation-divide sentences protected (apply #'append (mapcar #'car decided))))
         (old (mapcar (lambda (s) (cons (plist-get s :sent-num) (mapcar #'car (plist-get s :segs))))
                      sentences))
         (labels (lambda (items)
                   (delete-dups (mapcar (lambda (item) (bcat-quotation--bare (plist-get item :section-label)))
                                        items)))))
    (append result
            (list :file file
                  :old sentences
                  :decided decided
                  :protected (funcall labels (cl-remove-if-not
                                              (lambda (c) (eq 'protected (plist-get c :kind)))
                                              (plist-get result :cases)))
                  :refetch (funcall labels
                                    (cl-remove-if-not
                                     (lambda (s)
                                       (and (member (plist-get s :section-label) analysed)
                                            (not (equal (cdr (assq (plist-get s :sent-num) old))
                                                        (mapcar #'car (plist-get s :segs))))))
                                     (plist-get result :sentences)))))))

(defun bcat-quotation--backup (file)
  "Copy FILE to archiv/ beside it, date and time in the name („savbh-9-cat
2026-12-03 1502.org“ — as the handouts that are replaced); the copy."
  (let* ((dir (expand-file-name "archiv" (file-name-directory (expand-file-name file))))
         (stem (format "%s %s" (file-name-base file) (format-time-string "%Y-%m-%d %H%M")))
         (ext (or (file-name-extension file t) ""))
         (target (expand-file-name (concat stem ext) dir))
         (n 1))
    (make-directory dir t)
    (while (file-exists-p target)
      (setq n (1+ n)
            target (expand-file-name (format "%s-%d%s" stem n ext) dir)))
    (copy-file file target nil t)
    target))

(defun bcat-quotation--place-sections (sentences)
  "In the current buffer — a cascade whose sentence headings are set —
move every Section heading that does not stand right before the heading
of the first of SENTENCES with its label to there: the heading line, its
property drawer and, where two empty lines stand before it, one of them
\(so the empty lines stay as they were on both sides)."
  (let ((seen '())
        (case-fold-search nil))
    (dolist (sentence sentences)
      (let ((label (plist-get sentence :section-label))
            (num (plist-get sentence :sent-num)))
        (when (and label (not (member label seen)))
          (push label seen)
          (goto-char (point-min))
          (when (re-search-forward (format "^\\*\\{1,2\\} %s[ \t]*$" (regexp-quote label)) nil t)
            (let* ((heading (line-beginning-position))
                   (begin (if (and (> heading 3)
                                   (string= "\n\n\n" (buffer-substring (- heading 3) heading)))
                              (1- heading)
                            heading))
                   (end (progn
                          (forward-line 1)
                          (when (looking-at ":PROPERTIES:[ \t]*\n")
                            (re-search-forward "^:END:[ \t]*\n" nil t))
                          (point))))
              (unless (looking-at (format "\\*+ Sentence %d[ \t]*$" num))
                (unless (looking-at "\\*+ ")
                  (user-error "%s: unter der Überschrift steht mehr als ihre Eigenschaften — nichts geändert"
                              label))
                (let ((block (delete-and-extract-region begin end)))
                  (goto-char (point-min))
                  (unless (re-search-forward (format "^\\*+ Sentence %d[ \t]*$" num) nil t)
                    (user-error "Satz %d nicht gefunden — nichts geändert" num))
                  (goto-char (line-beginning-position))
                  (insert block))))))))))

(defun bcat-quotation--shape (sentences)
  "SENTENCES as (NUMBER SECTION-LABEL SEGMENT …) lists."
  (mapcar (lambda (s)
            (append (list (plist-get s :sent-num) (plist-get s :section-label))
                    (mapcar #'car (plist-get s :segs))))
          sentences))

(defun bcat-quotation--write (file sentences)
  "Give the cascade FILE the sentence headings of SENTENCES: the lines
„*** Sentence N“ are taken out and set — each right before the first
segment of its sentence —, and a Section heading whose first sentence
begins earlier now is moved there with its drawer
\(`bcat-quotation--place-sections'); every other byte stays.  Before
anything is written the new text is read as the tool reads it: unless
it has SENTENCES — numbers, Sections, segments —, nothing is written."
  (let ((visiting (find-buffer-visiting file)))
    (when (and visiting (buffer-modified-p visiting))
      (user-error "%s ist nicht gespeichert — erst speichern" (file-name-nondirectory file)))
    (with-temp-buffer
      (insert-file-contents file)
      (let ((coding last-coding-system-used)
            (wanted (make-hash-table))
            (stars nil)
            (case-fold-search nil))
        (dolist (s sentences)
          (puthash (car (car (plist-get s :segs))) (plist-get s :sent-num) wanted))
        ;; the headings that are there: kept where they are wanted
        (goto-char (point-min))
        (while (re-search-forward "^\\(\\*+\\) Sentence \\([0-9]+\\)[ \t]*\n" nil t)
          (let ((begin (match-beginning 0))
                (num (string-to-number (match-string 2))))
            (unless stars (setq stars (match-string 1)))
            (unless (looking-at "[ \t\n]*\\*+ Segment \\([0-9]+\\)[ \t]*$")
              (user-error "Satz %d: unter der Überschrift steht kein Segment — nichts geändert" num))
            (let ((first (string-to-number (match-string 1))))
              (if (eql num (gethash first wanted))
                  (remhash first wanted)
                (delete-region begin (point))))))
        ;; the headings that are missing
        (goto-char (point-min))
        (while (re-search-forward "^\\*+ Segment \\([0-9]+\\)[ \t]*$" nil t)
          (let ((num (gethash (string-to-number (match-string 1)) wanted)))
            (when num
              (remhash (string-to-number (match-string 1)) wanted)
              (save-excursion
                (goto-char (match-beginning 0))
                (insert (format "%s Sentence %d\n" (or stars "***") num))))))
        (unless (zerop (hash-table-count wanted))
          (user-error "Segmente nicht gefunden — nichts geändert"))
        ;; the Sections that begin with another sentence now
        (bcat-quotation--place-sections sentences)
        ;; read as the tool reads it
        (let* ((text (buffer-string))
               (read (with-temp-buffer
                       (insert text)
                       (org-mode)
                       (tibetan-cascade--collect-sentences))))
          (unless (equal (bcat-quotation--shape sentences) (bcat-quotation--shape read))
            (user-error "%s ließe sich danach nicht so lesen wie geplant — nichts geändert"
                        (file-name-nondirectory file))))
        (let ((coding-system-for-write (or coding 'utf-8-unix)))
          (write-region nil nil file nil 'silent))))
    (when visiting
      (with-current-buffer visiting (revert-buffer t t t)))))

(defun bcat-quotation-resentence-file (file &optional redo)
  "Divide the cascade FILE at its quotations (REDO as in
`bcat-quotation-plan'); the plan.  Where something changes, FILE is
first copied to archiv/ beside it (:backup in the plan).  Only sentence
headings move — and the heading of a Section that began inside a
quotation, to the beginning of that quotation's sentence."
  (let ((plan (bcat-quotation-plan file redo)))
    (if (and (zerop (plist-get plan :changed)) (null (plist-get plan :moved)))
        plan
      (let ((backup (bcat-quotation--backup file)))
        (bcat-quotation--write file (plist-get plan :sentences))
        (append plan (list :backup backup))))))

;; ----------------------------------------------------------------------------
;; The report
;; ----------------------------------------------------------------------------

(defconst bcat-quotation--case-titles
  '((fused . "Marke und Erklärung in einer Shad-Einheit, die nicht schließt (… na / dang) — beim Zitat, der Satz läuft bis zu seinem alten Ende")
    (leads-on . "Marke führt weiter (… phyir / dang / bas), eine schließende Marke folgt nicht — beim Zitat, der nächste Satz beginnt danach")
    (section . "Section beginnt mitten im Zitat — nicht verschoben, die Zeilen bleiben auf ihren Seiten")
    (no-line . "Marke ohne Zeile davor — nicht geändert")
    (lines . "Gleich lange Zeilen ohne Marke, kein klarer Vers — nicht verbunden")
    (uneven . "Zeile anderer Länge direkt vor dem Zitat — nicht dazugenommen")
    (ended . "Satzschluss gleicher Länge direkt vor dem Zitat — nicht dazugenommen")
    (final . "Einzelne Zeile nach einem Satzschluss im selben Satz — Hinführung nicht abgetrennt"))
  "The kinds of cases that are his to check, in the order of the report,
each with its heading.")

(defun bcat-quotation--ranges (numbers)
  "NUMBERS (ascending) as text, runs of three and more drawn together:
„798–802, 804, 805“."
  (let ((out '()) (start nil) (prev nil))
    (dolist (num (append numbers '(nil)))
      (cond
       ((null start) (setq start num))
       ((and num (= num (1+ prev))))
       (t (push (cond ((= start prev) (number-to-string start))
                      ((= (1+ start) prev) (format "%d, %d" start prev))
                      (t (format "%d–%d" start prev)))
                out)
          (setq start num)))
      (setq prev num))
    (string-join (nreverse out) ", ")))

(defun bcat-quotation--words (sentence &optional limit)
  "The text of SENTENCE for the report: its shad units with „ | “ between
them, at most LIMIT (6) of them."
  (let* ((texts (mapcar #'cdr (plist-get sentence :segs)))
         (limit (or limit 6))
         (shown (cl-subseq texts 0 (min limit (length texts)))))
    (concat (string-join (mapcar #'string-trim shown) " | ")
            (if (> (length texts) limit) (format " | … (+%d)" (- (length texts) limit)) ""))))

(defun bcat-quotation-report (plan &optional file)
  "The report on PLAN (of `bcat-quotation-plan') for the cascade FILE, as
org text: the numbers, the list to check — every case with the
sentence it stands in now, Section and words —, what he has decided by
hand (:decided — each decision with his words and the sentences as they
are), the Sections that begin elsewhere, and every sentence that changes
with the old ones it is made of."
  (let* ((file (or file (plist-get plan :file)))
         (old (plist-get plan :old))
         (old-shape (mapcar (lambda (s) (cons (plist-get s :sent-num) (mapcar #'car (plist-get s :segs))))
                            old))
         (new (plist-get plan :sentences))
         (cases (plist-get plan :cases))
         (of-kind (lambda (kind) (cl-remove-if-not (lambda (c) (eq kind (plist-get c :kind))) cases)))
         (to-check (cl-remove-if-not (lambda (c) (assq (plist-get c :kind) bcat-quotation--case-titles))
                                     cases))
         (changed (cl-remove-if (lambda (s) (equal (cdr (assq (plist-get s :sent-num) old-shape))
                                                   (mapcar #'car (plist-get s :segs))))
                                new))
         ;; a place: the sentence its segment stands in NOW (the number
         ;; it had may be gone) and the Section that sentence is in
         (place (lambda (item)
                  (let ((sentence (cl-find-if (lambda (s) (assq (plist-get item :segment)
                                                                (plist-get s :segs)))
                                              new)))
                    (format "Satz %d (%s), Segment %d"
                            (if sentence (plist-get sentence :sent-num) (plist-get item :sent-num))
                            (bcat-quotation--bare (plist-get (or sentence item) :section-label))
                            (plist-get item :segment))))))
    (concat
     (format "#+TITLE: Satzgrenzen an den Zitaten — %s\n" (if file (file-name-nondirectory file) ""))
     (format "#+DATE: %s\n\n" (format-time-string "%Y-%m-%d %H:%M"))
     (format "%d Sätze → %d; %d Sätze geändert.\n" (length old) (length new) (plist-get plan :changed))
     (if (plist-get plan :removed)
         (format "Nummern, die es nicht mehr gibt: %s.\n" (bcat-quotation--ranges (plist-get plan :removed)))
       "")
     (if (plist-get plan :protected)
         (format "Nicht neu geteilt, weil das Kommentardokument analysiert ist: %s.\n"
                 (string-join (plist-get plan :protected) ", "))
       "")
     (if (plist-get plan :refetch)
         (format "Neu abzurufen (analysiert und neu geteilt): %s.\n"
                 (string-join (plist-get plan :refetch) ", "))
       "")
     (format "\n* Zum Prüfen (%d)\n" (length to-check))
     (mapconcat
      (lambda (title)
        (let ((items (funcall of-kind (car title))))
          (if (null items)
              ""
            (concat
             (format "** %s (%d)\n" (cdr title) (length items))
             (mapconcat
              (lambda (c)
                (concat "- " (funcall place c) ": " (string-trim (plist-get c :text))
                        (pcase (plist-get c :kind)
                          ('lines (format " — %d Zeilen zu %d Silben"
                                          (plist-get c :lines) (plist-get c :syllables)))
                          ('uneven (format " — %d Silben, das Zitat %d"
                                           (plist-get c :syllables) (plist-get c :others)))
                          ('section (concat
                                     (if (plist-get c :empties)
                                         (format " — die Section davor (%s) hätte keinen Satz mehr"
                                                 (bcat-quotation--bare (plist-get c :empties)))
                                       "")
                                     (if (plist-get c :before)
                                         (concat " — davor: " (string-trim (plist-get c :before)))
                                       "")))
                          ('leads-on (if (plist-get c :next)
                                         (concat " → " (string-trim (plist-get c :next)))
                                       ""))
                          (_ ""))
                        "\n"))
              items "")))))
      bcat-quotation--case-titles "")
     (let ((items (plist-get plan :decided)))
       (if (null items)
           ""
         (concat
          (format "\n* Von Hand entschieden (%d)\n" (length items))
          "Diese Sätze bleiben, wie sie sind (Zeilen #+CAT_SENTENCE_DECIDED im Kopf der Datei); ihre Stellen stehen nicht mehr unter „Zum Prüfen“.\n"
          (mapconcat
           (lambda (item)
             (let* ((sentences (mapcar (lambda (num)
                                         (cons num (cl-find num new :key (lambda (s) (plist-get s :sent-num)))))
                                       (car item)))
                    (labels (delete-dups
                             (delq nil (mapcar (lambda (pair)
                                                 (and (cdr pair)
                                                      (bcat-quotation--bare
                                                       (plist-get (cdr pair) :section-label))))
                                               sentences)))))
               (concat (format "- Satz %s%s%s\n"
                               (mapconcat #'number-to-string (car item) ", ")
                               (if labels (format " (%s)" (string-join labels ", ")) "")
                               (if (cdr item) (concat ": " (cdr item)) ""))
                       (mapconcat (lambda (pair)
                                    (format "  %d: %s\n" (car pair)
                                            (if (cdr pair)
                                                (bcat-quotation--words (cdr pair))
                                              "(nicht in der Datei)")))
                                  sentences ""))))
           items ""))))
     (let ((items (plist-get plan :moved)))
       (if (null items)
           ""
         (concat (format "\n* Section-Anfänge verschoben (%d)\n" (length items))
                 "Die Section begann mitten in einem Zitat; sie beginnt jetzt mit dem Satz dieses Zitats.\n"
                 (mapconcat
                  (lambda (item)
                    (let ((sentence (cl-find-if (lambda (s) (assq (nth 2 item) (plist-get s :segs)))
                                                new)))
                      (format "- Section %s beginnt jetzt bei Segment %d (Satz %s), vorher bei Segment %d\n"
                              (bcat-quotation--bare (nth 0 item)) (nth 2 item)
                              (if sentence (plist-get sentence :sent-num) "—")
                              (nth 1 item))))
                  items ""))))
     (let ((items (funcall of-kind 'number)))
       (if (null items)
           ""
         (concat (format "\n* Neue Nummern (%d)\n" (length items))
                 "Mehr Sätze als alte Nummern: der neue Satz trägt eine Nummer über allen anderen.\n"
                 (mapconcat (lambda (c)
                              (format "- Satz %d (%s) steht nach Satz %s, ab Segment %d: %s\n"
                                      (plist-get c :sent-num)
                                      (bcat-quotation--bare (plist-get c :section-label))
                                      (or (plist-get c :after) "—")
                                      (plist-get c :segment) (string-trim (plist-get c :text))))
                            items ""))))
     (let ((items (funcall of-kind 'protected)))
       (if (null items)
           ""
         (concat (format "\n* Nicht neu geteilt, weil analysiert (%d)\n" (length items))
                 (mapconcat (lambda (c) (concat "- " (funcall place c) ": "
                                                (string-trim (plist-get c :text)) "\n"))
                            items ""))))
     (format "\n* Geänderte Sätze (%d)\n" (length changed))
     (mapconcat (lambda (s)
                  (format "- %d (%s) ← %s: %s\n" (plist-get s :sent-num)
                          (bcat-quotation--bare (plist-get s :section-label))
                          (bcat-quotation--ranges (plist-get s :from))
                          (bcat-quotation--words s)))
                changed ""))))

;; ----------------------------------------------------------------------------
;; The command
;; ----------------------------------------------------------------------------

;;;###autoload
(defun bcat-quotation-resentence (&optional redo)
  "Divide the sentences of the commentary cascade in this buffer at its
quotations: the quoted lines and the formula after them one sentence, a
question before them one of its own, the explanation after the formula
a new one.  Shows the report — what changes, and the places to check
that stay as they are — and asks before it writes; the file is copied
to archiv/ beside it first.  Sections whose commentary document is
analysed stay as they are; with a prefix argument REDO they are divided
too (their documents then have to be fetched again)."
  (interactive "P")
  (let* ((file (or (buffer-file-name) (user-error "Dieser Puffer hat keine Datei")))
         (redo (and redo t))
         (plan (bcat-quotation-plan file redo)))
    (with-current-buffer (get-buffer-create "*Satzgrenzen*")
      (let ((inhibit-read-only t))
        (erase-buffer)
        (insert (bcat-quotation-report plan file))
        (goto-char (point-min))
        (when (fboundp 'org-mode) (org-mode)))
      (display-buffer (current-buffer)))
    (cond
     ((zerop (plist-get plan :changed))
      (message "Satzgrenzen: nichts zu ändern"))
     ((yes-or-no-p (format "%d Sätze neu teilen (Kopie der Datei nach archiv/)? "
                           (plist-get plan :changed)))
      (let ((done (bcat-quotation-resentence-file file redo)))
        (message "Satzgrenzen: %d Sätze neu geteilt; Kopie: %s"
                 (plist-get done :changed) (plist-get done :backup)))))))

(provide 'bcat-quotation)
;;; bcat-quotation.el ends here
