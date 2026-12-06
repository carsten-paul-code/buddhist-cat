;;; bcat-concepts-test.el --- Tests for the key concepts in the language of the condensed  -*- lexical-binding: t; -*-

;;; Commentary:
;; Carsten 5.12.2026: „ja, condensed durchgängig deutsch“.  The condensed
;; of a passage is German whatever the class reads in; its last part, the
;; key concepts (4.12.), stood there in the language of the class — the
;; notes as the analyses give them, English.  Since 5.12. ONE small
;; request per passage puts the list into the language of the condensed:
;; the terms at the head of the entries stay as they are, the notes and
;; what stands in parentheses come from the answer, which is kept as long
;; as the list is the same.  Temp dirs only; no network; no AI call.

;;; Code:

(require 'ert)
(require 'cl-lib)

(let ((root (expand-file-name ".." (file-name-directory
                                    (or load-file-name buffer-file-name)))))
  (dolist (d '("persist" "core" "analysis" "philology" "data" "config" "doc-prep" "test"))
    (add-to-list 'load-path (expand-file-name d root))))

(require 'org)
(require 'bcat-concepts)
(require 'bcat-export)
(require 'bcat-handout-test)

(defconst bcat-concepts-test--answer
  (concat "{\"concepts\": ["
          "{\"n\": 1, \"paren\": \"„Bild“\", \"note\": \"das gespiegelte Bild.\"}, "
          "{\"n\": 2, \"paren\": \"sattva\", \"note\": \"die fühlenden Wesen.\"}, "
          "{\"n\": 3, \"paren\": \"candra\", \"note\": \"der Mond.\"}]}")
  "The three key concepts of the fixture (`bcat-handout-test--with-concepts')
in German, as Claude answers.")

(defconst bcat-concepts-test--part
  (concat "* Schlüsselbegriffe\n:PROPERTIES:\n:CUSTOM_ID: condensed-concepts\n:END:\n"
          "*bimba* · *gzugs brnyan* („Bild“): das gespiegelte Bild.\n\n"
          "*sems can* (sattva): die fühlenden Wesen.\n\n"
          "/zla ba/ (candra): der Mond.\n")
  "The last part of the fixture's condensed with `bcat-concepts-test--answer'.")

(defun bcat-concepts-test--answers (&optional concepts)
  "The answers of the fixture, a request for the key concepts answered
with CONCEPTS (by default `bcat-concepts-test--answer')."
  (let ((others (bcat-handout-test--concept-answers)))
    (lambda (kind)
      (if (equal kind "bcat-concepts")
          (or concepts bcat-concepts-test--answer)
        (funcall others kind)))))

(defun bcat-concepts-test--handout (lead lang &rest texts)
  "A handout as `bcat-handout-text' gives it, as far as the key concepts
go: of the verse file LEAD, written in LANG, its segments noting TEXTS."
  (list :lead lead :lang lang
        :concepts (bcat-handout-key-concepts texts)
        :concept-entries (bcat-handout-key-concept-entries texts)))

(defmacro bcat-concepts-test--with-lead (&rest body)
  "BODY with LEAD, a sentence file in a temporary folder."
  (declare (indent 0))
  `(let* ((dir (make-temp-file "bcat-concepts-" t))
          (lead (expand-file-name "analysis/sent-036-msa.org" dir)))
     (unwind-protect
         (progn (make-directory (file-name-directory lead) t)
                (with-temp-file lead (insert "#+TITLE: Satz 36\n"))
                ,@body)
       (delete-directory dir t))))

(defmacro bcat-concepts-test--with-request (answer &rest body)
  "BODY with the request landing ANSWER at once — a string; `fail': it
ends without an answer.  Binds KINDS and PROMPTS (latest first)."
  (declare (indent 1))
  `(let ((kinds '()) (prompts '()))
     (cl-letf (((symbol-function 'tibetan-discussion--submit)
                (lambda (kind file thunk land &optional fail)
                  (push kind kinds)
                  (push (funcall thunk) prompts)
                  (if (eq ,answer 'fail)
                      (funcall fail file "kein Netz")
                    (funcall land file ,answer))
                  t)))
       ,@body)))

;; ----------------------------------------------------------------------------
;; The request
;; ----------------------------------------------------------------------------

(ert-deftest bcat-concepts-request-names-every-entry ()
  "The request: the language of the condensed and the entries of the
list, numbered, as the condensed would print them — without the links to
the zettels, which are the tool's.  The answer is asked for as JSON, per
entry what stands in parentheses and the note; the terms at the head are
not asked for again — a term only for a note without one (6.12.2026)."
  (bcat-concepts-test--with-lead
    (let* ((bcat-analysis-overview-language "de")
           (handout (bcat-concepts-test--handout
                     lead "en"
                     "*[[denote:20250827T082230][bimba]]* ('image'): the reflected image."
                     "/zla ba/ (candra): the moon."
                     "The *vineya* are the beings to be trained."))
           (user (bcat-concepts-user-prompt handout))
           (system (bcat-concepts-system-prompt)))
      (should (string-prefix-p "Language: German\nEntries: 3\n\n" user))
      (should (string-match-p "^1\\. \\*bimba\\* ('image'): the reflected image\\.$" user))
      (should (string-match-p "^2\\. /zla ba/ (candra): the moon\\.$" user))
      (should (string-match-p "^3\\. The \\*vineya\\* are the beings to be trained\\.$" user))
      (should-not (string-match-p "denote:" user))
      (should (string-match-p (regexp-quote "{\"concepts\": [{\"n\": 1, \"term\": \"…\", \"paren\": \"…\", \"note\": \"…\"}]}") system))
      (should (string-match-p "stay exactly as they are" system))
      (should (string-match-p "are not repeated in the answer" system))
      ;; the same for every passage: the prompt cache stays warm
      (should-not (string-match-p "German\\|bimba" system)))))

(ert-deftest bcat-concepts-only-where-the-languages-differ ()
  "A list is put into another language only where the notes are written
in another than the condensed: a class that reads in German has them in
German already.  And only where there is a list."
  (bcat-concepts-test--with-lead
    (let ((bcat-analysis-overview-language "de"))
      (should (bcat-concepts-pending-p
               (bcat-concepts-test--handout lead "en" "*bimba* ('image'): the reflected image.")))
      (should-not (bcat-concepts-pending-p
                   (bcat-concepts-test--handout lead "de" "*bimba* („Bild“): das gespiegelte Bild.")))
      (should-not (bcat-concepts-pending-p (bcat-concepts-test--handout lead "en")))
      (should-not (bcat-concepts-pending-p nil)))))

;; ----------------------------------------------------------------------------
;; The answer
;; ----------------------------------------------------------------------------

(ert-deftest bcat-concepts-answer-is-kept-for-the-list-as-it-is ()
  "ONE request; its answer is kept beside the answers of the sentence
file and gives the list in the language of the condensed: the heads as
they stand — the terms, linked or not, several joined by „·“ —, the
note and what stands in parentheses from the answer.  The same list
again asks nothing — also when only its links changed (C-c u L sets
them anew).  A list that changed — a note, an entry more — is asked
about again; until then it is printed as it is."
  (bcat-concepts-test--with-lead
    (let* ((bcat-analysis-overview-language "de")
           (texts '("*bimba* ('image'): the reflected image."
                    "*gzugs brnyan* (bimba): Sanskrit *bimba*, the reflection."
                    "*sems can* (sattva): sentient beings."
                    "/zla ba/ (candra): the moon."))
           (handout (apply #'bcat-concepts-test--handout lead "en" texts))
           (done 0))
      (should-not (bcat-concepts-text handout))
      (bcat-concepts-test--with-request bcat-concepts-test--answer
        (should (bcat-concepts-fetch handout (lambda () (cl-incf done))))
        (should (equal '("bcat-concepts") kinds)))
      (should (= 1 done))
      (should (file-exists-p (expand-file-name "analysis/.answers/sent-036-msa-concepts.eld" dir)))
      (should-not (bcat-concepts-pending-p handout))
      (should (equal (concat "*bimba* · *gzugs brnyan* („Bild“): das gespiegelte Bild.\n\n"
                             "*sems can* (sattva): die fühlenden Wesen.\n\n"
                             "/zla ba/ (candra): der Mond.")
                     (bcat-concepts-text handout)))
      ;; linked since: the same list, the heads with their links
      (let ((linked (apply #'bcat-concepts-test--handout lead "en"
                           (cons "*[[denote:20250827T082230][bimba]]* ('image'): the reflected image."
                                 (cdr texts)))))
        (should-not (bcat-concepts-pending-p linked))
        (should (string-prefix-p "*[[denote:20250827T082230][bimba]]* · *gzugs brnyan* („Bild“): das gespiegelte Bild.\n\n"
                                 (bcat-concepts-text linked))))
      ;; a note changed: asked about again, printed as it is until then
      (let ((changed (apply #'bcat-concepts-test--handout lead "en"
                            (cons "*bimba* ('image'): the mirrored image." (cdr texts)))))
        (should (bcat-concepts-pending-p changed))
        (should-not (bcat-concepts-text changed)))
      ;; asked for anew on demand
      (should (bcat-concepts-pending-p handout t)))))

(ert-deftest bcat-concepts-answer-must-cover-the-list ()
  "An answer that does not cover the list — an entry missing, a note
empty, no JSON — is not kept, and neither is anything when the request
ends without an answer: the list is then printed as it was fetched.
What follows the request (the PDFs) follows all the same, once."
  (bcat-concepts-test--with-lead
    (let* ((bcat-analysis-overview-language "de")
           (handout (bcat-concepts-test--handout
                     lead "en" "*bimba* ('image'): the reflected image." "/zla ba/ (candra): the moon."))
           (done 0))
      (dolist (answer (list "{\"concepts\": [{\"n\": 1, \"paren\": \"„Bild“\", \"note\": \"das gespiegelte Bild.\"}]}"
                            "{\"concepts\": [{\"n\": 1, \"paren\": \"\", \"note\": \"das Bild.\"}, {\"n\": 2, \"paren\": \"candra\", \"note\": \"\"}]}"
                            "{\"concepts\": [{\"n\": 1, \"paren\": \"\", \"note\": \"das Bild.\"}, {\"n\": 3, \"paren\": \"candra\", \"note\": \"der Mond.\"}]}"
                            "Gern, hier ist die Liste."
                            'fail))
        (setq done 0)
        (bcat-concepts-test--with-request answer
          (bcat-concepts-fetch handout (lambda () (cl-incf done))))
        (should (= 1 done))
        (should (bcat-concepts-pending-p handout))
        (should-not (bcat-concepts-text handout)))
      ;; a term keeps its parentheses where the answer gives none for them
      (bcat-concepts-test--with-request
          "{\"concepts\": [{\"n\": 1, \"paren\": \"\", \"note\": \"das Bild.\"}, {\"n\": 2, \"note\": \"der Mond.\"}]}"
        (bcat-concepts-fetch handout))
      (should (equal "*bimba* ('image'): das Bild.\n\n/zla ba/ (candra): der Mond."
                     (bcat-concepts-text handout))))))

(ert-deftest bcat-concepts-head-of-several-terms-stays ()
  "6.12.2026, condensed of MSA IX.65: „/gnas/ or /rten/ (āśraya): basis,
support, or ground; …“ stood in the German list as „Grundlage, Stütze
oder Grund; …“ — without its terms.  The request shows the entry with
its head, and the answer leaves the head out, as asked; the tool took
the entry for one without a head and printed the answer as the whole of
it.  A head of several terms is a head: it stays, the note comes from
the answer."
  (bcat-concepts-test--with-lead
    (let* ((bcat-analysis-overview-language "de")
           (handout (bcat-concepts-test--handout
                     lead "en"
                     "/gnas/ or /rten/ (āśraya): basis, support, or ground."
                     "/rten/ and /gnas/: āśraya and sthāna — 'support' and 'abode'.")))
      (should (string-match-p "^1\\. /gnas/ · /rten/ (āśraya): basis, support, or ground\\.$"
                              (bcat-concepts-user-prompt handout)))
      (bcat-concepts-test--with-request
          (concat "{\"concepts\": ["
                  "{\"n\": 1, \"paren\": \"āśraya\", \"note\": \"Grundlage, Stütze oder Grund.\"}, "
                  "{\"n\": 2, \"paren\": \"\", \"note\": \"āśraya und sthāna — „Stütze“ und „Aufenthaltsort“.\"}]}")
        (bcat-concepts-fetch handout))
      (should (equal (concat "/gnas/ · /rten/ (āśraya): Grundlage, Stütze oder Grund.\n\n"
                             "/rten/ · /gnas/: āśraya und sthāna — „Stütze“ und „Aufenthaltsort“.")
                     (bcat-concepts-text handout))))))

(ert-deftest bcat-concepts-names-the-term-of-a-note-without-a-head ()
  "Carsten 6.12.2026 („2. ja“), after the condensed of MSA IX.65: three
of its key concepts were prose without a headword („Der Begriff
svaparārtha … ist ein zentrales Konzept …“), and āśraya was explained
four times.  A third of the concept notes of the course folders begin so
\(146 of 425: „The term *X* (…) is …“, „*X* — …“).  The request that
puts the list into the language of the condensed names, for an entry
without a term at its head, the term its note explains — and gives a
note that explains several terms one after the other as several objects
with the number of the entry.  The tool sets the term at the head, as
the note has it (in its emphasis, with its link), and what then has the
headword of another entry is one entry with it: each concept once, the
note of the first.  A note that names no term stays as it is."
  (bcat-concepts-test--with-lead
    (let* ((bcat-analysis-overview-language "de")
           (handout (bcat-concepts-test--handout
                     lead "en"
                     "*āśraya* ('basis'): the support on which something rests."
                     (concat "The term *[[denote:20261105T140035][svaparārtha]]* ('aim of self and others') is central. "
                             "The term *āśraya* ('basis') is the support of the other bodies.")
                     "The term prabhāvita conveys the bringing forth."
                     "Basis, support, or ground."))
           (system (bcat-concepts-system-prompt)))
      (should (string-match-p (regexp-quote "{\"n\": 1, \"term\": \"…\", \"paren\": \"…\", \"note\": \"…\"}") system))
      (should (string-match-p "several objects with the same n" system))
      (bcat-concepts-test--with-request
          (concat "{\"concepts\": ["
                  "{\"n\": 1, \"term\": \"\", \"paren\": \"„Grundlage“\", \"note\": \"die Stütze, auf der etwas ruht.\"}, "
                  "{\"n\": 2, \"term\": \"svaparārtha\", \"paren\": \"\", \"note\": \"Der Begriff *svaparārtha* („Ziel des Selbst und anderer“) ist zentral.\"}, "
                  "{\"n\": 2, \"term\": \"āśraya\", \"paren\": \"\", \"note\": \"Der Begriff *āśraya* („Grundlage“) ist die Stütze der anderen Körper.\"}, "
                  "{\"n\": 3, \"term\": \"prabhāvita\", \"paren\": \"\", \"note\": \"Der Begriff prabhāvita vermittelt das Hervorbringen.\"}, "
                  "{\"n\": 4, \"term\": \"\", \"paren\": \"\", \"note\": \"Grundlage, Stütze oder Grund.\"}]}")
        (should (bcat-concepts-fetch handout)))
      (should-not (bcat-concepts-pending-p handout))
      (should (equal (concat "*āśraya* („Grundlage“): die Stütze, auf der etwas ruht.\n\n"
                             "*[[denote:20261105T140035][svaparārtha]]*: Der Begriff *svaparārtha* („Ziel des Selbst und anderer“) ist zentral.\n\n"
                             "*prabhāvita*: Der Begriff prabhāvita vermittelt das Hervorbringen.\n\n"
                             "Grundlage, Stütze oder Grund.")
                     (bcat-concepts-text handout))))))

(ert-deftest bcat-concepts-a-term-must-stand-in-its-note ()
  "The term of a note without a head is the note's own: one the entry
does not name is none, and the note is printed as it is.  Two terms a
note explains together — joined by „·“ in the answer — are a group, a
concept of its own beside the entry of either.  An entry that has its
head keeps it, whatever the answer names; given as two objects, it is
one entry with both notes.  An answer that leaves an entry out, or has
one too many, is not kept."
  (bcat-concepts-test--with-lead
    (let* ((bcat-analysis-overview-language "de")
           (handout (bcat-concepts-test--handout
                     lead "en"
                     "*stong pa* (śūnya): empty."
                     "The dyad *stong pa* and /snying rje/ is the Mahāyāna pairing."
                     "A remark on the passage.")))
      (bcat-concepts-test--with-request
          (concat "{\"concepts\": ["
                  "{\"n\": 1, \"term\": \"śūnyatā\", \"paren\": \"śūnya\", \"note\": \"leer.\"}, "
                  "{\"n\": 1, \"term\": \"\", \"paren\": \"\", \"note\": \"Ein Nachsatz.\"}, "
                  "{\"n\": 2, \"term\": \"*stong pa* · snying rje\", \"paren\": \"\", \"note\": \"Die Dyade *stong pa* und /snying rje/ ist das Paar des Mahāyāna.\"}, "
                  "{\"n\": 3, \"term\": \"ālayavijñāna\", \"paren\": \"\", \"note\": \"Eine Bemerkung zur Stelle.\"}]}")
        (bcat-concepts-fetch handout))
      (should (equal (concat "*stong pa* (śūnya): leer. Ein Nachsatz.\n\n"
                             "*stong pa* · /snying rje/: Die Dyade *stong pa* und /snying rje/ ist das Paar des Mahāyāna.\n\n"
                             "Eine Bemerkung zur Stelle.")
                     (bcat-concepts-text handout)))
      ;; not covering the list: an entry left out, one too many
      (dolist (answer (list (concat "{\"concepts\": [{\"n\": 1, \"term\": \"\", \"note\": \"leer.\"}, "
                                    "{\"n\": 1, \"term\": \"\", \"note\": \"noch einmal.\"}, "
                                    "{\"n\": 3, \"term\": \"\", \"note\": \"Bemerkung.\"}]}")
                            (concat "{\"concepts\": [{\"n\": 1, \"note\": \"leer.\"}, {\"n\": 2, \"note\": \"Dyade.\"}, "
                                    "{\"n\": 3, \"note\": \"Bemerkung.\"}, {\"n\": 4, \"note\": \"zu viel.\"}]}")))
        (when (file-exists-p (bcat-concepts--store lead))
          (delete-file (bcat-concepts--store lead)))
        (bcat-concepts-test--with-request answer
          (bcat-concepts-fetch handout))
        (should (bcat-concepts-pending-p handout))
        (should-not (bcat-concepts-text handout))))))

(ert-deftest bcat-concepts-answer-kept-before-holds ()
  "An answer kept before 6.12.2026 — per entry what stands in parentheses
and the note, no term — holds as long as the list is the same: it is
printed as it was, and nothing is asked."
  (bcat-concepts-test--with-lead
    (let* ((bcat-analysis-overview-language "de")
           (handout (bcat-concepts-test--handout
                     lead "en" "*bimba* ('image'): the reflected image." "The *vineya* are the beings to be trained.")))
      (bcat-concepts--keep lead (bcat-concepts--key handout)
                           '(("„Bild“" . "das gespiegelte Bild.") (nil . "Die *vineya* sind die zu Schulenden.")))
      (should-not (bcat-concepts-pending-p handout))
      (should (equal "*bimba* („Bild“): das gespiegelte Bild.\n\nDie *vineya* sind die zu Schulenden."
                     (bcat-concepts-text handout))))))

;; ----------------------------------------------------------------------------
;; In the condensed, and with the fetch
;; ----------------------------------------------------------------------------

(ert-deftest bcat-concepts-german-in-the-condensed ()
  "Carsten 5.12.: „ja, condensed durchgängig deutsch“.  With the answer
kept, C-c u H sets the last part of the condensed, „Schlüsselbegriffe“,
with the notes in German — the heads as they are.  C-c u H itself asks
nothing: without an answer the part stands as it was fetched."
  (bcat-handout-test--with-concepts
    (let* ((file (tibetan-sentence--filepath 36 folder src))
           (bcat-handout-layout 'two-parts)
           (bcat-analysis-overview-language "de")
           (condensed (lambda (exported)
                        (cdr (cl-find-if (lambda (e) (string-match-p "-condensed\\.org\\'" (car e))) exported)))))
      ;; no answer yet: as fetched, and no request
      (bcat-concepts-test--with-request bcat-concepts-test--answer
        (bcat-commentary-test--with-export-stubs
          (let ((bcat-export-upload nil))
            (bcat-export-file file)
            (should (string-match-p "the reflected image" (funcall condensed exported)))))
        (should-not kinds))
      ;; the request
      (bcat-concepts-test--with-request bcat-concepts-test--answer
        (should (bcat-concepts-fetch (bcat-export--two-parts file)))
        (should (string-match-p "\\`Language: German\nEntries: 3\n" (cdr (car prompts)))))
      ;; with the answer: German
      (bcat-commentary-test--with-export-stubs
        (let ((bcat-export-upload nil))
          (bcat-export-file file)
          (let ((text (funcall condensed exported)))
            (should text)
            (should (equal '("Schlüsselbegriffe") (bcat-handout-test--headings text 1)))
            (should (string-suffix-p bcat-concepts-test--part text))))))))

(ert-deftest bcat-concepts-with-the-fetch ()
  "C-c u G of a passage ends, once all of it is in, with ONE request more
that puts its key concepts into the language of the condensed — BEFORE
its PDFs, so that the condensed goes onto the device once, in German;
what follows the PDFs (the survey) follows them still.  The same passage
again asks nothing.  A request that brings nothing does not hold the
PDFs back.  Without `bcat-concepts-auto' C-c u G is as before."
  (bcat-commentary-test--with-msa
    (let* ((file (tibetan-sentence--filepath 36 folder src))
           (bcat-handout-layout 'two-parts)
           (bcat-analysis-overview-language "de")
           (bcat-export-auto t)
           (events '())
           (bcat-export-passage-complete-functions
            (list (lambda (f) (push (list 'complete (file-name-nondirectory f)) events)))))
      (cl-letf (((symbol-function 'bcat-export-file)
                 (lambda (f)
                   (push (list 'pdf (file-name-nondirectory f)
                               (and (bcat-concepts-text (bcat-export--two-parts file)) t))
                         events)
                   nil))
                ((symbol-function 'tibetan-discussion-paper--temp-source-p) #'ignore))
        ;; without the switch: as before
        (let ((bcat-concepts-auto nil))
          (bcat-sentence-test--with-stubs (bcat-concepts-test--answers)
            (add-hook 'bcat-sentence-after-fetch-functions #'bcat-export-after-fetch)
            (bcat-sentence-test--fetch-n src 36)
            (should-not (member "bcat-concepts" kinds))
            (should (member '(pdf "sent-036-msa.org" nil) events))))
        ;; with it: the request, then the PDFs of the verse, then what follows them
        (setq events '())
        (let ((bcat-concepts-auto t))
          (bcat-sentence-test--with-stubs (bcat-concepts-test--answers)
            (bcat-export-after-fetch file)
            (should (equal '("bcat-concepts") kinds)))
          (should (equal '((pdf "sent-036-msa.org" t) (complete "sent-036-msa.org"))
                         (reverse events)))
          ;; the same passage again: no request
          (setq events '())
          (bcat-sentence-test--with-stubs (bcat-concepts-test--answers)
            (bcat-export-after-fetch file)
            (should-not kinds))
          (should (equal '((pdf "sent-036-msa.org" t) (complete "sent-036-msa.org"))
                         (reverse events)))))))
  ;; a request that brings nothing: the PDFs all the same, once
  (bcat-commentary-test--with-msa
    (let* ((file (tibetan-sentence--filepath 36 folder src))
           (bcat-handout-layout 'two-parts)
           (bcat-analysis-overview-language "de")
           (bcat-export-auto t)
           (bcat-concepts-auto t)
           (pdfs '()))
      (cl-letf (((symbol-function 'bcat-export-file)
                 (lambda (f) (push (file-name-nondirectory f) pdfs) nil))
                ((symbol-function 'tibetan-discussion-paper--temp-source-p) #'ignore))
        (bcat-sentence-test--with-stubs (bcat-concepts-test--answers "Gern.")
          (add-hook 'bcat-sentence-after-fetch-functions #'bcat-export-after-fetch)
          (bcat-sentence-test--fetch-n src 36)
          (should (= 1 (cl-count "bcat-concepts" kinds :test #'equal)))
          ;; … after everything of the verse
          (should (equal "bcat-concepts" (car kinds))))
        (should (= 1 (cl-count "sent-036-msa.org" pdfs :test #'equal)))
        (should (bcat-concepts-pending-p (bcat-export--two-parts file)))))))

(ert-deftest bcat-concepts-request-under-way-holds-the-pdfs ()
  "One C-c u G lands several times.  While the request for the key
concepts of a passage is under way, another landing asks nothing more
and sets no PDFs: they come once, when the request has ended.  With the
answer there nothing holds them back; nor without `bcat-concepts-auto'."
  (bcat-concepts-test--with-lead
    (let* ((bcat-analysis-overview-language "de")
           (bcat-concepts-auto t)
           (handout (bcat-concepts-test--handout lead "en" "*bimba* ('image'): the reflected image."))
           (land nil) (done 0) (requests 0))
      (cl-letf (((symbol-function 'bcat-export--two-parts) (lambda (_f) handout))
                ((symbol-function 'tibetan-discussion--submit)
                 (lambda (_kind _file _thunk l &optional _fail)
                   (unless land
                     (cl-incf requests)
                     (setq land l)
                     t))))
        (should (bcat-concepts-hold lead (lambda () (cl-incf done))))
        (should (bcat-concepts-hold lead (lambda () (cl-incf done))))
        (should (= 1 requests))
        (should (= 0 done))
        (funcall land lead "{\"concepts\": [{\"n\": 1, \"paren\": \"„Bild“\", \"note\": \"das gespiegelte Bild.\"}]}")
        (should (= 1 done))
        ;; the answer is there: nothing to wait for
        (should-not (bcat-concepts-hold lead (lambda () (cl-incf done))))
        (should (= 1 requests))
        ;; switched off: a list that would be asked about is not
        (setq handout (bcat-concepts-test--handout lead "en" "*bimba* ('image'): the mirrored image.")
              land nil)
        (let ((bcat-concepts-auto nil))
          (should-not (bcat-concepts-hold lead #'ignore)))
        (should (= 1 requests))))))

(ert-deftest bcat-concepts-command-asks-first ()
  "M-x bcat-concepts in a sentence file — for a passage fetched before
5.12., or whose request brought nothing: it asks first, naming the
passage, the number of concepts and the one request; with the answer at
hand it says so and asks nothing (C-u asks for it again).  The PDFs of
the passage follow (when `bcat-export-auto')."
  (bcat-handout-test--with-concepts
    (let* ((file (tibetan-sentence--filepath 36 folder src))
           (bcat-handout-layout 'two-parts)
           (bcat-analysis-overview-language "de")
           (bcat-export-auto t)
           (asked '()) (pdfs '()))
      (cl-letf (((symbol-function 'y-or-n-p) (lambda (prompt) (push prompt asked) t))
                ((symbol-function 'bcat-export-file) (lambda (f) (push (file-name-nondirectory f) pdfs) nil))
                ((symbol-function 'tibetan-discussion-paper--temp-source-p) #'ignore))
        (with-current-buffer (find-file-noselect file)
          (unwind-protect
              (progn
                (bcat-concepts-test--with-request bcat-concepts-test--answer
                  (bcat-concepts)
                  (should (equal '("bcat-concepts") kinds)))
                (should (equal '("Schlüsselbegriffe von MSA IX.16 ins Deutsche — 3 Begriffe, 1 Abruf? ") asked))
                (should (equal '("sent-036-msa.org") pdfs))
                ;; at hand: nothing asked, no request
                (setq asked '())
                (bcat-concepts-test--with-request bcat-concepts-test--answer
                  (bcat-concepts)
                  (should-not kinds))
                (should-not asked)
                ;; C-u: again
                (bcat-concepts-test--with-request bcat-concepts-test--answer
                  (bcat-concepts t)
                  (should (equal '("bcat-concepts") kinds)))
                (should (= 1 (length asked))))
            (kill-buffer)))))))

(provide 'bcat-concepts-test)
;;; bcat-concepts-test.el ends here
