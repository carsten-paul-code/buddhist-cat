;;; bcat-concepts.el --- The key concepts of a passage in the language of its condensed  -*- lexical-binding: t; -*-

;;; Commentary:
;; Carsten 5.12.2026: „ja, condensed durchgängig deutsch“.  The condensed
;; of a passage is written in German whatever the class reads in
;; \(`bcat-analysis-overview-language').  Its last part, the key concepts
;; of the passage (4.12., `bcat-export--with-key-concepts'), is put
;; together from what the analyses note at their segments — in the
;; language of the class, English in all four classes: a German document
;; ended in a page of English.
;;
;; ONE small request per passage puts that list into the language of the
;; condensed:
;;   - it is given the list as the condensed would print it, numbered,
;;     without the tool's links to the zettels;
;;   - it answers, per entry, with the note and with what stands in
;;     parentheses after the term — never with the terms at the head of
;;     an entry: those stay as the analyses and the linking to the zettels
;;     (bcat-zettel.el) left them;
;;   - the answer is kept beside those of the sentence file
;;     \(analysis/.answers/<lead>-concepts.eld) and holds as long as the
;;     list is the same — a note changed, an entry more, and it is asked
;;     about again; links set anew change nothing;
;;   - an answer that does not cover the list is not kept.  The list then
;;     stands in the condensed as it was fetched.
;; The analyses themselves are not touched and need no new fetch.
;;
;; When: with C-c u G, once all of a passage is in and BEFORE its PDFs
;; \(`bcat-concepts-hold', asked by `bcat-export-after-fetch') — the
;; condensed goes onto the device once, in German; a request that brings
;; nothing does not hold the PDFs back.  Off with `bcat-concepts-auto'.
;; For a passage fetched before 5.12., or whose request brought nothing:
;; M-x bcat-concepts in its sentence file (asks first).  C-c u H and
;; C-c u L ask nothing: they print the answer that is kept, or the list
;; as it is.
;;
;; Only for the handout in two parts (`bcat-handout-layout'): in the old
;; layout the concepts stand at their segments, in the language of the
;; handout.

;;; Code:

(require 'cl-lib)
(require 'subr-x)
(require 'bcat-sentence)
(require 'bcat-analysis)
(require 'bcat-export)
(require 'bcat-handout)

(declare-function bcat-status-step "bcat-status" (file key text))
(declare-function tibetan-discussion--submit "tibetan-translation-discussion" (kind file prompts land &optional fail))
(declare-function tibetan-discussion-paper--temp-source-p "tibetan-discussion-paper" (file))

(defcustom bcat-concepts-auto t
  "Non-nil: C-c u G ends, before the PDFs of a passage, with ONE request
more that puts its key concepts into the language of its condensed
\(`bcat-analysis-overview-language') — where the analyses note them in
another, and no answer is kept for the list as it is.  nil: the list
stands in the condensed as it was fetched; M-x bcat-concepts asks on
demand."
  :type 'boolean
  :group 'buddhist-cat)

;; ----------------------------------------------------------------------------
;; The list
;; ----------------------------------------------------------------------------

(defun bcat-concepts--plain (text)
  "TEXT without links to zettels: [[denote:ID][term]] → term.  They are
the tool's; the request and the key of its answer do not depend on them."
  (replace-regexp-in-string "\\[\\[denote:[^]\n]+\\]\\[\\([^]\n]+\\)\\]\\]" "\\1" text t))

(defun bcat-concepts--entries (handout)
  "The key concepts of the passage of HANDOUT (`bcat-handout-text'), its
entries — nil when their notes are written in the language of the
condensed already, or there are none."
  (and handout
       (not (equal (plist-get handout :lang) bcat-analysis-overview-language))
       (plist-get handout :concept-entries)))

;; ----------------------------------------------------------------------------
;; The request
;; ----------------------------------------------------------------------------

(defconst bcat-concepts--schema
  "{\"concepts\": [{\"n\": 1, \"paren\": \"…\", \"note\": \"…\"}]}"
  "The JSON contract of the request (`bcat-concepts-system-prompt').")

(defun bcat-concepts-system-prompt ()
  "The system prompt of the request — the same for every passage and
every language, so the prompt cache stays warm."
  (concat
   "You are given the key concepts of one passage of a classical Indian or Tibetan text, as a university reading class noted them: numbered entries. An entry is a term of the original in *bold* or /italics/ — sometimes several, joined by „·“ —, optionally followed by something in parentheses, then a colon and a note. An entry may also be a note without a term at its head. Put the notes into the language named in the first line, for the same readers. Answer with ONE JSON object and nothing else (no prose, no code fence):\n\n"
   bcat-concepts--schema
   "\n\nRules:\n"
   "- One object per entry, in the order given; n is the number of the entry. Leave none out, add none, merge none.\n"
   "- note: the note of the entry — what follows the colon after its head; for an entry without a term at its head, the whole entry — in the language named. Translate it faithfully and completely: add nothing, drop nothing, correct nothing, bring in nothing from general knowledge.\n"
   "- Terms of the original (Sanskrit, Tibetan, Pāli, Chinese), proper names and titles of works stay exactly as they are written, with their diacritics and their markup (*bold*, /italics/). A rendering of a term that the note gives in quotation marks is rendered in the language named, in quotation marks of that language.\n"
   "- paren: what stands in the parentheses after the term, without the parentheses. A term of the original there stays exactly as it is; a rendering or a remark is put into the language named. \"\" when the entry has no parentheses.\n"
   "- The terms at the head of an entry are not repeated in the answer.\n"
   "- Plain prose in the register of the notes; nothing about yourself or your method.\n"
   "- JSON escaping: only \\\" and \\\\ — never a backslash before an apostrophe."))

(defun bcat-concepts-user-prompt (handout)
  "The user prompt of the request for the key concepts of HANDOUT: the
language of the condensed and the entries, numbered, as the condensed
would print them, without links."
  (let ((entries (bcat-concepts--entries handout)) (n 0))
    (concat
     (format "Language: %s\nEntries: %d\n\n"
             (bcat-analysis--language bcat-analysis-overview-language) (length entries))
     (mapconcat (lambda (entry)
                  (format "%d. %s\n" (cl-incf n)
                          (bcat-concepts--plain (bcat-handout-concepts-text (list entry)))))
                entries "\n")
     "\nPut the notes into the language named now.")))

(defun bcat-concepts--read (response count)
  "The answer in Claude's RESPONSE for a list of COUNT entries, as
\((PAREN . NOTE) …) in their order — PAREN nil when it gives none —, or
nil when it does not cover the list: no JSON, an entry missing, a note
empty."
  (let* ((object (bcat-analysis-read-object response))
         (given (and object (append (alist-get 'concepts object) nil)))
         (text (lambda (item key)
                 (let ((v (and (consp item) (alist-get key item))))
                   (and (stringp v) (not (string-empty-p (string-trim v))) (string-trim v)))))
         (number (lambda (item)
                   (let ((v (and (consp item) (alist-get 'n item))))
                     (cond ((integerp v) v)
                           ((stringp v) (string-to-number v)))))))
    (when (and given (= (length given) count))
      (let ((out (cl-loop for i from 1 to count
                          for item = (cl-find-if (lambda (g) (equal i (funcall number g))) given)
                          for note = (funcall text item 'note)
                          while note
                          collect (cons (funcall text item 'paren) note))))
        (and (= (length out) count) out)))))

;; ----------------------------------------------------------------------------
;; The answer is kept
;; ----------------------------------------------------------------------------

(defun bcat-concepts--store (lead)
  "Where the answer for the key concepts of the passage of the sentence
file LEAD is kept: analysis/.answers/<its name>-concepts.eld — with the
answers of the sentence files."
  (expand-file-name (concat ".answers/" (file-name-base lead) "-concepts.eld")
                    (file-name-directory lead)))

(defun bcat-concepts--stored (lead)
  "What is kept for LEAD: (:key MD5 :lang CODE :answer LIST), or nil."
  (let ((path (bcat-concepts--store lead)))
    (when (file-readable-p path)
      (ignore-errors
        (with-temp-buffer
          (insert-file-contents path)
          (let ((data (read (current-buffer))))
            (and (listp data) (plist-get data :answer) data)))))))

(defun bcat-concepts--keep (lead key answer)
  "Keep ANSWER, given for the list with KEY, for LEAD."
  (let ((path (bcat-concepts--store lead))
        (coding-system-for-write 'utf-8-unix)
        (print-length nil) (print-level nil))
    (make-directory (file-name-directory path) t)
    (with-temp-file path
      (insert ";; Schlüsselbegriffe der Stelle in der Sprache des condensed — gilt, solange die Liste dieselbe ist; C-u M-x bcat-concepts ruft neu ab.\n")
      (prin1 (list :key key :lang bcat-analysis-overview-language :answer answer) (current-buffer))
      (insert "\n"))))

(defun bcat-concepts--key (handout)
  "What makes the key concepts of HANDOUT the same list again: its
request."
  (md5 (bcat-concepts-user-prompt handout) nil nil 'utf-8))

(defun bcat-concepts--answer (handout)
  "The answer kept for the key concepts of HANDOUT as they are now, or
nil."
  (let* ((lead (plist-get handout :lead))
         (entries (bcat-concepts--entries handout))
         (stored (and entries lead (bcat-concepts--stored lead)))
         (answer (plist-get stored :answer)))
    (and stored
         (equal (plist-get stored :key) (bcat-concepts--key handout))
         (= (length answer) (length entries))
         answer)))

(defun bcat-concepts-pending-p (handout &optional fresh)
  "Non-nil when the key concepts of the passage of HANDOUT
\(`bcat-handout-text') need a request: their notes are written in
another language than the condensed, and no answer is kept for the list
as it is now — or FRESH asks for a new one."
  (and (bcat-concepts--entries handout)
       (or fresh (not (bcat-concepts--answer handout)))
       t))

(defun bcat-concepts-text (handout)
  "The key concepts of the passage of HANDOUT in the language of the
condensed, as the list is printed — its heads as they are, the notes and
what stands in parentheses from the answer kept for the list as it is
now.  nil without such an answer, and when the notes are in that
language already: then the list is printed as it is (:concepts)."
  (let ((answer (bcat-concepts--answer handout)))
    (when answer
      (bcat-handout-concepts-text
       (cl-mapcar
        (lambda (entry given)
          (let ((entry (copy-sequence entry)))
            (if (plist-get entry :text)
                (plist-put entry :text (cdr given))
              (setq entry (plist-put entry :rest (cdr given)))
              ;; parentheses only where the entry has them
              (if (and (car given) (plist-get entry :paren))
                  (plist-put entry :paren (car given))
                entry))))
        (bcat-concepts--entries handout) answer)))))

;; ----------------------------------------------------------------------------
;; The request goes out
;; ----------------------------------------------------------------------------

(defun bcat-concepts--language-noun (code)
  "The language with the code CODE as the messages name it („ins
Deutsche“)."
  (if (equal code "de") "Deutsche" "Englische"))

(defun bcat-concepts-fetch (handout &optional done)
  "Ask for the key concepts of the passage of HANDOUT
\(`bcat-handout-text') in the language of the condensed: ONE request,
its answer kept when it covers the list (`bcat-concepts--read').  DONE,
a function of no arguments, is called once when the request has ended —
with an answer, with one that is not kept, or without any.
Asynchronous; returns non-nil when the request was queued, nil while one
for the passage is under way (DONE is then not called)."
  (let* ((lead (plist-get handout :lead))
         (count (length (bcat-concepts--entries handout)))
         (key (bcat-concepts--key handout))
         (system (bcat-concepts-system-prompt))
         (user (bcat-concepts-user-prompt handout))
         (label (or (plist-get (bcat-export-info lead) :label) (file-name-nondirectory lead)))
         (as-fetched "im condensed stehen sie wie abgerufen (M-x bcat-concepts fragt erneut)"))
    (require 'tibetan-translation-discussion)
    (message "Schlüsselbegriffe %s: Abruf (%d Begriffe, ins %s) …"
             label count (bcat-concepts--language-noun bcat-analysis-overview-language))
    (tibetan-discussion--submit
     "bcat-concepts" lead
     (lambda () (cons system user))
     (lambda (_file response)
       (let ((answer (bcat-concepts--read response count)))
         (if (not answer)
             (message "Schlüsselbegriffe %s: die Antwort deckt die Liste nicht (%d Begriffe) — nichts aufbewahrt; %s"
                      label count as-fetched)
           (bcat-concepts--keep lead key answer)
           (message "Schlüsselbegriffe %s: %d Begriffe im %sn — Entwurf, mit dem condensed prüfen"
                    label count (bcat-concepts--language-noun bcat-analysis-overview-language))))
       (when done (funcall done)))
     (lambda (_file reason)
       (message "Schlüsselbegriffe %s: kein Ergebnis (%s) — %s" label (or reason "ohne Antwort") as-fetched)
       (when done (funcall done))))))

(defun bcat-concepts-hold (lead done)
  "For `bcat-export-after-fetch': non-nil when the PDFs of the passage of
the sentence file LEAD wait for its key concepts in the language of the
condensed (`bcat-concepts-auto') — the request goes out, or is under
way, and DONE, a function of no arguments that sets the PDFs, is called
when it has ended, with or without an answer.  nil when nothing is to be
asked: the PDFs are set at once.  Never signals — the key concepts are no
reason to spoil a fetch."
  (when bcat-concepts-auto
    (condition-case err
        (let ((handout (bcat-export--two-parts lead)))
          (when (bcat-concepts-pending-p handout)
            (bcat-status-step lead :pdf "PDF folgt mit den Schlüsselbegriffen")
            (bcat-concepts-fetch handout done)
            t))
      (error (message "Schlüsselbegriffe nach C-c u G (%s): %s"
                      (file-name-nondirectory lead) (error-message-string err))
             nil))))

;;;###autoload
(defun bcat-concepts (&optional fresh)
  "M-x bcat-concepts, in a sentence file: the key concepts of its passage
in the language of the condensed (Carsten 5.12.: „condensed durchgängig
deutsch“) — ONE request, for a passage fetched before 5.12. or whose
request with C-c u G brought nothing.  Asks first, naming the passage,
the number of concepts and the request; with the answer for the list as
it is at hand it only says so.  With a prefix argument (FRESH) it is
asked for again.  The PDFs of the passage follow (C-c u H, when
`bcat-export-auto').  The result is a draft to be checked."
  (interactive "P")
  (let* ((here (or (buffer-file-name) (user-error "Dieser Puffer hat keine Datei")))
         (file (if (bcat-sentence-file-p here)
                   here
                 (user-error "M-x bcat-concepts gilt der Stelle einer Satzdatei — dort aufrufen")))
         (handout (or (bcat-export--two-parts file)
                      (user-error "%s hat kein Handout in zwei Teilen (bcat-handout-layout) — die Begriffe stehen an ihren Segmenten"
                                  (file-name-nondirectory file))))
         (lead (plist-get handout :lead))
         (label (or (plist-get (bcat-export-info lead) :label) (file-name-nondirectory lead)))
         (count (length (bcat-concepts--entries handout)))
         (language (bcat-concepts--language-noun bcat-analysis-overview-language)))
    (cond
     ((zerop count)
      (message "Schlüsselbegriffe %s: nichts zu tun — %s"
               label (if (plist-get handout :concept-entries)
                         (format "die Notizen stehen schon im %sn" language)
                       "die Stelle nennt keine")))
     ((not (bcat-concepts-pending-p handout fresh))
      (message "Schlüsselbegriffe %s: liegen im %sn vor (%d Begriffe) — C-c u H setzt das condensed; C-u M-x bcat-concepts ruft neu ab"
               label language count))
     ((y-or-n-p (format "Schlüsselbegriffe von %s ins %s — %d Begriffe, 1 Abruf? " label language count))
      (bcat-concepts-fetch
       handout
       (lambda ()
         (require 'tibetan-discussion-paper)
         (when (and bcat-export-auto
                    (not (tibetan-discussion-paper--temp-source-p lead)))
           (condition-case err
               (bcat-export-file lead)
             (error (message "C-c u H nach M-x bcat-concepts fehlgeschlagen (%s): %s"
                             (file-name-nondirectory lead) (error-message-string err)))))))))))

(provide 'bcat-concepts)
;;; bcat-concepts.el ends here
