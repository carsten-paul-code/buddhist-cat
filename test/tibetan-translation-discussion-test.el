;;; tibetan-translation-discussion-test.el --- §5.62 seminar discussion -*- lexical-binding: t -*-

;;; Commentary:
;; Carsten (12.10.2026): an assessment of the provided translation
;; (Dyczkowski, Lopez, …) with the passages worth discussing in the
;; reading seminar — where Claude and DharmaMitra translate
;; differently.  Fixtures in temp dirs; every AI entry point stubbed.

;;; Code:

(require 'ert)
(require 'cl-lib)

(let ((base-dir (file-name-directory (or load-file-name buffer-file-name))))
  (add-to-list 'load-path (expand-file-name "../persist" base-dir))
  (add-to-list 'load-path (expand-file-name "../core" base-dir))
  (add-to-list 'load-path (expand-file-name "../analysis" base-dir)))

(require 'tibetan-translation-discussion)
(require 'tibetan-sentence-persist)

(defconst tibetan-discussion-test--dyc
  (concat "“I bow to the goddess Parā (the Supreme One), who is the creative "
          "intuition of consciousness (citpratibhā). Bhairava’s Yoginī, She "
          "has made (her) place on (top of) the lotuses.” (2)")
  "Fixture reference translation (Dyczkowski-like).")

(defun tibetan-discussion-test--sent (target &optional dm claude)
  "Sent-file text with Claude, DM (unless DM is `:none') and the
Dyczkowski slot; TARGET the document language."
  (ignore target)
  (concat
   "#+TITLE: Sentence 2 Analysis\n#+TIBETAN_LAYOUT: cascade\n"
   "#+SOURCE_LANG: sa\n"
   "#+SOURCE: [[file:../TA.org::*Sentence 2][TA.org / Sentence 2]]\n"
   "#+SEGMENTS: 3, 4\n\n"
   "* Translation\n"
   (or claude "I bow to the goddess Parā, the luminous intuition of consciousness.")
   "\n\n* Reading\n** Gloss Tables\n*** Segment 3\n| naumi |\n- ⟦3⟧ I bow\n\n"
   "* Sanskrit Analysis\n:PROPERTIES:\n:GENERATED: t\n:END:\n\n"
   "** Claude Vocabulary\nnaumi, verb, \"I bow\", note\n\n"
   "** Claude Grammar\n- *Syntax:* x\n\n"
   "** Concept Notes\n- note\n\n"
   "** Word Analysis\n*** Segment 3\nnaumi cit-pratibhām devīm\n\n"
   "- naumi — √nu; V.PRS.1SG\n\n"
   "*** Segment 4\nmātṛ-māna-prameya-aṃśa\n\n"
   "* Provided Translations\n"
   "** DharmaMitra Translation\n"
   (if (eq dm :none)
       "[Awaiting DharmaMitra…]\n\n"
     (concat ":PROPERTIES:\n:LAST_TRANSLATED: 2026-10-12\n:END:\n\n"
             "(Sentence 2 — segments 3–4)\n\n"
             (or dm "I praise the goddess Parā, the radiance of consciousness.")
             "\n\n"))
   "** Dyczkowski 2023\n" tibetan-discussion-test--dyc "\n\n"
   "* Working Translation\n\n* My Notes\n\n* Footnotes\n"))

(defmacro tibetan-discussion-test--with-corpus (target &rest body)
  "Temp corpus: source TA.org (sa, TARGET language) with Sentence 2
\(segments 3, 4) and its analysis file.  Binds DIR, SRC, FILE."
  (declare (indent 1))
  `(let* ((dir (make-temp-file "discussion-" t))
          (src (expand-file-name "TA.org" dir))
          (folder (file-name-as-directory (expand-file-name "analysis" dir)))
          file)
     (unwind-protect
         (progn
           (make-directory folder t)
           (with-temp-file src
             (insert "#+TITLE: TA\n#+TIBETAN_LAYOUT: cascade\n#+SOURCE_LANG: sa\n"
                     (format "#+TIBETAN_TARGET_LANG: %s\n\n" ,target)
                     "* Text\n** Section Praise\n*** Sentence 2\n"
                     "**** Segment 3\nnaumi citpratibhāṃ devīṃ parāṃ bhairavayoginīm /\n"
                     "**** Segment 4\nmātṛmānaprameyāṃśaśūlāmbujakṛtāspadām // 2\n"))
           (setq file (tibetan-sentence--filepath 2 folder src))
           (with-temp-file file (insert (tibetan-discussion-test--sent ,target)))
           ,@body)
       (dolist (b (buffer-list))
         (when (and (buffer-file-name b)
                    (string-prefix-p dir (buffer-file-name b)))
           (with-current-buffer b (set-buffer-modified-p nil))
           (kill-buffer b)))
       (delete-directory dir t))))

(defun tibetan-discussion-test--read (file)
  (with-temp-buffer (insert-file-contents file) (buffer-string)))

(defconst tibetan-discussion-test--response
  "## Assessment
Dyczkowski renders freely and adds explanatory parentheses; Claude and DharmaMitra stay closer to the compound.

## Discussion Points
### 1. citpratibhā
- Text: citpratibhāṃ
- Dyczkowski 2023: \"the creative intuition of consciousness\"
- Claude: \"the luminous intuition of consciousness\"
- DharmaMitra: \"the radiance of consciousness\"
- Issue: pratibhā as intuition or as radiance.
- Assessment: A genitive tatpuruṣa; both readings are lexically possible.
- Question: Which sense of pratibhā fits the Trika context?

### 2. bhairavayoginī
- Text: bhairavayoginīm
- Dyczkowski 2023: \"A PHRASE HE NEVER WROTE\"
- Claude: \"the yoginī of Bhairava\"
- DharmaMitra: \"(not rendered)\"
- Issue: DharmaMitra omits the epithet.
- Assessment: The accusative epithet qualifies devīm.
- Question: Is yoginī here consort or practitioner?"
  "Canned discussion response (point 2 quotes a phrase absent from the
reference — it must stay a point without a marker).")

;; ----------------------------------------------------------------------------
;; Inputs / readiness
;; ----------------------------------------------------------------------------

(ert-deftest tibetan-discussion-inputs-and-ready ()
  "The inputs: every reference translation under * Provided Translations
\(NOT the DM slot, never a discussion), Claude's and DharmaMitra's
translation as plain text (machine label / drawer stripped).  Ready
only when all three kinds are there."
  (tibetan-discussion-test--with-corpus "en"
    (let ((in (tibetan-discussion--inputs file)))
      (should (equal (list (cons "Dyczkowski 2023" tibetan-discussion-test--dyc))
                     (plist-get in :refs)))
      (should (string-prefix-p "I bow to the goddess" (plist-get in :claude)))
      (should (equal "I praise the goddess Parā, the radiance of consciousness."
                     (plist-get in :dm)))
      (should (equal "sa" (plist-get in :lang)))
      (should (equal "en" (plist-get in :target)))
      (should (string-match-p "naumi citpratibhāṃ" (plist-get in :source-text)))
      (should (string-match-p "naumi cit-pratibhām devīm" (plist-get in :padapatha)))
      (should (tibetan-discussion--ready-p in)))
    ;; DM still a placeholder → not ready.
    (with-temp-file file (insert (tibetan-discussion-test--sent "en" :none)))
    (should-not (tibetan-discussion--ready-p (tibetan-discussion--inputs file)))))

(ert-deftest tibetan-discussion-prompt-language-and-contract ()
  "System prompt: seminar role, the output contract, verbatim-quote
rule, the DOCUMENT's target language (English for the Tantrāloka,
German for a de document).  User prompt: source + padapāṭha and every
translation under its label."
  (tibetan-discussion-test--with-corpus "en"
    (let* ((p (tibetan-discussion--build-prompts
               (tibetan-discussion--inputs file)))
           (sys (car p)) (user (cdr p)))
      (dolist (needle '("## Assessment" "## Discussion Points" "verbatim"
                        "English" "seminar"))
        (should (string-match-p (regexp-quote needle) sys)))
      (dolist (needle '("naumi citpratibhāṃ" "naumi cit-pratibhām devīm"
                        "=== Dyczkowski 2023 ===" "=== Claude ==="
                        "=== DharmaMitra ===" "radiance of consciousness"))
        (should (string-match-p (regexp-quote needle) user)))))
  (tibetan-discussion-test--with-corpus "de"
    (should (string-match-p
             "German"
             (car (tibetan-discussion--build-prompts
                   (tibetan-discussion--inputs file)))))))

;; ----------------------------------------------------------------------------
;; Landing
;; ----------------------------------------------------------------------------

(ert-deftest tibetan-discussion-land-renders-and-marks ()
  "Landing writes `** Discussion' as the LAST child of * Provided
Translations: assessment, the reference translation with the
discussed passages marked (⟨N⟩ after the verbatim quote; a quote
not found stays unmarked), the numbered points with labels in the
document language.  The editable Dyczkowski slot is untouched."
  (tibetan-discussion-test--with-corpus "en"
    (should (tibetan-discussion--land file tibetan-discussion-test--response))
    (let ((s (tibetan-discussion-test--read file)))
      (should (< (string-match "^\\* Provided Translations$" s)
                 (string-match "^\\*\\* Dyczkowski 2023$" s)
                 (string-match "^\\*\\* Discussion$" s)
                 (string-match "^\\* Working Translation$" s)))
      (should (string-match-p "Dyczkowski renders freely" s))
      (should (string-match-p "^\\*\\*\\* Dyczkowski 2023 — marked$" s))
      (should (string-match-p
               (regexp-quote "who is *the creative intuition of consciousness⟨1⟩* (citpratibhā)")
               s))
      (should-not (string-match-p "⟨2⟩" s))
      (should (string-match-p "^\\*\\*\\* 1\\. citpratibhā$" s))
      (should (string-match-p "^\\*\\*\\* 2\\. bhairavayoginī$" s))
      (should (string-match-p "^- Issue :: pratibhā as intuition" s))
      (should (string-match-p "^- Question :: Which sense" s))
      (should (string-match-p "^- DharmaMitra :: “(not rendered)”" s))
      ;; The PT slot itself carries no markers.
      (should (string-match-p
               (regexp-quote (concat "** Dyczkowski 2023\n"
                                     tibetan-discussion-test--dyc))
               s))
      ;; A second landing replaces, never duplicates.
      (should (tibetan-discussion--land file tibetan-discussion-test--response))
      (should (= 1 (cl-count "** Discussion"
                             (split-string (tibetan-discussion-test--read file) "\n")
                             :test #'equal))))))

(defun tibetan-discussion-test--bold-texts (line)
  "The bold objects org itself parses in LINE (the arbiter: a marker
org does not recognise is no highlight)."
  (with-temp-buffer
    (org-mode)
    (insert line "\n")
    (org-element-map (org-element-parse-buffer) 'bold
      (lambda (b)
        (buffer-substring-no-properties
         (org-element-property :contents-begin b)
         (org-element-property :contents-end b))))))

(ert-deftest tibetan-discussion-mark-org-emphasis ()
  "A marked passage must be BOLD as org parses it: the ⟨N⟩ marker
goes inside the emphasis (after the closing `*' org requires
whitespace or punctuation — `⟨' would kill the bold).  Where org's
emphasis rules forbid bold (passage inside a word), the passage
still gets its ⟨N⟩, unbolded."
  (let ((m (tibetan-discussion--mark
            "and his body is full. Then (the end)"
            '((1 . "his body is full") (2 . "the end")))))
    (should (equal m "and *his body is full⟨1⟩*. Then (*the end⟨2⟩*)"))
    (should (equal (tibetan-discussion-test--bold-texts m)
                   '("his body is full⟨1⟩" "the end⟨2⟩"))))
  (let ((m (tibetan-discussion--mark "unhappy" '((3 . "happy")))))
    (should (equal m "unhappy⟨3⟩"))
    (should-not (tibetan-discussion-test--bold-texts m))))

(ert-deftest tibetan-discussion-ref-label-drift ()
  "Claude may shorten the reference label (\"Dyczkowski:\" for
\"Dyczkowski 2023\") — the quote is still found and marked, and the
bullet is still rendered as a quote."
  (tibetan-discussion-test--with-corpus "en"
    (should (tibetan-discussion--land
             file
             (replace-regexp-in-string "^- Dyczkowski 2023:" "- Dyczkowski:"
                                       tibetan-discussion-test--response)))
    (let ((s (tibetan-discussion-test--read file)))
      (should (string-match-p "consciousness⟨1⟩\\*" s))
      (should (string-match-p "^- Dyczkowski :: “the creative intuition" s)))))

(ert-deftest tibetan-discussion-read-roundtrip ()
  "`tibetan-discussion-read' turns the written `** Discussion' back
into data for the handout: assessment + points, item keys canonical
\(English) whatever the document language, quote marks stripped, the
marked full-text reference NEVER returned."
  (dolist (target '("en" "de"))
    (tibetan-discussion-test--with-corpus target
      (should (null (tibetan-discussion-read file)))
      (tibetan-discussion--land file tibetan-discussion-test--response)
      (let* ((d (tibetan-discussion-read file))
             (p1 (car (plist-get d :points)))
             (items (plist-get p1 :items)))
        (should (string-match-p "\\`Dyczkowski renders freely"
                                (plist-get d :assessment)))
        (should (= 2 (length (plist-get d :points))))
        (should (equal "citpratibhā" (plist-get p1 :title)))
        (should (equal "the creative intuition of consciousness"
                       (cdr (assoc "Dyczkowski 2023" items))))
        (should (string-prefix-p "pratibhā as intuition"
                                 (cdr (assoc "Issue" items))))
        (should (string-prefix-p "Which sense"
                                 (cdr (assoc "Question" items))))
        (should (assoc "Assessment" items))
        (should (equal "(not rendered)"
                       (cdr (assoc "DharmaMitra"
                                   (plist-get (cadr (plist-get d :points))
                                              :items)))))
        (should-not (string-match-p "⟨" (format "%S" d)))))))

(ert-deftest tibetan-discussion-land-german-labels ()
  "A German document gets German labels (Problem / Einschätzung /
Frage) and `— markiert'."
  (tibetan-discussion-test--with-corpus "de"
    (tibetan-discussion--land file tibetan-discussion-test--response)
    (let ((s (tibetan-discussion-test--read file)))
      (should (string-match-p "^- Problem :: " s))
      (should (string-match-p "^- Einschätzung :: " s))
      (should (string-match-p "^- Frage :: " s))
      (should (string-match-p "— markiert$" s)))))

(ert-deftest tibetan-discussion-survives-regenerate ()
  "The discussion lives in * Provided Translations — the cascade
regenerate preserves it (PT rest), exactly once."
  (tibetan-discussion-test--with-corpus "en"
    (tibetan-discussion--land file tibetan-discussion-test--response)
    (cl-letf (((symbol-function 'tibetan-analysis-generate-content)
               (lambda (&rest _) "")))
      (tibetan-cascade--regenerate
       file 2 (tibetan-cascade--segs-for-sentence src 2) src))
    (let ((s (tibetan-discussion-test--read file)))
      (should (= 1 (cl-count "** Discussion" (split-string s "\n")
                             :test #'equal)))
      (should (string-match-p "⟨1⟩" s)))))

;; ----------------------------------------------------------------------------
;; Firing
;; ----------------------------------------------------------------------------

(ert-deftest tibetan-discussion-auto-fires-when-both-landed ()
  "Whichever lands second (Claude or DharmaMitra) triggers the
discussion — through the §5.62 hooks; never when inputs are missing,
a discussion exists, the switch is off or MT is deferred."
  (tibetan-discussion-test--with-corpus "en"
    (let ((calls '()))
      (cl-letf (((symbol-function 'tibetan-discussion--request)
                 (lambda (f &optional force) (push (cons f force) calls))))
        (run-hook-with-args 'tibetan-cascade-after-land-functions file)
        (should (equal (list (cons file nil)) calls))
        (setq calls nil)
        (run-hook-with-args 'tibetan-dharmamitra-translation-after-write-functions
                            file)
        (should (= 1 (length calls)))
        ;; switch off
        (setq calls nil)
        (let ((tibetan-discussion-auto nil))
          (tibetan-discussion--maybe-fire file))
        (should-not calls)
        ;; defer-MT
        (cl-letf (((symbol-function 'tibetan-analysis--defer-mt-p)
                   (lambda (&rest _) t)))
          (tibetan-discussion--maybe-fire file))
        (should-not calls)
        ;; discussion already present
        (tibetan-discussion--land file tibetan-discussion-test--response)
        (tibetan-discussion--maybe-fire file)
        (should-not calls)
        ;; inputs missing (DM placeholder)
        (with-temp-file file (insert (tibetan-discussion-test--sent "en" :none)))
        (tibetan-discussion--maybe-fire file)
        (should-not calls)))))

(ert-deftest tibetan-discussion-request-queues-and-lands ()
  "The request runs through the Claude queue (budget
`tibetan-claude-max-tokens'), defers the landing out of the gptel
callback and lands the discussion; a second request for the same
file while one is in flight is a no-op."
  (tibetan-discussion-test--with-corpus "en"
    (let ((added (not (featurep 'gptel)))
          (submits 0) (pending nil))
      (when added (provide 'gptel))
      (unwind-protect
          (cl-letf (((symbol-function 'tibetan-claude-queue-submit)
                     (lambda (job &rest _) (cl-incf submits)
                       (setq pending job)))
                    ((symbol-function 'tibetan-analysis--ensure-gptel-ready)
                     (lambda () t))
                    ((symbol-function 'run-at-time)
                     (lambda (_s _r fn &rest args) (apply fn args)))
                    ((symbol-function 'gptel-request)
                     (lambda (_prompt &rest args)
                       (funcall (plist-get args :callback)
                                tibetan-discussion-test--response nil))))
            (tibetan-discussion--request file)
            (tibetan-discussion--request file)   ; in flight → no-op
            (should (= 1 submits))
            (funcall pending #'ignore)
            (should (string-match-p "^\\*\\* Discussion$"
                                    (tibetan-discussion-test--read file)))
            ;; landed → no longer in flight
            (tibetan-discussion--request file t)
            (should (= 2 submits)))
        (when added (setq features (delq 'gptel features)))))))


(ert-deftest tibetan-discussion-submit-not-without-the-claude-backend ()
  "3.12.2026: a request must not go out while the backend is not
Claude's (`tibetan-analysis--ensure-gptel-ready' says no — a batch Emacs
whose gptel still had its default backend sent two requests, with the
Anthropic key, to api.openai.com).  Nothing is sent; the request ends
as failed, with the reason."
  (tibetan-discussion-test--with-corpus "en"
    (let ((added (not (featurep 'gptel)))
          (pending nil) (sent 0) (status nil))
      (when added (provide 'gptel))
      (unwind-protect
          (cl-letf (((symbol-function 'tibetan-claude-queue-submit)
                     (lambda (job &rest _) (setq pending job)))
                    ((symbol-function 'tibetan-analysis--ensure-gptel-ready)
                     (lambda () nil))
                    ((symbol-function 'gptel-request)
                     (lambda (&rest _) (cl-incf sent))))
            (tibetan-discussion--submit "bcat-test" file (lambda () (cons "s" "u")) #'ignore)
            (funcall pending (lambda (s) (setq status s)))
            (should (= 0 sent))
            (should (eq 'error (plist-get status :status)))
            (should (string-match-p "Claude" (format "%s" (plist-get status :error)))))
        (when added (setq features (delq 'gptel features)))))))

(defvar gptel-model)

(ert-deftest tibetan-discussion-submit-uses-the-cat-model ()
  "Carsten 27.11.: the model of the CAT's requests is set in its own
configuration (`bcat-model') — the live Emacs sent them to whatever
gptel's global model happened to be (claude-sonnet-4-6, set at run
time, while the init file says claude-opus-4-8).  Every request through
`tibetan-discussion--submit' (sentence, commentary, survey, outline)
goes out with `bcat-model'; nil follows gptel's own."
  (let ((file (make-temp-file "bcat-model-")) (added (not (featurep 'gptel)))
        (seen '()) (pending nil))
    (when added (provide 'gptel))
    (unwind-protect
        (cl-letf (((symbol-function 'tibetan-claude-queue-submit)
                   (lambda (job &rest _) (setq pending job)))
                  ((symbol-function 'tibetan-analysis--ensure-gptel-ready) (lambda () t))
                  ((symbol-function 'run-at-time) (lambda (_s _r fn &rest args) (apply fn args)))
                  ((symbol-function 'gptel-request)
                   (lambda (_prompt &rest args)
                     (push gptel-model seen)
                     (funcall (plist-get args :callback) "{}" nil))))
          (let ((gptel-model 'claude-sonnet-4-6))
            (let ((bcat-model "claude-fable-5-2"))
              (tibetan-discussion--submit "test" file (lambda () '("s" . "u")) #'ignore)
              (funcall pending #'ignore))
            (let ((bcat-model nil))
              (tibetan-discussion--submit "test" file (lambda () '("s" . "u")) #'ignore)
              (funcall pending #'ignore)))
          (should (equal '(claude-fable-5-2 claude-sonnet-4-6) (reverse seen))))
      (when added (setq features (delq 'gptel features)))
      (delete-file file))))

(defvar gptel-temperature)

(ert-deftest tibetan-discussion-submit-sends-no-temperature ()
  "Carsten 27.11. (Opus 5.5 as the CAT's model, Fable 5.2 as a second
opinion): Fable 5.2 takes no sampling parameters — a request with a
temperature is rejected —, and gptel sends `gptel-temperature' (1.0)
whenever it is set.  A CAT request goes out without one (1.0 is the
API's default anyway, nothing changes for Sonnet 4.6 or Opus 5.5)."
  (let ((file (make-temp-file "bcat-temperature-")) (added (not (featurep 'gptel)))
        (seen 'unset) (pending nil))
    (when added (provide 'gptel))
    (unwind-protect
        (cl-letf (((symbol-function 'tibetan-claude-queue-submit)
                   (lambda (job &rest _) (setq pending job)))
                  ((symbol-function 'tibetan-analysis--ensure-gptel-ready) (lambda () t))
                  ((symbol-function 'run-at-time) (lambda (_s _r fn &rest args) (apply fn args)))
                  ((symbol-function 'gptel-request)
                   (lambda (_prompt &rest args)
                     (setq seen gptel-temperature)
                     (funcall (plist-get args :callback) "{}" nil))))
          (let ((gptel-temperature 1.0))
            (tibetan-discussion--submit "test" file (lambda () '("s" . "u")) #'ignore)
            (funcall pending #'ignore))
          (should (null seen)))
      (when added (setq features (delq 'gptel features)))
      (delete-file file))))

(ert-deftest tibetan-discussion-submit-keeps-the-model-it-was-sent-with ()
  "Carsten 27.11. (second round: Opus asks Fable): a request keeps the
model that was current when it was submitted — the queue may send it
later, when a let-binding of `bcat-model' (Fable for the second
opinion) has long ended."
  (let ((file (make-temp-file "bcat-model-later-")) (added (not (featurep 'gptel)))
        (seen nil) (pending nil))
    (when added (provide 'gptel))
    (unwind-protect
        (cl-letf (((symbol-function 'tibetan-claude-queue-submit)
                   (lambda (job &rest _) (setq pending job)))
                  ((symbol-function 'tibetan-analysis--ensure-gptel-ready) (lambda () t))
                  ((symbol-function 'run-at-time) (lambda (_s _r fn &rest args) (apply fn args)))
                  ((symbol-function 'gptel-request)
                   (lambda (_prompt &rest args)
                     (setq seen gptel-model)
                     (funcall (plist-get args :callback) "{}" nil))))
          (let ((bcat-model "claude-opus-5-5"))
            (let ((bcat-model "claude-fable-5-2"))
              (tibetan-discussion--submit "test" file (lambda () '("s" . "u")) #'ignore))
            ;; the queue sends it now
            (funcall pending #'ignore))
          (should (eq 'claude-fable-5-2 seen)))
      (when added (setq features (delq 'gptel features)))
      (delete-file file))))

(ert-deftest bcat-model-default-is-opus ()
  "Carsten 27.11., after the comparison of Sonnet 4.6, Opus 5.5 and
Fable 5.2 on TĀ 1012, 1025 and bDen gnyis 28: „Opus 5.5 als Vorgabe“ —
cleaner forms and translations than Sonnet 4.6 for about two and a half
to three times the price; Fable for hard sentences, not as default."
  (should (equal "claude-opus-5-5" (eval (car (get 'bcat-model 'standard-value)) t))))

(ert-deftest tibetan-discussion-submit-ignores-the-reasoning-call ()
  "Bug (27.11., found before switching to Opus 5.5): with a model that
thinks (Opus 5.5, Fable 5.2 — thinking always on), gptel calls the
callback TWICE: first with (reasoning . TEXT), then with the answer.
The first call was taken for „no response“ — the queue got an error
status (counted as failed, ON-FAIL ran, the in-flight mark dropped),
and then a second `done' with ok.  The reasoning call is to be ignored:
one landing, one `done' with ok, no failure."
  (let ((file (make-temp-file "bcat-reasoning-")) (added (not (featurep 'gptel)))
        (statuses '()) (landed 0) (failed 0) (pending nil))
    (when added (provide 'gptel))
    (unwind-protect
        (cl-letf (((symbol-function 'tibetan-claude-queue-submit)
                   (lambda (job &rest _) (setq pending job)))
                  ((symbol-function 'tibetan-analysis--ensure-gptel-ready) (lambda () t))
                  ((symbol-function 'run-at-time) (lambda (_s _r fn &rest args) (apply fn args)))
                  ((symbol-function 'gptel-request)
                   (lambda (_prompt &rest args)
                     (let ((cb (plist-get args :callback)))
                       (funcall cb '(reasoning . "Let me think about the sandhi …") nil)
                       (funcall cb "{\"segments\": []}" nil)))))
          (tibetan-discussion--submit "test" file (lambda () '("s" . "u"))
                                      (lambda (_f _r) (cl-incf landed))
                                      (lambda (_f _r) (cl-incf failed)))
          (funcall pending (lambda (status) (push (plist-get status :status) statuses)))
          (should (= 1 landed))
          (should (= 0 failed))
          (should (equal '(ok) statuses)))
      (when added (setq features (delq 'gptel features)))
      (delete-file file))))

(ert-deftest tibetan-discussion-fetched-by-c-c-u-g ()
  "§5.64: C-c u G requests the missing discussion of a sentence whose
Claude, DharmaMitra and reference are already there (a reference
added later — Rahula for the Abhidharmasamuccaya); never when one
exists; the landing runs `tibetan-discussion-after-land-functions'."
  (tibetan-discussion-test--with-corpus "en"
    (let ((requested '()) (landed '()))
      (cl-letf (((symbol-function 'tibetan-cascade--fire-sentence)
                 (lambda (&rest _) nil))
                ((symbol-function 'tibetan-discussion--request)
                 (lambda (f &optional _force) (push (file-name-nondirectory f) requested) t)))
        (let ((r (tibetan-cascade-fetch (list :source src :sent-nums '(2) :label "Satz 2"))))
          (should (equal (list (file-name-nondirectory file)) requested))
          (should (equal 1 (plist-get r :companion))))
        (setq requested '())
        (let ((tibetan-discussion-after-land-functions
               (list (lambda (f) (push (file-name-nondirectory f) landed)))))
          (tibetan-discussion--land file tibetan-discussion-test--response))
        (should (equal (list (file-name-nondirectory file)) landed))
        (tibetan-cascade-fetch (list :source src :sent-nums '(2) :label "Satz 2"))
        (should-not requested)))))

(ert-deftest tibetan-discussion-command-at-point ()
  "C-c u c in a cascade source re-creates the discussion for the
sentence at point (FORCE); in an old par-NNN file the old
similarity matrix keeps its key."
  (tibetan-discussion-test--with-corpus "en"
    (let ((calls '()) (old nil))
      (cl-letf (((symbol-function 'tibetan-discussion--request)
                 (lambda (f &optional force) (push (cons f force) calls)))
                ((symbol-function 'tibetan-translation-comparison-refresh)
                 (lambda () (setq old t))))
        (with-current-buffer (find-file-noselect src)
          (goto-char (point-min))
          (re-search-forward "^naumi")
          (tibetan-translation-compare-dwim))
        (should (equal (list (cons (file-truename file) t))
                       (mapcar (lambda (c) (cons (file-truename (car c)) (cdr c)))
                               calls)))
        (let ((par (expand-file-name "par-007.org" folder)))
          (with-temp-file par (insert "* Reference Translations\n"))
          (with-current-buffer (find-file-noselect par)
            (tibetan-translation-compare-dwim)))
        (should old)))))

(ert-deftest tibetan-discussion-submit-reports-failure ()
  "11.11. (MSA IX.62, C-u C-c u G ohne Netz): a request that ends
without an answer — no response, an error, retries exhausted — was only
dropped from the in-flight marks; the caller (the commentary run) never
heard of it and waited for ever.  FAIL is called with FILE and the
reason, outside the queue's callback; LAND is not."
  (let ((on-fail nil) (failed nil) (landed nil)
        (file (make-temp-file "disc-fail-" nil ".org")))
    (unwind-protect
        (cl-letf (((symbol-function 'tibetan-claude-queue-submit)
                   (lambda (_thunk &rest args) (setq on-fail (plist-get args :on-fail)) t))
                  ((symbol-function 'run-at-time)
                   (lambda (_time _repeat fn &rest args) (apply fn args) nil)))
          (should (tibetan-discussion--submit "bcat-commentary-1" file
                                              (lambda () (cons "S" "U"))
                                              (lambda (_f _r) (setq landed t))
                                              (lambda (f reason) (setq failed (list f reason)))))
          (should (functionp on-fail))
          (funcall on-fail '(:status error :error "no response"))
          (should (equal (list file "no response") failed))
          (should-not landed)
          (should-not (tibetan-discussion--inflight-p "bcat-commentary-1" file)))
      (delete-file file))))

(provide 'tibetan-translation-discussion-test)
;;; tibetan-translation-discussion-test.el ends here
