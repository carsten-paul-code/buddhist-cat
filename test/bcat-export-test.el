;;; bcat-export-test.el --- Tests for C-c u H on template files  -*- lexical-binding: t; -*-

;;; Commentary:
;; §5.74 step 4 (Carsten 28.10.2026): the handout is no function of its
;; own any more — C-c u H exports exactly the sentence file to PDF and
;; puts it on the reMarkable; C-c u G ends with it.  PDF: no title
;; block, tables flush left at natural width, a running head
;; "folder · work · Satz N · verse".  rmapi and LaTeX are stubbed except
;; in the skip-unless smoke test.

;;; Code:

(require 'ert)
(require 'cl-lib)

(let ((root (expand-file-name ".." (file-name-directory
                                    (or load-file-name buffer-file-name)))))
  (dolist (d '("persist" "core" "analysis" "philology" "data" "config" "doc-prep" "test"))
    (add-to-list 'load-path (expand-file-name d root))))

(require 'org)
(require 'bcat-export)
(require 'bcat-sentence-test)
(require 'bcat-analysis-test)

(defun bcat-export-test--view-of (file)
  "The file C-c u H writes the view of the sentence FILE to (5.11.)."
  (expand-file-name (concat "pdfview-" (file-name-nondirectory file)) (file-name-directory file)))

(ert-deftest bcat-export-running-head ()
  "The running head: folder of the source · work title (from the
source's #+TITLE before „ — “, italic) · Satz N · verse — LaTeX-safe."
  (should (equal (concat "#+LATEX_HEADER: \\usepackage{fancyhdr}\\pagestyle{fancy}\\fancyhf{}\\renewcommand{\\headrulewidth}{0.4pt}\n"
                         "#+LATEX_HEADER: \\fancyhead[L]{\\small Tibetisch V · \\textit{bDen pa gnyis la 'jug pa (Satyadvayāvatāra)} · Satz 9 · SDA 9}\\fancyhead[R]{\\small\\thepage}\n")
                 (bcat-export-head-lines "Tibetisch V" "bDen pa gnyis la 'jug pa (Satyadvayāvatāra)" 9 "SDA 9")))
  (should (string-match-p "Satz 3}" (bcat-export-head-lines "K" "W" 3 nil)))
  (should (string-match-p (regexp-quote "A\\&B 50\\%") (bcat-export-head-lines "A&B 50%" "W" 1 nil))))

(ert-deftest bcat-export-info-from-file ()
  "Folder, work, sentence and verse come from the sentence file and its
source."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (let ((info (bcat-export-info (tibetan-sentence--filepath 9 folder src))))
      (should (equal (file-name-nondirectory (directory-file-name dir)) (plist-get info :folder)))
      (should (equal "bDen pa gnyis la 'jug pa" (plist-get info :work)))
      (should (equal 9 (plist-get info :sent-num)))
      (should (equal "SDA 9" (plist-get info :verse)))
      (should (equal "SDA 9" (plist-get info :label))))))

(ert-deftest bcat-export-speaking-names ()
  "Carsten 30.10.: „dass die PDFs möglichst sprechend benannt sind z.B.
...IX.60.pdf und zusätzlich im Handouts Ordner gespeichert sind“.  The
document on the reMarkable is named after the verse (SDA 9, MSA
IX.60), without one „Satz N“; the copy in the source's handouts/ is
<short>-<verse number> (bden-9.pdf, msa-IX.60.pdf), without a verse
<short>-satz-N — beside the old handouts (<short>-par-60 …)."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (let ((info (bcat-export-info (tibetan-sentence--filepath 9 folder src))))
      (should (equal "SDA 9" (plist-get info :label)))
      (should (equal (expand-file-name "handouts/bden-9.pdf" dir) (plist-get info :handout))))
    (with-temp-file src
      (insert (replace-regexp-in-string ":VERSE: SDA 9\n" "" bcat-sentence-test--source)))
    (let ((info (bcat-export-info (tibetan-sentence--filepath 9 folder src))))
      (should (equal "Satz 9" (plist-get info :label)))
      (should (equal (expand-file-name "handouts/bden-satz-9.pdf" dir) (plist-get info :handout))))))

(ert-deftest bcat-export-handouts-at-text-level ()
  "Carsten 31.10. (AS Satz 1002, the PDF in Sanskrit/handouts/): „Das
Muster sollte … immer gleich sein … Handouts kommen in den handouts
Ordner auf der obersten Ebene des Textes.“  The text's folder is the one
right below the semester (WS26-27/, SS26/) — the source's own folder
for TĀ and Tibetisch V, the one above for AS and MSA with their language
folders; without a semester the source's folder.  #+CAT_HANDOUTS:
names the handouts folder itself (relative to the source)."
  (dolist (c '(("/x/WS26-27/Abhidharmasamuccaya/Sanskrit/asam-1-cat.org" . "/x/WS26-27/Abhidharmasamuccaya/")
               ("/x/WS26-27/Mahayanasutralamkara/Sthiramati-9/savbh-9-cat.org" . "/x/WS26-27/Mahayanasutralamkara/")
               ("/x/WS26-27/Tantraloka/tantraloka-1.org" . "/x/WS26-27/Tantraloka/")
               ("/x/WS26-27/Tibetisch V/bden-gnyis-cat.org" . "/x/WS26-27/Tibetisch V/")
               ("/x/SS26/Tibetisch IV/work in progress/Milarepa-prepared.org" . "/x/SS26/Tibetisch IV/")
               ("/tmp/bcat-x/src.org" . "/tmp/bcat-x/")))
    (should (equal (cdr c) (bcat-export--text-folder (car c)))))
  (let* ((dir (make-temp-file "bcat-handouts-" t))
         (src (expand-file-name "WS26-27/Werk/Sanskrit/src.org" dir)))
    (unwind-protect
        (progn
          (make-directory (file-name-directory src) t)
          (with-temp-file src (insert "#+TITLE: W\n"))
          (should (equal (expand-file-name "WS26-27/Werk/handouts/src-1.1.pdf" dir)
                         (bcat-export--handout src "src-1.1")))
          (with-temp-file src (insert "#+TITLE: W\n#+CAT_HANDOUTS: ../../Andere/handouts\n"))
          (should (equal (expand-file-name "WS26-27/Andere/handouts/src-1.1.pdf" dir)
                         (bcat-export--handout src "src-1.1"))))
      (delete-directory dir t))))

(ert-deftest bcat-export-wraps-wide-tables ()
  "31.10., TĀ Satz 1008 (and TĀ 1, 1000, 1001, MSA 130, 132): tables
written before the wrapping of long cells have a cell wider than the
page; the PDF shrank them to an unreadable size.  The export copy
breaks such a cell at its „·“ into further lines of the table (the
file stays as it is); a table without a long cell is left alone."
  (let ((wide (concat "| vakṣyamāṇa-ṣaḍardha-śāstra-artha-garbhīkāreṇa |\n"
                      "| √vac · ṣaḍ-ardha · śāstra · artha · garbhī-√kṛ-a |\n"
                      "| √vac (2) speak · -ṣyamāṇa fut. pass. part. · ṣaḍ six · ardha half · śāstra treatise · artha meaning · garbhī- womb/containing · √kṛ (8) make · -a action noun |\n"
                      "| by incorporating the meaning of the Ṣaḍardhaśāstra to be expounded |\n"
                      "| m. inst. sg. |\n"))
        (narrow "| iha | khalu |\n| —   | —     |\n"))
    (with-temp-buffer
      (insert "* Segments\n** Segment 687\n" wide "\n" narrow "\n⟦687⟧ *Translation:* Here.\n")
      (org-mode)
      (bcat-export--wrap-wide-tables)
      (let ((lines (split-string (buffer-string) "\n")))
        (should (cl-every (lambda (l) (or (not (string-prefix-p "|" l))
                                          (<= (string-width l) bcat-export-wide-table-width)))
                          lines))
        (should (member "| iha | khalu |" lines))
        (should (string-match-p "-a action noun" (buffer-string)))
        (should (string-match-p "^⟦687⟧ \\*Translation:\\* Here\\.$" (buffer-string)))))))

(ert-deftest bcat-export-file-moves-only-its-own-pdf ()
  "30.10.: the first version moved whatever path the export returned —
a test stub's /tmp/x.pdf existed on Carsten's machine and was moved
into the fixture and deleted with it.  Only the PDF beside the sentence
file (the one the export made) goes to handouts/; any other file stays
where it is."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (let ((elsewhere (make-temp-file "bcat-foreign-" nil ".pdf" "FOREIGN")))
      (unwind-protect
          (cl-letf (((symbol-function 'bcat-export-pdf) (lambda (&rest _) elsewhere)))
            (let ((bcat-export-upload nil))
              (bcat-export-file (tibetan-sentence--filepath 9 folder src))
              (should (file-exists-p elsewhere))
              (should-not (file-exists-p (expand-file-name "handouts/bden-9.pdf" dir)))))
        (when (file-exists-p elsewhere) (delete-file elsewhere))))))

(ert-deftest bcat-export-file-moves-to-handouts ()
  "C-c u H (and so C-c u G) puts the PDF into the handouts folder under
its speaking name — Carsten 30.10.: „Das PDF brauchen wir nicht noch
mal im Analyse Ordner“ — each export anew, the latest wins."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (let* ((file (tibetan-sentence--filepath 9 folder src))
           (pdf (concat (file-name-sans-extension file) ".pdf"))
           (copy (expand-file-name "handouts/bden-9.pdf" dir))
           (content "PDF 1"))
      (cl-letf (((symbol-function 'bcat-export-pdf)
                 (lambda (&rest _) (with-temp-file pdf (insert content)) pdf)))
        (let ((bcat-export-upload nil))
          (should (equal copy (bcat-export-file file)))
          (should-not (file-exists-p pdf))
          (should (equal "PDF 1" (with-temp-buffer (insert-file-contents copy) (buffer-string))))
          (setq content "PDF 2")
          (bcat-export-file file)
          (should-not (file-exists-p pdf))
          (should (equal "PDF 2" (with-temp-buffer (insert-file-contents copy) (buffer-string)))))))))

(ert-deftest bcat-export-after-fetch-uploads ()
  "C-c u G ends with C-c u H: after the analysis has landed, the file is
exported and uploaded once — folder = the work, document named after
the verse („SDA 9“).
Switched off (`bcat-export-auto' nil): nothing."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (let ((exported '()) (uploaded '()))
      (cl-letf (((symbol-function 'bcat-export-pdf)
                 (lambda (file &rest _) (push file exported) "/nonexistent/bcat-test.pdf"))
                ((symbol-function 'tibetan-discussion-paper--upload)
                 (lambda (pdf title label &rest _) (push (list pdf title label) uploaded) t))
                ;; The fixture lives under the temp directory, which the
                ;; hook skips (next test) — here it stands for a real source.
                ((symbol-function 'tibetan-discussion-paper--temp-source-p) #'ignore))
        (let ((bcat-export-auto t) (bcat-export-upload t))
          (bcat-sentence-test--with-stubs bcat-sentence-test--answer
            (add-hook 'bcat-sentence-after-fetch-functions #'bcat-export-after-fetch)
            (bcat-sentence-test--fetch src)))
        ;; 5.11.: exported is the file's view (one document with jump marks).
        (should (equal (list (bcat-export-test--view-of (tibetan-sentence--filepath 9 folder src))) exported))
        (should (equal '(("/nonexistent/bcat-test.pdf" "bDen pa gnyis la 'jug pa" "SDA 9")) uploaded))
        (setq exported nil uploaded nil)
        (let ((bcat-export-auto nil))
          (bcat-export-after-fetch (tibetan-sentence--filepath 9 folder src)))
        (should-not exported)
        (should-not uploaded)))))

(ert-deftest bcat-export-status ()
  "Carsten 29.10.: a status after C-c u G.  The export writes on the
sentence's status line — PDF, then the upload with the document name
as placed (or the reason it failed)."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (let ((file (tibetan-sentence--filepath 9 folder src))
          (bcat-status-show nil)
          (bcat-status--entries (make-hash-table :test 'equal)))
      (when (get-buffer bcat-status-buffer-name) (kill-buffer bcat-status-buffer-name))
      (bcat-status-begin "C-c u G" "Satz 9" (list (cons file "Satz 9")))
      (cl-letf (((symbol-function 'bcat-export-pdf) (lambda (&rest _) "/nonexistent/bcat-test.pdf"))
                ((symbol-function 'tibetan-discussion-paper--upload)
                 (lambda (_pdf _title _label &optional done &rest _)
                   (funcall done t "/Reading/bDen/Satz 9 2026-10-29 1802") t)))
        (let ((bcat-export-upload t)) (bcat-export-file file)))
      (should (string-match-p
               "^  Satz 9  PDF ✓ · reMarkable ✓ /Reading/bDen/Satz 9 2026-10-29 1802$"
               (with-current-buffer bcat-status-buffer-name (buffer-string))))
      (kill-buffer bcat-status-buffer-name))))

(ert-deftest bcat-export-after-fetch-skips-fixtures ()
  "A sentence file under `temporary-file-directory' is a test fixture:
C-c u G's export hook never builds or uploads it, even with
`bcat-export-auto' on — an ERT run in a live Emacs (where the batch
runner's switch does not apply) must not put fixtures on the device
(the §5.69 incident, 26.10.: `Reading/D/Satz 4')."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (let ((exported 0) (uploaded 0))
      (cl-letf (((symbol-function 'bcat-export-pdf)
                 (lambda (&rest _) (cl-incf exported) "/nonexistent/bcat-test.pdf"))
                ((symbol-function 'tibetan-discussion-paper--upload)
                 (lambda (&rest _) (cl-incf uploaded) t)))
        (let ((bcat-export-auto t) (bcat-export-upload t))
          (bcat-export-after-fetch (tibetan-sentence--filepath 9 folder src))))
      (should (= 0 exported))
      (should (= 0 uploaded)))))

(ert-deftest bcat-export-command ()
  "C-c u H: in a template sentence file it exports that file; on a
sentence in the source it exports that sentence's file; an old-layout
file is not exported (C-c u G first)."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (let ((file (tibetan-sentence--filepath 9 folder src))
          (exported '()))
      (cl-letf (((symbol-function 'bcat-export-pdf)
                 (lambda (f &rest _) (push f exported) "/nonexistent/bcat-test.pdf"))
                ((symbol-function 'tibetan-discussion-paper--upload) (lambda (&rest _) t)))
        (with-current-buffer (find-file-noselect file)
          (bcat-export))
        ;; 5.11.: exported is the file's view.
        (should (equal (list (bcat-export-test--view-of file)) exported))
        (setq exported nil)
        (with-current-buffer (find-file-noselect src)
          (goto-char (point-min))
          (re-search-forward "^\\*\\*\\*\\* Segment 38")
          (bcat-export))
        (should (equal (list (bcat-export-test--view-of file)) exported))
        (setq exported nil)
        (let ((bcat-sentence-templates nil))
          (delete-file file)
          (bcat-sentence-test--create src))
        (with-current-buffer (find-file-noselect src)
          (goto-char (point-min))
          (re-search-forward "^\\*\\*\\*\\* Segment 38")
          (bcat-export))
        (should-not exported)))))

(ert-deftest bcat-export-replaces-discussion-paper ()
  "C-c u D (the old discussion paper) in a source with a template: the
paper is gone (its sections no longer exist) — C-c u H runs instead."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (let ((exported 0) (built 0))
      (cl-letf (((symbol-function 'bcat-export) (lambda () (interactive) (cl-incf exported)))
                ((symbol-function 'tibetan-discussion-paper-build)
                 (lambda (&rest _) (cl-incf built) "/tmp/x.org")))
        (require 'tibetan-discussion-paper)
        (with-current-buffer (find-file-noselect src)
          (goto-char (point-min))
          (re-search-forward "^\\*\\*\\*\\* Segment 38")
          (tibetan-discussion-paper)))
      (should (= 1 exported))
      (should (= 0 built)))))

(ert-deftest bcat-export-verse-units ()
  "29.10.: the glossed verse lines are longer than the text width; LaTeX
broke them inside a gloss (hyphenated „[ob-struction]“, „[CONV“ / „·
cond.]“) and left the shad „/“ alone on a line.  A glossed line is
made of unbreakable word+gloss units — a break falls only between
them — and the shad is tied to the last; such a verse is set ragged
right (justified, TeX let the longest line run into the margin rather
than stretch three spaces).  Plain lines and plain verses stay as they
are."
  (should (equal (concat "\\begin{verse}\n"
                         "\\rightskip=0pt plus 1fil\\relax%\n"
                         "\\mbox{rnal 'byor pa \\bcatg{[yogin]}} \\mbox{yis \\bcatg{[ERG]}} "
                         "\\mbox{na \\bcatg{[CONV · cond.]}}~/~/\\\\\n"
                         "brjod du med pa/ /\\\\\n"
                         "\\end{verse}\n")
                 (bcat-export--verse-units
                  (concat "\\begin{verse}\n"
                          "rnal 'byor pa [yogin] yis [ERG] na [CONV · cond.] / /\\\\\n"
                          "brjod du med pa/ /\\\\\n"
                          "\\end{verse}\n"))))
  (let ((plain "\\begin{verse}\nbrjod du med pa/ /\\\\\n\\end{verse}\n"))
    (should (equal plain (bcat-export--verse-units plain)))))

(ert-deftest bcat-export-verse-units-long-gloss ()
  "30.10., TĀ Satz 1001: „śiva-śāsana-āgama-rahasya-ācchādana-dhvaṃsi
[destroying the concealment of the secret of Śiva's teaching-tradition]“
is one unit longer than the line and ran into the margin.  A unit
longer than `bcat-export-unit-max' may break between the words of its
gloss — never inside a word; the bracket stays with its word and its
last gloss word.  Shorter units stay whole (29.10.)."
  (let ((bcat-export-unit-max 50))
    (should (equal (concat "\\begin{verse}\n"
                           "\\rightskip=0pt plus 1fil\\relax%\n"
                           "\\mbox{me \\bcatg{[my]}} \\mbox{dhvaṃsi \\bcatg{[destroying}} \\mbox{\\bcatg{the}} \\mbox{\\bcatg{concealment}}"
                           " \\mbox{\\bcatg{of}} \\mbox{\\bcatg{Śiva's}} \\mbox{\\bcatg{teaching-tradition]}}~//\\\\\n"
                           "\\end{verse}\n")
                   (bcat-export--verse-units
                    (concat "\\begin{verse}\n"
                            "me [my] dhvaṃsi [destroying the concealment of Śiva's teaching-tradition] //\\\\\n"
                            "\\end{verse}\n"))))))

(ert-deftest bcat-export-tables-fit ()
  "30.10., TĀ Satz 1001: the metre table (19 syllables and the pause)
ran off the page.  A table wider than the line is scaled down to it
\(bcattable: measured, then scaled) — narrower ones keep their size;
18.11.: inside the tables of a segment all by the widest
\(`bcat-export-table-runs').  graphicx's \\scalebox comes with adjustbox."
  (should (equal (concat "\\begin{bcattable}\n"
                         "\\begin{tabular}{ll}\na & b\\\\\n\\end{tabular}\n"
                         "\\end{bcattable}\n")
                 (bcat-export--table-filter "\\begin{tabular}{ll}\na & b\\\\\n\\end{tabular}\n"
                                            'latex nil)))
  (should (string-match-p (regexp-quote "\\usepackage{adjustbox}") (bcat-export--font-lines))))

(ert-deftest bcat-export-table-ends-paragraph ()
  "30.10., TĀ 1002–1007: since 1f6da5b „⟦683⟧ Translation:“ hung on
the segment table in the PDF — the table filter cut the blank line
after the table, and the next paragraph ran on beside the adjustbox.
The table keeps its blank line: in the LaTeX of a table and a
paragraph, a blank line stands between them."
  (should (string-suffix-p "\\end{bcattable}\n\n"
                           (bcat-export--table-filter
                            "\\begin{tabular}{l}\na\\\\\n\\end{tabular}\n\n" 'latex nil)))
  (require 'ox-latex)
  (let* ((org-export-filter-table-functions (list #'bcat-export--table-filter))
         (latex (org-export-string-as "| a | b |\n\n⟦683⟧ *Translation:* Not having heard\n"
                                      'latex t)))
    (should (string-match-p "\\\\end{bcattable}\n\n+⟦683⟧" latex))))

(ert-deftest bcat-export-missing-characters ()
  "30.10.: Satz 1001 showed boxes for ¦ and the status said „PDF ✓“ — a
missing glyph is only a LaTeX warning.  The export reads the log:
the status line names the missing characters."
  (should (equal '(("¦" . "Noto Sans Devanagari") ("⏑" . "Times New Roman"))
                 (bcat-export--missing-characters
                  (concat "Missing character: There is no ¦ (U+00A6) in font name:Noto Sans Devanagari:mode=harf;script=dev2;language=dflt;!\n"
                          "Missing character: There is no ¦ (U+00A6) in font name:Noto Sans Devanagari:mode=harf;!\n"
                          "Missing character: There is no ⏑ (U+23D1) in font Times New Roman/OT:script=latn;!\n"))))
  ;; The real log quotes the font (30.10., TĀ 1.1 with Sanderson): the
  ;; first version read the font as „"name“.  An invisible character
  ;; (U+009A, from a mis-decoded „Ś“ in a transcript) is named by its
  ;; code in the status.
  (let ((real (concat "Missing character: There is no \u009a (U+009A) in font \"name:Times New Roman:mode=node;script=latn;language=dflt;\"!\n"
                      "Missing character: There is no ¦ (U+00A6) in font \"name:Noto Sans Devanagari:mode=harf;script=dev2;\"!\n")))
    (should (equal '(("\u009a" . "Times New Roman") ("¦" . "Noto Sans Devanagari"))
                   (bcat-export--missing-characters real)))
    (should (equal "U+009A (Times New Roman), ¦ (Noto Sans Devanagari)"
                   (bcat-export--missing-text (bcat-export--missing-characters real)))))
  (should-not (bcat-export--missing-characters "Output written on x.pdf (7 pages).\n"))
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (let* ((file (tibetan-sentence--filepath 9 folder src))
           (pdf (concat (file-name-sans-extension file) ".pdf")))
      (cl-letf (((symbol-function 'bcat-export-pdf)
                 (lambda (&rest _)
                   (setq bcat-export--missing '(("¦" . "Noto Sans Devanagari")))
                   (with-temp-file pdf (insert "PDF")) pdf)))
        (let ((bcat-export-upload nil)
              (bcat-status-show nil)
              (bcat-status--entries (make-hash-table :test 'equal)))
          (bcat-status-begin "C-c u H" "Satz 9" (list (cons file "SDA 9")))
          (bcat-export-file file)
          (should (string-match-p "^  SDA 9  PDF ✓ · fehlende Zeichen: ¦ (Noto Sans Devanagari)$"
                                  (with-current-buffer bcat-status-buffer-name (buffer-string))))
          (kill-buffer bcat-status-buffer-name))))))

(ert-deftest bcat-export-missing-characters-of-both-pdfs ()
  "19.11.: C-c u H sets two PDFs when the file has „Worum es geht“ — the
status names the characters either lacks, the file's first, each once;
and what an earlier export lacked is not carried into one without the
second PDF."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (let* ((file (tibetan-sentence--filepath 9 folder src))
           (overview t))
      (cl-letf (((symbol-function 'bcat-export-views)
                 (lambda (_f) (append (list :view "* Reading\nR.\n")
                                      (and overview (list :overview "* Worum es geht\nW.\n")))))
                ((symbol-function 'bcat-export-pdf)
                 (lambda (f &rest _)
                   (let ((pdf (concat (file-name-sans-extension f) ".pdf")))
                     (setq bcat-export--missing
                           (if (string-match-p "condensed" f)
                               '(("⏑" . "Times New Roman") ("¦" . "Noto Sans Devanagari"))
                             '(("¦" . "Noto Sans Devanagari"))))
                     (with-temp-file pdf (insert "PDF")) pdf))))
        (let ((bcat-export-upload nil)
              (bcat-status-show nil)
              (bcat-status--entries (make-hash-table :test 'equal))
              (line (lambda () (with-current-buffer bcat-status-buffer-name
                                 (goto-char (point-max))
                                 (forward-line -1)
                                 (buffer-substring-no-properties (line-beginning-position) (line-end-position))))))
          (bcat-status-begin "C-c u H" "Satz 9" (list (cons file "SDA 9")))
          (bcat-export-file file)
          (should (equal "  SDA 9  PDF ✓ · fehlende Zeichen: ¦ (Noto Sans Devanagari), ⏑ (Times New Roman)"
                         (funcall line)))
          (setq overview nil)
          (setq bcat-export--missing '(("x" . "Stale")))
          (bcat-status-begin "C-c u H" "Satz 9" (list (cons file "SDA 9")))
          (bcat-export-file file)
          (should (equal "  SDA 9  PDF ✓ · fehlende Zeichen: ¦ (Noto Sans Devanagari)" (funcall line)))
          (kill-buffer bcat-status-buffer-name))))))

(ert-deftest bcat-export-colours ()
  "Carsten 31.10.: reading the segment on the reMarkable (Paper Pro,
colour) „fällt es mir schwer … die einzelnen Wörter im Überblick zu
halten“ — colour, word against gloss.  The first try (words blue) came
out greyish on the device and took contrast from the words: „kehren wir
es einfach so um“ — the words stay black; blue (\bcatg) are the glosses
in the line with the vocabulary and in every table the rows below the
words (formation, parts, gloss, form).  The metre table of the
Recitation stays uncoloured (its second row only – and ⏑).  Same
evening, TĀ 1006: „In den Segmenttabellen sollte dann auch die
Übersetzung der einzelnen Terme schwarz sein, dann sehe ich gleich was
wichtig ist“ — the gloss row (next to last, as in
`bcat-sentence--dictionary-words') is black too; per band of a table
cut by \\hline."
  (let ((head (bcat-export--font-lines)))
    (should (string-match-p (regexp-quote "\\usepackage{xcolor}") head))
    (should (string-match-p (regexp-quote "\\definecolor{bcatgloss}{HTML}{1F4E9E}") head))
    (should (string-match-p (regexp-quote "\\newcommand{\\bcatg}[1]{\\textcolor{bcatgloss}{#1}}") head))
    ;; 9.11. (TĀ 1009): the original under ⟦N⟧ bold in its colour, the
    ;; segment's translation italic in its own, a small title over the
    ;; parts of the words.
    (should (string-match-p (regexp-quote (format "\\definecolor{bcatorig}{HTML}{%s}" bcat-export-original-color)) head))
    (should (string-match-p (regexp-quote (format "\\definecolor{bcattrans}{HTML}{%s}" bcat-export-translation-color)) head))
    ;; 4.12.: the original ends the paragraph of its mark; no page
    ;; breaks inside it (bcat-export-mark-stays-with-its-table-smoke)
    (should (string-match-p (regexp-quote "\\newcommand{\\bcatorig}[1]{\\\\{\\bfseries\\color{bcatorig}#1}{\\interlinepenalty=10000 \\par}}") head))
    (should (string-match-p (regexp-quote "\\newcommand{\\bcattrans}[1]{{\\itshape\\color{bcattrans}#1}}") head))
    (should (string-match-p (regexp-quote "\\newcommand{\\bcatsub}[1]{") head)))
  (let ((out (bcat-export--table-filter
              (concat "\\begin{tabular}{ll}\n"
                      "iha & \\href{steinert:x}{khalu}\\\\\n"
                      "here & indeed\\\\\n"
                      "ind. & \\\\\n"
                      "\\end{tabular}\n\n")
              'latex nil)))
    (should (string-match-p (regexp-quote "\niha & \\href{steinert:x}{khalu}\\\\\n") out))
    (should (string-match-p (regexp-quote "\nhere & indeed\\\\\n") out))
    (should (string-match-p (regexp-quote "\n\\bcatg{ind.} & \\\\\n") out)))
  ;; Sanskrit: word, formation, parts, gloss, form — formation, parts
  ;; and form blue.
  (let ((out (bcat-export--table-filter
              (concat "\\begin{tabular}{l}\n"
                      "an-ākarṇya\\\\\n"
                      "an- + ā-√karṇ-ya\\\\\n"
                      "an- not · √karṇ (10) listen\\\\\n"
                      "not having heard\\\\\n"
                      "gerund\\\\\n"
                      "\\end{tabular}\n\n")
              'latex nil)))
    (should (string-match-p (regexp-quote "\nan-ākarṇya\\\\\n") out))
    (should (string-match-p (regexp-quote "\n\\bcatg{an- + ā-√karṇ-ya}\\\\\n") out))
    (should (string-match-p (regexp-quote "\n\\bcatg{an- not · √karṇ (10) listen}\\\\\n") out))
    (should (string-match-p (regexp-quote "\nnot having heard\\\\\n") out))
    (should (string-match-p (regexp-quote "\n\\bcatg{gerund}\\\\\n") out)))
  ;; A table in bands (\\hline between): each band its own words and gloss.
  (let ((out (bcat-export--table-filter
              (concat "\\begin{tabular}{l}\n"
                      "bden\\\\\n" "truth\\\\\n" "N\\\\\n"
                      "\\hline\n"
                      "gnyis\\\\\n" "two\\\\\n" "NUM\\\\\n"
                      "\\end{tabular}\n\n")
              'latex nil)))
    (should (string-match-p (regexp-quote "\ngnyis\\\\\ntwo\\\\\n\\bcatg{NUM}\\\\\n") out))
    (should (string-match-p (regexp-quote "\nbden\\\\\ntruth\\\\\n\\bcatg{N}\\\\\n") out)))
  (let* ((metre (concat "\\begin{tabular}{lll}\n"
                        "ta & da & nā\\\\\n"
                        "⏑ & – & ¦\\\\\n"
                        "\\end{tabular}\n\n"))
         (out (bcat-export--table-filter metre 'latex nil)))
    (should-not (string-match-p "bcatg" out))))

(ert-deftest bcat-export-tibetan-tables ()
  "Carsten 31.10. abends, Tibetisch V: the tables carry the Uchen of
each word above the Wylie, both black — only the function row blue.
The Uchen is set in the Tibetan font (the main font has none)."
  (let ((out (bcat-export--table-filter
              (concat "\\begin{tabular}{ll}\n"
                      "དེ & བརྒྱུད་པའི\\\\\n"
                      "\\href{steinert:de}{de} & brgyud pa'i\\\\\n"
                      "that & transmitted\\\\\n"
                      "DEM & V pf.\\\\\n"
                      "\\end{tabular}\n\n")
              'latex nil)))
    (should (string-match-p (regexp-quote "\n{\\bcattib\\large དེ} & {\\bcattib\\large བརྒྱུད་པའི}\\\\\n") out))
    (should (string-match-p (regexp-quote "\n\\href{steinert:de}{de} & brgyud pa'i\\\\\n") out))
    (should (string-match-p (regexp-quote "\nthat & transmitted\\\\\n") out))
    (should (string-match-p (regexp-quote "\n\\bcatg{DEM} & \\bcatg{V pf.}\\\\\n") out))))

(ert-deftest bcat-export-verse-scripts-foreign-signs ()
  "30.10., TĀ Satz 1001: in the recitation the pause sign ¦ stands in
the Devanāgarī line, and Noto Sans Devanagari has no ¦ — an empty box
in the PDF (LuaLaTeX: „Missing character: There is no ¦ (U+00A6) in
font Noto Sans Devanagari“, 12 times).  A sign of neither the line's
script nor ASCII is set in the main font, inside the line."
  (should (equal (concat "\\begin{verse}\n"
                         "{\\bcatdeva\\large यस्मात् {\\normalfont ¦} ह्यानन्द ।}\\\\*\n"
                         "yasmāt ¦ hyānanda /\\\\[1ex]\n"
                         "\\end{verse}\n")
                 (bcat-export--verse-scripts
                  (concat "\\begin{verse}\n"
                          "यस्मात् ¦ ह्यानन्द ।\\\\\n"
                          "yasmāt ¦ hyānanda /\\\\\n"
                          "\\end{verse}\n")))))

(ert-deftest bcat-export-verse-scripts ()
  "29.10.: Uchen above Wylie, Devanāgarī above IAST.  Through the
fallback font the Devanāgarī lost its conjuncts (visible virāmas) and
the Uchen came out small.  A line in the original script gets its own
font, larger (as the old handout's Uchen line); after the transcription
line of each pair a little space.  Roman-only verses stay as they are.
30.10.: no page break between a line in the original script and its
transcription (AS 3, Segment 22: Uchen at the foot of one page, its
Wylie at the top of the next) — `\\\\*' after the script line."
  (should (equal (concat "\\begin{verse}\n"
                         "{\\bcattib\\large བརྗོད་དུ། །}\\\\*\n"
                         "brjod du/ /\\\\[1ex]\n"
                         "{\\bcatdeva\\large अत्र ।}\\\\*\n"
                         "atra /\\\\[1ex]\n"
                         "\\end{verse}\n")
                 (bcat-export--verse-scripts
                  (concat "\\begin{verse}\n"
                          "བརྗོད་དུ། །\\\\\n"
                          "brjod du/ /\\\\\n"
                          "अत्र ।\\\\\n"
                          "atra /\\\\\n"
                          "\\end{verse}\n"))))
  (let ((roman "\\begin{verse}\nbrjod du/ /\\\\\n\\end{verse}\n"))
    (should (equal roman (bcat-export--verse-scripts roman)))))

(ert-deftest bcat-export-verse-script-line-bold ()
  "3.12., MSA IX.64 (Sthiramati, sentence 798): a lemma line — the
commentary takes up the verse, bold in the .org — stood in the PDF
smaller and in the fallback font beside its neighbours, and not bold:
the line begins with \\textbf and counted as a LaTeX command, not as
Uchen.  A script line in bold gets the script's font and size like
any other, the bold inside; its transcription follows as usual."
  (should (equal (concat "\\begin{verse}\n"
                         "{\\bcattib\\large དེའི་ཕྱིར།}\\\\*\n"
                         "de'i phyir/\\\\[1ex]\n"
                         "{\\bcattib\\large \\textbf{བཟོ་དང་། །}}\\\\*\n"
                         "bzo dang / /\\\\[1ex]\n"
                         "\\end{verse}\n")
                 (bcat-export--verse-scripts
                  (concat "\\begin{verse}\n"
                          "དེའི་ཕྱིར།\\\\\n"
                          "de'i phyir/\\\\\n"
                          "\\textbf{བཟོ་དང་། །}\\\\\n"
                          "bzo dang / /\\\\\n"
                          "\\end{verse}\n"))))
  ;; other commands at the start of a line stay what they are
  (let ((plain "\\begin{verse}\n\\vspace*{1em}\n\\textbf{bzo dang}\\\\\n\\end{verse}\n"))
    (should (equal plain (bcat-export--verse-scripts plain)))))

(ert-deftest bcat-export-verse-script-line-with-brackets ()
  "22.11., MSA XI.15 (bhāṣya: „yantra [mantra]parigṛhītaṃ“, Devanāgarī
„यन्त्र [मन्त्र]“) and XI.20 („na [?]bhāvaḥ“), Phywa pa („རྟེན་ནི་[?]རྡོ་“): a
line in the original script that has an editor's bracket came out small
and without its conjuncts — it was taken for a glossed line (a „]“),
made of \\mbox units, and a line that begins with a command is not set
in the script's font.  A bracket in a line of the original script is no
gloss: the line stays whole and gets its font, as every other."
  (should (equal (concat "\\begin{verse}\n"
                         ;; (the IAST line has a bracket too: ragged right)
                         "\\rightskip=0pt plus 1fil\\relax%\n"
                         "{\\bcatdeva\\large यथा माया यन्त्र [मन्त्र]परिगृहीतं ।}\\\\*\n"
                         "\\mbox{yathā māyā yantra \\bcatg{[mantra]}}parigṛhītaṃ~/\\\\[1ex]\n"
                         "{\\bcattib\\large རྟེན་ནི་[?]རྡོ་ལ་སོགས་པའོ། །}\\\\*\n"
                         "rten ni rdo la sogs pa'o/ /\\\\[1ex]\n"
                         "\\end{verse}\n")
                 (bcat-export--verse-filter
                  (concat "\\begin{verse}\n"
                          "यथा माया यन्त्र [मन्त्र]परिगृहीतं ।\\\\\n"
                          "yathā māyā yantra [mantra]parigṛhītaṃ /\\\\\n"
                          "རྟེན་ནི་[?]རྡོ་ལ་སོགས་པའོ། །\\\\\n"
                          "rten ni rdo la sogs pa'o/ /\\\\\n"
                          "\\end{verse}\n")
                  'latex nil))))

(ert-deftest bcat-export-plain-table ()
  "22.11., the survey of the sources („Überblick“): its tables — layers,
voices — have a header row, and the export took them for tables of a
word's parts: every row from the third on came out in the colour of the
glosses.  A table marked as plain (#+ATTR_LATEX: :font \\bcatplain, a
command that does nothing) keeps all its rows as they are."
  (let ((table (concat "\\bcatplain\n\\begin{tabular}{lll}\n\\toprule\n"
                       "Schicht & Kern & Was sich verschiebt\\\\\n\\midrule\n"
                       "Vers & zwei Vergleiche & —\\\\\n"
                       "Bhāṣya & Beweis & Logik\\\\\n"
                       "Phywa pa & drei Naturen & Träger wandert\\\\\n"
                       "\\bottomrule\n\\end{tabular}")))
    (should (equal table (bcat-export--detail-rows table)))
    ;; without the mark: as a table of parts, as before
    (should (string-match-p "\\\\bcatg{Phywa pa}"
                            (bcat-export--detail-rows (string-remove-prefix "\\bcatplain\n" table)))))
  (should (string-match-p (regexp-quote "\\newcommand{\\bcatplain}{}") (bcat-export--font-lines))))

(ert-deftest bcat-export-drops-word-analysis ()
  "A Sanskrit sentence file keeps its `** Word Analysis' (surface →
lemma, read by the zettel highlighting, the discussion and the
padapāṭha PDF) — the PDF leaves it out: machine data, the table and
the Forms say it for the reader.  The rest stays."
  (with-temp-buffer
    (insert "* Sentence\n** Grammar\nG\n\n** Translations compared\nT\n\n"
            "** Word Analysis\n*** Segment 1\nka\n\n- ka — ka; ind.\n\n"
            "* Working Translation\nW\n")
    (org-mode)
    (bcat-export--drop-machine-sections)
    (should (equal (concat "* Sentence\n** Grammar\nG\n\n** Translations compared\nT\n\n"
                           "* Working Translation\nW\n")
                   (buffer-string)))))

(ert-deftest bcat-export-drops-handout ()
  "Carsten 30.10.: the AS sentence files keep `* Handout' (the input of
handout-synopse.py, carried through every rebuild) — the PDF of the
sentence file leaves it out, with all its children; it stays in the
file.  Other sections at the end stay in the PDF."
  (with-temp-buffer
    (insert "* Working Translation\nW\n\n* My Notes\n\n* Footnotes\n\n"
            "* Handout\n# Eingabe für handout-synopse.py\n** Segment 22\n*** Skt.\nWhy?\n"
            "** SG 2015 (Japanese, English draft)\n[Q] Why?\n\n"
            "* Eigene Liste\nL\n")
    (org-mode)
    (bcat-export--drop-machine-sections)
    (should (equal (concat "* Working Translation\nW\n\n* My Notes\n\n* Footnotes\n\n"
                           "* Eigene Liste\nL\n")
                   (buffer-string)))))

(ert-deftest bcat-export-detail-rows-empty-cells ()
  "Bug (Carsten 2.11.: „es kommen jetzt wieder PDF Warnungen“ — „PDF
file produced with errors“ nach C-c u G auf TĀ 1006 und 1007): eine
Zeile mit zwei leeren Zellen nebeneinander — die Teile-Zeile, wenn alle
Wörter Pronomen sind (anyaiḥ yat tena), LaTeX „ &  & \\\\“ — wurde am
Trenner falsch zerlegt: das Leerzeichen-gierige [ \t]+&[ \t]+ fraß den
Raum vor dem zweiten &, das & selbst wurde zur Zelle \\bcatg{&}, LaTeX
meldete „Missing } inserted“.  Leere Zellen bleiben leer, ein \\& im
Text bleibt in seiner Zelle."
  (let ((out (bcat-export--detail-rows
              (concat "\\begin{tabular}{lll}\n"
                      "anyaiḥ & yat & tena\\\\\n"
                      "— & — & —\\\\\n"
                      " &  & \\\\\n"
                      "R\\&D & a & b\\\\\n"
                      "by others & whatever & by that\\\\\n"
                      "pron. & pron. & pron.\\\\\n"
                      "\\end{tabular}"))))
    (should-not (string-match-p (regexp-quote "\\bcatg{&}") out))
    (should (string-match-p (regexp-quote "\n &  & \\\\\n") out))
    (should (string-match-p (regexp-quote "\n\\bcatg{R\\&D} & \\bcatg{a} & \\bcatg{b}\\\\\n") out))
    (should (string-match-p (regexp-quote "\n\\bcatg{—} & \\bcatg{—} & \\bcatg{—}\\\\\n") out))))

(ert-deftest bcat-export-marks-apart ()
  "4.11.: in the file ⟦N⟧ stands right above its table; in the PDF it
must not sit beside it (ad89035) — the export copy gets the blank line
back.  Other lines before a table stay as they are."
  (with-temp-buffer
    (insert "* Text\n⟦66⟧\n| a |\n\n| b |\n\n<<skt-44>>⟦44⟧ · [[tib-110][Tib. 110]]\n| c |\n"
            "#+ATTR_LATEX: :align r\n| d |\n")
    (bcat-export--marks-apart)
    (should (equal (concat "* Text\n⟦66⟧\n\n| a |\n\n| b |\n\n<<skt-44>>⟦44⟧ · [[tib-110][Tib. 110]]\n\n| c |\n"
                           "#+ATTR_LATEX: :align r\n| d |\n")
                   (buffer-string)))))

(ert-deftest bcat-export-rechunk-tibetan-tables ()
  "4.11.: the tables of a Tibetan segment fill the Emacs window in the
file; the export copy chunks them anew for the page (6 per column,
`bcat-export-tibetan-table-width' 130 — the width the PDF had).  Other
tables (the comparison's, Sanskrit ones) and other segments' tables stay
apart."
  (with-temp-buffer
    (insert "⟦70⟧\n"
            "| ཆོས་ཉིད               | འདི                | ལ             | གཞོལ           | ཞིང                  | འབབ                  |\n"
            "| chos nyid           | 'di              | la            | gzhol          | zhing               | 'bab                |\n"
            "| nature of phenomena | this             | toward / into | incline toward | and                 | flow into / lead to |\n"
            "| N · goal/locus      | DEM · specifying | DAT/LOC       | V pres.        | CONV · coordinative | V pres. · main verb |\n"
            "\n→ t\n\n| Nr. | Stelle |\n|-----+--------|\n|   1 | /a/    |\n")
    (bcat-export--rechunk-gloss-tables)
    (let ((text (buffer-string)))
      ;; two tables now, the first five columns, 'bab alone
      (should (string-match-p "\n| ཆོས་ཉིད +| འདི +| ལ +| གཞོལ +| ཞིང +|\n" text))
      (should (string-match-p "|\n\n| འབབ +|\n| 'bab +|\n" text))
      (should (string-match-p "\n\n→ t\n\n| Nr\\. | Stelle |\n|-----\\+--------|\n|   1 | /a/    |\n\\'" text)))))

(defun bcat-export-test--fits-page (table)
  "Non-nil when the org TABLE fits the PDF page by the export's measure:
each column's widest line plus 6, within `bcat-export-table-width'."
  (<= (1+ (apply #'+ (mapcar (lambda (col)
                               (+ 6 (apply #'max (mapcar #'string-width (split-string (string-join col "\n") "\n")))))
                             (let* ((rows (mapcar (lambda (l) (mapcar #'string-trim (butlast (cdr (split-string l "|")))))
                                                  (split-string table "\n" t))))
                               (cl-loop for j below (length (car rows))
                                        collect (mapcar (lambda (r) (nth j r)) rows))))))
      bcat-export-table-width))

(defun bcat-export-test--without-parts (words)
  "WORDS without their formation and parts: their table is the overview
alone, no rule."
  (mapcar (lambda (w) (cl-remove-if (lambda (c) (memq (car c) '(formation parts members layers))) w)) words))

(ert-deftest bcat-export-rechunk-sanskrit-tables ()
  "5.11. (generic): the tables of a segment fill the Emacs window in the
file — Sanskrit as well since 5.11. —; the export copy lays them out
anew for the page, whatever the language: the run of tables under a
⟦N⟧ mark, wide cells broken as far as it saves lines.  Nothing lost:
read back, the columns are those of the file."
  (let* ((file-tables (bcat-analysis-sanskrit-tables ; 5.11.: one table in the file, too wide for the page
                       ;; 18.11.: words without parts — with parts under
                       ;; them the table has a rule and its own layout for
                       ;; the page (`bcat-export-sanskrit-page-tables')
                       (bcat-export-test--without-parts
                        (append (seq-take bcat-analysis-test--ta-1-1-words 5)
                                (last bcat-analysis-test--ta-1-1-words)))))
         (columns (apply #'append (mapcar #'bcat-analysis--table-columns (split-string file-tables "\n\n")))))
    (should-not (cl-every #'bcat-export-test--fits-page (split-string file-tables "\n\n")))
    (with-temp-buffer
      (insert "* Text\n⟦1⟧\n" file-tables "\n\n→ t\n\n| Nr. | Stelle |\n|-----+--------|\n|   1 | /a/    |\n")
      (bcat-export--rechunk-gloss-tables)
      (let* ((text (buffer-string))
             (run (progn (string-match "⟦1⟧\n\\(\\(?:|.*\n\\|\n\\)+\\)\n→ t" text)
                         (string-trim (match-string 1 text))))
             (tables (split-string run "\n\n")))
        (should (cl-every #'bcat-export-test--fits-page tables))
        (should (equal columns (apply #'append (mapcar #'bcat-analysis--table-columns tables))))
        (should (string-match-p "\n→ t\n\n| Nr\\. | Stelle |\n|-----\\+--------|\n|   1 | /a/    |\n\\'" text))))))

(ert-deftest bcat-export-rechunk-under-original-line ()
  "Bug (18.11., Carsten, TĀ 1016: the last table of the overview in a
larger font than the others): since 9.11. the original stands between
⟦N⟧ and the first table — in the view as \\bcatorig, in the file as a
bold line under the heading ⟦N⟧, with „Prüfen:“ below it since 16.11.
— and the export took no table of a segment for one any more: none was
laid out for the page, each wide table of the file was shrunk to the
line on its own (TĀ 1016: four tables in four sizes, 77 % to 100 %).
The run under the original is laid out anew, in the view and in the
file; nothing lost."
  (let* ((file-tables (bcat-analysis-sanskrit-tables
                       (bcat-export-test--without-parts
                        (append (seq-take bcat-analysis-test--ta-1-1-words 5)
                                (last bcat-analysis-test--ta-1-1-words)))))
         (columns (apply #'append (mapcar #'bcat-analysis--table-columns (split-string file-tables "\n\n")))))
    (should-not (cl-every #'bcat-export-test--fits-page (split-string file-tables "\n\n")))
    (dolist (head (list
                   ;; the view (pdf-sanskrit)
                   "⟦1⟧ · [[#grammar-1][Grammar]]\n@@latex:\\bcatorig{@@a b c /@@latex:}@@\n"
                   ;; with the check of the padapāṭha
                   "⟦1⟧ · [[#grammar-1][Grammar]]\n@@latex:\\bcatorig{@@a b c /@@latex:}@@\n*Prüfen:* fehlt: d\n"
                   ;; the file itself
                   "** ⟦1⟧\n*a b c /*\n\n"
                   "** <<skt-1>>⟦1⟧ · [[tib-7][Tib. 7]]\n*a b c /*\n\n*Prüfen:* fehlt: d\n\n"))
      (with-temp-buffer
        (insert "* Text\n" head file-tables "\n\n→ t\n")
        (bcat-export--rechunk-gloss-tables)
        (let* ((text (buffer-string))
               (run (progn (should (string-match "\n\\(|\\(?:.*\n\\|\n\\)+\\)\n→ t" text))
                           (string-trim (match-string 1 text))))
               (tables (split-string run "\n\n")))
          (should (cl-every #'bcat-export-test--fits-page tables))
          (should (equal columns (apply #'append (mapcar #'bcat-analysis--table-columns tables))))
          (should (string-prefix-p (concat "* Text\n" head "|") text)))))
    ;; A bold line that follows no ⟦N⟧ opens no run.
    (with-temp-buffer
      (insert "* Text\n*a b c*\n\n" file-tables "\n")
      (bcat-export--rechunk-gloss-tables)
      (should (equal (concat "* Text\n*a b c*\n\n" file-tables "\n") (buffer-string))))))

(ert-deftest bcat-export-table-under-a-check-line-of-any-language ()
  "Bug (4.12.2026, seen while reading the handout's templates): between
the mark ⟦N⟧ and its table may stand the line that says what the
padapāṭha check found.  The sentence files call it „Prüfen:“, and
`bcat-export--under-mark-p' knew only that word — the handout in two
parts prints the word of its language („Check:“ in an English one,
3.12.).  Under such a line the table was no segment's any more: not
laid out for the page, no run (the same fault as 18.11., TĀ 1016, with
the original in between)."
  (dolist (label '("Prüfen" "Check"))
    (with-temp-buffer
      (insert "* Segments\n<<skt-306>>⟦306⟧ · [[tib-497][Tib. 497]]\n"
              "@@latex:\\bcatorig{@@a b@@latex:}@@\n\n"
              "*" label ":* the padapāṭha differs from the text\n\n"
              "| a |\n| x |\n")
      (goto-char (point-min))
      (re-search-forward "^| a")
      (goto-char (line-beginning-position))
      (should (bcat-export--under-mark-p))))
  ;; another paragraph with a label is no check line
  (with-temp-buffer
    (insert "* Segments\n⟦306⟧\n\n*Note:* a remark\n\n| a |\n| x |\n")
    (goto-char (point-min))
    (re-search-forward "^| a")
    (goto-char (line-beginning-position))
    (should-not (bcat-export--under-mark-p))))

(ert-deftest bcat-export-table-runs ()
  "18.11. (Carsten, TĀ 1016): the tables of a segment are one run — the
overview and what stands under its translation (the parts of the
words) —, marked for LaTeX by \\bcatrunbegin before the first and
\\bcatrunend after the last, so all of them get one size
\(`bcat-export--font-lines').  The next ⟦N⟧ or heading ends the run;
tables elsewhere (the comparison's overview) belong to none."
  (with-temp-buffer
    (insert "* Segments\n⟦1⟧ · [[#grammar-1][Grammar]]\n@@latex:\\bcatorig{@@a b@@latex:}@@\n"
            "| a |\n| x |\n\n| b |\n| y |\n\n"
            "@@latex:\\bcattrans{@@→ t@@latex:}@@\n\n"
            "| b1 | b2 |\n|----+----|\n| p  | q  |\n\n"
            "⟦2⟧\n\n| c |\n| z |\n\n"
            "* Discussion\n| Nr. | Stelle |\n|-----+--------|\n|   1 | /a/    |\n")
    (bcat-export--table-runs)
    (should (equal (concat "* Segments\n⟦1⟧ · [[#grammar-1][Grammar]]\n@@latex:\\bcatorig{@@a b@@latex:}@@\n"
                           ;; 4.12.: under a mark the run begins with
                           ;; \bcatkeep — the mark stays with its table
                           "#+LATEX: \\bcatkeep\\bcatrunbegin\n"
                           "| a |\n| x |\n\n| b |\n| y |\n\n"
                           "@@latex:\\bcattrans{@@→ t@@latex:}@@\n\n"
                           "| b1 | b2 |\n|----+----|\n| p  | q  |\n"
                           "#+LATEX: \\bcatrunend\n\n"
                           "⟦2⟧\n\n"
                           "#+LATEX: \\bcatkeep\\bcatrunbegin\n"
                           "| c |\n| z |\n"
                           "#+LATEX: \\bcatrunend\n\n"
                           "* Discussion\n| Nr. | Stelle |\n|-----+--------|\n|   1 | /a/    |\n")
                   (buffer-string))))
  ;; Tibetan without marks: the tables with an Uchen row are the run —
  ;; no \bcatkeep: what stands before it is the segment before.
  (with-temp-buffer
    (insert "* Text\n| ཆོས |\n| chos |\n\n| ཉིད |\n| nyid |\n\n→ t\n")
    (bcat-export--table-runs)
    (should (equal (concat "* Text\n#+LATEX: \\bcatrunbegin\n| ཆོས |\n| chos |\n\n| ཉིད |\n| nyid |\n"
                           "#+LATEX: \\bcatrunend\n\n→ t\n")
                   (buffer-string))))
  (let ((head (bcat-export--font-lines)))
    (should (string-match-p (regexp-quote "\\newcommand{\\bcatrunbegin}") head))
    (should (string-match-p (regexp-quote "\\newcommand{\\bcatkeep}") head))
    (should (string-match-p (regexp-quote "\\newcommand{\\bcatrunend}") head))
    (should (string-match-p (regexp-quote "\\newenvironment{bcattable}") head))))

(ert-deftest bcat-export-mark-keeps-what-stands-above-its-table ()
  "4.12. (the handout of MSA IX.64, after 2581378): between a mark ⟦N⟧
and its table may stand the check line, a paragraph of its own.
\\bcatkeep before the table ties the table to the check line — but the
page could still break between the mark (with its original) and the
check line: the head of the segment alone at the foot, „Check:“ and the
table on the next page.  Every paragraph between the mark and its table
begins with \\bcatkeep."
  ;; the handout in two parts: mark and original are one paragraph
  (with-temp-buffer
    (insert "<<skt-1>>⟦1⟧ · x\n@@latex:\\bcatorig{@@a b@@latex:}@@\n\n*Check:* differs\n\n| a |\n| x |\n")
    (bcat-export--table-runs)
    (should (equal (concat "<<skt-1>>⟦1⟧ · x\n@@latex:\\bcatorig{@@a b@@latex:}@@\n\n"
                           "#+LATEX: \\bcatkeep\n*Check:* differs\n\n"
                           "#+LATEX: \\bcatkeep\\bcatrunbegin\n| a |\n| x |\n#+LATEX: \\bcatrunend\n")
                   (buffer-string))))
  ;; the sentence file: the mark a heading, the original a bold line
  (with-temp-buffer
    (insert "** <<skt-306>>⟦306⟧ · t\n*a b*\n\n*Prüfen:* weicht ab\n\n| a |\n| x |\n")
    (bcat-export--table-runs)
    (should (equal (concat "** <<skt-306>>⟦306⟧ · t\n*a b*\n\n"
                           "#+LATEX: \\bcatkeep\n*Prüfen:* weicht ab\n\n"
                           "#+LATEX: \\bcatkeep\\bcatrunbegin\n| a |\n| x |\n#+LATEX: \\bcatrunend\n")
                   (buffer-string))))
  ;; the original a paragraph of its own under the mark
  (with-temp-buffer
    (insert "⟦2⟧\n\n*a b*\n\n| a |\n| x |\n")
    (bcat-export--table-runs)
    (should (equal (concat "⟦2⟧\n\n#+LATEX: \\bcatkeep\n*a b*\n\n"
                           "#+LATEX: \\bcatkeep\\bcatrunbegin\n| a |\n| x |\n#+LATEX: \\bcatrunend\n")
                   (buffer-string)))))

(ert-deftest bcat-export-mark-stays-with-its-table-smoke ()
  "Bug (4.12.2026, Carsten on the handout of MSA IX.64, p. 11): the
heading „Tibetan“ and the mark „⟦495⟧ · Skt. 305“ stood alone at the foot
of the page, the table of the segment on the next one.  LaTeX keeps a
heading with the line after it, but a page may break between the mark
and its table.  A real LuaLaTeX run (only where lualatex and pdftotext
are installed): a mark with room for itself but not for its table goes
to the next page with the table."
  (skip-unless (and (executable-find "lualatex") (executable-find "pdftotext")))
  (let* ((dir (make-temp-file "bcat-keep-" t))
         (file (expand-file-name "keep.org" dir))
         (bcat-export-upload nil)
         (bcat-export-disclaimer nil)
         (warning-minimum-level :emergency))
    (unwind-protect
        (progn
          (let ((coding-system-for-write 'utf-8-unix))
            (with-temp-file file
              (insert "#+TITLE: Keep\n#+OPTIONS: toc:nil num:nil title:nil\n\n"
                      "FIRSTLINE\n\n"
                      ;; twelve lines left on the page: room for the mark,
                      ;; none for a table of twenty rows
                      "#+LATEX: \\vspace*{\\dimexpr\\textheight-13\\baselineskip\\relax}\n\n"
                      ;; (the space is tied to the line after it: a
                      ;; line of text between it and the mark)
                      "SECONDLINE\n\n"
                      ;; the head of a segment as in the handout: mark and
                      ;; original, then the check line, then the table
                      "⟦7⟧ · MARKSEVEN\n@@latex:\\bcatorig{@@ORIGSEVEN@@latex:}@@\n\n"
                      "*Check:* CHECKSEVEN\n\n"
                      (mapconcat (lambda (i) (format "| alpha%d | beta%d |" i i))
                                 (number-sequence 1 20) "\n")
                      "\n")))
          (let ((pdf (bcat-export-pdf file (bcat-export-head-lines "K" "W" 1 nil))))
            (should (and pdf (file-exists-p pdf)))
            (let ((page (lambda (n)
                          (with-temp-buffer
                            (call-process "pdftotext" nil t nil
                                          "-f" (number-to-string n) "-l" (number-to-string n) pdf "-")
                            (buffer-string)))))
              (should (string-match-p "FIRSTLINE" (funcall page 1)))
              (should (string-match-p "SECONDLINE" (funcall page 1)))
              (should (string-match-p "alpha20" (funcall page 2)))
              (should (string-match-p "CHECKSEVEN" (funcall page 2)))
              (should-not (string-match-p "MARKSEVEN" (funcall page 1)))
              (should (string-match-p "MARKSEVEN" (funcall page 2))))))
      (let ((buf (get-file-buffer file))) (when buf (kill-buffer buf)))
      (delete-directory dir t))))

(ert-deftest bcat-export-file-smoke-one-table-size ()
  "Bug (18.11., Carsten, TĀ 1016): each table wider than the line was
shrunk to it on its own (adjustbox) — the tables of one segment stood in
different sizes, a narrow one in the largest.  All tables of a segment
are set in one size, that of its widest (measured in the first LaTeX
run, applied in the second).  A real LuaLaTeX run (only where lualatex
and pdftotext are installed): the words of a wide and of a narrow table
of the same segment are equally high."
  (skip-unless (and (executable-find "lualatex") (executable-find "pdftotext")))
  (let* ((dir (make-temp-file "bcat-size-" t))
         (file (expand-file-name "size.org" dir))
         (wide (mapconcat (lambda (i) (format "wort%02dabcdefghijklmnop" i)) (number-sequence 1 12) " | "))
         (bcat-export-upload nil)
         (bcat-export-table-width 400)      ; no layout for the page: the wide table overflows
         (warning-minimum-level :emergency))
    (unwind-protect
        (progn
          (let ((coding-system-for-write 'utf-8-unix))
            (with-temp-file file
              (insert "#+TITLE: t\n#+OPTIONS: toc:nil num:nil\n* Text\n⟦1⟧\n\n"
                      "| breit | " wide " |\n| a | "
                      (mapconcat (lambda (_) "b") (number-sequence 1 12) " | ") " |\n\n"
                      "→ t\n\n"
                      "| schmal |\n|--------|\n| c      |\n")))
          (let* ((pdf (bcat-export-pdf file))
                 (heights (with-temp-buffer
                            (call-process "pdftotext" nil t nil "-tsv" pdf "-")
                            (let ((out '()))
                              (dolist (l (split-string (buffer-string) "\n" t))
                                (let ((f (split-string l "\t")))
                                  (when (member (nth 11 f) '("breit" "schmal"))
                                    (push (cons (nth 11 f) (string-to-number (nth 9 f))) out))))
                              out))))
            (should (and pdf (file-exists-p pdf)))
            (should (assoc "breit" heights))
            (should (assoc "schmal" heights))
            (should (< (abs (- (cdr (assoc "breit" heights)) (cdr (assoc "schmal" heights)))) 0.05))))
      (delete-directory dir t))))

(ert-deftest bcat-export-rechunk-header-tables ()
  "The tables of the parts of a word (a header row, its rule, the parts
below) are laid out for the page too (5.11., TĀ 1.1 ⟦2⟧: seven members
side by side, 558 pt on a line of 466, shrunk to 84 %): wider than
`bcat-export-table-width', split into tables of their own, each with its
header and rule, a row empty in a part left out.  A narrow one, and the
overview of a comparison (#+ATTR_LATEX, fixed columns), stay as they
are."
  (with-temp-buffer
    (insert "** ⟦2⟧\n"
            "| tad  | ubhaya | yāmala      | sphurita                 |\n"
            "|------+--------+-------------+--------------------------|\n"
            "| that | both   | pair, union | /√sphur/ (6) flash forth |\n"
            "|      |        |             | /-ita/ ppp               |\n"
            "\n"
            "| hṛd |\n|-----|\n| heart |\n\n"
            "#+ATTR_LATEX: :align rp{4cm}\n"
            "| No. | Passage that is long enough to be wide |\n"
            "|-----+----------------------------------------|\n"
            "|   1 | /vimalā-kalā-āśrayā/ and more words here |\n")
    (let ((bcat-export-table-width 40))
      (bcat-export--rechunk-header-tables))
    (should (equal (concat "** ⟦2⟧\n"
                           "| tad  | ubhaya | yāmala      |\n"
                           "|------+--------+-------------|\n"
                           "| that | both   | pair, union |\n"
                           "\n"
                           "| sphurita                 |\n"
                           "|--------------------------|\n"
                           "| /√sphur/ (6) flash forth |\n"
                           "| /-ita/ ppp               |\n"
                           "\n"
                           "| hṛd |\n|-----|\n| heart |\n\n"
                           "#+ATTR_LATEX: :align rp{4cm}\n"
                           "| No. | Passage that is long enough to be wide |\n"
                           "|-----+----------------------------------------|\n"
                           "|   1 | /vimalā-kalā-āśrayā/ and more words here |\n")
                   (buffer-string)))))

(ert-deftest bcat-export-parts-tables-blue ()
  "5.11. (Carsten, draft B): in the PDF the tables of the words' parts —
a header row (the members, black), \\hline, the parts — have the parts
in \\bcatg, as the formation and parts rows before; the comparison's
overview, also a table with a header row, keeps its \\cellcolor and no
\\bcatg (`bcat-export-comparison-table')."
  (should (equal (concat "\\begin{tabular}{ll}\nvimala & kalā\\\\\n\\hline\n"
                         "\\bcatg{\\emph{vi-} apart} & \\bcatg{part, power}\\\\\n"
                         "\\bcatg{\\emph{-a} adj} & \\\\\n\\end{tabular}")
                 (bcat-export--detail-rows
                  (concat "\\begin{tabular}{ll}\nvimala & kalā\\\\\n\\hline\n"
                          "\\emph{vi-} apart & part, power\\\\\n"
                          "\\emph{-a} adj & \\\\\n\\end{tabular}")))))

(ert-deftest bcat-export-detail-rows-booktabs ()
  "Bug (18.11., in Carsten's PDFs since 5.11.): with
`org-latex-tables-booktabs' — his export setting — the rules of a table
are \\toprule, \\midrule and \\bottomrule, not \\hline.  The table of a
word's parts was not taken for one (no header row seen) and coloured
like an overview: blue, black, blue (TĀ 1016: „√gam (1) go“ black
between „vi- away“ and „-ta ppp“).  The rules of booktabs count like
\\hline: every part blue, the members black; the overview as before
\(word and gloss black, form blue); the comparison's overview untouched."
  (should (equal (concat "\\begin{tabular}{l}\n\\toprule\nvigatā\\\\\n\\midrule\n"
                         "\\bcatg{\\emph{vi-} away}\\\\\n"
                         "\\bcatg{\\emph{√gam} (1) go}\\\\\n"
                         "\\bcatg{\\emph{-ta} ppp}\\\\\n\\bottomrule\n\\end{tabular}")
                 (bcat-export--detail-rows
                  (concat "\\begin{tabular}{l}\n\\toprule\nvigatā\\\\\n\\midrule\n"
                          "\\emph{vi-} away\\\\\n"
                          "\\emph{√gam} (1) go\\\\\n"
                          "\\emph{-ta} ppp\\\\\n\\bottomrule\n\\end{tabular}"))))
  (should (equal (concat "\\begin{tabular}{ll}\n\\toprule\nkalā & sā\\\\\n"
                         "power & that\\\\\n"
                         "\\bcatg{f. nom. sg.} & \\bcatg{pron.}\\\\\n\\bottomrule\n\\end{tabular}")
                 (bcat-export--detail-rows
                  (concat "\\begin{tabular}{ll}\n\\toprule\nkalā & sā\\\\\n"
                          "power & that\\\\\n"
                          "f. nom. sg. & pron.\\\\\n\\bottomrule\n\\end{tabular}"))))
  (let ((comparison (concat "\\begin{tabular}{rp{4.3cm}}\n\\toprule\nNr. & Einstufung\\\\\n\\midrule\n"
                            "1 & \\cellcolor{bad}rot\\\\\n2 & \\cellcolor{ok}grün\\\\\n\\bottomrule\n\\end{tabular}")))
    (should (equal comparison (bcat-export--detail-rows comparison)))))

(ert-deftest bcat-export-member-row-and-resolution ()
  "18.11. (TĀ 1016): in the table of a compound's parts the row of the
members' meanings — the first under the members, no Sanskrit form in
italics in it — stays black like the members: it is what is read; roots
and suffixes below blue.  The table of the resolution (no header, three
cells a row, the relation in brackets in the middle) has only the
relation blue.  With \\hline and with the rules of booktabs."
  (dolist (rules '(("" "\\hline\n" "") ("\\toprule\n" "\\midrule\n" "\\bottomrule\n")))
    (should (equal (concat "\\begin{tabular}{ll}\n" (nth 0 rules) "para & vimarśa\\\\\n" (nth 1 rules)
                           "supreme & reflective awareness\\\\\n"
                           " & \\bcatg{\\emph{vi-√mṛś} (6) reflect}\\\\\n"
                           " & \\bcatg{\\emph{-a} action noun}\\\\\n" (nth 2 rules) "\\end{tabular}")
                   (bcat-export--detail-rows
                    (concat "\\begin{tabular}{ll}\n" (nth 0 rules) "para & vimarśa\\\\\n" (nth 1 rules)
                            "supreme & reflective awareness\\\\\n"
                            " & \\emph{vi-√mṛś} (6) reflect\\\\\n"
                            " & \\emph{-a} action noun\\\\\n" (nth 2 rules) "\\end{tabular}"))))
    (should (equal (concat "\\begin{tabular}{lll}\n" (nth 0 rules)
                           "…-lakṣaṇā & \\bcatg{[bahuvrīhi, of kalā]} & whose mark is\\\\\n"
                           "…-kartṛtā- & \\bcatg{[head]} & agency,\\\\\n"
                           "para-vimarśa- & \\bcatg{[karmadhāraya]} & supreme reflective awareness\\\\\n"
                           (nth 2 rules) "\\end{tabular}")
                   (bcat-export--detail-rows
                    (concat "\\begin{tabular}{lll}\n" (nth 0 rules)
                            "…-lakṣaṇā & [bahuvrīhi, of kalā] & whose mark is\\\\\n"
                            "…-kartṛtā- & [head] & agency,\\\\\n"
                            "para-vimarśa- & [karmadhāraya] & supreme reflective awareness\\\\\n"
                            (nth 2 rules) "\\end{tabular}")))))
  ;; A first row of parts with a form in italics is no row of meanings.
  (should (string-match-p (regexp-quote "\\bcatg{\\emph{vi-} apart} & \\bcatg{part, power}")
                          (bcat-export--detail-rows
                           (concat "\\begin{tabular}{ll}\nvimala & kalā\\\\\n\\hline\n"
                                   "\\emph{vi-} apart & part, power\\\\\n\\end{tabular}")))))

(ert-deftest bcat-export-sanskrit-page-tables ()
  "18.11. (Carsten: the parts of the words under them in the table —
„Für das PDF ist das 1. Bild ok“): for the PDF the tables of a Sanskrit
segment are laid out for the page with the parts under the words — a
rule, then per word its parts in \\bcatg, of a compound a line per
member: member and meaning black (\\bcatk), roots and suffixes in
\\bcatg —; the steps of a compound's resolution stay in the file (the
segment keeps its page).  Italics and LaTeX's special characters are
set by hand — a cell in an export snippet is not read by org.  Tables
without parts are left to the layout of every language."
  (let ((file (concat "| vigatā           | mad-vāk                        |\n"
                      "| departed         | my speech                      |\n"
                      "| ppp. f. nom. pl. | f. nom. sg.                    |\n"
                      "|------------------+--------------------------------|\n"
                      "| /vi-/ away       | mad: my                        |\n"
                      "| /√gam/ (1) go    | vāk: speech ← /√vac/ (2) speak |\n"
                      "| R&D 50 %         | …-vāk [tatpuruṣa] speech       |\n"
                      "|                  | mad- [genitive] my             |")))
    (should (equal (concat "| vigatā | mad-vāk |\n"
                           "| departed | my speech |\n"
                           "| ppp. f. nom. pl. | f. nom. sg. |\n"
                           "|-\n"
                           "| @@latex:\\bcatg{\\emph{vi-} away}@@ | @@latex:\\bcatk{mad: my}@@ |\n"
                           "| @@latex:\\bcatg{\\emph{√gam} (1) go}@@ | @@latex:\\bcatk{vāk: speech} \\bcatg{← \\emph{√vac} (2) speak}@@ |\n"
                           "| @@latex:\\bcatg{R\\&D 50 \\%}@@ |  |")
                   (bcat-export-sanskrit-page-tables file))))
  ;; a member without its meaning: the member black, its parts blue
  (should (string-match-p
           (regexp-quote "@@latex:\\bcatk{vimarśa:} \\bcatg{\\emph{vi-√mṛś} (6) reflect · \\emph{-a} action noun}@@")
           (bcat-export-sanskrit-page-tables
            "| a-vimarśa |\n| g |\n| f |\n|---|\n| a: one |\n| vimarśa: /vi-√mṛś/ (6) reflect · /-a/ action noun |")))
  ;; wider than the page: split, each table with its rule and its rows
  (let* ((words (seq-take bcat-analysis-test--ta-1-1-words 4))
         (page (bcat-export-sanskrit-page-tables (bcat-analysis-sanskrit-tables words)))
         (tables (split-string page "\n\n")))
    (should (> (length tables) 1))
    (should (equal (mapcar (lambda (w) (alist-get 'word w)) words)
                   (mapcar #'caar (bcat-analysis-band-columns page))))
    (dolist (tb tables)
      (should (string-match-p "\n|-\n| " tb))))
  ;; no parts: as it is
  (let ((plain "| atra |\n| here |\n| ind. |"))
    (should (equal plain (bcat-export-sanskrit-page-tables plain))))
  (should (string-match-p (regexp-quote "\\newcommand{\\bcatk}[1]{\\textcolor{black}{#1}}") (bcat-export--font-lines))))

(ert-deftest bcat-export-detail-rows-explicit-colours ()
  "18.11.: a row whose cells carry their colours (\\bcatg, \\bcatk — the
parts under the words of a Sanskrit table) is left as it is; the rows
of the overview above it as before (the form in \\bcatg)."
  (dolist (rules '(("" "\\hline\n" "") ("\\toprule\n" "\\midrule\n" "\\bottomrule\n")))
    (let ((tabular (concat "\\begin{tabular}{ll}\n" (nth 0 rules)
                           "vigatā & mad-vāk\\\\\n"
                           "departed & my speech\\\\\n"
                           "ppp. & f.\\\\\n" (nth 1 rules)
                           "\\bcatg{\\emph{vi-} away} & \\bcatk{mad: my}\\\\\n"
                           "\\bcatg{\\emph{√gam} (1) go} & \\bcatk{vāk: speech} \\bcatg{← \\emph{√vac}}\\\\\n"
                           "\\bcatg{\\emph{-ta} ppp} & \\\\\n" (nth 2 rules) "\\end{tabular}")))
      (should (equal (replace-regexp-in-string (regexp-quote "ppp. & f.\\\\")
                                               "\\bcatg{ppp.} & \\bcatg{f.}\\\\" tabular t t)
                     (bcat-export--detail-rows tabular))))))

(ert-deftest bcat-export-comparison-table ()
  "2.11. (Muster vergleich-ta1-1.org): the overview table of the
comparison — the ratings with \\cellcolor{ok|mid|bad} — needs colortbl
and the Muster's three colours in the header; as a table with a header
row (one row, then \\hline) it is no table of words: no row in
\\bcatg."
  (let ((head (bcat-export--font-lines)))
    (should (string-match-p (regexp-quote "\\usepackage{colortbl}") head))
    (should (string-match-p (regexp-quote "\\definecolor{ok}{RGB}{200,235,200}") head))
    (should (string-match-p (regexp-quote "\\definecolor{mid}{RGB}{250,235,160}") head))
    (should (string-match-p (regexp-quote "\\definecolor{bad}{RGB}{245,190,185}") head)))
  (let ((tabular (concat "\\begin{tabular}{rp{4.3cm}p{1.6cm}p{8cm}}\n"
                         "Nr. & Stelle & Einstufung & Kern\\\\\n"
                         "\\hline\n"
                         "1 & \\emph{a} & \\cellcolor{bad}rot & x\\\\\n"
                         "2 & \\emph{b} & \\cellcolor{ok}grün & y\\\\\n"
                         "3 & \\emph{c} & \\cellcolor{mid}gelb & z\\\\\n"
                         "\\end{tabular}")))
    (should (equal tabular (bcat-export--detail-rows tabular)))))

(ert-deftest bcat-export-comparison-smoke ()
  "Real LuaLaTeX run: the comparison's units (**** headings) export as
headings, not as list items (H:4 bound for the export), the cell colours
reach the LaTeX, and the PDF is made."
  (skip-unless (executable-find "lualatex"))
  (let* ((dir (make-temp-file "bcat-export-" t))
         (file (expand-file-name "sent-001-tantralo.org" dir)))
    (unwind-protect
        (progn
          (with-temp-file file
            (insert "#+TITLE: Sentence 1 Analysis\n#+OPTIONS: toc:nil num:nil title:nil author:nil date:nil\n"
                    "#+CAT_TEMPLATE: sanskrit\n\n* Sentence\n** Translations compared\n"
                    "*Translation:* May my heart flash forth.\n\n"
                    "*** Übersicht\nSigel: C = Translation (oben), D = Dyczkowski 2023\n\n"
                    "#+ATTR_LATEX: :align rp{4.3cm}p{1.6cm}p{8cm} :font \\small\n"
                    "| Nr. | Stelle | Einstufung                   | Kern |\n"
                    "|-----+--------+------------------------------+------|\n"
                    "|   1 | /a/    | @@latex:\\cellcolor{bad}@@rot | x    |\n\n"
                    "*** Die Stellen im Einzelnen\n**** 1. /a/ — rot\n- D :: „a“\n*Befund:* b\n"))
          (let ((bcat-export-keep-tex t))
            (should (file-exists-p (bcat-export-pdf file))))
          (let ((tex (with-temp-buffer
                       (insert-file-contents (expand-file-name "sent-001-tantralo.tex" dir))
                       (buffer-string))))
            (should (string-match-p (regexp-quote "\\cellcolor{bad}rot") tex))
            (should (string-match-p (regexp-quote "\\paragraph*{1. \\emph{a} — rot}") tex))
            (should-not (string-match-p (regexp-quote "\\item 1. \\emph{a}") tex))
            (should-not (string-match-p "\\\\bcatg{[23] &" tex))))
      (let ((buf (get-file-buffer file))) (when buf (kill-buffer buf)))
      (delete-directory dir t))))

(ert-deftest bcat-export-no-false-reference-warning ()
  "Bug (Carsten 2.11.: „Warning (ox-latex): PDF file produced with
warnings: [undefined reference]“ bei jedem zweisprachigen AS-Satz): die
Sprungmarken (<<skt-N>>, [[tib-M][Tib. M]]) sind im ersten LaTeX-Lauf
noch unbekannt, im zweiten aufgelöst — org prüfte aber die Ausgabe des
ersten Laufs (die zwei Läufe lagen in umgekehrter Folge in *Org PDF
LaTeX Output*, die Suche ab der letzten „This is …TeX“-Zeile traf den
ersten).  Ein Dokument mit interner Verknüpfung gibt keine Warnung."
  (skip-unless (executable-find "lualatex"))
  (let* ((dir (make-temp-file "bcat-export-" t))
         (file (expand-file-name "sent-006-asam.org" dir))
         (warnings '()))
    (unwind-protect
        (progn
          (with-temp-file file
            (insert "#+TITLE: Sentence 6\n#+OPTIONS: toc:nil num:nil title:nil\n\n* Text\n"
                    "<<skt-44>>⟦44⟧ · [[tib-110][Tib. 110]]\n\nOne.\n\n"
                    "* Tibetan\n<<tib-110>>⟦110⟧ · [[skt-44][Skt. 44]]\n\nTwo.\n"))
          (cl-letf (((symbol-function 'display-warning)
                     (lambda (type message &rest _) (push (cons type message) warnings))))
            (should (file-exists-p (bcat-export-pdf file))))
          (should-not (cl-some (lambda (w) (string-match-p "undefined reference" (cdr w))) warnings)))
      (let ((buf (get-file-buffer file))) (when buf (kill-buffer buf)))
      (delete-directory dir t))))

;; ----------------------------------------------------------------------------
;; One document with jump marks (Carsten 5.11.2026)
;; ----------------------------------------------------------------------------

(defun bcat-export-test--parts (view)
  "The level-1 headings of VIEW, in order."
  (let ((out '()) (start 0))
    (while (string-match "^\\* \\(.+\\)$" view start)
      (push (match-string 1 view) out)
      (setq start (match-end 0)))
    (nreverse out)))

(defun bcat-export-test--part (view title)
  "The text of the level-1 part TITLE of VIEW (heading included)."
  (when (string-match (concat "^\\* " (regexp-quote title) "\n") view)
    (let ((start (match-beginning 0)))
      (substring view start (if (string-match "^\\* " view (1+ start)) (match-beginning 0) (length view))))))

(ert-deftest bcat-export-view-sanskrit ()
  "Carsten 5.11.: the PDF is one document with jump marks, not the file
in its order — Reading (the recitation, the translation), Segments (the
overview of the words — since 18.11. with their parts under them —, →
per segment), Grammar (the grammar, per segment sandhi, forms,
compounds, structure — until 18.11. the parts of the words), Concepts,
Discussion; each part with a CUSTOM_ID (a page of its own, a link in
the bar).  Rendered from the fields C-c u L reads back; the file stays
as it is; no request; no Word Analysis."
  (bcat-sentence-test--with-sa-source
    (bcat-sentence-test--create-n src 1007)
    (bcat-sentence-test--with-stubs (bcat-sentence-test--sa-answer)
      (bcat-sentence-test--fetch-n src 1007))
    (let* ((file (tibetan-sentence--filepath 1007 folder src))
           (before (bcat-sentence-test--text-of file))
           (fired nil)
           (view (cl-letf (((symbol-function 'tibetan-discussion--submit)
                            (lambda (&rest _) (setq fired t))))
                   (bcat-export-view file))))
      (should (stringp view))
      (should-not fired)
      (should (equal before (bcat-sentence-test--text-of file)))
      (should (equal '("Reading" "Segments" "Grammar" "Concepts" "Discussion")
                     (bcat-export-test--parts view)))
      (dolist (id '("reading" "segments" "grammar" "concepts" "discussion"))
        (should (string-match-p (concat "^\\* .+\n:PROPERTIES:\n:CUSTOM_ID: " id "\n:END:$") view)))
      (let ((reading (bcat-export-test--part view "Reading"))
            (segments (bcat-export-test--part view "Segments"))
            (grammar (bcat-export-test--part view "Grammar")))
        (should (string-match-p "^#\\+begin_verse\nअत्र" reading))
        (should (string-match-p "^\\*Translation:\\* Although my speech (vāc)" reading))
        ;; The metre, not the tables of the words.
        (should-not (string-match-p "^| atra" reading))
        ;; The overview, its link into the grammar, the translation of
        ;; the segment — the parts of the words not here.
        ;; 9.11.: under ⟦N⟧ the original, bold and coloured; the
        ;; translation of the segment italic and coloured; a small
        ;; title Word Formation over the parts in the grammar.
        (should (string-match-p
                 (regexp-quote (concat "⟦685⟧ · [[#grammar-685][Grammar]]\n"
                                       "@@latex:\\bcatorig{@@atra mad-vāk aśaktā api yat niyantraṇam ullaset /@@latex:}@@\n\n"
                                       "| atra |"))
                 segments))
        (should (string-match-p "^@@latex:\\\\bcattrans{@@→ Although my speech .*@@latex:}@@$" segments))
        (should-not (string-match-p "^→ " segments))
        ;; 18.11. (Carsten, TĀ 1016: „dann aber auch noch sagen was ich
        ;; wie übersetze, was z.B. die root ist“ — „als Subtable im
        ;; Table“): the parts of the words under them in the table of
        ;; their segment, below a rule, with their colours — a compound
        ;; a line per member, the member black; no Word Formation, in
        ;; the grammar they were two pages away.
        (should (string-match-p
                 (regexp-quote (concat "| ind. | f. nom. sg. | ppp. f. nom. sg. | ind. | pron. n. nom. sg. | n. nom. sg. |\n"
                                       "|-\n"
                                       "|  | @@latex:\\bcatk{mad: my}@@ | @@latex:\\bcatg{\\emph{a-} not}@@ |"))
                 segments))
        (should-not (string-match-p "Word Formation" view))
        (should-not (string-match-p "^/mad-vāk/\\|\\*Forms:\\*" segments))
        (should (string-match-p "^\\*Grammar:\\* Two clauses\\." grammar))
        (should (string-match-p "^\\*\\* ⟦685⟧\n:PROPERTIES:\n:CUSTOM_ID: grammar-685\n:END:$" grammar))
        (should (string-match-p "^\\*Forms:\\*\n- /mad-vāk/ — vāc- f\\." grammar))
        (should (string-match-p "my\\b.*speech" grammar)))
      (should (string-match-p "^⟦685⟧ \\*niyantraṇa\\*" (bcat-export-test--part view "Concepts")))
      (should (string-match-p "^\\*Dyczkowski 2023:\\* Although my speech is powerless here"
                              (bcat-export-test--part view "Discussion")))
      (should-not (string-match-p "Word Analysis\\|^\\* Working Translation\\|^\\* My Notes" view)))))

(defun bcat-export-test--answer-without-ullaset ()
  "The Sanskrit answer for TĀ 1007 with the last word of 685 left out."
  (replace-regexp-in-string ",[ \n]*{[ \n]*\"word\": \"ullaset\"[^}]*}" ""
                            (bcat-sentence-test--sa-answer)))

(ert-deftest bcat-export-view-padapatha-check ()
  "Carsten 16.11. (TĀ 1001: the PDF of 15:18 showed the swapped lines
without a word): the PDF shows „Prüfen:“ under the original too, as the
sentence file does — in the view of a Sanskrit file and, by the
template, in both views of a pair; none where the padapāṭha is right."
  (bcat-sentence-test--with-sa-source
    (bcat-sentence-test--create-n src 1007)
    (let ((file (tibetan-sentence--filepath 1007 folder src)))
      (bcat-sentence-test--with-stubs (bcat-export-test--answer-without-ullaset)
        (bcat-sentence-test--fetch-n src 1007))
      (should (string-match-p
               (regexp-quote (concat "@@latex:\\bcatorig{@@atra mad-vāk aśaktā api yat niyantraṇam /@@latex:}@@\n\n"
                                     "*Prüfen:* Padapāṭha weicht vom Text ab — im Text, nicht im Padapāṭha: „ullaset“\n\n"
                                     "| atra |"))
               (bcat-export-test--part (bcat-export-view file) "Segments")))
      (cl-letf (((symbol-function 'y-or-n-p) (lambda (&rest _) t)))
        (bcat-sentence-test--with-stubs (bcat-sentence-test--sa-answer)
          (tibetan-cascade-fetch (list :source src :sent-nums '(1007) :label "Satz 1007") t)))
      (should-not (string-match-p "Prüfen:" (bcat-export-view file))))
    ;; the pair's templates
    (dolist (spec '(("pdf-bilingual" . segments) ("pdf-bilingual-tibetan" . sanskrit-segments)))
      (let ((view (bcat-template-render-named
                   (car spec)
                   `((sent-num . 3) (sanskrit-p . t)
                     (,(cdr spec) ((num . 22) (shown . t) (mark . "") (padapatha . "kasmāt pañca /")
                                   (padapatha-check . "Padapāṭha weicht vom Text ab — CHECK"))))
                   src)))
        (should (string-match-p
                 (regexp-quote "@@latex:\\bcatorig{@@kasmāt pañca /@@latex:}@@\n\n*Prüfen:* Padapāṭha weicht vom Text ab — CHECK\n")
                 view))))))

(ert-deftest bcat-export-views-overview-apart ()
  "19.11. (Carsten: „Zusätzlich können wir das PDF jetzt splitten. ein
PDF mit dem Philologie Part und eines mit Worum es geht“ — he reads
„Worum es geht“ first, in the preparation; in class the rest): the
view of a sentence file starts with Reading, with or without the
section — „Worum es geht“ is a document of its own (:overview of
`bcat-export-views', template pdf-overview): its title line, the part
with the text as in the file.  A file without the section has none.
The same in every pdf template.  (Until 19.11. the section was the
first part of the one PDF, 16.11.)"
  (bcat-sentence-test--with-sa-source
    (bcat-sentence-test--create-n src 1007)
    (let ((file (tibetan-sentence--filepath 1007 folder src)))
      (bcat-sentence-test--with-stubs (bcat-sentence-test--sa-answer)
        (bcat-sentence-test--fetch-n src 1007))
      (should (equal "Reading" (car (bcat-export-test--parts (bcat-export-view file)))))
      (should-not (plist-get (bcat-export-views file) :overview))
      (bcat-sentence-test--put-overview file "* Text")
      (let* ((views (bcat-export-views file))
             (view (plist-get views :view))
             (overview (plist-get views :overview)))
        (should (equal "Reading" (car (bcat-export-test--parts view))))
        (should-not (member "Worum es geht" (bcat-export-test--parts view)))
        (should-not (string-match-p "Erklärt wird" view))
        (should (equal '("Worum es geht") (bcat-export-test--parts overview)))
        (should (string-match-p "\\`#\\+TITLE: Sentence 1007 — Worum es geht\n#\\+OPTIONS: toc:nil num:nil title:nil" overview))
        (should (equal (concat "* Worum es geht\n:PROPERTIES:\n:CUSTOM_ID: overview\n:END:\n"
                               bcat-sentence-test--overview "\n\n")
                       (bcat-export-test--part overview "Worum es geht")))
        ;; 22.11.: nothing sets the two together any more — the dossier
        ;; of a verse with layers is two PDFs too
        (should-not (fboundp 'bcat-export-view-with-overview))))
    (dolist (name '("pdf-tibetan" "pdf-sanskrit" "pdf-bilingual" "pdf-bilingual-tibetan"))
      (ert-info ((format "Vorlage %s" name))
        (should (equal "Reading"
                       (car (bcat-export-test--parts
                             (bcat-template-render-named name '((sent-num . 3) (overview . "Kurz.")) src)))))
        (should-not (string-match-p "Kurz\\."
                                    (bcat-template-render-named name '((sent-num . 3) (overview . "Kurz.")) src)))))
    (should (equal '("Worum es geht")
                   (bcat-export-test--parts
                    (bcat-template-render-named "pdf-overview" '((sent-num . 3) (overview . "Kurz.")) src))))
    (should-not (bcat-export-test--parts (bcat-template-render-named "pdf-overview" '((sent-num . 3)) src)))))

(ert-deftest bcat-export-view-overview-generated ()
  "16.11.: a generated „Worum es geht“ in the PDF — its text, not the
drawer that marks it as generated (19.11.: in its own document)."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (bcat-sentence-test--with-stubs (bcat-sentence-test--with-overview bcat-sentence-test--answer)
      (bcat-sentence-test--fetch src))
    (let* ((views (bcat-export-views (tibetan-sentence--filepath 9 folder src)))
           (overview (plist-get views :overview)))
      (should (equal (concat "* Worum es geht\n:PROPERTIES:\n:CUSTOM_ID: overview\n:END:\n"
                             (bcat-sentence-test--generated) "\n\n")
                     (bcat-export-test--part overview "Worum es geht")))
      (should-not (string-match-p "GENERATED_HASH" overview))
      (should-not (string-match-p "GENERATED_HASH\\|Worum es geht" (plist-get views :view))))))

(ert-deftest bcat-export-file-overview-document ()
  "19.11. (Carsten: one PDF with the philology, one with „Worum es
geht“): C-c u H writes a second PDF beside the first in handouts/
\(<name>-condensed.pdf) and puts it on the reMarkable after the
first and the lectures (rmapi one at a time), as „<label> Worum es
geht“.  A file without the section: one PDF."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (let* ((file (tibetan-sentence--filepath 9 folder src))
           (overview (expand-file-name "handouts/bden-9-condensed.pdf" dir))
           (text "* Worum es geht\nW.\n")
           (uploaded '()))
      (cl-letf (((symbol-function 'bcat-export-views)
                 (lambda (_f) (append (list :view "* Reading\nR.\n") (and text (list :overview text)))))
                ((symbol-function 'bcat-export-pdf)
                 (lambda (f &rest _)
                   (let ((pdf (concat (file-name-sans-extension f) ".pdf")))
                     (with-temp-file pdf (insert "PDF")) pdf)))
                ((symbol-function 'tibetan-discussion-paper--upload)
                 (lambda (pdf _title label &optional done &rest _)
                   (push (cons (file-name-nondirectory pdf) label) uploaded)
                   (when done (funcall done t label)) t)))
        (let ((bcat-export-upload t))
          (bcat-export-file file)
          (should (file-exists-p overview))
          (should (equal '(("bden-9.pdf" . "SDA 9") ("bden-9-condensed.pdf" . "SDA 9 condensed"))
                         (reverse uploaded)))
          (should-not (directory-files folder nil "\\.pdf\\'\\|\\`pdfview"))))
      ;; no section: one PDF
      (setq uploaded nil text nil)
      (cl-letf (((symbol-function 'bcat-export-views) (lambda (_f) (list :view "* Reading\nNeu.\n")))
                ((symbol-function 'bcat-export-pdf)
                 (lambda (f &rest _)
                   (let ((pdf (concat (file-name-sans-extension f) ".pdf")))
                     (with-temp-file pdf (insert "PDF")) pdf)))
                ((symbol-function 'tibetan-discussion-paper--upload)
                 (lambda (pdf _title label &optional done &rest _)
                   (push (cons (file-name-nondirectory pdf) label) uploaded)
                   (when done (funcall done t label)) t)))
        (let ((bcat-export-upload t))
          (bcat-export-file file)
          (should (equal '(("bden-9.pdf" . "SDA 9")) uploaded)))))))

(ert-deftest bcat-export-device-folder ()
  "19.11. (Carsten: „Die Ordner Struktur sollte der im Finder
entsprechen (vor allem die Benamsung macht es im Moment schwer schnell
das richtige zu finden)“; chosen: Reading/WS26-27/Tantraloka, the
documents named as before, without a date): the PDFs of a source go on
the reMarkable into the folder of the source as the Finder has it, from
the semester folder on — a text with several sources (AS: Sanskrit and
Tibetisch, each with a „Satz 1002“) keeps them apart as the Finder
does.  Names as the device takes them.  Without a semester folder above
the source: nil — the title names the folder, as before."
  (should (equal "WS26-27/Tantraloka"
                 (bcat-export--device-folder "/Users/x/buddhist-studies/WS26-27/Tantraloka/tantraloka-1.org")))
  (should (equal "WS26-27/Tibetisch V/bden-gnyis-cat"
                 (bcat-export--device-folder
                  "/Users/x/buddhist-studies/WS26-27/Tibetisch V/bden-gnyis-cat/bden-gnyis-cat.org")))
  (should (equal "WS26-27/Abhidharmasamuccaya/Sanskrit"
                 (bcat-export--device-folder "/Users/x/buddhist-studies/WS26-27/Abhidharmasamuccaya/Sanskrit/asam.org")))
  (should (equal "SS27/Tantraloka 2"
                 (bcat-export--device-folder "/Users/x/WS26-27/alt/SS27/Tantrāloka (2)/t.org")))
  (should-not (bcat-export--device-folder "/Users/x/buddhist-studies/Masterarbeit/Textgrundlage/rgyan.org"))
  (should-not (bcat-export--device-folder nil))
  ;; part of what the export knows of a file — here a source without a semester
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (let ((info (bcat-export-info (tibetan-sentence--filepath 9 folder src))))
      (should (plist-member info :device-folder))
      (should-not (plist-get info :device-folder)))))

(ert-deftest bcat-export-condensed-replaces-worum-es-geht ()
  "Carsten 22.11.: on the reMarkable „condensed“ instead of „Worum es
geht“ — for every sentence file, not only the verses with commentaries.
The PDF of the section is <name>-condensed.pdf, „<label> condensed“ on
the device; the document „<label> Worum es geht“ that C-c u H put there
before goes into the archive of its folder in the same session (no
second document of the same section beside it), and the index forgets
it.  Where nothing was put there before, nothing is moved."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (let* ((file (tibetan-sentence--filepath 9 folder src))
           (index (expand-file-name "handouts/.bcat-remarkable.eld" dir))
           (calls '()))
      (make-directory (file-name-directory index) t)
      (with-temp-file index (insert "((\"bden-9-worum-es-geht.pdf\" \"x\" \"2026-11-19 0632\"))\n"))
      (cl-letf (((symbol-function 'bcat-export--device-folder) (lambda (_s) "WS26-27/Tibetisch V/bden-gnyis-cat"))
                ((symbol-function 'bcat-export-views)
                 (lambda (_f) (list :view "* Reading\nR.\n" :overview "* Worum es geht\nW.\n")))
                ((symbol-function 'bcat-export-pdf)
                 (lambda (f &rest _)
                   (let ((pdf (concat (file-name-sans-extension f) ".pdf")))
                     (with-temp-file pdf (insert "PDF")) pdf)))
                ((symbol-function 'tibetan-discussion-paper--upload)
                 (lambda (pdf _title label &optional done folder stamp from)
                   (push (list (file-name-nondirectory pdf) label folder stamp from) calls)
                   (when done (funcall done t label)) t)))
        (let ((bcat-export-upload t))
          (bcat-export-file file)
          (should (equal '(("bden-9.pdf" "SDA 9" "WS26-27/Tibetisch V/bden-gnyis-cat" nil nil)
                           ("bden-9-condensed.pdf" "SDA 9 condensed" "WS26-27/Tibetisch V/bden-gnyis-cat" nil
                            (("WS26-27/Tibetisch V/bden-gnyis-cat" "SDA 9 Worum es geht" "2026-11-19 0632"))))
                         (reverse calls)))
          (let ((entries (with-temp-buffer (insert-file-contents index) (read (current-buffer)))))
            (should (assoc "bden-9-condensed.pdf" entries))
            (should-not (assoc "bden-9-worum-es-geht.pdf" entries)))
          ;; a new version: the condensed there goes into the archive as
          ;; ever, nothing else is moved
          (setq calls '())
          (cl-letf (((symbol-function 'bcat-export-views)
                     (lambda (_f) (list :view "* Reading\nR.\n" :overview "* Worum es geht\nW2.\n"))))
            (bcat-export-file file))
          (should (equal '(("bden-9-condensed.pdf" "SDA 9 condensed" "WS26-27/Tibetisch V/bden-gnyis-cat")) 
                         (mapcar (lambda (c) (seq-take c 3)) calls)))
          (should-not (nth 4 (car calls))))))))

(ert-deftest bcat-export-file-new-versions ()
  "19.11. (Carsten: „Sollte eine neue Version dazukommen, dann diese
bitte ohne Datum Suffix und den Datum Suffix an die Bestehende anheften
und in ein jeweiliges Archiv verschieben“): C-c u H gives the upload
the folder of the source as in the Finder and, for a document it has
put there before, the date of that version — its stamp in the archive
\(`tibetan-discussion-paper--upload').  A new version is a PDF set
from another text: what the device has unchanged is not sent again —
the document there, with the notes on it, stays where it is —, each of
the three PDFs for itself; an upload that failed is tried again, and
nothing follows a failed one; without upload nothing is remembered as
sent.  `bcat-export-force-upload' sends all the same."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (let* ((file (tibetan-sentence--filepath 9 folder src))
           (main "* Reading\nR.\n")
           (text "* Worum es geht\nW.\n")
           (lectures nil)
           (fail nil)
           (exported '())
           (uploaded '())
           (args '())
           (stamp-re "\\`20[0-9][0-9]-[0-9][0-9]-[0-9][0-9] [0-9]\\{4\\}\\'")
           (names (lambda () (mapcar #'car (reverse uploaded)))))
      (cl-letf (((symbol-function 'bcat-export--device-folder) (lambda (_s) "WS26-27/Tibetisch V/bden-gnyis-cat"))
                ((symbol-function 'bcat-export-views)
                 (lambda (_f) (append (list :view main)
                                      (and text (list :overview text))
                                      (and lectures (list :lectures "* Sanderson\nS.\n" :lecturer "Sanderson")))))
                ((symbol-function 'bcat-export-pdf)
                 (lambda (f &rest _)
                   (let ((pdf (concat (file-name-sans-extension f) ".pdf")))
                     (push (file-name-nondirectory f) exported)
                     (with-temp-file pdf (insert "PDF")) pdf)))
                ((symbol-function 'tibetan-discussion-paper--upload)
                 (lambda (pdf _title label &optional done folder stamp)
                   (let ((ok (not (member label fail))))
                     (push (cons (file-name-nondirectory pdf) (if ok label (concat "FEHLER " label))) uploaded)
                     (push (list (file-name-nondirectory pdf) folder stamp) args)
                     (when done (funcall done ok (if ok label "429"))))
                   t)))
        (let ((bcat-export-upload t)
              (bcat-status-show nil)
              (bcat-status--entries (make-hash-table :test 'equal))
              (status (lambda () (with-current-buffer bcat-status-buffer-name
                                   (goto-char (point-max))
                                   (forward-line -1)
                                   (buffer-substring-no-properties (line-beginning-position) (line-end-position))))))
          (bcat-status-begin "C-c u H" "Satz 9" (list (cons file "SDA 9")))
          ;; first time: both, into the folder as in the Finder, nothing to archive
          (bcat-export-file file)
          (should (equal '("bden-9.pdf" "bden-9-condensed.pdf") (funcall names)))
          (should (equal '(("bden-9.pdf" "WS26-27/Tibetisch V/bden-gnyis-cat" nil)
                           ("bden-9-condensed.pdf" "WS26-27/Tibetisch V/bden-gnyis-cat" nil))
                         (reverse args)))
          (should (string-match-p "reMarkable ✓ SDA 9 · condensed ✓\\'" (funcall status)))
          ;; unchanged: nothing is sent; the PDF of the file is set all
          ;; the same, the second not even that
          (setq uploaded nil args nil exported nil)
          (bcat-export-file file)
          (should-not uploaded)
          (should (equal '("pdfview-sent-009-bden.org") exported))
          (should (string-match-p "reMarkable: unverändert\\'" (funcall status)))
          ;; the section changed: it alone, with the date of the version there
          (setq uploaded nil args nil text (concat text "Mehr.\n"))
          (bcat-export-file file)
          (should (equal '("bden-9-condensed.pdf") (funcall names)))
          (should (string-match-p stamp-re (nth 2 (car args))))
          (should (string-match-p "reMarkable: unverändert · condensed ✓\\'" (funcall status)))
          ;; the file changed: its PDF alone, with the date of the version there
          (setq uploaded nil args nil main (concat main "Neu.\n"))
          (bcat-export-file file)
          (should (equal '("bden-9.pdf") (funcall names)))
          (should (string-match-p stamp-re (nth 2 (car args))))
          ;; nothing follows a failed upload — what did not get there
          ;; goes with the next export, the lectures too
          (setq uploaded nil text (concat text "Noch mehr.\n") fail '("SDA 9 Sanderson") lectures t)
          (bcat-export-file file)
          (should (equal '(("bden-9-lectures.pdf" . "FEHLER SDA 9 Sanderson")) (reverse uploaded)))
          (should (string-match-p "reMarkable: unverändert · Vortrag: Fehler — 429\\'" (funcall status)))
          (setq uploaded nil fail nil)
          (bcat-export-file file)
          (should (equal '("bden-9-lectures.pdf" "bden-9-condensed.pdf") (funcall names)))
          ;; the first one failing: nothing after it
          (setq uploaded nil main (concat main "Wieder.\n") text (concat text "Weiter.\n") fail '("SDA 9"))
          (bcat-export-file file)
          (should (equal '(("bden-9.pdf" . "FEHLER SDA 9")) uploaded))
          (should (string-match-p "reMarkable: Fehler — 429\\'" (funcall status)))
          (setq uploaded nil fail nil)
          (bcat-export-file file)
          (should (equal '("bden-9.pdf" "bden-9-condensed.pdf") (funcall names)))
          ;; without upload nothing is remembered as sent
          (setq uploaded nil main (concat main "Und noch.\n"))
          (let ((bcat-export-upload nil)) (bcat-export-file file))
          (should-not uploaded)
          (bcat-export-file file)
          (should (equal '("bden-9.pdf") (funcall names)))
          ;; on request all the same
          (setq uploaded nil)
          (let ((bcat-export-force-upload t)) (bcat-export-file file))
          (should (equal '("bden-9.pdf" "bden-9-lectures.pdf" "bden-9-condensed.pdf") (funcall names)))
          (should-not (directory-files folder nil "\\.pdf\\'\\|\\`pdfview"))
          (kill-buffer bcat-status-buffer-name))))))

(ert-deftest bcat-export-view-tibetan ()
  "The Tibetan file as one document: Reading with every segment's Uchen
over its Wylie, Segments with the tables, Grammar with structure and
note per segment; a part with nothing in it is left out (no Concepts
without concepts); My Notes with text: a part Notes at the end."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (bcat-sentence-test--with-stubs bcat-sentence-test--answer
      (bcat-sentence-test--fetch src))
    (let ((file (tibetan-sentence--filepath 9 folder src)))
      (with-temp-file file
        (insert (replace-regexp-in-string "^\\* My Notes\n" "* My Notes\nMeine Notiz.\n"
                                          (bcat-sentence-test--text-of file) t t)))
      (let* ((view (bcat-export-view file))
             (reading (and view (bcat-export-test--part view "Reading"))))
        (should (stringp view))
        (should (equal "Reading" (car (bcat-export-test--parts view))))
        (should (equal "Notes" (car (last (bcat-export-test--parts view)))))
        (should (string-match-p "^བརྗོད་དུ་མེད་པ་བལྟར་མེད་པ། །\nbrjod du med pa" reading))
        (should (string-match-p (regexp-quote "⟦38⟧ · [[#grammar-38][Grammar]]\n| བརྗོད་དུ་མེད་པ")
                                (bcat-export-test--part view "Segments")))
        ;; 9.11.: the segment's translation italic and coloured in every
        ;; language; no Sanskrit original line in a Tibetan file.
        (should (string-match-p "^@@latex:\\\\bcattrans{@@→ " (bcat-export-test--part view "Segments")))
        (should-not (string-match-p "bcatorig{" view))
        (should (string-match-p "^\\*Structure:\\* no finite verb$" (bcat-export-test--part view "Grammar")))
        (should (string-match-p "^Meine Notiz\\.$" (bcat-export-test--part view "Notes")))))))

(ert-deftest bcat-export-view-pair ()
  "Both files of a bilingual pair as one document each: every jump mark
\(<<skt-N>>, <<tib-N>>) once, every link to one of them with its
target — the export would stop at a broken link; the other language's
lines in Reading, its tables in Segments."
  (bcat-sentence-test--with-pair
    (bcat-sentence-test--create-n src 3)
    (bcat-sentence-test--with-stubs #'bcat-sentence-test--pair-answers
      (bcat-sentence-test--fetch-n src 3))
    (dolist (file (list (tibetan-sentence--filepath 3 folder src)
                        (bcat-sentence-partner-file 3 src)))
      (let ((view (bcat-export-view file)) (start 0))
        (should (stringp view))
        (should (equal '("Reading" "Segments") (cl-subseq (bcat-export-test--parts view) 0 2)))
        (should (string-match-p "^<<skt-22>>⟦22⟧" view))
        (should (string-match-p "^<<tib-77>>⟦77⟧" view))
        (while (string-match "\\[\\[\\(\\(?:skt\\|tib\\)-[0-9]+\\)\\]" view start)
          (let ((target (match-string 1 view)))
            (setq start (match-end 0))
            (should (= 1 (with-temp-buffer
                           (insert view)
                           (how-many (concat "<<" (regexp-quote target) ">>") (point-min) (point-max)))))))
        (let ((reading (bcat-export-test--part view "Reading")))
          (should (string-match-p "kasmāt" reading))
          (should (string-match-p "ཅིའི་ཕྱིར" reading)))))))

(ert-deftest bcat-export-view-pair-page-breaks ()
  "Carsten 9.11. (Notizen auf dem reMarkable): in den PDFs eines
zweisprachigen Satzes beginnt die zweite Sprache auf einer neuen
Seite — im Reading ihre Zeilen (die Übersetzungen folgen wie in der
Datei), in Segments ihre Tabellen; die erste Sprache bleibt oben am
Teil.  Sanskrit-Datei: Tibetisch neu; tibetische Datei: Sanskrit neu."
  (bcat-sentence-test--with-pair
    (bcat-sentence-test--create-n src 3)
    (bcat-sentence-test--with-stubs #'bcat-sentence-test--pair-answers
      (bcat-sentence-test--fetch-n src 3))
    (pcase-dolist (`(,file ,other ,heading)
                   `((,(tibetan-sentence--filepath 3 folder src) "ཅིའི་ཕྱིར" "Tibetan")
                     (,(bcat-sentence-partner-file 3 src) "kasmāt" "Sanskrit")))
      (let* ((view (bcat-export-view file))
             (reading (bcat-export-test--part view "Reading"))
             (segments (bcat-export-test--part view "Segments"))
             (count (lambda (text) (with-temp-buffer (insert text)
                                     (how-many "^#\\+LATEX: \\\\clearpage$" (point-min) (point-max))))))
        (should (string-match-p (concat "^#\\+LATEX: \\\\clearpage\n#\\+begin_verse\n[^#]*" other) reading))
        (should (= 1 (funcall count reading)))
        (should (string-match-p (concat "^#\\+LATEX: \\\\clearpage\n\\*\\* " heading "$") segments))
        (should (= 1 (funcall count segments)))))))

(ert-deftest bcat-export-view-decisions ()
  "The proposed translation is read first (Reading), the decisions that
justify it belong to the discussion (Carsten 5.11.)."
  (let ((ctx (bcat-export--view-context
              '((proposal . "*Proposed translation:*\n#+begin_quote\nX.\n#+end_quote\n\n*Decisions:* Unit 1: kalā.")
                (segments . (((num . 1) (concepts . "") (sandhi . "s"))
                             ((num . 2) (concepts . "*kalā* — power")))))))
        (render (lambda (tpl ctx) (bcat-template-render tpl ctx))))
    (should (equal "*Proposed translation:*\n#+begin_quote\nX.\n#+end_quote" (alist-get 'proposal ctx)))
    (should (equal "*Decisions:* Unit 1: kalā." (alist-get 'decisions ctx)))
    (should (alist-get 'concepts-p ctx))
    (should (alist-get 'discussion-p ctx))
    (should (equal "[1 · [[#grammar-1][Grammar]]]\n[2]\n"
                   (funcall render "{{#segments}}\n[{{num}}{{grammar-link}}]\n{{/segments}}\n" ctx)))
    (should-not (alist-get 'notes-p ctx))))

(ert-deftest bcat-export-view-none ()
  "No PDF template for the file (a commentary document, a sentence file
of no template): no view — C-c u H exports the file as it is."
  (let ((dir (make-temp-file "bcat-view-" t)))
    (unwind-protect
        (let ((file (expand-file-name "notes.org" dir)))
          (with-temp-file file (insert "* Notes\n"))
          (should-not (bcat-export-view file)))
      (delete-directory dir t))))

(ert-deftest bcat-export-parts-pages ()
  "In the export buffer every part of level 1 with a CUSTOM_ID after the
first starts a new page, and the foot of every page carries the bar of
links to the parts (the reMarkable follows internal links); the bar
after the running head (fancyhdr clears it).  A buffer without parts
stays as it is."
  (with-temp-buffer
    (insert "#+LATEX_HEADER: \\usepackage{fancyhdr}\\pagestyle{fancy}\\fancyhf{}\n"
            "#+LATEX_HEADER: \\fancyhead[L]{X}\n"
            "* Reading\n:PROPERTIES:\n:CUSTOM_ID: reading\n:END:\nR.\n"
            "* Segments\n:PROPERTIES:\n:CUSTOM_ID: segments\n:END:\nS.\n"
            "** ⟦1⟧\n:PROPERTIES:\n:CUSTOM_ID: grammar-1\n:END:\n"
            "* Further Reading\n:PROPERTIES:\n:CUSTOM_ID: further-reading\n:END:\nF.\n")
    (bcat-export--parts-pages)
    (let ((text (buffer-string)))
      (should (string-match-p "^#\\+LATEX_HEADER: \\\\fancyhead\\[L\\]{X}\n#\\+LATEX_HEADER: \\\\newcommand{\\\\bcatbar}{" text))
      ;; on every page — the title page's plain style too (5.11.)
      (should (string-match-p (regexp-quote "\\fancyfoot[C]{\\bcatbar}\\fancypagestyle{plain}{\\fancyhf{}\\fancyfoot[C]{\\bcatbar}}") text))
      (should (string-match-p (regexp-quote "\\hyperref[reading]{Reading}") text))
      (should (string-match-p (regexp-quote "\\hyperref[further-reading]{Further Reading}") text))
      (should-not (string-match-p "hyperref\\[grammar-1\\]" text))
      (should-not (string-match-p "clearpage\n\\* Reading" text))
      (should (string-match-p "^#\\+LATEX: \\\\clearpage\n\\* Segments$" text))
      (should (string-match-p "^#\\+LATEX: \\\\clearpage\n\\* Further Reading$" text))
      (should-not (string-match-p "clearpage\n\\*\\* " text))))
  (with-temp-buffer
    (insert "* Verse\nV.\n* Commentary\nC.\n")
    (bcat-export--parts-pages)
    (should (equal "* Verse\nV.\n* Commentary\nC.\n" (buffer-string))))
  ;; 19.11.: a document of one part („Worum es geht“ on its own) needs
  ;; no bar
  (with-temp-buffer
    (insert "#+LATEX_HEADER: \\fancyhead[L]{X}\n* Worum es geht\n:PROPERTIES:\n:CUSTOM_ID: overview\n:END:\nW.\n")
    (let ((before (buffer-string)))
      (bcat-export--parts-pages)
      (should (equal before (buffer-string))))))

(ert-deftest bcat-export-page-format ()
  "Carsten 5.11.: reMarkable Paper Pro — the page is its screen (180 ×
240 mm, 3:4), shown at its size; narrow margins, 10 pt.  The format
goes into the export copy only."
  (let ((lines (bcat-export-page-lines)))
    (should (string-match-p "^#\\+LATEX_CLASS_OPTIONS: \\[10pt\\]$" lines))
    (should (string-match-p "\\\\geometry{paperwidth=180mm,paperheight=240mm," lines))
    ;; Bug 9.11.: \geometry alone relied on the class loading geometry
    ;; (Carsten's does, a4paper) — elsewhere „Undefined control
    ;; sequence“, the page not set.  Loaded without options it is
    ;; neither a clash nor a second load.
    (should (string-match-p (regexp-quote "\\usepackage{geometry}\\geometry{paperwidth=") lines))))

(ert-deftest bcat-export-file-exports-the-view ()
  "C-c u H exports the view (one document with jump marks), not the
file: written beside the file under a name no folder scan takes for a
sentence file, gone after the export; the PDF into handouts/ under the
speaking name.  Without a view: the file itself, as before."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (bcat-sentence-test--with-stubs bcat-sentence-test--answer
      (bcat-sentence-test--fetch src))
    (let* ((file (tibetan-sentence--filepath 9 folder src))
           (exported nil) (seen nil))
      (cl-letf (((symbol-function 'bcat-export-pdf)
                 (lambda (f &rest _)
                   (setq exported f
                         seen (with-temp-buffer (insert-file-contents f) (buffer-string)))
                   (let ((pdf (concat (file-name-sans-extension f) ".pdf")))
                     (with-temp-file pdf (insert "PDF")) pdf))))
        (let ((bcat-export-upload nil))
          (should (equal (expand-file-name "handouts/bden-9.pdf" dir) (bcat-export-file file)))
          (should-not (string-prefix-p "sent-" (file-name-nondirectory exported)))
          (should (equal folder (file-name-directory exported)))
          (should (string-match-p "^\\* Reading\n" seen))
          (should-not (file-exists-p exported))
          (should-not (directory-files folder nil "\\.pdf\\'"))
          ;; No view: the file itself.
          (cl-letf (((symbol-function 'bcat-export-views) #'ignore))
            (bcat-export-file file)
            (should (equal file exported))))))))

(defconst bcat-export-test--lecture
  (concat "[[https://www.youtube.com/watch?v=x&t=0s][0:00:00]] Opening words.\n\n"
          "[[https://www.youtube.com/watch?v=x&t=180s][0:03:00]] Benedictory verses.\n\n"
          "[[https://www.youtube.com/watch?v=x&t=1453s][0:24:13]] The heart is the seat of the emotions.\n\n"
          "[[https://www.youtube.com/watch?v=x&t=1527s][0:25:27]] So the heart of I, the core.\n\n"
          "[[https://www.youtube.com/watch?v=x&t=1650s][0:27:30]] Whoops!")
  "A lecture body as #+CAT_LECTURES gives it: paragraphs with time marks.")

(ert-deftest bcat-export-lecture-excerpt ()
  "Carsten 5.11.: in the reading PDF only an excerpt of the lecture, the
whole in a document of its own.  The excerpt: the paragraphs the
analysis cites by time mark — „(S, I 0:24:13)“; a mark inside a
paragraph takes that paragraph — in their order, each once; a mark of
another lecture (II) not.  Mechanical: the transcript goes to no one."
  (let* ((ctx (bcat-export--view-context
               `((comparison . "Sanderson (S, I 0:24:13) rejects heart; (S, I 0:26:00); (S, II 0:03:00).")
                 (segments . (((num . 1) (concepts . "*hṛdaya* (S, I 0:24:13)"))))
                 (lectures-p . t)
                 (lectures . (((lecture-name . "Sanderson, Readings in the Tantrāloka I")
                               (lecture-body . ,bcat-export-test--lecture)))))))
         (lecture (car (alist-get 'lectures ctx))))
    (should (equal (concat "[[https://www.youtube.com/watch?v=x&t=1453s][0:24:13]] The heart is the seat of the emotions.\n\n"
                           "[[https://www.youtube.com/watch?v=x&t=1527s][0:25:27]] So the heart of I, the core.")
                   (alist-get 'excerpt lecture)))
    (let ((view (bcat-template-render-named "pdf-part-further-reading" ctx)))
      (should (string-match-p "^\\*\\* Sanderson, Readings in the Tantrāloka I$" view))
      (should (string-match-p "0:24:13\\]\\] The heart" view))
      (should-not (string-match-p "Opening words\\|Whoops" view))
      (should (string-match-p "a document of its own" view)))
    (let ((doc (bcat-template-render-named "pdf-lectures" ctx)))
      (should (string-match-p "^\\* Sanderson, Readings in the Tantrāloka I$" doc))
      (should (string-match-p "Opening words" doc))
      (should (string-match-p "Whoops!" doc)))))

(ert-deftest bcat-export-file-lecture-document ()
  "C-c u H with a lecture: a second PDF beside the first in handouts/
\(<name>-lectures.pdf), onto the reMarkable after the first (rmapi one
at a time) — only when the device does not have it: the transcript does
not change, a copy per export would crowd the device.  (19.11.: by the
record of what is on the device, `bcat-export--on-device-p' — until
then by the PDF being new on disk, so that a document lost on the
device never came back.)"
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (let* ((file (tibetan-sentence--filepath 9 folder src))
           (lectures (expand-file-name "handouts/bden-9-lectures.pdf" dir))
           (uploaded '()))
      (cl-letf (((symbol-function 'bcat-export-views)
                 (lambda (_f) (list :view "* Reading\nR.\n" :lectures "* Sanderson\nS.\n"
                                   :lecturer "Sanderson")))
                ((symbol-function 'bcat-export-pdf)
                 (lambda (f &rest _)
                   (let ((pdf (concat (file-name-sans-extension f) ".pdf")))
                     (with-temp-file pdf (insert "PDF")) pdf)))
                ((symbol-function 'tibetan-discussion-paper--upload)
                 (lambda (pdf _title label &optional done &rest _)
                   (push (cons (file-name-nondirectory pdf) label) uploaded)
                   (when done (funcall done t label)) t)))
        (let ((bcat-export-upload t))
          (bcat-export-file file)
          (should (file-exists-p lectures))
          (should (equal '(("bden-9.pdf" . "SDA 9") ("bden-9-lectures.pdf" . "SDA 9 Sanderson"))
                         (reverse uploaded)))
          (setq uploaded nil)
          (bcat-export-file file)
          (should-not uploaded)
          (should-not (directory-files folder nil "\\.pdf\\'\\|\\`pdfview")))))))

(ert-deftest bcat-export-auto-parts ()
  "Carsten 5.11.: the bar of links „überall“ — in the documents of the
readings.  A document without parts of its own (Einführung,
Schlüsselbegriffe, the lectures) gets jump targets for its headings of
level 1 (nav-1 …, a drawer of its own or the one it has) and the bar
— but no new page per heading (short sections would leave half pages).
One heading, or ten and more: no bar (useless, or too long)."
  (with-temp-buffer
    (insert "#+LATEX_HEADER: \\fancyhead[L]{X}\n"
            "* Einleitung\nE.\n"
            "* Text und Kommentar\n:PROPERTIES:\n:FOLIO: 1\n:END:\nT.\n"
            "** Unterabschnitt\nU.\n"
            "* Literatur\nL.\n")
    (let ((bcat-export-navbar-auto t))
      (bcat-export--auto-parts)
      (bcat-export--parts-pages))
    (let ((text (buffer-string)))
      (should (string-match-p "^\\* Einleitung\n:PROPERTIES:\n:CUSTOM_ID: nav-1\n:END:\nE\\.$" text))
      (should (string-match-p "^\\* Text und Kommentar\n:PROPERTIES:\n:CUSTOM_ID: nav-2\n:FOLIO: 1\n:END:$" text))
      (should (string-match-p (regexp-quote "\\hyperref[nav-3]{Literatur}") text))
      (should-not (string-match-p "clearpage" text))
      (should-not (string-match-p "CUSTOM_ID: nav-[0-9]+\n:END:\nU" text))))
  (with-temp-buffer
    (insert "* Nur einer\nE.\n")
    (let ((bcat-export-navbar-auto t))
      (bcat-export--auto-parts)
      (bcat-export--parts-pages))
    (should-not (string-match-p "fancyfoot" (buffer-string))))
  (with-temp-buffer
    (insert "* A\n* B\n")
    (bcat-export--auto-parts)
    (should (equal "* A\n* B\n" (buffer-string)))))

(ert-deftest bcat-export-bar-labels ()
  "The bar stays one line (5.11., Einführung MSA IX: eight long titles
ran over three lines): when the titles together are too long, a
numbered title shows its number, another its first word."
  (should (equal '("Reading" "Segments") (bcat-export--bar-labels '("Reading" "Segments"))))
  (should (equal '("1." "2." "3." "Weiterlesen" "IX.60")
                 (bcat-export--bar-labels
                  '("1. Das Kapitel im Werk" "2. Sthiramati und sein Kommentar"
                    "3. Textgrundlage und Hilfsmittel und noch mehr Worte" "Weiterlesen und Literatur zum Kapitel"
                    "IX.60 Die drei Körper des Buddha")))))

(ert-deftest bcat-export-reading-document ()
  "C-c u H in a document of the readings that is no cascade source and
no sentence file (Einführung-MSA-9.org): its own page — Carsten 5.11.:
„in Handouts A4 ist sehr fein“, no Paper Pro page here —, the bar of
its headings, into handouts/ beside the text, onto the reMarkable under
its name in the Finder (Carsten 22.11. — the full title was „Abhidharma-
samuccaya mit Bhasya, Heft 1 Laksanasamuccaya … - Gliederung“ on the
device); the file untouched."
  (let* ((dir (make-temp-file "bcat-reading-" t))
         (text-dir (expand-file-name "WS26-27/Mahayanasutralamkara" dir))
         (file (expand-file-name "Einfuehrung-MSA-9.org" text-dir))
         (exported nil) (uploaded nil) (page 'unset))
    (unwind-protect
        (progn
          (make-directory text-dir t)
          (with-temp-file file
            (insert "#+TITLE: Mahāyānasūtrālaṃkāra IX — Einführung\n"
                    "#+LATEX_CLASS_OPTIONS: [11pt,a4paper]\n"
                    "#+LATEX_HEADER: \\usepackage[a4paper,left=2.5cm]{geometry}\n"
                    "#+LATEX_HEADER: \\usepackage{libertinus}\n\n"
                    "* Der Text\nT.\n* Die Klasse\nK.\n"))
          (let ((before (with-temp-buffer (insert-file-contents file) (buffer-string))))
            (cl-letf (((symbol-function 'bcat-export-pdf)
                       (lambda (f &rest _)
                         (setq exported (with-temp-buffer (insert-file-contents f) (buffer-string))
                               page bcat-export-page)
                         (let ((pdf (concat (file-name-sans-extension f) ".pdf")))
                           (with-temp-file pdf (insert "PDF")) pdf)))
                      ((symbol-function 'tibetan-discussion-paper--upload)
                       (lambda (pdf _title label &rest _) (setq uploaded (cons pdf label)) t)))
              (let ((bcat-export-upload t))
                (with-current-buffer (find-file-noselect file)
                  (unwind-protect (bcat-export) (kill-buffer)))
                (should-not page)))
            (should (equal before (with-temp-buffer (insert-file-contents file) (buffer-string)))))
          (should (string-match-p "a4paper" exported))
          ;; 6.11. (Carsten: „es gab PDF error“): the class loads geometry
          ;; already — a second \usepackage with options clashed; in the
          ;; export copy its options go to \geometry.
          (should (string-match-p (regexp-quote "#+LATEX_HEADER: \\usepackage{geometry}\\geometry{a4paper,left=2.5cm}") exported))
          (should-not (string-match-p "usepackage\\[[^]]*\\]{geometry}" exported))
          (should (string-match-p "libertinus" exported))
          (should (string-match-p "^#\\+CAT_NAVBAR: t$" exported))
          (should (equal (expand-file-name "handouts/Einfuehrung-MSA-9.pdf" text-dir) (car uploaded)))
          (should (equal "Einfuehrung MSA 9" (cdr uploaded))))
      (delete-directory dir t))))

(ert-deftest bcat-export-finder-name ()
  "The name of a reading document on the reMarkable is its file name as
the Finder shows it, readable (Carsten 22.11.: „Wie im Finder“): a
hyphen is a space — but not between two digits, where it is a range."
  (should (equal "Einfuehrung MSA 9" (bcat-export--finder-name "/x/Einfuehrung-MSA-9.org")))
  (should (equal "Glossar TA1 bis V2" (bcat-export--finder-name "/x/Glossar-TA1-bis-V2.org")))
  (should (equal "Schluesselbegriffe bDen gnyis bum"
                 (bcat-export--finder-name "/x/y z/Schluesselbegriffe-bDen-gnyis-bum.org")))
  (should (equal "msa XI.15-20" (bcat-export--finder-name "/x/handouts/msa-XI.15-20.pdf")))
  (should (equal "tantraloka 1 padapatha" (bcat-export--finder-name "tantraloka-1-padapatha.pdf"))))

(ert-deftest bcat-export-file-smoke ()
  "Bug (6.11., Carsten: „es gab PDF error“): C-c u H wrote the view as
.pdfview-<name>.org — LuaLaTeX writes no file whose name begins with a
dot (openout_any = p: „I can't write on file `.pdfview-….log'“), no PDF
came out.  The other tests stub the LaTeX run; here it is real (only
where lualatex is installed): the PDF of a sentence file in handouts/."
  (skip-unless (executable-find "lualatex"))
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (bcat-sentence-test--with-stubs bcat-sentence-test--answer
      (bcat-sentence-test--fetch src))
    (let ((bcat-export-upload nil)
          (warning-minimum-level :emergency)
          (said '()))
      (let ((pdf (cl-letf* ((orig (symbol-function 'message))
                            ((symbol-function 'message)
                             (lambda (fmt &rest args)
                               (when fmt (push (apply #'format fmt args) said))
                               (apply orig fmt args))))
                   (bcat-export-file (tibetan-sentence--filepath 9 folder src)))))
        (should (equal (expand-file-name "handouts/bden-9.pdf" dir) pdf))
        (should (file-exists-p pdf))
        ;; Bug 9.11.: LaTeX went on past „Undefined control sequence“
        ;; (\geometry without the package) — a PDF, but with errors.
        (should-not (cl-some (lambda (m) (string-match-p "with errors" m)) said))
        (should-not (directory-files folder nil "pdfview"))))))

(ert-deftest bcat-export-file-smoke-sanskrit ()
  "9.11. (TĀ 1009): the PDF of a Sanskrit sentence file with the original
under ⟦N⟧ (\\bcatorig), the coloured translation (\\bcattrans) and the
title over the parts (\\bcatsub) — a real LuaLaTeX run (only where
lualatex is installed), no error in the log."
  (skip-unless (executable-find "lualatex"))
  (bcat-sentence-test--with-sa-source
    (bcat-sentence-test--create-n src 1007)
    (bcat-sentence-test--with-stubs (bcat-sentence-test--sa-answer)
      (bcat-sentence-test--fetch-n src 1007))
    (let ((bcat-export-upload nil)
          (warning-minimum-level :emergency)
          (said '()))
      (let ((pdf (cl-letf* ((orig (symbol-function 'message))
                            ((symbol-function 'message)
                             (lambda (fmt &rest args)
                               (when fmt (push (apply #'format fmt args) said))
                               (apply orig fmt args))))
                   (bcat-export-file (tibetan-sentence--filepath 1007 folder src)))))
        (should (and pdf (file-exists-p pdf)))
        (should-not (cl-some (lambda (m) (string-match-p "with errors\\|wasn't produced" m)) said))
        (should-not (directory-files folder nil "pdfview"))))))

(ert-deftest bcat-export-file-smoke-resolution ()
  "18.11. (TĀ 1016): the PDF of a Sanskrit sentence file whose compound
has the meanings of its members and the steps of its resolution under
it in the table of its segment — a real LuaLaTeX run (only where
lualatex is installed), no error in the log.  The lines of the members
are in the PDF, with their meanings; the steps of the resolution are
not („Für das PDF ist das 1. Bild ok“) — checked where pdftotext is
installed."
  (skip-unless (executable-find "lualatex"))
  (bcat-sentence-test--with-sa-source
    (bcat-sentence-test--create-n src 1007)
    (bcat-sentence-test--with-stubs (bcat-sentence-test--sa-answer-with-layers)
      (bcat-sentence-test--fetch-n src 1007))
    (let ((bcat-export-upload nil)
          (warning-minimum-level :emergency)
          (said '()))
      (let* ((file (tibetan-sentence--filepath 1007 folder src))
             (segments (bcat-export-test--part (bcat-export-view file) "Segments"))
             (pdf (cl-letf* ((orig (symbol-function 'message))
                             ((symbol-function 'message)
                              (lambda (fmt &rest args)
                                (when fmt (push (apply #'format fmt args) said))
                                (apply orig fmt args))))
                    (bcat-export-file file))))
        (should (string-match-p "\\[tatpuruṣa, head\\]" (bcat-sentence-test--text-of file)))
        (should (string-match-p (regexp-quote "@@latex:\\bcatk{ānanda: bliss} \\bcatg{← \\emph{ā-√nand} (1) rejoice}@@")
                                segments))
        (should-not (string-match-p "tatpuruṣa, head" segments))
        (should (and pdf (file-exists-p pdf)))
        (should-not (cl-some (lambda (m) (string-match-p "with errors\\|wasn't produced" m)) said))
        (when (executable-find "pdftotext")
          (let ((text (with-temp-buffer (call-process "pdftotext" nil t nil pdf "-") (buffer-string))))
            (should (string-match-p "ānanda: bliss" text))
            (should (string-match-p "vijṛmbhitam: unfolding" text))
            (should-not (string-match-p "\\[karmadhāraya\\]" text))))))))

(ert-deftest bcat-export-file-smoke-padapatha-check ()
  "16.11.: the PDF with „Prüfen:“ under the original — a real LuaLaTeX
run (only where lualatex is installed), no error in the log."
  (skip-unless (executable-find "lualatex"))
  (bcat-sentence-test--with-sa-source
    (bcat-sentence-test--create-n src 1007)
    (bcat-sentence-test--with-stubs (bcat-export-test--answer-without-ullaset)
      (bcat-sentence-test--fetch-n src 1007))
    (let ((bcat-export-upload nil)
          (warning-minimum-level :emergency)
          (said '()))
      (should (string-match-p "Prüfen:" (bcat-export-view (tibetan-sentence--filepath 1007 folder src))))
      (let ((pdf (cl-letf* ((orig (symbol-function 'message))
                            ((symbol-function 'message)
                             (lambda (fmt &rest args)
                               (when fmt (push (apply #'format fmt args) said))
                               (apply orig fmt args))))
                   (bcat-export-file (tibetan-sentence--filepath 1007 folder src)))))
        (should (and pdf (file-exists-p pdf)))
        (should-not (cl-some (lambda (m) (string-match-p "with errors\\|wasn't produced" m)) said))))))

(ert-deftest bcat-export-file-smoke-overview ()
  "19.11.: two PDFs from a file with „Worum es geht“ — a real LuaLaTeX
run (only where lualatex is installed), no error in the log: the PDF of
the file begins with the recitation, without the section; the section
is the PDF <name>-condensed.pdf beside it (checked where pdftotext
is installed).  (16.11.–19.11.: the section the first page of the one
PDF.)"
  (skip-unless (executable-find "lualatex"))
  (bcat-sentence-test--with-sa-source
    (bcat-sentence-test--create-n src 1007)
    (bcat-sentence-test--with-stubs (bcat-sentence-test--sa-answer)
      (bcat-sentence-test--fetch-n src 1007))
    (bcat-sentence-test--put-overview (tibetan-sentence--filepath 1007 folder src) "* Text")
    (let ((bcat-export-upload nil)
          (warning-minimum-level :emergency)
          (said '()))
      (let* ((pdf (cl-letf* ((orig (symbol-function 'message))
                             ((symbol-function 'message)
                              (lambda (fmt &rest args)
                                (when fmt (push (apply #'format fmt args) said))
                                (apply orig fmt args))))
                    (bcat-export-file (tibetan-sentence--filepath 1007 folder src))))
             (overview (concat (file-name-sans-extension pdf) "-condensed.pdf")))
        (should (and pdf (file-exists-p pdf)))
        (should (file-exists-p overview))
        (should-not (cl-some (lambda (m) (string-match-p "with errors\\|wasn't produced" m)) said))
        (should-not (directory-files folder nil "\\`pdfview"))
        (when (executable-find "pdftotext")
          (let ((page (lambda (file n)
                        (with-temp-buffer
                          (call-process "pdftotext" nil t nil "-f" (number-to-string n)
                                        "-l" (number-to-string n) file "-")
                          (buffer-string)))))
            (should (string-match-p "yanniyantraṇam" (funcall page pdf 1)))
            (should-not (string-match-p "Worum es geht\\|Fragen für die Diskussion" (funcall page pdf 1)))
            (should (string-match-p "Worum es geht" (funcall page overview 1)))
            (should (string-match-p "Fragen für die Diskussion" (funcall page overview 1)))
            (should-not (string-match-p "yanniyantraṇam" (funcall page overview 1)))))))))

(ert-deftest bcat-export-pdf-smoke ()
  "Real LuaLaTeX run (only where lualatex is installed): the reviewed
Tibetan sample becomes a PDF and the .tex is cleared away; kept on
request, the .tex has no title, no centred and no tabularx tables, and
carries the running head."
  (skip-unless (executable-find "lualatex"))
  (let* ((dir (make-temp-file "bcat-export-" t))
         (file (expand-file-name "sent-009-bden.org" dir)))
    (unwind-protect
        (progn
          (copy-file (expand-file-name "../Templates/analysis/samples/Tibetan.org"
                                       (file-name-directory (locate-library "bcat-export-test")))
                     file)
          ;; Carsten 30.10.: „das .tex können wir … wegräumen, wenn das
          ;; PDF erzeugt ist“ — kept only on request (for these checks).
          (let ((pdf (bcat-export-pdf file (bcat-export-head-lines "Tibetisch V" "bDen" 9 "SDA 9"))))
            (should (file-exists-p pdf))
            (should-not (file-exists-p (expand-file-name "sent-009-bden.tex" dir))))
          (let ((bcat-export-keep-tex t))
            (bcat-export-pdf file (bcat-export-head-lines "Tibetisch V" "bDen" 9 "SDA 9")))
          (let ((tex (with-temp-buffer
                       (insert-file-contents (expand-file-name "sent-009-bden.tex" dir))
                       (buffer-string))))
            (should-not (string-match-p "\\\\maketitle" tex))
            (should-not (string-match-p "\\\\begin{center}" tex))
            (should-not (string-match-p "\\\\begin{tabularx}" tex))
            (should (string-match-p "Satz 9 · SDA 9" tex))
            ;; 31.10. abends: the tables under * Text — words and gloss
            ;; black, the function row blue.
            (should (string-match-p (regexp-quote "\\bcatg{ADJ · predicate}") tex))
            (should-not (string-match-p (regexp-quote "\\bcatg{indescribable}") tex))
            (should (string-match-p (regexp-quote "\\bcatfontfamily\\bcattib{Noto Serif Tibetan}") tex))
            (should (string-match-p (regexp-quote "{\\bcattib\\large བརྗོད་དུ་མེད་པ་བལྟར་མེད་པ། །}") tex))))
      (let ((buf (get-file-buffer file))) (when buf (kill-buffer buf)))
      (delete-directory dir t))))

;; ----------------------------------------------------------------------------
;; The notice in every PDF (3.12.2026)
;; ----------------------------------------------------------------------------

(defun bcat-export-test--copy-text (export file &rest args)
  "The text the function EXPORT (applied to FILE and ARGS) hands to
LaTeX: the export copy after the functions of
`org-export-before-processing-functions' — the LaTeX run stubbed."
  (require 'ox-latex)
  (let ((text nil))
    (cl-letf (((symbol-function 'org-latex-export-to-pdf)
               (lambda (&rest _)
                 (let ((src (buffer-string))
                       (fns org-export-before-processing-functions)
                       (pdf (concat (file-name-sans-extension (buffer-file-name)) ".pdf")))
                   (with-temp-buffer
                     (insert src)
                     (delay-mode-hooks (org-mode))
                     (dolist (f fns) (when (functionp f) (funcall f 'latex)))
                     (setq text (buffer-string)))
                   pdf))))
      (apply export file args))
    text))

(ert-deftest bcat-export-disclaimer-lines ()
  "Carsten 3.12.2026 (he shares the handouts with his reading class):
every PDF the tool sets carries a notice — the long form in a frame on
page 1, the short one at the foot of every page, in the language of the
document's fixed words.  The lines are header lines of the export copy;
a language without a notice gets the English one, no notice at all
\(`bcat-export-disclaimer' nil) gives nothing; the texts are LaTeX-safe."
  (let ((en (bcat-export-disclaimer-lines "en"))
        (de (bcat-export-disclaimer-lines "de")))
    (should (string-match-p "For private study within the reading class only\\. Contains copyrighted translations and excerpts; do not copy, upload or redistribute\\." en))
    (should (string-match-p "Private study only · not for redistribution" en))
    (should (string-match-p "Nur zum privaten Studium innerhalb der Lektüreklasse\\. Enthält urheberrechtlich geschützte Übersetzungen und Auszüge; nicht vervielfältigen, hochladen oder weitergeben\\." de))
    (should (string-match-p "Nur zum privaten Studium · nicht zur Weitergabe" de))
    (should-not (string-match-p "Private study only" de))
    (dolist (l (split-string en "\n" t))
      (should (string-prefix-p "#+LATEX_HEADER: " l)))
    (should (string-suffix-p "\n" en))
    ;; the frame once (\bcatdisclaimer), the short form on every page
    (should (string-match-p (regexp-quote "\\newcommand{\\bcatdisclaimer}") en))
    (should (string-match-p (regexp-quote "\\AddToHook{shipout/background}") en))
    (should (equal en (bcat-export-disclaimer-lines "fr")))
    (should (equal en (bcat-export-disclaimer-lines nil))))
  (let ((bcat-export-disclaimer '(("en" "A & B 50%" "x_y"))))
    (should (string-match-p (regexp-quote "A \\& B 50\\%") (bcat-export-disclaimer-lines "en")))
    (should (string-match-p (regexp-quote "x\\_y") (bcat-export-disclaimer-lines "en"))))
  (let ((bcat-export-disclaimer nil))
    (should (equal "" (bcat-export-disclaimer-lines "en")))))

(ert-deftest bcat-export-disclaimer-in-the-export-copy ()
  "The notice goes into the export copy: its header lines, and the frame
\(#+LATEX: \\bcatdisclaimer) before the first line of the body — after
the keywords, a comment block and the blank lines at the top, above the
first paragraph or heading („gut sichtbar auf Seite 1“).  The language:
the one who sets the PDF says (`bcat-export-language'), else the
document's own #+LANGUAGE, else English."
  (cl-flet ((run (text)
              (with-temp-buffer
                (insert text)
                (bcat-export--disclaimer)
                (buffer-string))))
    (let ((out (run "#+TITLE: T\n#+OPTIONS: toc:nil\n#+begin_comment\nnote\n\n* not a heading\n#+end_comment\n\nIntro.\n\n* Reading\nText.\n")))
      (should (string-match-p "For private study within the reading class only" out))
      (should (string-match-p "#\\+end_comment\n\n#\\+LATEX: \\\\bcatdisclaimer\nIntro\\.\n" out))
      (should (= 1 (cl-count-if (lambda (l) (equal l "#+LATEX: \\bcatdisclaimer"))
                                (split-string out "\n")))))
    ;; a heading right after the keywords: above it
    (should (string-match-p "toc:nil\n#\\+LATEX: \\\\bcatdisclaimer\n\\* Reading\n"
                            (run "#+TITLE: T\n#+OPTIONS: toc:nil\n* Reading\nText.\n")))
    ;; a drawer of the file and a comment line are no body
    (should (string-match-p ":END:\n# generated\n#\\+LATEX: \\\\bcatdisclaimer\nText\\.\n"
                            (run ":PROPERTIES:\n:ID: x\n:END:\n# generated\nText.\n")))
    ;; nothing but keywords: at the end
    (should (string-suffix-p "#+TITLE: T\n#+LATEX: \\bcatdisclaimer\n" (run "#+TITLE: T\n")))
    ;; the language
    (let ((de (run "#+TITLE: T\n#+LANGUAGE: de\nText.\n")))
      (should (string-match-p "Nur zum privaten Studium innerhalb der Lektüreklasse" de))
      (should-not (string-match-p "For private study" de)))
    (let ((bcat-export-language "en"))
      (should (string-match-p "For private study" (run "#+TITLE: T\n#+LANGUAGE: de\nText.\n"))))
    (let ((bcat-export-language "de"))
      (should (string-match-p "Nur zum privaten Studium" (run "#+TITLE: T\nText.\n"))))
    ;; a language of the text, not of its words (#+LANGUAGE: sa): English
    (should (string-match-p "For private study" (run "#+TITLE: T\n#+LANGUAGE: sa\nText.\n")))
    ;; no notice: the copy as it is
    (let ((bcat-export-disclaimer nil))
      (should (equal "#+TITLE: T\nText.\n" (run "#+TITLE: T\nText.\n"))))))

(ert-deftest bcat-export-pdf-carries-the-disclaimer ()
  "Every PDF `bcat-export-pdf' sets — the view of a sentence file,
condensed, Überblick, a commentary document, a document of the readings
all go through it — carries the notice; the file itself stays as it is."
  (let* ((dir (make-temp-file "bcat-notice-" t))
         (file (expand-file-name "doc.org" dir))
         (text "#+TITLE: Einführung\n#+LANGUAGE: de\n#+OPTIONS: toc:nil num:nil\n\nVorweg.\n\n* Eins\nText.\n"))
    (unwind-protect
        (progn
          (let ((coding-system-for-write 'utf-8-unix))
            (with-temp-file file (insert text)))
          (let ((copy (bcat-export-test--copy-text #'bcat-export-pdf file
                                                   (bcat-export-head-lines "K" "W" nil nil))))
            (should (string-match-p "Nur zum privaten Studium innerhalb der Lektüreklasse" copy))
            (should (string-match-p "Nur zum privaten Studium · nicht zur Weitergabe" copy))
            (should (string-match-p "^#\\+LATEX: \\\\bcatdisclaimer\nVorweg\\.$" copy)))
          (should (equal text (with-temp-buffer (insert-file-contents file) (buffer-string)))))
      (let ((buf (get-file-buffer file))) (when buf (kill-buffer buf)))
      (delete-directory dir t))))

(ert-deftest bcat-export-old-handout-carries-the-disclaimer ()
  "The old handout and the discussion paper (`tibetan-handout-export-pdf',
their own preamble, #+LANGUAGE: de) carry the notice too — „jedes
Layout und jede Art“."
  (require 'tibetan-handout)
  (let* ((dir (make-temp-file "bcat-notice-" t))
         (file (expand-file-name "handout.org" dir)))
    (unwind-protect
        (progn
          (let ((coding-system-for-write 'utf-8-unix))
            (with-temp-file file
              (insert "# generated\n#+TITLE: W — 1\n#+LANGUAGE: de\n#+OPTIONS: toc:nil num:nil title:nil\n\n* Text\nText.\n")))
          (let ((copy (bcat-export-test--copy-text #'tibetan-handout-export-pdf file)))
            (should (string-match-p "Nur zum privaten Studium innerhalb der Lektüreklasse" copy))
            (should (string-match-p "^#\\+LATEX: \\\\bcatdisclaimer\n\\* Text$" copy))))
      (let ((buf (get-file-buffer file))) (when buf (kill-buffer buf)))
      (delete-directory dir t))))

(ert-deftest bcat-export-disclaimer-language-of-a-sentence-file ()
  "The PDFs of a sentence file (its view, condensed, Überblick) take the
language of the notice from the target language of the source — the
language of the class."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (let ((file (tibetan-sentence--filepath 9 folder src))
          (bcat-export-upload nil)
          (seen '()))
      (cl-letf (((symbol-function 'bcat-export-pdf)
                 (lambda (&rest _) (push bcat-export-language seen) "/nonexistent/bcat-test.pdf")))
        (bcat-export-file file)
        (should seen)
        (should (equal '("en") (delete-dups seen)))
        (with-temp-file src
          (insert (replace-regexp-in-string "#\\+TIBETAN_TARGET_LANG: en\n" "#+TIBETAN_TARGET_LANG: de\n"
                                            bcat-sentence-test--source t t)))
        (setq seen '())
        (bcat-export-file file)
        (should (equal '("de") (delete-dups seen)))))))

(ert-deftest bcat-export-disclaimer-smoke ()
  "A real LuaLaTeX run (only where lualatex and pdftotext are installed):
the long notice stands on page 1 — with the title, which stays on that
page — and not again; the short one at the foot of every page."
  (skip-unless (and (executable-find "lualatex") (executable-find "pdftotext")))
  (let* ((dir (make-temp-file "bcat-notice-" t))
         (file (expand-file-name "notice.org" dir))
         (bcat-export-upload nil)
         (warning-minimum-level :emergency)
         (page (lambda (pdf n)
                 (with-temp-buffer
                   (call-process "pdftotext" nil t nil "-f" (number-to-string n) "-l" (number-to-string n) pdf "-")
                   (replace-regexp-in-string "[ \t\n\f]+" " " (buffer-string))))))
    (unwind-protect
        (dolist (head (list "#+TITLE: Ein Titel\n#+OPTIONS: toc:nil num:nil author:nil date:nil\n"
                            "#+TITLE: Ein Titel\n#+OPTIONS: toc:nil num:nil title:nil\n"
                            "#+TITLE: Ein Titel\n#+OPTIONS: toc:t num:nil author:nil date:nil\n"))
          (let ((coding-system-for-write 'utf-8-unix))
            (with-temp-file file
              (insert head "\n* Reading\nErste Seite.\n\n#+LATEX: \\clearpage\n* Analysis\nZweite Seite.\n\n"
                      "#+LATEX: \\clearpage\n* Notes\nDritte Seite.\n")))
          (let ((pdf (bcat-export-pdf file (bcat-export-head-lines "K" "W" 1 nil))))
            (should (and pdf (file-exists-p pdf)))
            (let ((p1 (funcall page pdf 1)) (p2 (funcall page pdf 2)) (p3 (funcall page pdf 3)))
              (should (string-match-p "For private study within the reading class only" p1))
              (should (string-match-p "Erste Seite" p1))
              (unless (string-match-p "title:nil" head)
                (should (string-match-p "Ein Titel" p1)))
              (dolist (p (list p1 p2 p3))
                (should (string-match-p "Private study only · not for redistribution" p)))
              (dolist (p (list p2 p3))
                (should-not (string-match-p "For private study within the reading class" p)))
              (should (string-match-p "Zweite Seite" p2))
              (should (string-match-p "Dritte Seite" p3)))
            (delete-file pdf)))
      (let ((buf (get-file-buffer file))) (when buf (kill-buffer buf)))
      (delete-directory dir t))))

;; ----------------------------------------------------------------------------
;; Uchen as running text (3.12.)
;; ----------------------------------------------------------------------------

(ert-deftest bcat-export-uchen-block ()
  "3.12. (the handout sets a commentary as a whole): Uchen as running
text stands in a block bcatuchen — the Tibetan font, larger, ragged
right (TeX breaks a Tibetan line after a tsheg and cannot stretch it).
In its LaTeX a shad stays with its syllable and with the shad of its
pair — no line begins with a shad: „ང་། །“ is one box —, and a sign the
Tibetan font does not have (an editor's dash) is set in the main font,
as in a verse line."
  (let ((head (bcat-export--font-lines)))
    (should (string-match-p (regexp-quote "\\newenvironment{bcatuchen}{\\par\\raggedright\\bcattib\\large") head)))
  (let ((info '(:back-end latex)))
    (cl-letf (((symbol-function 'org-export-derived-backend-p) (lambda (backend &rest _) (eq backend 'latex))))
      (should (equal (concat "\\begin{bcatuchen}\n"
                             "\\bcatfolio{D137b1} དེའི་ཕྱིར\\mbox{།} \\textbf{བཟོ་དང་སྐྱེ\\mbox{། །}} "
                             "སྟོང\\mbox{་།} ཁ {\\normalfont —}\\mbox{།}\n"
                             "\\end{bcatuchen}\n")
                     (bcat-export--script-block-filter
                      (concat "\\begin{bcatuchen}\n"
                              "\\bcatfolio{D137b1} དེའི་ཕྱིར། \\textbf{བཟོ་དང་སྐྱེ། །} སྟོང་། ཁ —།\n"
                              "\\end{bcatuchen}\n")
                      'latex info)))
      ;; another block, another backend: as they are
      (should (equal "\\begin{center}\nཀ།\n\\end{center}\n"
                     (bcat-export--script-block-filter "\\begin{center}\nཀ།\n\\end{center}\n" 'latex info)))
      (should (equal "<div class=\"bcatuchen\">ཀ།</div>"
                     (bcat-export--script-block-filter "<div class=\"bcatuchen\">ཀ།</div>" 'html info))))))

(ert-deftest bcat-export-uchen-block-smoke ()
  "A real LuaLaTeX run (only where lualatex and pdftotext are installed):
a block bcatuchen of a document is set — its Uchen and the mark of a
folio in it reach the PDF."
  (skip-unless (and (executable-find "lualatex") (executable-find "pdftotext")))
  (let* ((dir (make-temp-file "bcat-uchen-" t))
         (file (expand-file-name "uchen.org" dir))
         (bcat-export-upload nil)
         (warning-minimum-level :emergency))
    (unwind-protect
        (progn
          (let ((coding-system-for-write 'utf-8-unix))
            (with-temp-file file
              (insert "#+TITLE: Uchen\n#+OPTIONS: toc:nil num:nil title:nil\n"
                      "#+LATEX_HEADER: \\newcommand{\\bcatfolio}[1]{{\\normalfont\\scriptsize[#1]}\\nobreak}\n\n"
                      "* Text\n#+begin_bcatuchen\n"
                      "@@latex:\\bcatfolio{D137b1}@@ དཔེ་བསྟན་པའི་ཕྱིར། *ཇི་ལྟར་ཆུ་ཡི་སྣོད་ཆག་ན། །* ཞེས་བྱ་བ་སྨོས་ཏེ།\n"
                      "#+end_bcatuchen\n")))
          (let ((pdf (bcat-export-pdf file (bcat-export-head-lines "K" "W" 1 nil))))
            (should (and pdf (file-exists-p pdf)))
            (should-not bcat-export--missing)
            (let ((text (with-temp-buffer (call-process "pdftotext" nil t nil pdf "-") (buffer-string))))
              (should (string-match-p (regexp-quote "[D137b1]") text))
              ;; pdftotext returns the vowel signs out of order — the
              ;; letters are there, and none was missing in the font
              (should (string-match-p "[\u0F40-\u0F6C]" text)))))
      (let ((buf (get-file-buffer file))) (when buf (kill-buffer buf)))
      (delete-directory dir t))))

;; ----------------------------------------------------------------------------
;; Devanāgarī as running text; particles in italics (3.12., Runde 5)
;; ----------------------------------------------------------------------------

(ert-deftest bcat-export-nagari-block ()
  "Carsten 3.12. (Runde 5: „Verse in Zeilen, Prosa am Stück“ — the
bhāṣya of MSA IX.64 as running text): Devanāgarī as running text stands
in a block bcatnagari — the Devanāgarī font, larger, ragged right (a
long compound cannot be broken, the spaces would be torn open).  In its
LaTeX a daṇḍa stays with the word it closes — no line begins with one
—, and a sign the font does not have is set in the main font."
  (let ((head (bcat-export--font-lines)))
    (should (string-match-p (regexp-quote "\\newenvironment{bcatnagari}{\\par\\raggedright\\bcatdeva\\large") head))
    ;; after the font it uses
    (should (< (string-match (regexp-quote "\\bcatfontfamily\\bcatdeva") head)
               (string-match (regexp-quote "\\newenvironment{bcatnagari}") head))))
  (let ((info '(:back-end latex)))
    (cl-letf (((symbol-function 'org-export-derived-backend-p) (lambda (backend &rest _) (eq backend 'latex))))
      (should (equal (concat "\\begin{bcatnagari}\n"
                             "अथ पञ्चमः श्लोकः~। अनेन साधयति~॥ क {\\normalfont —} ख~।\n"
                             "\\end{bcatnagari}\n")
                     (bcat-export--script-block-filter
                      (concat "\\begin{bcatnagari}\n"
                              "अथ पञ्चमः श्लोकः । अनेन साधयति ॥ क — ख ।\n"
                              "\\end{bcatnagari}\n")
                      'latex info)))
      (should (equal "<div class=\"bcatnagari\">क ।</div>"
                     (bcat-export--script-block-filter "<div class=\"bcatnagari\">क ।</div>" 'html info))))))

(defun bcat-export-test--latex-body (file)
  "The LaTeX body `bcat-export-pdf' makes of FILE — under its filters;
the LaTeX run itself stubbed."
  (require 'ox-latex)
  (let ((tex nil))
    (cl-letf (((symbol-function 'org-latex-export-to-pdf)
               (lambda (&rest _)
                 (setq tex (org-export-as 'latex nil nil t))
                 (concat (file-name-sans-extension (buffer-file-name)) ".pdf"))))
      (bcat-export-pdf file))
    tex))

(ert-deftest bcat-export-verbatim-italic ()
  "3.12. (MSA IX.64 p. 15, Structure of a Sthiramati sentence): the
analysis marks case particles =la= and converbs ~she na~ — in the file
they have their colours, in the PDF org set them in typewriter type
beside the italic Wylie words.  A document that says
#+CAT_VERBATIM: italic (the handout) has them in italics; what org
protected in them (an underscore) stays protected.  Any other document
as before."
  (let ((info '(:back-end latex)))
    (cl-letf (((symbol-function 'org-export-derived-backend-p) (lambda (backend &rest _) (eq backend 'latex))))
      (should (equal "\\textit{la} " (bcat-export--verbatim-italic-filter "\\texttt{la} " 'latex info)))
      (should (equal "\\textit{nyid\\char\"5F{}la}"
                     (bcat-export--verbatim-italic-filter "\\texttt{nyid\\char\"5F{}la}" 'latex info)))
      (should (equal "\\verb~la~" (bcat-export--verbatim-italic-filter "\\verb~la~" 'latex info)))
      (should (equal "<code>la</code>" (bcat-export--verbatim-italic-filter "<code>la</code>" 'html info)))))
  (let* ((dir (make-temp-file "bcat-verbatim-" t))
         (file (expand-file-name "verbatim.org" dir))
         (body "* Structure\nThe particle =la= marks the place, ~she na~ the question; /zhes/ closes it.\n")
         (bcat-export-upload nil)
         (coding-system-for-write 'utf-8-unix)
         (close (lambda () (let ((buf (get-file-buffer file))) (when buf (kill-buffer buf))))))
    (unwind-protect
        (progn
          (with-temp-file file
            (insert "#+TITLE: V\n#+OPTIONS: toc:nil num:nil\n#+CAT_VERBATIM: italic\n\n" body))
          (let ((tex (bcat-export-test--latex-body file)))
            (should (string-match-p (regexp-quote "\\textit{la}") tex))
            (should (string-match-p (regexp-quote "\\textit{she na}") tex))
            (should (string-match-p (regexp-quote "\\emph{zhes}") tex))
            (should-not (string-match-p (regexp-quote "\\texttt{") tex)))
          (funcall close)
          ;; without the line: as org sets them
          (with-temp-file file (insert "#+TITLE: V\n#+OPTIONS: toc:nil num:nil\n\n" body))
          (let ((tex (bcat-export-test--latex-body file)))
            (should (string-match-p (regexp-quote "\\texttt{la}") tex))
            (should (string-match-p (regexp-quote "\\texttt{she na}") tex))
            (should-not (string-match-p (regexp-quote "\\textit{") tex))))
      (funcall close)
      (delete-directory dir t))))

(ert-deftest bcat-export-nagari-block-smoke ()
  "A real LuaLaTeX run (only where lualatex and pdftotext are installed):
a block bcatnagari and particles in italics are set — the Devanāgarī
reaches the PDF, no character is missing."
  (skip-unless (and (executable-find "lualatex") (executable-find "pdftotext")))
  (let* ((dir (make-temp-file "bcat-nagari-" t))
         (file (expand-file-name "nagari.org" dir))
         (bcat-export-upload nil)
         (warning-minimum-level :emergency))
    (unwind-protect
        (progn
          (let ((coding-system-for-write 'utf-8-unix))
            (with-temp-file file
              (insert "#+TITLE: Nagari\n#+OPTIONS: toc:nil num:nil title:nil\n#+CAT_VERBATIM: italic\n\n"
                      "* Text\n#+begin_bcatnagari\n"
                      "अथ पञ्चमः श्लोकः । अनेन पञ्चमेन सर्वगतत्वे ऽप्यभाजनभूतेषु सत्त्वेषु अबुद्धबिम्बदर्शनं दृष्टान्तेन साधयति ।\n"
                      "#+end_bcatnagari\n\n"
                      "atha pañcamaḥ ślokaḥ / the particle =la=, the converb ~she na~.\n")))
          (let ((pdf (bcat-export-pdf file (bcat-export-head-lines "K" "W" 1 nil))))
            (should (and pdf (file-exists-p pdf)))
            (should-not bcat-export--missing)
            (let ((text (with-temp-buffer (call-process "pdftotext" nil t nil pdf "-") (buffer-string))))
              (should (string-match-p "[\u0904-\u0939]" text))
              (should (string-match-p "she na" text)))))
      (let ((buf (get-file-buffer file))) (when buf (kill-buffer buf)))
      (delete-directory dir t))))

;; ----------------------------------------------------------------------------
;; The script fonts have a bold (3.12.)
;; ----------------------------------------------------------------------------

(ert-deftest bcat-export-script-fonts-have-a-bold ()
  "Bug (3.12., MSA IX.64, Sthiramati 798): the words of a commentary that
take up the verse are bold in the file (*…*) — in the PDF they stood
like their neighbours.  „Noto Serif Tibetan“ and „Noto Sans Devanagari“
are variable fonts: fontspec found no bold face (log: „Font shape
`TU/NotoSerifTibetan(0)/b/n' undefined“) and set the regular one.  The
script fonts are defined through \\bcatfontfamily: a font without a bold
of its own takes it from its weight axis; a font with a bold file keeps
that."
  (let ((head (bcat-export--font-lines)))
    (should (string-match-p (regexp-quote "\\newcommand{\\bcatfontfamily}[3]{\\newfontfamily#1{#2}[#3]") head))
    (should (string-match-p (regexp-quote "\\renewfontfamily#1{#2}[#3,BoldFont={*},BoldFeatures={Weight=700}]") head))
    (should (string-match-p (regexp-quote "\\bcatfontfamily\\bcattib{Noto Serif Tibetan}{Script=Tibetan,Renderer=HarfBuzz}")
                            head))
    (should (string-match-p (regexp-quote "\\bcatfontfamily\\bcatdeva{Noto Sans Devanagari}{Script=Devanagari,Renderer=HarfBuzz}")
                            head))
    ;; the helper stands before its first use
    (should (< (string-match (regexp-quote "\\newcommand{\\bcatfontfamily}") head)
               (string-match (regexp-quote "\\bcatfontfamily\\bcattib") head)))))

(defvar org-latex-remove-logfiles)

(ert-deftest bcat-export-bold-script-smoke ()
  "A real LuaLaTeX run (only where lualatex is installed): a bold Uchen
line and a bold Devanāgarī line are set from a bold face — the log names
no bold shape of a script font as undefined."
  (skip-unless (executable-find "lualatex"))
  (let* ((dir (make-temp-file "bcat-bold-" t))
         (file (expand-file-name "bold.org" dir))
         (bcat-export-upload nil)
         (org-latex-remove-logfiles nil)
         (warning-minimum-level :emergency))
    (unwind-protect
        (progn
          (let ((coding-system-for-write 'utf-8-unix))
            (with-temp-file file
              (insert "#+TITLE: Fett\n#+OPTIONS: toc:nil num:nil title:nil\n\n* Text\n#+begin_verse\n"
                      "དཔེ་བསྟན་པའི་ཕྱིར།\ndpe bstan pa'i phyir/\n"
                      "*ཇི་ལྟར་ཆུ་ཡི་སྣོད་ཆག་ན། །*\nji ltar chu yi snod chag na/ /\n"
                      "*यथोदभाजने भिन्ने*\nyathodabhājane bhinne\n#+end_verse\n")))
          (let* ((pdf (bcat-export-pdf file (bcat-export-head-lines "K" "W" 1 nil)))
                 (log (concat (file-name-sans-extension pdf) ".log")))
            (should (and pdf (file-exists-p pdf)))
            (should (file-readable-p log))
            (let ((text (with-temp-buffer (insert-file-contents log) (buffer-string))))
              (should-not (string-match-p "Font shape `TU/Noto[^']*/b/n' undefined" text)))))
      (let ((buf (get-file-buffer file))) (when buf (kill-buffer buf)))
      (delete-directory dir t))))

(defun bcat-export-test--emphasis-latex (text)
  "TEXT as LaTeX with the two steps every export of the tool takes for
emphasis at brackets (`bcat-export--emphasis-at-brackets' before,
`bcat-export--emphasis-joiners-out' after)."
  (require 'ox-latex)
  (let ((org-export-before-processing-functions (list #'bcat-export--emphasis-at-brackets))
        (org-export-filter-final-output-functions (list #'bcat-export--emphasis-joiners-out)))
    (org-export-string-as text 'latex t)))

(ert-deftest bcat-export-italics-before-a-closing-bracket ()
  "6.12.2026, review of MSA IX.64/65 („thabs chen po/] · /thabs chen po“
in italics, the slashes printed): org takes „/“ before „]“ as no end of
emphasis, and the next „/“ of the line closed what the first had opened.
A *Structure:* line as the answers write it (sent-200-mdo, 4 such lines
in the files of IX.64/65) comes out with each word in italics, the
brackets upright, and nothing of the step in the LaTeX."
  (let ((out (bcat-export-test--emphasis-latex
              "/phung po thams cad/ [object of /bsdus par/] · /bsdus par/ [V pf.]\n")))
    (should (string-match-p (regexp-quote "object of \\emph{bsdus par}] · \\emph{bsdus par} ") out))
    (should (string-match-p (regexp-quote "\\emph{phung po thams cad} ") out))
    (should-not (string-match-p "/" out))
    (should-not (string-match-p (string #x200b) out))))

(ert-deftest bcat-export-emphasis-inside-brackets-and-quotation-marks ()
  "The same on both sides and for the other markers: emphasis right
inside brackets or typographic quotation marks — „/sku gsum/“ as the
German texts write it — is emphasis."
  (let ((out (bcat-export-test--emphasis-latex
              "[/thabs chen po/] and „/sku gsum/“ and “*bold*” and ⟦/x/⟧\n")))
    ;; ox-latex writes „[“ as „{[}“
    (should (string-match-p "\\(?:{\\[}\\|\\[\\)\\\\emph{thabs chen po}\\]" out))
    (should (string-match-p (regexp-quote "„\\emph{sku gsum}“") out))
    (should (string-match-p (regexp-quote "“\\textbf{bold}”") out))
    (should (string-match-p (regexp-quote "\\emph{x}") out))
    (should-not (string-match-p (string #x200b) out))))

(ert-deftest bcat-export-emphasis-step-leaves-the-rest ()
  "What is no emphasis stays as it is in the export copy: the path of a
link that ends in a slash or begins with one, a fraction, a shad before
a bracket — the step asks org itself whether emphasis begins or ends at
the marker.  And the step sets what the first test needs."
  (dolist (text '("See [[file:/tmp/a/][the folder]] and [[/tmp/b.org][b]].\n"
                  "Two thirds [2/3] of it, [a/b] and (kyi/gyi].\n"
                  "The line [sku gsum du yang shes par bya/] ends in a shad.\n"
                  "| a/] | [/b |\n"))
    (with-temp-buffer
      (insert text)
      (delay-mode-hooks (org-mode))
      (bcat-export--emphasis-at-brackets 'latex)
      (should (equal text (buffer-string)))))
  (with-temp-buffer
    (insert "[object of /bsdus par/] · /bsdus par/\n")
    (delay-mode-hooks (org-mode))
    (bcat-export--emphasis-at-brackets 'latex)
    (should (equal (concat "[object of /bsdus par/" (string #x200b) "] · /bsdus par/\n")
                   (buffer-string)))))

(ert-deftest bcat-export-every-pdf-sets-emphasis-at-brackets ()
  "Both ways to a PDF take the step (`bcat-export-pdf' — sentence files,
condensed, Überblick, commentary documents, readings — and
`tibetan-handout-export-pdf'); the file itself stays as it is."
  (require 'tibetan-handout)
  (let* ((dir (make-temp-file "bcat-emph-" t))
         (file (expand-file-name "doc.org" dir))
         (text "#+TITLE: T\n#+OPTIONS: toc:nil num:nil\n\n* Text\n/a/ [role of /b/] · /c/\n"))
    (unwind-protect
        (progn
          (let ((coding-system-for-write 'utf-8-unix))
            (with-temp-file file (insert text)))
          (dolist (copy (list (bcat-export-test--copy-text #'bcat-export-pdf file "")
                              (bcat-export-test--copy-text #'tibetan-handout-export-pdf file)))
            (should (string-match-p (concat "role of /b/" (string #x200b) "\\]") copy)))
          (should (equal text (with-temp-buffer (insert-file-contents file) (buffer-string)))))
      (let ((buf (get-file-buffer file))) (when buf (kill-buffer buf)))
      (delete-directory dir t))))

(provide 'bcat-export-test)
;;; bcat-export-test.el ends here
