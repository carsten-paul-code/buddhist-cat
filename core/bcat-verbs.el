;;; bcat-verbs.el --- Verb stems after Hill's lexicon: check the labels  -*- lexical-binding: t -*-

;;; Commentary:
;; 5.12.2026 (Prüfung der Handouts MSA IX.64/65, Ursache 3): the word
;; tables labelled verbs mechanically — „V pf.“ at ston pa, byed pa'i
;; and bsdu ba —, and bsten te was given to rten pa.  Which stem a form
;; is can be looked up: Nathan Hill's lexicon of Tibetan verb stems is
;; the table „Verbinator“ of the Steinert database, a verb per entry
;; with its present, past, future and imperative as the native
;; dictionaries give them.
;;
;;   (bcat-verbs-forms "bstan")
;;     → ((:lemma "ston" :tenses (pf fut) :paradigm ((pres "ston") …)))
;;   (bcat-verbs-check-function "ston pa" "V pf. · agent noun")
;;     → (:function "V pres. · agent noun" :finding "ston pa: „V pf.“ → …")
;;   (bcat-verbs-context-lines '("bzo ston pa dang"))
;;     → ("ston: pres. ston · pf. bstan · fut. bstan · imp. ston")
;;
;; The check is cautious: it speaks only where the table excludes the
;; label — the form is under no verb in the stem named.  A form the
;; table does not have, a function that names no stem and a verb whose
;; stems are alike are left alone.  Without the database nothing is
;; checked.

;;; Code:

(require 'cl-lib)
(require 'subr-x)

(declare-function tibetan-steinert--db "tibetan-steinert" ())
(declare-function sqlite-select "sqlite.c" (db query &optional values return-type))

(defconst bcat-verbs-source "26-Verbinator"
  "The source of the Steinert database that is Hill's lexicon.")

(defconst bcat-verbs--tenses
  '(("Present" pres "pres." "Präsens" "present")
    ("Past" pf "pf." "Perfekt" "perfect")
    ("Future" fut "fut." "Futur" "future")
    ("Imperative" imp "imp." "Imperativ" "imperative"))
  "The stems of a verb: the word of the lexicon's line, the symbol, the
label of the word tables, the German name, the English word of a running
text — in the order of a paradigm.")

(defconst bcat-verbs--label-tenses
  '(("pf" . pf) ("perf" . pf) ("pres" . pres) ("prs" . pres) ("fut" . fut)
    ("imp" . imp) ("imper" . imp) ("ipv" . imp))
  "What a function writes after „V “ for a stem, and the stem.")

(defconst bcat-verbs--label-regexp
  (concat "\\(?:\\`\\|[^[:alpha:]]\\)V \\("
          (regexp-opt (mapcar #'car bcat-verbs--label-tenses))
          "\\)\\.")
  "The label of a stem in a function: „V pf.“ (group 1 the stem's word).")

(defconst bcat-verbs--after-stem
  '("pa" "ba" "po" "bo" "pa'i" "ba'i" "pas" "bas" "par" "bar" "pa'o" "ba'o"
    "pa'ang" "ba'ang" "pa'am" "ba'am"
    "ni" "la" "na" "nas" "las" "dang" "kyi" "gyi" "gi" "yi" "kyis" "gyis" "gis" "yis"
    "te" "ste" "de" "cing" "zhing" "shing" "kyang" "yang" "tu" "du" "su" "ru"
    "go" "ngo" "do" "no" "mo" "ro" "lo" "so" "to" "'o" "rnams" "dag")
  "The syllables that follow a verb in a word of the table: nominaliser,
case and converb particles, the final particle.")

(defvar bcat-verbs--index nil
  "The table: a hash of form → its entries, each (LEMMA . PARADIGM) with
PARADIGM an alist of stem → forms; nil before it is loaded
\(`bcat-verbs-index').")

(defun bcat-verbs--tense (symbol n)
  "The N-th field of the stem SYMBOL in `bcat-verbs--tenses'."
  (nth n (cl-find symbol bcat-verbs--tenses :key #'cadr)))

(defun bcat-verbs--form-variants (form)
  "The forms the lexicon writes as FORM: itself when it is a syllable,
„byo(s)“ as byo and byos; nil for anything else."
  (let ((case-fold-search nil))
    (cond ((string-match "\\`[a-z'.]+\\'" form) (list form))
          ((string-match "\\`\\([a-z'.]+\\)(\\([a-z]+\\))\\'" form)
           (let ((base (match-string 1 form)))
             (list base (concat base (match-string 2 form))))))))

(defun bcat-verbs--paradigm (gloss)
  "The paradigm of an entry of the lexicon with the text GLOSS: an alist
of stem → forms from its lines „Present: {ston} …“, nil for an entry
without such lines (a reference, an auxiliary, a note)."
  (let ((paradigm '()))
    (dolist (line (split-string (or gloss "") "\\(?:\\\\n\\|\n\\)" t))
      (when (string-match "\\`[ \t]*\\(Present\\|Past\\|Future\\|Imperative\\)[^:{]*:" line)
        (let ((tense (cadr (assoc (match-string 1 line) bcat-verbs--tenses)))
              (pos (match-end 0))
              (forms '()))
          (while (string-match "{\\([^}]*\\)}" line pos)
            (let ((at (match-beginning 0))
                  (raw (match-string 1 line)))
              (setq pos (match-end 0))
              (unless (string-match-p "unattested[ \t]*\\'" (substring line 0 at))
                (dolist (f (bcat-verbs--form-variants
                            (replace-regexp-in-string "[’ʼ]" "'" (string-trim raw))))
                  (unless (member f forms) (push f forms))))))
          (when forms
            (let ((cell (assq tense paradigm)))
              (if cell
                  (setcdr cell (delete-dups (append (cdr cell) (nreverse forms))))
                (push (cons tense (nreverse forms)) paradigm)))))))
    (nreverse paradigm)))

(defun bcat-verbs-load (rows)
  "Make ROWS — ((WYLIE GLOSS) …), entries of the lexicon as the database
has them — the table.  Returns the table."
  (let ((index (make-hash-table :test 'equal)))
    (dolist (row rows)
      (let ((paradigm (bcat-verbs--paradigm (nth 1 row))))
        (when paradigm
          (let ((entry (cons (nth 0 row) paradigm)))
            (dolist (form (delete-dups (copy-sequence (apply #'append (mapcar #'cdr paradigm)))))
              (puthash form (append (gethash form index) (list entry)) index))))))
    (setq bcat-verbs--index index)))

(defun bcat-verbs--db-rows ()
  "The entries of the lexicon from the Steinert database, or nil when
there is none."
  (ignore-errors
    (when (and (require 'tibetan-steinert nil t)
               (fboundp 'tibetan-steinert--db)
               (fboundp 'sqlite-select))
      (let ((db (tibetan-steinert--db)))
        (and db
             (sqlite-select db "SELECT wylie, gloss FROM entries WHERE source = ? ORDER BY id"
                            (list bcat-verbs-source)))))))

(defun bcat-verbs-index ()
  "The table, loaded from the database at the first call — empty when
there is no database."
  (or bcat-verbs--index
      (bcat-verbs-load (bcat-verbs--db-rows))))

(defun bcat-verbs-forms (form)
  "The verbs that have FORM, a syllable in Wylie: a plist each — :lemma
the entry's word, :tenses the stems FORM is (in the order of a
paradigm), :paradigm the entry's stems with their forms.  nil for a
form the table does not have."
  (when (and (stringp form) (not (string-empty-p form)))
    (mapcar (lambda (entry)
              (list :lemma (car entry)
                    :tenses (cl-loop for (_w symbol) in bcat-verbs--tenses
                                     when (member form (cdr (assq symbol (cdr entry))))
                                     collect symbol)
                    :paradigm (cdr entry)))
            (gethash form (bcat-verbs-index)))))

(defun bcat-verbs--dictionary-form (lemma)
  "LEMMA with its nominaliser, as the functions cite a verb: „ston pa“,
„spong ba“ — ba after ng, r, l, a vowel and the a chung, else pa."
  (concat lemma (if (string-match-p "\\(?:ng\\|[rl'aeiou]\\)\\'" lemma) " ba" " pa")))

(defun bcat-verbs-word-stem (word)
  "The verb of WORD, a word of the table in Wylie that the function
calls a verb: its last syllable before nominaliser and particles
\(`bcat-verbs--after-stem'), without a particle written onto it („bya'o“
→ bya).  nil for no word."
  (when (stringp word)
    (let ((syllables (reverse (split-string (replace-regexp-in-string "[’ʼ]" "'" word)
                                            "[ \t\n/]+" t))))
      (while (and (cdr syllables) (member (car syllables) bcat-verbs--after-stem))
        (setq syllables (cdr syllables)))
      (let ((stem (car syllables)))
        (when stem
          (if (string-match "\\`\\(.+?\\)'\\(?:i\\|o\\|ang\\|am\\)\\'" stem)
              (match-string 1 stem)
            stem))))))

(defun bcat-verbs--claimed-lemma (function)
  "The dictionary form FUNCTION gives in parentheses — „V pf. ('pong ba)“
— as (START END STEM): the span of the parentheses and the verb's last
syllable; nil when it gives none."
  (when (string-match "(\\([a-z'. ]+?\\) [pb]a)" function)
    (list (match-beginning 0) (match-end 0)
          (car (last (split-string (match-string 1 function) " " t))))))

(defun bcat-verbs--described (form entries)
  "FORM under ENTRIES (`bcat-verbs-forms') in German words: „ston:
Präsens/Imperativ von ston pa“, the verbs joined by „oder“."
  (concat form ": "
          (mapconcat (lambda (e)
                       (format "%s von %s"
                               (mapconcat (lambda (s) (bcat-verbs--tense s 3))
                                          (plist-get e :tenses) "/")
                               (bcat-verbs--dictionary-form (plist-get e :lemma))))
                     entries " oder ")))

(defun bcat-verbs-check-function (word function &optional _lang)
  "Check FUNCTION, the function of WORD in a word table („V pf. · agent
noun“), against the table.  nil when the table has nothing against it;
else a plist: :function, the function set right (nil when it cannot be
said in the label), and :finding, what was found, in German for the
status of a fetch — and what was set: :lemma, the verb cited instead,
:tenses, the stems the label names instead.

The stem: where the form is under no verb in the stem the label names,
the label becomes the stems it is („V pres.“, „V pf./fut.“ — the
imperative only where the label names it or the form is nothing else).
The verb: where the function cites a dictionary form the form is not
of, and the form is of one verb only, that verb is cited."
  (when (and (stringp word) (stringp function)
             (let ((case-fold-search nil))
               (string-match bcat-verbs--label-regexp function)))
    (let* ((from (match-beginning 1))
           (to (1+ (match-end 1)))
           (tense (cdr (assoc (match-string 1 function) bcat-verbs--label-tenses)))
           (stem (bcat-verbs-word-stem word))
           (entries (and stem (bcat-verbs-forms stem))))
      (when entries
        (let* ((all (cl-loop for (_w symbol) in bcat-verbs--tenses
                             when (cl-some (lambda (e) (memq symbol (plist-get e :tenses))) entries)
                             collect symbol))
               (new function)
               (findings '())
               (verb nil)
               (stems nil))
          ;; the verb first: its span lies behind the label's
          (let ((claim (bcat-verbs--claimed-lemma function)))
            (when (and claim
                       (not (cl-some (lambda (e)
                                       (or (equal (nth 2 claim) (plist-get e :lemma))
                                           (member (nth 2 claim) (cdr (assq 'pres (plist-get e :paradigm))))))
                                     entries)))
              (let ((lemmas (delete-dups (mapcar (lambda (e) (plist-get e :lemma)) entries)))
                    (old (substring function (nth 0 claim) (nth 1 claim))))
                (if (cdr lemmas)
                    (push (format "%s: nicht von %s (%s)" word
                                  (substring old 1 -1) (bcat-verbs--described stem entries))
                          findings)
                  (let ((right (format "(%s)" (bcat-verbs--dictionary-form (car lemmas)))))
                    (setq verb (car lemmas))
                    (setq new (concat (substring new 0 (nth 0 claim)) right
                                      (substring new (nth 1 claim))))
                    (push (format "%s: „%s“ → „%s“ (%s)" word old right
                                  (bcat-verbs--described stem entries))
                          findings))))))
          (unless (memq tense all)
            (let* ((shown (or (if (eq tense 'imp) all (remq 'imp all)) all))
                   (label (mapconcat (lambda (s) (bcat-verbs--tense s 2)) shown "/")))
              (push (format "%s: „V %s“ → „V %s“ (%s)" word
                            (substring function from to) label
                            (bcat-verbs--described stem entries))
                    findings)
              (setq stems shown)
              (setq new (concat (substring new 0 from) label (substring new to)))))
          (when findings
            (list :function (and (not (equal new function)) new)
                  :finding (string-join findings "; ")
                  :lemma verb :tenses stems)))))))

(defconst bcat-verbs--claim-words
  '(("pf." pf 2) ("perf." pf 2) ("pres." pres 2) ("fut." fut 2) ("imp." imp 2)
    ("perfect" pf 4) ("past" pf 4) ("present" pres 4) ("future" fut 4) ("imperative" imp 4)
    ("Perfekt" pf 3) ("Präsens" pres 3) ("Futur" fut 3) ("Imperativ" imp 3))
  "What a running text writes for a stem where it says of which verb a
form is: the word, the stem, and the field of `bcat-verbs--tenses' that
writes a stem the same way (the label, the English word, the German
name).")

(defconst bcat-verbs--claim-regexp
  (concat "/\\([a-z' ]+\\)/"
          "\\(?: (\\| \\(?:is\\|ist\\) \\(?:\\(?:the\\|a\\|das\\|ein\\) \\)?\\(?:[[:alpha:]]+ \\)?\\)"
          "\\(" (regexp-opt (mapcar #'car bcat-verbs--claim-words)) "\\)"
          "\\(?: stem\\)? \\(?:of\\|von\\) /\\([a-z' ]+\\)/")
  "Where a running text says of which verb a Tibetan form is: the form
in its strokes (group 1), then — in a parenthesis, or after „is (the)“ —
the stem's word (group 2) and „of“ with the verb in its strokes (group
3): „/bstan/ (pf. of /ston pa/“, „/bstan/ is the passive perfect of
/ston/“.  Narrow on purpose: a verb named without strokes or further
from its form is not looked at.")

(defun bcat-verbs--with-verb (cited stem lemma)
  "CITED, a verb as a text cites it („rab tu \\='chad pa“, „rten“), with
LEMMA for its verb STEM: the words before the verb stay, and it has its
nominaliser where CITED has one.  nil when CITED is not „[words] STEM
[pa/ba]“."
  (let* ((syllables (split-string cited " " t))
         (nominal (and (cdr syllables) (member (car (last syllables)) '("pa" "ba")) t))
         (before (butlast syllables (if nominal 2 1))))
    (when (equal stem (car (last syllables (if nominal 2 1))))
      (string-join (append before (list (if nominal (bcat-verbs--dictionary-form lemma) lemma)))
                   " "))))

(defun bcat-verbs-check-claims (text)
  "Check what TEXT, a running text of an analysis, says of which verb a
Tibetan form is (`bcat-verbs--claim-regexp') against the table — the
judgement is that of the word tables (`bcat-verbs-check-function').  nil
when the table has nothing against TEXT; else a plist: :text, TEXT with
verb and stem set right (nil when nothing could be set), and :findings,
what was found, a line each in German for the status of a fetch.

6.12., MSA IX.65: „/bstan/ (pf. of /'chad pa/)“ and „/bsten te/ (perfect
of /rten/)“ in the notes.  The stem is written as the text writes stems
\(„pf.“, „perfect“, „Perfekt“); the rest stays word for word."
  (when (and (stringp text) (string-search "/" text))
    (let ((case-fold-search nil) (pos 0) (from 0) (out '()) (findings '()) (changed nil))
      (while (string-match bcat-verbs--claim-regexp text pos)
        ;; everything of the match first: the checks below match on their own
        (let* ((end (match-end 0))
               (word (match-string 1 text))
               (tb (match-beginning 2)) (te (match-end 2))
               (lb (match-beginning 3)) (le (match-end 3))
               (style (cdr (assoc (match-string 2 text) bcat-verbs--claim-words)))
               (cited (match-string 3 text))
               (claimed (bcat-verbs-word-stem cited))
               (result (and claimed
                            (bcat-verbs-check-function
                             word (format "V %s (%s)" (bcat-verbs--tense (car style) 2)
                                          (bcat-verbs--dictionary-form claimed))))))
          (setq pos end)
          (when result
            (let* ((tenses (plist-get result :tenses))
                   (verb (and (plist-get result :lemma)
                              (bcat-verbs--with-verb cited claimed (plist-get result :lemma))))
                   (stem-word (if tenses
                                  (mapconcat (lambda (s) (bcat-verbs--tense s (cadr style))) tenses "/")
                                (substring text tb te))))
              (if (not (or tenses verb))
                  (push (plist-get result :finding) findings)
                (let ((new (concat stem-word (substring text te lb) (or verb cited)))
                      (stem (bcat-verbs-word-stem word)))
                  (push (format "%s: „%s/“ → „%s/“ (%s)" word (substring text tb le) new
                                (bcat-verbs--described stem (bcat-verbs-forms stem)))
                        findings)
                  (push (substring text from tb) out)
                  (push new out)
                  (setq from le changed t)))))))
      (when findings
        (list :text (and changed
                         (apply #'concat (nreverse (cons (substring text from) out))))
              :findings (nreverse (delete-dups findings)))))))

(defun bcat-verbs--plain-forms (forms)
  "FORMS as a classical text writes them: without the da drag (bstand
is bstan, yind is yin), each once."
  (delete-dups (mapcar (lambda (f)
                         (if (string-match "\\`\\(.+[nrl]\\)d\\'" f) (match-string 1 f) f))
                       forms)))

(defun bcat-verbs-context-lines (wylies &optional limit)
  "The stems of the verbs in WYLIES, the lines of a text in Wylie, for a
request: a line per verb whose stems differ — „ston: pres. ston · pf.
bstan · fut. bstan · imp. ston“, the forms the dictionaries differ on
with a stroke —, in the order of the text, a verb once; at most LIMIT
lines (twelve).

Only what stands as a verb: a syllable before a nominaliser or a
particle (`bcat-verbs--after-stem'), with a particle written onto it,
or at the end of its line — „ston pa“, not the ston of „ston zla“.  And
only under the verb that has the form as the first of a stem: rtag is
a rare present of rtog, and „rtag tu“ is no verb."
  (let ((lines '()) (seen '()))
    (dolist (wylie wylies)
      (let ((syllables (split-string (replace-regexp-in-string "[’ʼ]" "'" (or wylie ""))
                                     "[ \t\n/]+" t)))
        (while syllables
          (let* ((syllable (pop syllables))
                 (stem (bcat-verbs-word-stem syllable)))
            (when (and (not (member syllable bcat-verbs--after-stem))
                       (or (null syllables)
                           (member (car syllables) bcat-verbs--after-stem)
                           (not (equal stem syllable))))
              (dolist (entry (bcat-verbs-forms stem))
                (let ((paradigm (cl-loop for (_w symbol label) in bcat-verbs--tenses
                                         for forms = (bcat-verbs--plain-forms
                                                      (cdr (assq symbol (plist-get entry :paradigm))))
                                         when forms collect (cons label forms)))
                      (lemma (plist-get entry :lemma)))
                  (when (and (not (member lemma seen))
                             (cl-some (lambda (p) (equal stem (cadr p))) paradigm)
                             (cdr (delete-dups (mapcar #'cdr (copy-sequence paradigm)))))
                    (push lemma seen)
                    (push (concat lemma ": "
                                  (mapconcat (lambda (p) (concat (car p) " " (string-join (cdr p) "/")))
                                             paradigm " · "))
                          lines)))))))))
    (let ((all (nreverse lines)))
      (cl-subseq all 0 (min (length all) (or limit 12))))))

(provide 'bcat-verbs)
;;; bcat-verbs.el ends here
