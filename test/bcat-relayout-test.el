;;; bcat-relayout-test.el --- Tests for setting a sentence file anew without a fetch  -*- lexical-binding: t; -*-

;;; Commentary:
;; Carsten 31.10.2026 abends, TĀ 1006: the sentence files got a new order
;; (984d377); for the files analysed already „Ohne Abruf umbauen“.  The
;; spec: an old file read back and rendered with the new template IS the
;; new sample — the reviewed old samples (test/fixtures/old-layout-*.org,
;; the samples of 78a26ed) against the reviewed new ones; and a file in
;; the new order comes out unchanged.

;;; Code:

(require 'ert)
(require 'cl-lib)

(let ((root (expand-file-name ".." (file-name-directory
                                    (or load-file-name buffer-file-name)))))
  (dolist (d '("persist" "analysis" "core" "test" "test/fixtures"))
    (add-to-list 'load-path (expand-file-name d root))))

(require 'bcat-analysis-test)
(require 'bcat-sentence-test)
(require 'bcat-relayout)

(defun bcat-relayout-test--file (name)
  "The text of FILE NAME under the package root."
  (with-temp-buffer
    (insert-file-contents (expand-file-name name bcat-analysis-test--root))
    (buffer-string)))

(defun bcat-relayout-test--render (template base text &optional other)
  "TEXT read back into BASE and rendered with the tool's TEMPLATE —
OTHER the text of the partner file of a bilingual pair."
  (let ((bcat-template-directory (expand-file-name "Templates/analysis" bcat-analysis-test--root)))
    (bcat-template-render-named template (bcat-relayout-context base text template other))))

(defun bcat-relayout-test--partner-base ()
  "The rump of the pair's Tibetan file of AS 3, with the Sanskrit
segments the rump has (Devanāgarī, the line as transmitted)."
  (append '((sanskrit-p . t))
          `((sanskrit . ,(alist-get 'segments (bcat-analysis-test--base-003))))
          (bcat-analysis-test--base-tib-003)))

(ert-deftest bcat-relayout-old-sanskrit ()
  "TĀ 1007 in the old order → the new sample: tables under * Text with
⟦N⟧, the concepts under * Sentence, the rest per segment."
  (should (equal (bcat-relayout-test--file "Templates/analysis/samples/Sanskrit.org")
                 (bcat-relayout-test--render
                  "sanskrit" (bcat-analysis-test--base-1007)
                  (bcat-relayout-test--file "test/fixtures/old-layout-Sanskrit.org")))))

(ert-deftest bcat-relayout-old-tibetan ()
  "bDen 9 in the old order → the new sample."
  (should (equal (bcat-relayout-test--file "Templates/analysis/samples/Tibetan.org")
                 (bcat-relayout-test--render
                  "tibetan" (bcat-analysis-test--base)
                  (bcat-relayout-test--file "test/fixtures/old-layout-Tibetan.org")))))

(ert-deftest bcat-relayout-old-bilingual ()
  "AS 3 (Sanskrit with the Tibetan) in the old order → the new sample:
per segment the Sanskrit tables and translation, the Tibetan tables
(Uchen added) and translation — read from the partner file —, the
differences; the assignment from the segment headings (1.11.)."
  (should (equal (bcat-relayout-test--file "Templates/analysis/samples/Bilingual.org")
                 (bcat-relayout-test--render
                  "bilingual" (bcat-analysis-test--base-003)
                  (bcat-relayout-test--file "test/fixtures/old-layout-Bilingual.org")
                  (bcat-relayout-test--file "test/fixtures/old-layout-Bilingual-Tibetan.org")))))

(ert-deftest bcat-relayout-old-partner ()
  "The Tibetan file of the pair in the old order → the new sample:
mirrored, the Sanskrit segment (tables, translation, differences — from
the Sanskrit file) after the last Tibetan segment of its group."
  (should (equal (bcat-relayout-test--file "Templates/analysis/samples/Bilingual-Tibetan.org")
                 (bcat-relayout-test--render
                  "bilingual-tibetan" (bcat-relayout-test--partner-base)
                  (bcat-relayout-test--file "test/fixtures/old-layout-Bilingual-Tibetan.org")
                  (bcat-relayout-test--file "test/fixtures/old-layout-Bilingual.org")))))

(ert-deftest bcat-relayout-layout-of-1118-to-three-parts ()
  "18.11. (Carsten: Content, Philologie, „Worum es geht“ — „drei
Oberabschnitte passen“): C-c u L sets a file as it stood until then —
* Recitation / * Text with the segments / * Tibetan or * Sanskrit /
* Sentence / * Segments, the reviewed samples of that day
\(test/fixtures/layout-1118-*.org) — in three parts: it IS the new
sample, for each template; the Tibetan original gets its Wylie.  And
the other way round nothing is lost: every line of the old file that is
no heading stands in the new one."
  (dolist (case `(("sanskrit" "Sanskrit" ,(bcat-analysis-test--base-1007) nil)
                  ("tibetan" "Tibetan" ,(bcat-analysis-test--base) nil)
                  ("bilingual" "Bilingual" ,(bcat-analysis-test--base-003) "Bilingual-Tibetan")
                  ("bilingual-tibetan" "Bilingual-Tibetan" ,(bcat-relayout-test--partner-base) "Bilingual")))
    (ert-info ((format "Vorlage %s" (car case)))
      (let* ((old (bcat-relayout-test--file (format "test/fixtures/layout-1118-%s.org" (nth 1 case))))
             (other (and (nth 3 case)
                         (bcat-relayout-test--file (format "test/fixtures/layout-1118-%s.org" (nth 3 case)))))
             (sample (bcat-relayout-test--file (format "Templates/analysis/samples/%s.org" (nth 1 case))))
             (new (bcat-relayout-test--render (nth 0 case) (nth 2 case) old other))
             (lines (split-string new "\n")))
        (should (equal sample new))
        (should (string-match-p "^\\* \\(?:Sentence\\|Segments\\)$" old))
        (should-not (string-match-p "^\\* \\(?:Recitation\\|Sentence\\|Segments\\|Tibetan\\|Sanskrit\\|Commentary\\)$" new))
        (dolist (line (split-string old "\n"))
          (unless (string-match-p "\\`\\*+ " line)
            (should (member line lines))))
        ;; the partner in the new form already: the same
        (when other
          (should (equal sample
                         (bcat-relayout-test--render
                          (nth 0 case) (nth 2 case) old
                          (bcat-relayout-test--file
                           (format "Templates/analysis/samples/%s.org" (nth 3 case)))))))))))

(ert-deftest bcat-relayout-comparison-on-the-point ()
  "18.11. (Carsten: the comparison „auf dem Punkt“, the points marked at
the segments; prototype on TĀ 1012: „passt“): C-c u L sets a file whose
Translations compared still has the rated form of 2.11.–18.11. (overview
table, For the class, every passage) anew from the answer kept at the
fetch — the translations as the file shows them (a reference added by
hand stays), then the points, the machine translation last; the
segments get their „Discuss:“ lines.  Only when nobody changed the
rated part: a part edited by hand stays as it is, and without the new
part no segment gets a line (its link would lead nowhere).  A file in
the new form comes back as it is — a line reworded by hand included."
  (let* ((parsed bcat-analysis-test--discussion-answer)
         (refs bcat-analysis-test--discussion-refs)
         (record (list :parsed parsed :refs refs))
         (rated (bcat-analysis-comparison-units-rated parsed refs "en"))
         (old (concat "*Translation:* Own translation.\n\n"
                      "*Dyczkowski 2023:* The Absolute is what is *most excellent*.\n\n"
                      "*DharmaMitra:* It is supreme.\n\nSuch is the meaning.\n\n"
                      "*Ruegg 1981:* Added by hand.\n\n"
                      rated))
         (discuss (cdr (car (bcat-analysis-discuss-lines parsed refs bcat-analysis-test--discussion-base))))
         (context (lambda (comparison)
                    `((comparison . ,comparison) (target-lang . "en")
                      (segments ((num . 1) (samhita . "anuttaraṃ katipayakālamṛtāntaravailakṣaṇyāt"))
                                ((discuss . ,discuss) (num . 2) (samhita . "amākhyakalāsvarūpam iti /"))))))
         (new (bcat-relayout--pointed (funcall context old) record))
         (text (alist-get 'comparison new)))
    (should (string-match-p "^\\*\\*\\* Overview\nSigla: " old))
    (should (string-prefix-p (concat "*Translation:* Own translation.\n\n"
                                     "*Dyczkowski 2023:* The Absolute is what is *most excellent*.\n\n"
                                     "*Ruegg 1981:* Added by hand.\n\n"
                                     "*** Discussion points\n**** <<point-1>>1. /amākhyakalāsvarūpam/ (⟦2⟧)\n")
                             text))
    (should (string-suffix-p (concat "\n\n*** DharmaMitra (machine translation, for completeness)\n"
                                     "*DharmaMitra:* It is supreme.\n\nSuch is the meaning.")
                             text))
    (should-not (string-match-p "Overview\\|cellcolor\\|For the class" text))
    (should (equal discuss (alist-get 'discuss (nth 1 (alist-get 'segments new)))))
    ;; written by an older version of the renderer — „(above)“ in the
    ;; sigla, „because because“, other column widths, sigla of references
    ;; since removed: no hand in it, set anew all the same
    (let* ((older (replace-regexp-in-string
                   "^Sigla: C = Translation" "Sigla: C = Translation (above)"
                   (replace-regexp-in-string
                    "— \\*doubtful\\*, because " "— *doubtful*, because because "
                    (replace-regexp-in-string
                     "-+|$" "-----|"
                     (replace-regexp-in-string
                      "D = Dyczkowski 2023" "D = Dyczkowski 2023, E = Entscheidungen" old t t)))
                   t t))
           (set (bcat-relayout--pointed (funcall context older) record)))
      (should-not (equal older old))
      (should (string-match-p "because because" older))
      (should (equal text (alist-get 'comparison set))))
    ;; the rated part changed by hand: it stays, and no line at a segment
    (let* ((edited (replace-regexp-in-string "All agree\\." "All agree, I think." old t t))
           (kept (bcat-relayout--pointed (funcall context edited) record)))
      (should-not (equal edited old))
      ;; (only the machine translation goes last, as at every C-c u L)
      (should (equal (bcat-relayout--machine-last edited "en") (alist-get 'comparison kept)))
      (should (string-match-p "^\\*\\*\\* Overview\nSigla: " (alist-get 'comparison kept)))
      (should (string-match-p "All agree, I think\\." (alist-get 'comparison kept)))
      (should (string-suffix-p (concat "\n\n*** DharmaMitra (machine translation, for completeness)\n"
                                       "*DharmaMitra:* It is supreme.\n\nSuch is the meaning.")
                               (alist-get 'comparison kept)))
      (should-not (cl-some (lambda (s) (alist-get 'discuss s)) (alist-get 'segments kept))))
    ;; no answer kept: the same
    (let ((kept (bcat-relayout--pointed (funcall context old) nil)))
      (should (equal (bcat-relayout--machine-last old "en") (alist-get 'comparison kept)))
      (should (string-match-p "^\\*\\*\\* Overview\nSigla: " (alist-get 'comparison kept)))
      (should-not (cl-some (lambda (s) (alist-get 'discuss s)) (alist-get 'segments kept))))
    ;; a comparison of before 2.11. — a paragraph after the translations:
    ;; it stays there, only the machine's labelled paragraph goes last
    (should (equal (concat "*Translation:* T\n\n*Lindtner 1981:* L. [fn:l]\n\nBoth agree.\n\n[fn:l] A note.\n\n"
                           "*** DharmaMitra (machine translation, for completeness)\n*DharmaMitra:* M.")
                   (bcat-relayout--machine-last
                    "*Translation:* T\n\n*Lindtner 1981:* L. [fn:l]\n\n*DharmaMitra:* M.\n\nBoth agree.\n\n[fn:l] A note."
                    "en")))
    (should (equal "*Translation:* T\n\n*Lindtner 1981:* L." 
                   (bcat-relayout--machine-last "*Translation:* T\n\n*Lindtner 1981:* L." "en")))
    ;; the new form: as it is
    (let ((again (bcat-relayout--pointed (funcall context text) record)))
      (should (equal text (alist-get 'comparison again)))
      (should (equal discuss (alist-get 'discuss (nth 1 (alist-get 'segments again))))))))

(ert-deftest bcat-relayout-reads-discuss-lines ()
  "18.11.: the „Discuss:“ line of a segment is read back with it — what
the file shows wins over the answer (a hand's wording stays); a segment
without one has none."
  (let* ((old (concat "* Text\n#+begin_verse\nཀ།\nka/\nཁ།\nkha/\n#+end_verse\n\n*Translation:* T\n\n"
                      "* Philology\n⟦38⟧\n| ཀ |\n| ka |\n| a |\n| N |\n\n→ one\n\n"
                      "*Discuss:* /ka/ — my own wording (→ [[point-1][point 1]])\n\n"
                      "⟦39⟧\n| ཁ |\n| kha |\n| b |\n| N |\n\n→ two\n\n"
                      "** Concepts\n** Translations compared\n*Translation:* T\n\n"
                      "** Segment 38\n⟦38⟧ *Translation:* one\n\n** Segment 39\n⟦39⟧ *Translation:* two\n\n"
                      "* Working Translation\n\n* My Notes\n\n* Footnotes\n"))
         (base '((segments ((discuss . "*Discuss:* /ka/ — from the answer") (num . 38) (uchen . "ཀ།") (wylie . "ka/"))
                           ((num . 39) (uchen . "ཁ།") (wylie . "kha/")))
                 (sent-num . "9")))
         (once (bcat-relayout-test--render "tibetan" base old)))
    (should (string-match-p (regexp-quote "→ one\n\n*Discuss:* /ka/ — my own wording (→ [[point-1][point 1]])\n\n⟦39⟧\n")
                            once))
    (should (= 1 (with-temp-buffer (insert once) (how-many "^\\*Discuss:\\*" (point-min) (point-max)))))
    (should (equal once (bcat-relayout-test--render "tibetan" base once)))))

(ert-deftest bcat-relayout-new-order-unchanged ()
  "A file in the new order read back and set anew is the same file —
for each template."
  (dolist (case `(("sanskrit" "Sanskrit" ,(bcat-analysis-test--base-1007) nil)
                  ("tibetan" "Tibetan" ,(bcat-analysis-test--base) nil)
                  ("bilingual" "Bilingual" ,(bcat-analysis-test--base-003) "Bilingual-Tibetan")
                  ("bilingual-tibetan" "Bilingual-Tibetan" ,(bcat-relayout-test--partner-base) "Bilingual")))
    (let ((sample (bcat-relayout-test--file
                   (format "Templates/analysis/samples/%s.org" (nth 1 case))))
          (other (and (nth 3 case)
                      (bcat-relayout-test--file
                       (format "Templates/analysis/samples/%s.org" (nth 3 case))))))
      (should (equal sample (bcat-relayout-test--render (nth 0 case) (nth 2 case) sample other))))))

(ert-deftest bcat-relayout-label-on-its-own-line ()
  "31.10. abends, the first PDF of TĀ 1006 in the new order: „⟦683⟧“
directly above a table stood beside it (LaTeX took both as one
paragraph) — the mark got a blank line under it (ad89035).  4.11.
(„ziemlich viel verschenkter Platz“): in the file the mark stands right
above its table again, the export puts the blank line in
\(`bcat-export--marks-apart').  Files written in between (mark, blank
line, table) read back to the new form."
  (let* ((sample (bcat-relayout-test--file "Templates/analysis/samples/Tibetan.org"))
         (spaced (replace-regexp-in-string "^\\(⟦[0-9]+⟧\\)\n|" "\\1\n\n|" sample)))
    (should-not (equal spaced sample))
    (should (string-match-p "^⟦38⟧\n| " sample))
    (should (equal sample (bcat-relayout-test--render "tibetan" (bcat-analysis-test--base) spaced)))))

(ert-deftest bcat-relayout-sanskrit-subtables ()
  "5.11.: C-c u L sets a Sanskrit file written before (tables of five
rows) anew; since 18.11. with the parts under their words in the tables
themselves (no Word Formation); a second run changes nothing."
  (let* ((words bcat-analysis-test--ta-1-1-words)
         (old (concat "* Text\n⟦1⟧\n" (bcat-analysis-test--old-sanskrit-tables words)
                      "\n\n→ t\n\n* Segments\n** Segment 1\n\n*Structure:* s\n"))
         (base '((segments ((num . 1) (samhita . "vimala…"))) (sent-num . "1")))
         (seg (car (alist-get 'segments (bcat-relayout-context base old "sanskrit")))))
    (should (equal (bcat-analysis-sanskrit-tables words) (alist-get 'gloss-table seg)))
    (should-not (alist-get 'formation-tables seg))
    (should (equal '("/√jan/ (1) beget" "/-aka/ m. agent")
                   (cdr (car (last (bcat-analysis-band-columns (alist-get 'gloss-table seg)))))))
    (let* ((once (bcat-relayout-test--render "sanskrit" base old))
           (again (bcat-relayout-test--render "sanskrit" base once)))
      (should-not (string-match-p "Word Formation" once))
      (should (string-match-p "| janakaḥ" once))
      (should (equal once again)))))

(defun bcat-relayout-test--segment-columns (text)
  "The columns (`bcat-analysis-band-columns') of the tables of the first
segment under * Text of the sentence file TEXT."
  (should (string-match "^\\*\\* [^\n]*⟦[0-9]+⟧[^\n]*\n\\*[^\n]*\\*\n\n\\(\\(?:|[^\n]*\n\\|\n\\)+?\\)\n*→ " text))
  (bcat-analysis-band-columns (string-trim (match-string 1 text))))

(ert-deftest bcat-relayout-block-goes-under-the-words ()
  "18.11. (Carsten: „dass die Word Formation näher am Text ist, also als
Subtable im Table“): C-c u L sets a file with a block Word Formation
\(as written until 18.11.) with the parts under the words in the table
of the segment — the compound a line per member from its table, the
steps of its resolution below, a word of one member its parts; the
cells as the file had them (a hand's wording stays).  The heading Word
Formation is gone; set anew, the file is the same, and what a hand
changes under a word stays."
  (let* ((old (concat "* Text\n** ⟦1⟧\n*x para-vimarśa-lakṣaṇā /*\n\n"
                      "| x | para-vimarśa-lakṣaṇā |\n| g | whose mark …         |\n| f | adj.                 |\n\n→ t\n\n"
                      "*** Word Formation\n:PROPERTIES:\n:VISIBILITY: folded\n:END:\n"
                      "| x        |\n|----------|\n| /√x/ (1) |\n\n"
                      "| para    | vimarśa               | lakṣaṇā           |\n"
                      "|---------+-----------------------+-------------------|\n"
                      "| supreme | reflective awareness  | mark              |\n"
                      "|         | /vi-√mṛś/ (6) reflect | /√lakṣ/ (10) mark |\n\n"
                      "| …-lakṣaṇā     | [bahuvrīhi, of kalā] | whose mark is                |\n"
                      "| para-vimarśa- | [my own wording]     | supreme reflective awareness |\n\n"
                      "** Translation\n*Translation:* T\n\n* Segments\n** Segment 1\n\n*Structure:* s\n"))
         (base '((segments ((num . 1) (samhita . "x paravimarśalakṣaṇā /"))) (sent-num . "1") (translation . "T")))
         (once (bcat-relayout-test--render "sanskrit" base old))
         (again (bcat-relayout-test--render "sanskrit" base once)))
    (should (equal '((("x" "g" "f") "/√x/ (1)")
                     (("para-vimarśa-lakṣaṇā" "whose mark …" "adj.")
                      "para: supreme"
                      "vimarśa: reflective awareness ← /vi-√mṛś/ (6) reflect"
                      "lakṣaṇā: mark ← /√lakṣ/ (10) mark"
                      "…-lakṣaṇā [bahuvrīhi, of kalā] whose mark is"
                      "para-vimarśa- [my own wording] supreme reflective awareness"))
                   (bcat-relayout-test--segment-columns once)))
    ;; (19.11.: the ** Segment N open folded — not the parts)
    (should-not (string-match-p "Word Formation" once))
    ;; 18.11.: the translation of the sentence closes * Text
    (should (string-match-p "^\\* Text\n\\*Translation:\\* T\n\n\\* Philology\n" once))
    (should (string-match-p "\n→ t\n\n\\*\\* Translation\n\\*\\* Concepts\n" once))
    (should (equal once again))
    (let ((fixed (replace-regexp-in-string "para: supreme " "para: highest " once t t)))
      (should-not (equal fixed once))
      (should (equal fixed (bcat-relayout-test--render "sanskrit" base fixed))))))

(ert-deftest bcat-relayout-parts-lines-to-tables ()
  "Carsten 9.11., TĀ 1009 („der Formatwechsel (Tabelle/Fließtext)
verwirrt mich“): C-c u L set a file of 5.11. (draft B) with the line of
a word of one member as its table of one column.  18.11.: the parts as
the line has them go under the word in the table of the segment, the
table of a compound a line per member; nothing is left for Word
Formation."
  (let* ((old (concat "* Text\n⟦1⟧\n| hṛdayam | a-b |\n| heart | g |\n| n. | f |\n\n→ t\n\n"
                      "/hṛdayam/: /hṛd/ heart · /-aya/ my suffix\n\n"
                      "| a  | b  |\n|----+----|\n| x  | y  |\n\n"
                      "* Segments\n** Segment 1\n\n*Structure:* s\n"))
         (base '((segments ((num . 1) (samhita . "hṛdayam ab"))) (sent-num . "1")))
         (seg (car (alist-get 'segments (bcat-relayout-context base old "sanskrit")))))
    (should (equal '((("hṛdayam" "heart" "n.") "/hṛd/ heart" "/-aya/ my suffix")
                     (("a-b" "g" "f") "a: x" "b: y"))
                   (bcat-analysis-band-columns (alist-get 'gloss-table seg))))
    (should-not (alist-get 'formation-tables seg))))

(ert-deftest bcat-relayout-segment-headings ()
  "9.11. (TĀ 1009): C-c u L sets a file of 5.11. (⟦N⟧ a line, the parts
right after „→“, the sentence's translation after the last segment) in
the new structure — ⟦N⟧ a heading, the original in bold under it, the
sentence under ** Translation; since 18.11. the parts under their word
in the table, no Word Formation; read back, a second run changes
nothing, and a hand correction of the bold line stays."
  (let* ((old (concat "* Text\n⟦1⟧\n| hṛdayam | ab |\n| heart | g |\n| n. | f |\n\n→ t\n\n"
                      "/hṛdayam/: /hṛd/ heart · /-aya/ suffix\n\n"
                      "*Grammar:* g\n\n*Translation:* T\n\n"
                      "* Segments\n** Segment 1\n\n*Structure:* s\n"))
         (base '((segments ((num . 1) (samhita . "hṛdayam ab /") (padapatha . "hṛdayam ab /")))
                 (sent-num . "1")))
         (once (bcat-relayout-test--render "sanskrit" base old))
         (again (bcat-relayout-test--render "sanskrit" base once)))
    (should (string-match-p "\n\\*\\* ⟦1⟧\n\\*hṛdayam ab /\\*\n\n| hṛdayam +| ab |" once))
    (should (equal '((("hṛdayam" "heart" "n.") "/hṛd/ heart" "/-aya/ suffix") (("ab" "g" "f")))
                   (bcat-relayout-test--segment-columns once)))
    (should-not (string-match-p "Word Formation" once))
    (should (string-match-p (regexp-quote "* Text\n*Translation:* T\n\n* Philology\n") once))
    (should (string-match-p (regexp-quote "\n** Translation\n*Grammar:* g\n") once))
    (should-not (string-match-p "^/hṛdayam/:" once))
    (should (equal once again))
    (let ((fixed (replace-regexp-in-string "^\\*hṛdayam ab /\\*$" "*hṛdayam a-b /*" once)))
      (should-not (equal fixed once))
      (should (equal fixed (bcat-relayout-test--render "sanskrit" base fixed))))))

(ert-deftest bcat-relayout-compacts-tables ()
  "4.11.: C-c u L sets a Tibetan file written before with compact tables
— the long function cut, its rest a line of the segment's Structure;
a second run changes nothing."
  (let* ((old (concat "* Text\n⟦66⟧\n"
                      "| དེ                  | བརྒྱུད་པའི                                                           |\n"
                      "| [[steinert:de][de]]                 | [[steinert:brgyud pa'i][brgyud pa'i]]                                                      |\n"
                      "| that/him           | transmitted/lineage of                                           |\n"
                      "| DEM · oblique base | V pf. (brgyud pa) · relative clause, GEN attributive to man ngag |\n\n"
                      "→ t\n\n* Segments\n** Segment 66\n⟦66⟧ *Translation:* t\n\n*Structure:* de [source]\n"))
         (base '((segments ((num . 66) (uchen . "དེ་བརྒྱུད་པའི"))) (sent-num . "16")))
         (ctx (bcat-relayout-context base old "tibetan"))
         (seg (car (alist-get 'segments ctx))))
    (should (string-match-p "| V pf\\. +|" (alist-get 'gloss-table seg)))
    (should (equal "de [source] \\\\\n/brgyud pa'i/: relative clause, GEN attributive to man ngag"
                   (alist-get 'structure seg)))
    (let* ((again (bcat-relayout-test--render "tibetan" base
                                               (bcat-relayout-test--render "tibetan" base old)))
           (once (bcat-relayout-test--render "tibetan" base old)))
      (should (equal once again)))))

(ert-deftest bcat-relayout-overflow-line-once ()
  "5.12., MSA IX.65 (sent-139-msa.org): C-c u L sets a file whose
Structure holds the rest of a cut form twice — two /dvayoḥ/ in the
segment, „/dvayoḥ/: or gen. sg. of dvaya“ one below the other — with
the line once; a second run changes nothing."
  (let* ((words '(((word . "dvayoḥ") (gloss . "of the two") (form . "num. m. gen. du."))
                  ((word . "ca") (gloss . "and") (form . "ind."))
                  ((word . "dvayoḥ") (gloss . "of the two") (form . "num. m. gen. du."))))
         (line "/dvayoḥ/: or gen. sg. of dvaya")
         (old (concat "* Text\n⟦313⟧\n" (bcat-analysis-sanskrit-tables words)
                      "\n\n→ t\n\n* Segments\n** Segment 313\n\n*Structure:* s \\\\\n"
                      line " \\\\\n" line "\n"))
         (base '((segments ((num . 313) (samhita . "dvayoḥ ca dvayoḥ /"))) (sent-num . "139")))
         (seg (car (alist-get 'segments (bcat-relayout-context base old "sanskrit")))))
    (should (equal (concat "s \\\\\n" line) (alist-get 'structure seg)))
    (let* ((once (bcat-relayout-test--render "sanskrit" base old))
           (again (bcat-relayout-test--render "sanskrit" base once)))
      (should (= 2 (length (split-string once (regexp-quote line)))))
      (should (equal once again)))))

(ert-deftest bcat-relayout-proposal-under-the-tables ()
  "4.11.: C-c u L sets a file of the layout before (Grammar under
* Sentence, the own translation under the tables, the proposal inside
Translations compared) in the new one — grammar, proposal and decisions
under the tables, the proposal's words those of its old heading; a
second run changes nothing."
  (let* ((old (concat "* Text\n⟦38⟧\n| a |\n| b |\n| c |\n\n→ s\n\n*Translation:* Own.\n\n"
                      "* Sentence\n** Grammar\nTwo pādas.\n\n** Concepts\n\n** Translations compared\n"
                      "*Translation:* Own.\n\n*Lindtner 1981:* L.\n\n"
                      "*** Übersicht\nSigel: C = Translation (oben), L = Lindtner 1981\n\n"
                      "*** Übersetzungsvorschlag\n*Erster Sinn:*\n#+begin_quote\nEins.\n#+end_quote\n\n"
                      "#+begin_quote\nZwei.\n#+end_quote\n\n*Entscheidungen:* Nr. 1.\n\n"
                      "*** Berichtigungen zur Analyse\n- k.\n\n* Segments\n** Segment 38\n⟦38⟧ *Translation:* s\n"))
         (base '((segments ((num . 38))) (sent-num . "9")))
         (once (bcat-relayout-test--render "tibetan" base old))
         (twice (bcat-relayout-test--render "tibetan" base once)))
    ;; 18.11.: the proposal closes * Text; its decisions and the grammar
    ;; after the segments
    (should (string-match-p
             (regexp-quote (concat "#+end_verse\n\n"
                                   "*Übersetzungsvorschlag — Erster Sinn:*\n#+begin_quote\nEins.\n#+end_quote\n\n"
                                   "*Übersetzungsvorschlag:*\n#+begin_quote\nZwei.\n#+end_quote\n\n"
                                   "* Philology\n⟦38⟧\n"))
             once))
    (should (string-match-p
             (regexp-quote "→ s\n\n*Entscheidungen:* Nr. 1.\n\n*Grammar:* Two pādas.\n\n** Concepts\n")
             once))
    (should-not (string-match-p "^\\*\\*\\* Übersetzungsvorschlag" once))
    (should (string-match-p "^\\*\\*\\* Berichtigungen zur Analyse\n- k\\." once))
    (should (string-match-p "^\\*\\* Translations compared\n\\*Translation:\\* Own\\." once))
    (should (equal once twice))))

(ert-deftest bcat-relayout-adds-uchen ()
  "Tables of a Tibetan file written before 31.10. abends (Wylie, gloss,
function) get the Uchen row when set anew — from the segment's Uchen;
a table that has it keeps it."
  (let* ((old "* Text\n⟦38⟧\n\n| [[steinert:brjod du med pa][brjod du med pa]] | [[steinert:bltar med pa][bltar med pa]] |\n| indescribable | invisible |\n| ADJ | ADJ |\n\n*Translation:* t\n")
         (ctx (bcat-relayout-context
               '((segments ((num . 38) (uchen . "བརྗོད་དུ་མེད་པ་བལྟར་མེད་པ། །"))))
               old "tibetan"))
         (table (alist-get 'gloss-table (car (alist-get 'segments ctx)))))
    (should (string-match-p "\\`| བརྗོད་དུ་མེད་པ +| བལྟར་མེད་པ +|\n| \\[\\[steinert:brjod" table))
    (should (equal table (bcat-analysis-uchen-table table "བརྗོད་དུ་མེད་པ་བལྟར་མེད་པ། །")))))

(ert-deftest bcat-relayout-segment-translation ()
  "Carsten 1.11.: „nach der Segmenttabelle eine Übersetzung (nur
Zielsprache) des Segments“ — a file written before gets it from the
first line of the segment's translation block; a line corrected by hand
under * Text stays."
  (let* ((sample (bcat-relayout-test--file "Templates/analysis/samples/Tibetan.org"))
         (edited (replace-regexp-in-string "^→ if a yogin .*$" "→ if the yogin realizes it," sample t t))
         (out (bcat-relayout-test--render "tibetan" (bcat-analysis-test--base) edited)))
    (should (string-match-p "^→ if the yogin realizes it,$" out))
    (should (string-match-p "^⟦40⟧ \\*Translation:\\* if a yogin (rnal 'byor pa: yogin) realizes that, " out))
    (should (string-match-p "| CONV · cond\\. |\n\n→ if the yogin realizes it,\n\n⟦41⟧"
                            out))))

(ert-deftest bcat-relayout-footnotes-last ()
  "SDA 9–20 (1.11.): a footnote definition in the middle of Translations
compared swallowed the paragraphs after it — set anew, it stands at the
end of the block."
  (let* ((text (concat "* Sentence\n** Grammar\nG\n\n** Concepts\n** Translations compared\n"
                       "*Lindtner 1981:* L. [fn:l10]\n\n[fn:l10] Lindtner, Anm. 10.\n\n"
                       "*Apple 2019:* A.\n\nThey differ.\n\n* Segments\n"))
         (ctx (bcat-relayout-context '((segments)) text "tibetan")))
    (should (equal "*Lindtner 1981:* L. [fn:l10]\n\n*Apple 2019:* A.\n\nThey differ.\n\n[fn:l10] Lindtner, Anm. 10."
                   (alist-get 'comparison ctx)))))

(ert-deftest bcat-relayout-second-translation ()
  "The translation in the second language (*Deutsch:* under * Text)
is read back and stays."
  (let* ((sample (bcat-relayout-test--file "Templates/analysis/samples/Tibetan.org"))
         (text (replace-regexp-in-string
                "^\\(\\*Translation:\\* Indescribable.*\\)$"
                "\\1\n\n*Deutsch:* Unsagbar und unsichtbar." sample t))
         (out (bcat-relayout-test--render "tibetan" (bcat-analysis-test--base) text)))
    (should (string-match-p "\n\n\\*Deutsch:\\* Unsagbar und unsichtbar\\.\n\n\\*Grammar:\\* " out))))

(ert-deftest bcat-relayout-file ()
  "C-c u L on an analysed file in the old order: the file in the new
order — My Notes, a section of its own (* Handout), #+CREATED and
#+LAST_ANALYZED kept (setting anew is no analysis), no request."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (bcat-sentence-test--with-stubs bcat-sentence-test--answer
      (bcat-sentence-test--fetch src))
    (let* ((file (tibetan-sentence--filepath 9 folder src))
           (new (bcat-sentence-test--text-of file))
           (fired nil))
      ;; Back to the old order: tables and concepts in the segments.
      (with-temp-file file
        (insert (replace-regexp-in-string
                 "^#\\+LAST_ANALYZED: .*$" "#+LAST_ANALYZED: 2026-10-20"
                 (concat
                  (car (split-string new "^\\* Text\n"))
                  "* Text\n#+begin_verse\nབརྗོད་དུ་མེད་པ་བལྟར་མེད་པ། །\nའགྱུར་བ་མེད་པ་འདུས་མ་བྱས། །\n#+end_verse\n\n"
                  "*Translation:* Indescribable and invisible, immutable and uncompounded\n\n"
                  "* Segments\n** Segment 38\n| [[steinert:brjod du med pa][brjod du med pa]] |\n| indescribable |\n| ADJ |\n\n"
                  "⟦38⟧ *Translation:* Indescribable and invisible,\n\n*Structure:* no finite verb\n\n"
                  "** Segment 39\n| [[steinert:'dus ma byas]['dus ma byas]] |\n| uncompounded |\n| ADJ |\n\n"
                  "⟦39⟧ *Translation:* immutable and uncompounded\n\n*Structure:* continues the chain\n\n"
                  "*Concepts:* *'dus ma byas* (asaṃskṛta)\n\n"
                  "* Sentence\n** Grammar\nTwo predicate pādas.\n\n** Translations compared\n*Lindtner 1981:* L.\n\n"
                  "* Working Translation\n\n* My Notes\nMeine Notiz.\n\n* Footnotes\n\n* Handout\nH\n")
                 t)))
      (cl-letf (((symbol-function 'tibetan-discussion--submit)
                 (lambda (&rest _) (setq fired t))))
        (with-current-buffer (find-file-noselect file)
          (unwind-protect (bcat-relayout)
            (kill-buffer))))
      (let ((text (bcat-sentence-test--text-of file)))
        (should-not fired)
        ;; The old table gets its Uchen row (31.10. abends, Tibetisch V).
        (should (string-match-p "#\\+end_verse\n\n\\*Translation:\\* [^\n]+\n\n\\* Philology\n⟦38⟧\n| བརྗོད་དུ་མེད་པ +|\n| \\[\\[steinert:brjod du med pa\\]\\[brjod du med pa\\]\\] |\n| indescribable +|" text))
        ;; 18.11.: the file of the earlier form comes out in three parts
        (should-not (string-match-p "^\\* \\(?:Sentence\\|Segments\\)$" text))
        (should (string-match-p (regexp-quote "** Concepts\n⟦39⟧ *'dus ma byas* (asaṃskṛta)\n") text))
        (should (string-match-p (regexp-quote "\n\n** Segment 38\n:PROPERTIES:\n:VISIBILITY: folded\n:END:\n⟦38⟧ *Translation:* Indescribable and invisible,\n\n*Structure:* no finite verb\n") text))
        (should (string-match-p "^#\\+LAST_ANALYZED: 2026-10-20$" text))
        (should (string-match-p "^\\* My Notes\nMeine Notiz\\.$" text))
        (should (string-match-p "^\\* Handout\nH$" text))
        (should (= 1 (with-temp-buffer (insert text) (how-many "^\\* Handout$" (point-min) (point-max)))))
        ;; Still analysed: the ⟦N⟧ translations under ** Segment N.
        (should-not (eq 'full (bcat-sentence-fetch-state file '(38 39))))))))

(ert-deftest bcat-relayout-file-names-no-field ()
  "5.12. (MSA IX.64, sent-196-mdo.org: „see substantive_difference.“ in a
note): C-c u L sets a sentence file anew without the names of the JSON's
fields in what the analysis wrote — the heading the reader sees stands
there; My Notes keep such a word, and there is no request."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (bcat-sentence-test--with-stubs bcat-sentence-test--answer
      (bcat-sentence-test--fetch src))
    (let* ((file (tibetan-sentence--filepath 9 folder src))
           (fired nil))
      (with-temp-file file
        (insert (replace-regexp-in-string
                 "^\\* My Notes\n" "* My Notes\nMein Wort: substantive_difference.\n"
                 (replace-regexp-in-string
                  "^\\*Structure:\\* " "*Structure:* see substantive_difference; "
                  (bcat-sentence-test--text-of file) t t)
                 t t)))
      (should (string-match-p "^\\*Structure:\\* see substantive_difference; " (bcat-sentence-test--text-of file)))
      (cl-letf (((symbol-function 'tibetan-discussion--submit)
                 (lambda (&rest _) (setq fired t))))
        (should (equal file (bcat-relayout-file file))))
      (let ((text (bcat-sentence-test--text-of file)))
        (should-not fired)
        (should (string-match-p "^\\*Structure:\\* see „Sanskrit and Tibetan differ“; " text))
        (should-not (string-match-p "^\\*Structure:\\* [^\n]*substantive_difference" text))
        (should (string-match-p "^\\* My Notes\nMein Wort: substantive_difference\\.$" text))))))

(ert-deftest bcat-relayout-file-keeps-overview ()
  "C-c u L (16.11.): „Worum es geht“ stays word for word and once —
setting anew is no analysis.  18.11.: standing at the head of the file
\(its place until then) it becomes the third part, after * Philology."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (bcat-sentence-test--with-stubs bcat-sentence-test--answer
      (bcat-sentence-test--fetch src))
    (let ((file (tibetan-sentence--filepath 9 folder src)))
      (bcat-sentence-test--put-overview file "* Text")
      (should (bcat-relayout-file file))
      (let ((text (bcat-sentence-test--text-of file)))
        (should (string-match-p
                 (regexp-quote (concat "\n\n* Worum es geht\n" bcat-sentence-test--overview
                                       "\n\n* Working Translation\n"))
                 text))
        (should (< (string-match "^\\* Philology$" text) (string-match "^\\* Worum es geht$" text)))
        (should (= 1 (bcat-sentence-test--overview-count text)))))))

(ert-deftest bcat-relayout-file-overview-from-answer ()
  "C-c u L (16.11.): a generated „Worum es geht“ stays as it is, mark
included, time and again; one deleted from the file comes back from
the answer kept at the fetch; a file whose kept answer has none stays
without."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (bcat-sentence-test--with-stubs (bcat-sentence-test--with-overview bcat-sentence-test--answer)
      (bcat-sentence-test--fetch src))
    (let* ((file (tibetan-sentence--filepath 9 folder src))
           (fetched (bcat-sentence-test--text-of file)))
      (should (string-match-p "^:GENERATED_HASH: [0-9a-f]\\{32\\}$" fetched))
      (should (bcat-relayout-file file))
      (should (equal (bcat-sentence-test--section fetched)
                     (bcat-sentence-test--section (bcat-sentence-test--text-of file))))
      (with-temp-file file
        (insert (replace-regexp-in-string (regexp-quote (bcat-sentence-test--section fetched)) "" fetched t t)))
      (should-not (string-match-p "Worum es geht" (bcat-sentence-test--text-of file)))
      (should (bcat-relayout-file file))
      (should (equal (bcat-sentence-test--section fetched)
                     (bcat-sentence-test--section (bcat-sentence-test--text-of file))))))
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (bcat-sentence-test--with-stubs bcat-sentence-test--answer
      (bcat-sentence-test--fetch src))
    (let ((file (tibetan-sentence--filepath 9 folder src)))
      (should (bcat-relayout-file file))
      (should-not (string-match-p "Worum es geht" (bcat-sentence-test--text-of file))))))

(ert-deftest bcat-relayout-answers-kept ()
  "C-c u G keeps Claude's answer beside the file (Carsten 31.10.: „ab
jetzt: Antwort aufbewahrt“ — a later change of the template needs no
new fetch): analysis/.answers/<file>.eld, Lisp data read back exactly —
the answer and the references sent; for a bilingual sentence the
Tibetan answer and its references too."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (bcat-sentence-test--with-stubs bcat-sentence-test--answer
      (bcat-sentence-test--fetch src))
    (let* ((file (tibetan-sentence--filepath 9 folder src))
           (record (bcat-sentence--answers file)))
      (should (file-exists-p (expand-file-name ".answers/sent-009-bden.eld" folder)))
      (should (equal (bcat-analysis-parse bcat-sentence-test--answer) (plist-get record :parsed)))
      (should (assoc "Lindtner 1981" (plist-get record :refs)))))
  (bcat-sentence-test--with-bil-source
    (bcat-sentence-test--create-n src 3)
    (bcat-sentence-test--with-stubs #'bcat-sentence-test--bil-answers
      (bcat-sentence-test--fetch-n src 3))
    (let ((record (bcat-sentence--answers (tibetan-sentence--filepath 3 folder src))))
      (should (assq 'segments (plist-get record :parsed)))
      (should (assq 'rendering (plist-get record :tibetan)))
      (should (listp (plist-get record :trefs))))))

(ert-deftest bcat-relayout-fills-from-answers ()
  "Setting anew with a kept answer: what the file shows wins — a hand
correction stays —, the answer fills what the file does not show (here
a class template that brings back the glossed verse lines)."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (bcat-sentence-test--with-stubs bcat-sentence-test--answer
      (bcat-sentence-test--fetch src))
    (let ((file (tibetan-sentence--filepath 9 folder src)))
      ;; A hand correction in the file.
      (with-temp-file file
        (insert (replace-regexp-in-string "^\\*Structure:\\* no finite verb$"
                                          "*Structure:* corrected by hand"
                                          (bcat-sentence-test--text-of file) t t)))
      ;; The class's own template (the cascade): the glossed lines under * Text.
      (make-directory (expand-file-name "Templates/analysis" dir) t)
      (with-temp-file (expand-file-name "Templates/analysis/tibetan.org" dir)
        (insert (replace-regexp-in-string
                 "^\\* Text\n" "* Text\n{{#segments}}\nGLOSSED {{glossed}}\n{{/segments}}\n"
                 (with-temp-buffer
                   (insert-file-contents (expand-file-name "tibetan.org" bcat-template-directory))
                   (buffer-string))
                 t t)))
      (bcat-relayout-file file)
      (let ((text (bcat-sentence-test--text-of file)))
        (should (string-match-p "^\\*Structure:\\* corrected by hand$" text))
        (should (string-match-p "^GLOSSED brjod du med pa \\[indescribable\\]" text))))))

(ert-deftest bcat-relayout-file-pair ()
  "C-c u L on the Sanskrit file of a pair (Carsten 1.11.): the Tibetan
tables and translations per segment come from the Tibetan file of the
pair; no request."
  (bcat-sentence-test--with-pair
    (bcat-sentence-test--create-n src 3)
    (bcat-sentence-test--with-stubs #'bcat-sentence-test--pair-answers
      (bcat-sentence-test--fetch-n src 3))
    (let ((file (tibetan-sentence--filepath 3 folder src))
          (fired nil))
      ;; A pair written before: no Tibetan part, no answer kept.
      (delete-file (bcat-sentence--answers-file file))
      (with-temp-file file
        (insert (replace-regexp-in-string "^\\*\\* Tibetan\n\\(?:.\\|\n\\)*?\\(^\\*\\* Concepts$\\)" "\\1"
                                          (bcat-sentence-test--text-of file) t)))
      (should-not (string-match-p "^| ཅིའི་ཕྱིར" (bcat-sentence-test--text-of file)))
      (cl-letf (((symbol-function 'tibetan-discussion--submit)
                 (lambda (&rest _) (setq fired t))))
        (bcat-relayout-file file))
      (should-not fired)
      (should (string-match-p "^\\*\\* <<skt-22>>⟦22⟧ · \\[\\[tib-77\\]\\[Tib\\. 77\\]\\]\n\\*kasmāt pañca eva skandhāḥ\\.\\*\n\n| kasmāt"
                              (bcat-sentence-test--text-of file)))
      (should (string-match-p "^\\*\\* Tibetan\n\\(?:.\\|\n\\)*\n| ཅིའི་ཕྱིར" (bcat-sentence-test--text-of file))))))

(ert-deftest bcat-relayout-file-context ()
  "What C-c u L sets a file anew from, on its own (Carsten 5.11.: the
PDF of C-c u H is rendered from the same fields): the template, the
source and the fields read back from the file — a hand correction
included; no request.  Not a sentence file of a template: an error text,
no fields."
  (bcat-sentence-test--with-source
    (bcat-sentence-test--create src)
    (bcat-sentence-test--with-stubs bcat-sentence-test--answer
      (bcat-sentence-test--fetch src))
    (let ((file (tibetan-sentence--filepath 9 folder src))
          (fired nil))
      (with-temp-file file
        (insert (replace-regexp-in-string "^\\*Structure:\\* no finite verb$"
                                          "*Structure:* corrected by hand"
                                          (bcat-sentence-test--text-of file) t t)))
      (let ((read (cl-letf (((symbol-function 'tibetan-discussion--submit)
                             (lambda (&rest _) (setq fired t))))
                    (bcat-relayout-file-context file))))
        (should-not fired)
        (should (equal "tibetan" (plist-get read :template)))
        (should (equal (expand-file-name src) (expand-file-name (plist-get read :source))))
        (should (equal "corrected by hand"
                       (alist-get 'structure (cl-find 38 (alist-get 'segments (plist-get read :context))
                                                      :key #'bcat-analysis--num))))
        (should-not (plist-get read :error))))
    (let ((other (expand-file-name "notes.org" folder)))
      (with-temp-file other (insert "* Notes\n"))
      (let ((read (bcat-relayout-file-context other)))
        (should (stringp (plist-get read :error)))
        (should-not (plist-get read :context))))))

(ert-deftest bcat-relayout-key-and-menu ()
  "C-c u L sets anew; the menu offers it next to the jumps."
  (require 'tibetan-keybindings)
  (require 'tibetan-menu)
  (should (eq (key-binding (kbd "C-c u L")) 'bcat-relayout))
  (should (string-match-p "bcat-relayout"
                          (prin1-to-string (symbol-value 'tibetan-cat-menu)))))

(provide 'bcat-relayout-test)
;;; bcat-relayout-test.el ends here
