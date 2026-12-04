;;; bcat-quotation-test.el --- Sentence boundaries at quotations -*- lexical-binding: t -*-

;;; Commentary:
;; Carsten 3.12.2026 (through the MSA session): the sentences of a
;; commentary cascade were cut at every „། །“ — every quoted pāda a
;; sentence of its own, the „zhes smos te“ after it the beginning of the
;; next one.  The rule: the quoted lines and the quotation formula after
;; them are ONE sentence; a question before them is a sentence of its
;; own; the explanation after the formula begins a new one.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'bcat-quotation)

(defun bcat-quotation-test--sentences (&rest specs)
  "Sentences as `tibetan-cascade--collect-sentences' gives them, from
SPECS (NUM SECTION TEXT …): the segments numbered on from 1."
  (let ((seg 0))
    (mapcar (lambda (spec)
              (list :sent-num (car spec) :section-label (cadr spec)
                    :segs (mapcar (lambda (text) (cons (cl-incf seg) text)) (cddr spec))))
            specs)))

(defun bcat-quotation-test--shape (result)
  "RESULT's sentences as (NUM SEGMENT …) lists."
  (mapcar (lambda (s) (cons (plist-get s :sent-num) (mapcar #'car (plist-get s :segs))))
          (plist-get result :sentences)))

(defun bcat-quotation-test--kinds (result)
  "The kinds of RESULT's cases, in order."
  (mapcar (lambda (c) (plist-get c :kind)) (plist-get result :cases)))

(defconst bcat-quotation-test--ix64
  '((797 "IX.63" "སྔ་མ་བཤད་ཟིན་ཏོ། །")
    (798 "IX.64" "སྤྲུལ་པའི་སྐུ་ལ་གཞན་གྱི་དོན་ཇི་ལྟར་ཉེ་བར་གནས་ཤེ་ན།" "དེའི་ཕྱིར།"
         "བཟོ་དང་སྐྱེ་དང་བྱང་ཆུབ་ཆེ། །")
    (799 "IX.64" "རྟག་ཏུ་མྱ་ངན་འདས་སྟོན་པ། །")
    (800 "IX.64" "སངས་རྒྱས་སྤྲུལ་པའི་སྐུ་འདི་ནི། །")
    (801 "IX.64" "རྣམ་པར་གྲོལ་བའི་ཐབས་ཆེན་པོ། །")
    (802 "IX.64" "ཞེས་སྨོས་ཏེ།" "སྤྲུལ་པའི་སྐུ་འདིས་རྟག་ཏུ་བཟོ་སྟོན་པ་དང་།" "སྐྱེ་བ་སྟོན་ཏོ། །")
    (803 "IX.64" "དེ་ལ་བཟོ་སྟོན་པ་ནི་ཤིང་མཁན་དུ་སྤྲུལ་པའོ། །"))
  "MSA IX.64 in Sthiramati as the cascade had it: the question, „de'i
phyir“ and pāda a one sentence, pādas b–d one each, „zhes smos te“ the
beginning of the explanation.")

(ert-deftest bcat-quotation-verse-and-formula-one-sentence ()
  "The quoted pādas and the formula after them („zhes smos te /“) are one
sentence; the question before them is one of its own, „de'i phyir /“
goes with the quotation; the explanation after the formula begins a new
sentence.  The numbers that are there stay: a sentence keeps the number
of the first old sentence it has a part of that is still free — 798,
799, 802; 800 and 801 are gone.  What is not touched stays as it is."
  (let ((result (bcat-quotation-divide
                 (apply #'bcat-quotation-test--sentences bcat-quotation-test--ix64))))
    (should (equal '((797 1) (798 2) (799 3 4 5 6 7 8) (802 9 10) (803 11))
                   (bcat-quotation-test--shape result)))
    (should-not (plist-get result :cases))
    ;; where each one comes from
    (should (equal '((797) (798) (798 799 800 801 802) (802) (803))
                   (mapcar (lambda (s) (plist-get s :from)) (plist-get result :sentences))))
    (should (equal "IX.64" (plist-get (nth 2 (plist-get result :sentences)) :section-label)))
    (should (equal "ཞེས་སྨོས་ཏེ།"
                   (cdr (car (last (plist-get (nth 2 (plist-get result :sentences)) :segs))))))))

(ert-deftest bcat-quotation-lead-in ()
  "What leads to the quotation and ends neither a question nor a
sentence („ji skad du /“, „mdo sde las /“, „dpe bstan pa'i phyir /“)
belongs to the sentence of the quotation.  A formula that is a sentence
of its own („zhes gsungs so / /“) joins it whole."
  (let ((result (bcat-quotation-divide
                 (bcat-quotation-test--sentences
                  '(258 "IX.16" "དཔེ་བསྟན་པའི་ཕྱིར།" "ཇི་ལྟར་ཆུ་ཡི་སྣོད་ཆག་ན། །")
                  '(259 "IX.16" "ཟླ་བའི་གཟུགས་བརྙན་མི་སྣང་བཞིན། །")
                  '(260 "IX.16" "ཞེས་བྱ་བ་སྨོས་ཏེ།" "དཔེར་ན་ཆུ་མེད་པའི་སྣོད་དུ་མི་སྣང་ངོ་། །")
                  '(261 "IX.16" "མདོ་སྡེ་ལས།" "དེ་བཞིན་སེམས་ཅན་ངན་པ་ལ། །")
                  '(262 "IX.16" "སངས་རྒྱས་གཟུགས་ནི་མི་སྣང་ངོ་། །")
                  '(263 "IX.16" "ཞེས་གསུངས་སོ། །")
                  '(264 "IX.16" "དེའི་དོན་ནི་འདི་ཡིན་ནོ། །")))))
    (should (equal '((258 1 2 3 4) (260 5) (261 6 7 8 9) (264 10))
                   (bcat-quotation-test--shape result)))
    (should-not (plist-get result :cases))))

(ert-deftest bcat-quotation-single-line ()
  "A single quoted line as a lemma („… / / zhes bya ba la /“): the line
and the formula one sentence, the explanation the next — line after
line."
  (let ((result (bcat-quotation-divide
                 (bcat-quotation-test--sentences
                  '(10 "IX.1" "སངས་རྒྱས་སྤྲུལ་པའི་སྐུ་འདི་ནི། །")
                  '(11 "IX.1" "ཞེས་བྱ་བ་ལ།" "སྤྲུལ་པའི་སྐུ་ནི་གཞན་གྱི་དོན་ཏོ། །")
                  '(12 "IX.1" "རྟག་ཏུ་མྱ་ངན་འདས་སྟོན་པ། །")
                  '(13 "IX.1" "ཅེས་བྱ་བ་ལ།" "རྟག་ཏུ་སྟོན་པའོ། །")))))
    (should (equal '((10 1 2) (11 3) (12 4 5) (13 6))
                   (bcat-quotation-test--shape result)))
    (should-not (plist-get result :cases))))

(ert-deftest bcat-quotation-doubtful-beginnings ()
  "Where the quotation begins is not always clear — then nothing is
guessed.  A single line after a sentence end in the same sentence („…
yin no / de la / line / /“): the quotation may be prose and begin
before it — line and formula are joined, the sentence is not cut, the
place is named.  A line one or two syllables longer or shorter right
before the quotation may be a pāda of it: it is not taken in, and
named."
  (let ((result (bcat-quotation-divide
                 (bcat-quotation-test--sentences
                  '(20 "IX.3" "དེ་ནི་སངས་རྒྱས་ཉིད་ཡིན་ནོ།" "དེ་ལ།" "སངས་རྒྱས་སྤྲུལ་པའི་སྐུ་འདི་ནི། །")
                  '(21 "IX.3" "ཞེས་གསུངས་སོ། །")
                  '(22 "IX.3" "སངས་རྒྱས་ཀུན་གྱི་སྤྲུལ་པའི་སྐུ་འདི་ནི། །")
                  '(23 "IX.3" "རྟག་ཏུ་མྱ་ངན་འདས་སྟོན་པ། །")
                  '(24 "IX.3" "ཞེས་བྱ་བ་ལ།" "དེ་ནི་རྟག་པའོ། །")))))
    (should (equal '((20 1 2 3 4) (22 5) (23 6 7) (24 8))
                   (bcat-quotation-test--shape result)))
    (should (equal '(final uneven) (bcat-quotation-test--kinds result)))
    (let ((final (car (plist-get result :cases)))
          (uneven (cadr (plist-get result :cases))))
      (should (equal 1 (plist-get final :segment)))
      (should (equal 22 (plist-get uneven :sent-num)))
      (should (equal 9 (plist-get uneven :syllables)))
      (should (equal 7 (plist-get uneven :others))))))

(ert-deftest bcat-quotation-uneven-line-that-leads-on ()
  "Carsten 3.12. (on the list of the second run; Sthiramati IX.51, IX.55):
a line of another length right before the quotation is a line of it when
it cannot end a sentence — it ends in a converb or a case particle („…
'od btang bas / /“, eleven syllables, before „… smin par byed / /“,
nine) — and a formula closes the lines after it: ONE sentence.  A line
that ends a sentence („'dis ni rgyu'i don bstan to / /“) is not taken in
and stays named, as before; so does one that ends in neither („… sku
'di ni / /“, `bcat-quotation-doubtful-beginnings')."
  (should (bcat-quotation--open-end-p "ཆོས་ཀྱི་ཉི་མ་རབ་ཞི་ཆོས་ཚུལ་འོད་བཏང་བས། །"))
  (should (bcat-quotation--open-end-p "དེ་བཞིན་སངས་རྒྱས་དབྱིངས་ཀྱང་རྣམ་དག་རྟག་འབབ་པས། །"))
  (should (bcat-quotation--open-end-p "སྒྲིབ་པ་ཀུན་ལས་རྣམ་པར་གྲོལ་ནས། །"))
  (should (bcat-quotation--open-end-p "ཆོས་ཀུན་བྲལ་བ་སྟེ། །"))
  (should (bcat-quotation--open-end-p "གནས་གཞན་དུ་གྱུར་ན། །"))
  (should (bcat-quotation--open-end-p "བདག་ཉིད་ཡོད་དེ། །"))
  (should-not (bcat-quotation--open-end-p "འདིས་ནི་རྒྱུའི་དོན་བསྟན་ཏོ། །"))
  (should-not (bcat-quotation--open-end-p "སངས་རྒྱས་ཀུན་གྱི་སྤྲུལ་པའི་སྐུ་འདི་ནི། །"))
  ;; „de“ the pronoun, „nas“ and „na“ inside a word
  (should-not (bcat-quotation--open-end-p "རྣམ་པར་གྲོལ་བའི་ཐབས་ཆེན་དེ། །"))
  (should-not (bcat-quotation--open-end-p "ཆོས་ཀྱི་དབྱིངས་ཀྱི་གནས། །"))
  (let* ((sentences (bcat-quotation-test--sentences
                     '(660 "IX.51" "འདིས་ནི་སྨིན་པར་བྱེད་པའི་དཔེ་བསྟན་ཏོ། །")
                     '(661 "IX.51" "ཆོས་ཀྱི་ཉི་མ་རབ་ཞི་ཆོས་ཚུལ་འོད་བཏང་བས། །")
                     '(662 "IX.51" "ཕྱོགས་ཕྱོགས་ཀུན་དུ་སེམས་ཅན་སྨིན་པར་བྱེད། །")
                     '(663 "IX.51" "ཅེས་བྱ་བ་ལ།" "ཆོས་ཀྱི་ཉི་མ་ཞེས་བྱའོ། །")
                     '(680 "IX.55" "འཕེལ་བར་མི་འགྱུར་ཞེས་བྱ་བའི་དོན་ཏོ། །")
                     '(681 "IX.55" "དེ་བཞིན་སངས་རྒྱས་དབྱིངས་ཀྱང་རྣམ་དག་རྟག་འབབ་པས། །")
                     '(682 "IX.55" "ངོམས་ཤིང་འཕེལ་བར་མི་འགྱུར་ངོ་མཚར་ཆེ། །")
                     '(683 "IX.55" "ཞེས་བྱ་བ་ལ།" "དེ་བཞིན་ཞེས་བྱ་བ་ནི་དེ་དང་འདྲ་བར་ཞེས་བྱ་བའི་དོན་ཏོ། །")
                     '(716 "IX.57" "འདིས་ནི་རྒྱུའི་དོན་བསྟན་ཏོ། །")
                     '(717 "IX.57" "རྣམ་པ་ཀུན་དུ་སེམས་ཅན་དོན། །")
                     '(718 "IX.57" "གཉིས་བསྐྱེད་མི་ཟད་འབྲས་བུའོ། །")
                     '(719 "IX.57" "ཞེས་བྱ་བ་ལ།" "འབྲས་བུ་ནི་མི་ཟད་པའོ། །")))
         (once (bcat-quotation-divide sentences))
         (twice (bcat-quotation-divide (plist-get once :sentences))))
    (should (equal '((660 1) (661 2 3 4) (663 5) (680 6) (681 7 8 9) (683 10)
                     (716 11) (717 12 13 14) (719 15))
                   (bcat-quotation-test--shape once)))
    ;; only the line that ends a sentence is still his to check
    (should (equal '(uneven) (bcat-quotation-test--kinds once)))
    (should (equal 716 (plist-get (car (plist-get once :cases)) :sent-num)))
    ;; once more: the same
    (should (equal (bcat-quotation-test--shape once) (bcat-quotation-test--shape twice)))
    (should (equal '(uneven) (bcat-quotation-test--kinds twice)))
    (should (= 0 (plist-get twice :changed)))))

(ert-deftest bcat-quotation-ga-without-shad ()
  "After ག the first shad is not written („… རྟོག །“): such a line is a
pāda like the others — the cascade did not end a sentence there, the
line stands inside the old sentence."
  (let ((result (bcat-quotation-divide
                 (bcat-quotation-test--sentences
                  '(834 "IX.67" "ཡེ་ཤེས་གསུམ་གང་ཞེ་ན།" "དེའི་ཕྱིར།" "མཉམ་པ་ཉིད་དང་སོ་སོར་རྟོག །"
                        "བྱ་བ་གྲུབ་པ་དག་ཀྱང་ངོ་། །")
                  '(835 "IX.67" "ཞེས་སྨོས་ཏེ།" "ཡེ་ཤེས་གསུམ་མོ། །")
                  '(836 "IX.67" "དེ་ལ་མེ་ལོང་ལྟ་བུའི་ཡེ་ཤེས་སོ། །")))))
    ;; three sentences where there were two: the third one gets a number
    ;; of its own, above all the others, and is named among the cases
    (should (equal '((834 1) (835 2 3 4 5) (837 6) (836 7))
                   (bcat-quotation-test--shape result)))
    (should (equal '(number) (bcat-quotation-test--kinds result)))
    (should (equal 837 (plist-get (car (plist-get result :cases)) :sent-num)))))

(ert-deftest bcat-quotation-formula-inside-a-sentence ()
  "Where the last line ends in „… རིག །“ the cascade saw no end of a
sentence: the line, the formula and the explanation are one old sentence
\(Sthiramati IX.11, 180/181).  The rule is the same wherever the formula
stands: the lines and the formula one sentence, the explanation the
next — it has no number left and gets a new one."
  (let ((result (bcat-quotation-divide
                 (bcat-quotation-test--sentences
                  '(180 "IX.11" "གང་གི་ཕྱིར་སྐྱོབ་ཅེ་ན།" "དེའི་ཕྱིར།" "སྡུག་བསྔལ་འབྱོར་པ་ཐམས་ཅད་ནི། །")
                  '(181 "IX.11" "བཟློག་པ་དང་ནི་འཕེལ་བར་རིག །" "ཅེས་བྱ་བ་སྨོས་ཏེ།"
                        "སེམས་ཅན་རྣམས་ཀྱི་སྡུག་བསྔལ་བཟློག་གོ། །")
                  '(182 "IX.11" "གནས་ཡོངས་སུ་གྱུར་པའི་དོན་ཡང་བསྟན་ཏོ། །")))))
    (should (equal '((180 1) (181 2 3 4 5) (183 6) (182 7))
                   (bcat-quotation-test--shape result)))
    (should (equal '(number) (bcat-quotation-test--kinds result))))
  ;; a formula inside a sentence with no line before it is that sentence's
  (let ((result (bcat-quotation-divide
                 (bcat-quotation-test--sentences
                  '(926 "IX.77" "སངས་རྒྱས་གཅིག་མིན་པ།" "ཞེས་བྱ་བ་ལ།" "སངས་རྒྱས་ནི་གཅིག་མ་ཡིན་ནོ། །")))))
    (should (equal '((926 1 2 3)) (bcat-quotation-test--shape result)))
    (should-not (plist-get result :cases))))

(ert-deftest bcat-quotation-fused-formula-joins-the-quotation ()
  "Carsten 3.12. (decision A): where the formula and the explanation are
one shad unit („zhes bya bas … bstan te /“, „zhes bya ba ni ri'i dbang po
ni ri rab ste /“), the whole unit belongs to the sentence of the
quotation, with the lines before it — one line or several —, and the
next sentence begins after it.  No case any more."
  (let ((result (bcat-quotation-divide
                 (bcat-quotation-test--sentences
                  '(215 "IX.20" "རི་ཡི་དབང་པོ་ལྟ་བུ་ཡིན། །")
                  '(216 "IX.20" "ཞེས་བྱ་བ་ནི་རིའི་དབང་པོ་ནི་རི་རབ་སྟེ།" "དེ་དང་འདྲའོ། །")
                  '(511 "IX.40" "རྣམ་པར་ཤེས་པ་ཙམ་ཉིད་དོ། །")
                  '(512 "IX.40" "ཞེས་རྣམ་པར་ཤེས་པ་ཙམ་དུ་སྟོན་པའི་བསྟན་བཅོས་ལས་འབྱུང་སྟེ།"
                        "དེ་ལྟར་ཤེས་པར་བྱའོ། །")
                  ;; several lines, a question before them
                  '(885 "IX.73" "ཅིའི་ཕྱིར་ཞེ་ན།" "འཁོར་གྱི་དཀྱིལ་འཁོར་རྣམས་སུ་ཡང་། །")
                  '(886 "IX.73" "འབྱོར་པ་ཐམས་ཅད་རབ་ཏུ་སྟོན། །")
                  '(887 "IX.73" "ཞེས་བྱ་བ་ལ་སོ་སོར་རྟོག་པའི་ཡེ་ཤེས་ཀྱིས་སྟོན་པར་བྱེད་དེ།" "ཤིང་དང་ངོ་། །")
                  ;; the last line and the unit one old sentence; the unit
                  ;; ends the sentence
                  '(900 "IX.74" "བྱམས་དང་སྙིང་རྗེ་ཆེན་པོ་དང་། །")
                  '(901 "IX.74" "ཐམས་ཅད་དུས་སུ་ལྡན་པར་རིག །"
                        "ཅེས་བྱ་བ་ནི་མཉམ་པ་ཉིད་ཀྱི་ཡེ་ཤེས་དེ་དུས་ཐམས་ཅད་དུ་ལྡན་པའོ། །")))))
    (should (equal '((215 1 2) (216 3) (511 4 5) (512 6)
                     (885 7) (886 8 9 10) (887 11) (900 12 13 14))
                   (bcat-quotation-test--shape result)))
    (should-not (plist-get result :cases))
    (should (equal '(901) (plist-get result :removed)))))

(ert-deftest bcat-quotation-fused-formula-that-does-not-close ()
  "A unit of formula and explanation that ends neither a clause nor a
sentence („zhes bya ba la … ma bskyed pas na /“, „… sa gzhi dang /“)
belongs to the quotation too, but there is nothing to cut at after it:
the sentence runs on to its old end — named, for him to check."
  (let ((result (bcat-quotation-divide
                 (bcat-quotation-test--sentences
                  '(590 "IX.49" "དགེ་བ་མ་བསགས་དགེ་བ་འཕེལ་བའི་མཆོག་ཏུ་འགྲོ། །")
                  '(591 "IX.49" "ཞེས་བྱ་བ་ལ་བྱང་ཆུབ་སེམས་མ་བསྐྱེད་པས་ན།"
                        "ས་བཅུ་དག་ཏུ་མ་ཞུགས་པ་ནི་དགེ་བ་མ་བསགས་པ་ཞེས་བྱ་སྟེ།"
                        "དགེ་བ་འཕེལ་བར་མཆོག་ཏུ་འགྲོ་བ་ཞེས་བྱའོ། །")
                  '(592 "IX.49" "གོང་དུ་བཤད་ཟིན་ཏོ། །")))))
    (should (equal '((590 1 2 3 4) (592 5)) (bcat-quotation-test--shape result)))
    (should (equal '(fused) (bcat-quotation-test--kinds result)))
    (should (equal 2 (plist-get (car (plist-get result :cases)) :segment))))
  (dolist (text '("ཞེས་བྱ་བས་དཀའ་བ་སྤྱོད་པ་བརྒྱ་ཕྲག་ཇི་སྙེད་ཅིག་བསྟན་ཏེ།"
                  "ཞེས་བྱ་བ་ནི་རིའི་དབང་པོ་ནི་རི་རབ་སྟེ།"
                  "ཞེས་བྱ་བས་བྱེད་པ་གཅིག་པའི་དོན་བསྟན་ཏོ། །" "ཞེས་བྱ་བ་ལ།" "ཞེས་སྨོས་ཏེ།"))
    (should (bcat-quotation--closes-p text)))
  (dolist (text '("ཞེས་བྱ་བ་ལ་བྱང་ཆུབ་སེམས་མ་བསྐྱེད་པས་ན།"
                  "ཞེས་བྱ་བ་ལ་འབྱོར་པ་རིན་པོ་ཆེའི་ས་གཞི་དང་།" "ཞེས་བྱ་བས།"
                  "ཞེས་བྱ་བའི་དོན་བསྟན་པའི་ཕྱིར།"))
    (should-not (bcat-quotation--closes-p text))))

(ert-deftest bcat-quotation-formula-that-leads-on ()
  "Carsten 3.12. (decision B): a formula that does not close but leads on
— „zhes bya ba'i don dang /“, „zhes bya ba'i don bstan pa'i phyir /“,
„zhes bya bas /“ — is one sentence with what follows, up to the next
closing mark: the formula that closes the next quotation („zhes bya ba
smos so / /“) or the verb of saying or showing („… bstan te /“, „…
zhes smos te /“).  Sthiramati IX.5 is one sentence.  The next sentence
begins after the mark."
  (let ((result (bcat-quotation-divide
                 (bcat-quotation-test--sentences
                  '(86 "IX.5" "ཐམས་ཅད་ཆོས་ནི་སངས་རྒྱས་ཏེ། །")
                  '(87 "IX.5" "ཞེས་བྱ་བའི་དོན་དང་།" "དཀར་པོའི་ཆོས་ཀྱི་རང་བཞིན་ཏེ། །")
                  '(88 "IX.5" "ཞེས་བྱ་བའི་དོན་བསྟན་པའི་ཕྱིར།" "སངས་རྒྱས་ཆོས་ཀུན་ཚོགས་པ་འམ། །")
                  '(89 "IX.5" "ཞེས་བྱ་བ་སྨོས་སོ། །")
                  '(90 "IX.5" "དཔག་མེད་དགེ་བ་བསགས་པ་དང་། །")
                  '(91 "IX.5" "ཞེས་བྱ་བས།" "དགེ་བའི་ཚོགས་ཇི་སྙེད་པ་བསྟན་ཏེ།" "བསགས་སོ། །")
                  ;; more than one shad unit up to the mark
                  '(22 "IX.1" "དཔག་མེད་སྒྲིབ་པ་ཟད་པའི་ཕྱིར། །")
                  '(23 "IX.1" "ཞེས་བྱ་བས།" "ཉོན་མོངས་པ་དང་།"
                       "ཤེས་བྱའི་སྒྲིབ་པ་ཇི་ཙམ་སྤངས་པ་བསྟན་ཏེ།" "སྤངས་ཞེས་བྱ་བའི་དོན་ཏོ། །")
                  ;; the next quotation inside a shad unit
                  '(38 "IX.2" "དཔག་མེད་དགེ་བ་བསགས་པ་དང་། །")
                  '(39 "IX.2" "ཞེས་བྱ་བའི་དོན་རྒྱས་པར་བསྟན་པའི་ཕྱིར།" "དགེ་བ་བསགས་ཀུན་ཞེས་སྨོས་ཏེ།"
                       "བསགས་ཞེས་བྱ་བའི་དོན་ཏོ། །")))))
    (should (equal '((86 1 2 3 4 5 6) (90 7 8 9) (91 10)
                     (22 11 12 13 14) (23 15) (38 16 17 18) (39 19))
                   (bcat-quotation-test--shape result)))
    (should-not (plist-get result :cases))
    (should (equal '(87 88 89) (plist-get result :removed))))
  ;; no closing mark follows — another clause, the end of a sentence, a
  ;; question: nothing is guessed.  As before the formula stays with its
  ;; quotation, the next sentence begins after it, the place is named
  ;; with what follows
  (let ((result (bcat-quotation-divide
                 (bcat-quotation-test--sentences
                  '(563 "IX.47" "བུད་མེད་ཉོན་མོངས་མེད་པ་ལྟ། །")
                  '(564 "IX.47" "ཞེས་བྱ་བ་འམ།" "འགྲོ་བ་བཟང་མོ་དག་མཐོང་དུ་ཟིན་ཀྱང་ཉོན་མོངས་པ་མི་སྐྱེ་སྟེ།"
                        "འདོད་ཆགས་མི་སྐྱེའོ་ཞེས་བྱ་བའི་དོན་ཏོ། །")
                  '(610 "IX.49" "རྣམ་པ་ཐམས་ཅད་མཁྱེན་པ་འཐོབ། །")
                  '(611 "IX.49" "ཅེས་བཤད་པ་ལྟར་ན།" "བྱང་ཆུབ་དེ་རྙེད་པར་དཀའ་བ་ཡིན་ནོ། །")
                  '(355 "IX.25" "དཔེར་ན་མིག་ལ་རབ་རིབ་ཞི་བ་དེ་ཡོད་པ། །")
                  '(356 "IX.25" "ཞེས་ཀྱང་མི་བརྗོད།" "མེད་པ་ཞེས་ཀྱང་མི་བརྗོད།"
                        "ཇི་ལྟར་ཡོད་པ་ཞེས་ཀྱང་མི་བརྗོད་ཅེ་ན།"
                        "རབ་རིབ་ཀྱི་དངོས་པོར་གྱུར་པ་མ་ཡིན་པའི་ཕྱིར་རོ། །")))))
    (should (equal '((563 1 2) (564 3 4) (610 5 6) (611 7) (355 8 9) (356 10 11 12))
                   (bcat-quotation-test--shape result)))
    (should (equal '(leads-on leads-on leads-on) (bcat-quotation-test--kinds result)))
    (should (equal '(2 6 9) (mapcar (lambda (c) (plist-get c :segment)) (plist-get result :cases))))
    (should (string-prefix-p "འགྲོ་བ་བཟང་མོ་" (plist-get (car (plist-get result :cases)) :next))))
  ;; the marks
  (dolist (text '("ཞེས་བྱ་བ་སྨོས་སོ། །" "དགེ་བ་བསགས་ཀུན་ཞེས་སྨོས་ཏེ།" "དགེ་བའི་ཚོགས་ཇི་སྙེད་པ་བསྟན་ཏེ།"
                  "བྱེད་པ་གཅིག་པའི་དོན་བསྟན་ཏོ། །" "ཚིག་གཉིས་སུ་སྦྱར་ཏེ།" "ཞེས་གསུངས་སོ། །"))
    (should (bcat-quotation--closing-mark-p text)))
  (dolist (text '("ཉོན་མོངས་པ་དང་།" "ཉོན་མོངས་པ་མི་སྐྱེ་སྟེ།" "རྙེད་པར་དཀའ་བ་ཡིན་ནོ། །"
                  "མེད་པ་ཞེས་ཀྱང་མི་བརྗོད།" "སྨོས་ཏེ།"))
    (should-not (bcat-quotation--closing-mark-p text)))
  (dolist (text '("ཞེས་བྱ་བ་ལ།" "ཅེས་བྱ་བ་ནི།" "ཞེས་སྨོས་ཏེ།" "ཞེས་གསུངས་སོ། །" "ཞེས་བྱའོ། །"
                  "ཞེས་གསུངས་པའི་ཕྱིར་ཏེ།" "ཞེས་བྱ་སྟེ།"))
    (should (bcat-quotation--closing-p text)))
  (dolist (text '("ཞེས་བྱ་བའི་དོན་དང་།" "ཞེས་བྱ་བའི་དོན་རྒྱས་པར་བསྟན་པའི་ཕྱིར།" "ཞེས་བྱ་བ་འམ།"
                  "ཅེས་བཤད་པ་ལྟར་ན།" "ཞེས་བྱ་བས།"))
    (should-not (bcat-quotation--closing-p text))))

(ert-deftest bcat-quotation-sentence-end-before-the-quotation ()
  "A sentence of prose that ends right before the quotation and happens
to be as long as its line („'dis ni shes rab dang ldan par bstan to /
/“, nine syllables, before a line of nine: Sthiramati IX.8, 161/162) is
no line of it — found 3.12.: the first run had made it one sentence with
the quotation.  The place is named.  A verse with the end of a sentence
inside it (IX.61: „… tha dad do / /“ its second line) stays whole."
  (let ((result (bcat-quotation-divide
                 (bcat-quotation-test--sentences
                  '(161 "IX.8" "འདིས་ནི་ཤེས་རབ་དང་ལྡན་པར་བསྟན་ཏོ། །")
                  '(162 "IX.8" "འགྲོ་བ་ཀུན་ལ་སྙིང་བརྩེས་ཕ་རོལ་སོང་། །")
                  '(163 "IX.8" "ཞེས་བྱ་བས།" "སྙིང་རྗེ་མཐར་ཕྱིན་པ་བསྟན་ཏེ།"
                        "སྙིང་རྗེས་ཕ་རོལ་སོང་ཞེས་བྱའོ། །")))))
    (should (equal '((161 1) (162 2 3 4) (163 5)) (bcat-quotation-test--shape result)))
    (should (equal '(ended) (bcat-quotation-test--kinds result)))
    (should (equal 1 (plist-get (car (plist-get result :cases)) :segment))))
  (let ((result (bcat-quotation-divide
                 (bcat-quotation-test--sentences
                  '(769 "IX.61" "རྫོགས་པའི་ཁམས་རྣམས་ཐམས་ཅད་དུ། །")
                  '(770 "IX.61" "མང་པོ་ཡོངས་སྡུད་ཐ་དད་དོ། །")
                  '(771 "IX.61" "ཞིང་དང་མིང་དུ་སྐུ་རྣམས་དང་། །")
                  '(772 "IX.61" "ཆོས་ལ་རྫོགས་ལོངས་སྤྱོད་བྱེད་པས། །")
                  '(773 "IX.61" "ཅེས་བྱ་བ་སྨོས་ཏེ།" "ཐ་དད་པའོ། །")))))
    (should (equal '((769 1 2 3 4 5) (773 6)) (bcat-quotation-test--shape result)))
    (should-not (plist-get result :cases))))

(ert-deftest bcat-quotation-formula-words ()
  "A formula is clear when its shad unit has nothing but the words of a
formula — however long: „zhes bya ba la sogs pa tshigs su bcad pa gnyis
smos te /“, „zhes bya ba'i don rgya cher bshad pa'i phyir /“.  „shes bya
ba“ after a line is the formula; „shes bya'i sgrib pa“ (the knowable) is
none."
  (dolist (text '("ཞེས་བྱ་བ་ལ།" "ཅེས་བྱ་བ་ལ།" "ཞེས་སྨོས་ཏེ།" "ཞེས་བྱ་བ་སྨོས་ཏེ།" "ཞེས་གསུངས་སོ། །"
                  "ཞེས་བྱ་བ་ལ་སོགས་པ་ཚིགས་སུ་བཅད་པ་གཉིས་སྨོས་ཏེ།"
                  "ཞེས་བྱ་བའི་དོན་རྒྱ་ཆེར་བཤད་པའི་ཕྱིར།" "ཞེས་བྱ་བའི་དོན་ཏོ། །" "ཤེས་བྱ་བ་ལ།"))
    (should (bcat-quotation--formula-p text))
    (should (bcat-quotation--clear-formula-p text)))
  (dolist (text '("ཞེས་བྱ་བ་ནི་སངས་རྒྱས་སོ། །" "ཞེས་བྱ་བས་ཚེའི་ཀུན་ནས་ཉོན་མོངས་པ་ལས་སྐྱོབ་པར་སྟོན་ཏེ།"))
    (should (bcat-quotation--formula-p text))
    (should-not (bcat-quotation--clear-formula-p text)))
  (dolist (text '("ཤེས་བྱའི་སྒྲིབ་པའི་ས་བོན་ནོ། །" "དེའི་ཕྱིར།" "ཞེ་ན།"))
    (should-not (bcat-quotation--formula-p text))))

(ert-deftest bcat-quotation-length-of-a-line ()
  "A line that ends in a syllable with the final particle („ston pa'o“)
is found both ways in a verse — counted as written („rnam par rig pa ma
rig pa'o“ beside lines of seven) and with one more („rtag tu thogs pa
med pa'o“ beside lines of seven): both lengths are its.  „la'ang“
within a line is one syllable."
  (should (equal '(7) (bcat-quotation--lengths "རྟག་ཏུ་མྱ་ངན་འདས་སྟོན་པ། །")))
  (should (equal '(6 7) (bcat-quotation--lengths "རྟག་ཏུ་ཐོགས་པ་མེད་པའོ། །")))
  (should (equal '(7 8) (bcat-quotation--lengths "རྣམ་པར་རིག་པ་མ་རིག་པའོ། །")))
  (should (equal '(7) (bcat-quotation--lengths "བྱ་བ་གྲུབ་པ་དག་ཀྱང་ངོ་། །")))
  (should (equal '(9) (bcat-quotation--lengths "ཞི་བར་མངོན་དགའི་འགྲོ་ལའང་ཐུགས་རྗེ་ཅན། །")))
  (let ((result (bcat-quotation-divide
                 (bcat-quotation-test--sentences
                  '(542 "IX.46" "ཡེ་ཤེས་དང་ནི་ལས་ཀུན་ཀྱང་། །")
                  '(543 "IX.46" "རྟག་ཏུ་ཐོགས་པ་མེད་པའོ། །")
                  '(544 "IX.46" "ཞེས་བྱ་བ་ལ།" "འབྱོར་པ་གཉིས་སོ། །")
                  '(551 "IX.47" "རྣམ་སྨིན་ས་བོན་ཐམས་ཅད་ལ། །")
                  '(552 "IX.47" "ལེན་པ་དག་དང་དེ་ཡི་གནས། །")
                  '(553 "IX.47" "རྣམ་པར་རིག་པ་མ་རིག་པའོ། །")
                  '(554 "IX.47" "ཞེས་གསུངས་པའི་ཕྱིར་ཏེ།" "གནས་གཞན་དུ་གྱུར་ཏོ། །")))))
    (should (equal '((542 1 2 3) (544 4) (551 5 6 7 8) (554 9))
                   (bcat-quotation-test--shape result)))
    (should-not (plist-get result :cases))))

(ert-deftest bcat-quotation-section-begins-inside-a-quotation ()
  "Carsten 3.12. (decision C): where a Section begins in the middle of a
quotation — between two of its lines, or between the lines and the
formula (the script took a later line for the beginning of the verse) —,
the quotation is one sentence all the same, and the Section begins
where that sentence begins: its segments carry the label of the later
Section, and the result names the move (:moved, each LABEL, the segment
it began with, the segment it begins with now)."
  ;; between the lines and the formula, in a chain (Sthiramati IX.5/IX.6)
  (let* ((result (bcat-quotation-divide
                  (bcat-quotation-test--sentences
                   '(91 "IX.5" "སངས་རྒྱས་ཞེས་བྱའོ། །")
                   '(92 "IX.5" "ཆོས་ནི་གང་ཡང་ཡོད་མ་ཡིན། །")
                   '(93 "IX.5" "ཞེས་བྱ་བ་དང་།" "དེས་ཀྱང་དེ་ནི་བསྟན་མ་ཡིན། །")
                   '(94 "IX.6" "ཞེས་བྱ་བའི་དོན་བསྟན་པའི་ཕྱིར།" "ཡང་ན་ཆོས་ཀུན་བྲལ་བ་སྟེ། །")
                   '(95 "IX.6" "ཞེས་སྨོས་ཏེ།" "ཆོས་ཀུན་དང་བྲལ་བ་ཞེས་བྱའོ། །")))))
    (should (equal '((91 1) (92 2 3 4 5 6 7) (95 8)) (bcat-quotation-test--shape result)))
    (should (equal '("IX.5" "IX.6" "IX.6")
                   (mapcar (lambda (s) (plist-get s :section-label)) (plist-get result :sentences))))
    (should (equal '(("IX.6" 5 2)) (plist-get result :moved)))
    (should-not (plist-get result :cases)))
  ;; between two lines (IX.78/80) — and where the line before the Section
  ;; is a syllable shorter (IX.46/47: „… 'gyur ro“)
  (let ((result (bcat-quotation-divide
                 (bcat-quotation-test--sentences
                  '(942 "IX.78" "རྙེད་པའི་མཆོག་གོ། །")
                  '(943 "IX.78" "དེ་ལྟར་བསྟན་པའི་ཕྱིར།" "ལྕི་བ་དང་ནི་རིང་བ་དང་། །")
                  '(944 "IX.78" "མཚན་མ་དག་གིས་བརྩོན་འགྲུས་མཐོང་། །")
                  '(945 "IX.80" "བྱང་ཆུབ་སེམས་དཔའ་ང་རྒྱལ་ཅན། །")
                  '(946 "IX.80" "བྱང་ཆུབ་ལས་ནི་རིང་ཞེས་བྱ། །")
                  '(947 "IX.80" "ཞེས་སྨོས་ཏེ།" "རིང་པོར་མཐོང་ངོ་། །")
                  '(546 "IX.86" "ཐོགས་པ་མེད་པར་འགྱུར་བ་ཞེས་བྱའོ། །")
                  '(547 "IX.86" "རྟེན་ཀྱང་གཞན་དུ་གྱུར་ན་ནི། །")
                  '(548 "IX.87" "འབྱོར་པ་དམ་པ་ཐོབ་པར་འགྱུར་རོ། །")
                  '(549 "IX.87" "ཞེས་བྱ་བ་ལ།" "ཀུན་གཞི་ལ་བྱའོ། །")))))
    (should (equal '((942 1) (943 2 3 4 5 6 7) (947 8) (546 9) (547 10 11 12) (549 13))
                   (bcat-quotation-test--shape result)))
    (should (equal '(("IX.80" 5 2) ("IX.87" 11 10)) (plist-get result :moved)))
    (should (equal "IX.80" (plist-get (nth 1 (plist-get result :sentences)) :section-label)))
    (should-not (plist-get result :cases)))
  ;; the Section before would be left without a sentence (Sthiramati
  ;; IX.42/43: the label is at the wrong line) — nothing is moved, the
  ;; lines stay on their sides, the place is named
  (let ((result (bcat-quotation-divide
                 (bcat-quotation-test--sentences
                  '(513 "IX.41" "འགལ་བ་མེད་དོ། །")
                  '(514 "IX.42" "ཡིད་ཀྱང་གཞན་དུ་གྱུར་ན་ནི། །")
                  '(515 "IX.43" "འབྱོར་པ་དམ་པ་ཐོབ་པར་འགྱུར། །")
                  '(516 "IX.43" "ཞེས་བྱ་བ་ལ།" "ཉོན་མོངས་པའི་ཡིད་ལ་བྱའོ། །")))))
    (should (equal '((513 1) (514 2) (515 3 4) (516 5)) (bcat-quotation-test--shape result)))
    (should-not (plist-get result :moved))
    (should (equal '(section) (bcat-quotation-test--kinds result)))
    (let ((case (car (plist-get result :cases))))
      (should (equal 3 (plist-get case :segment)))
      (should (equal "IX.42" (plist-get case :empties)))
      (should (equal "ཡིད་ཀྱང་གཞན་དུ་གྱུར་ན་ནི། །" (plist-get case :before)))))
  ;; so with a formula at the beginning of a Section whose only line is
  ;; all the Section before has
  (let ((result (bcat-quotation-divide
                 (bcat-quotation-test--sentences
                  '(93 "IX.7" "སངས་རྒྱས་ཉིད་ནི་སྐྱབས་ཀྱི་མཆོག །")
                  '(94 "IX.8" "ཞེས་བྱ་བའི་དོན་བསྟན་པའི་ཕྱིར།" "དེ་སྐད་སྨོས་སོ། །")))))
    (should (equal '((93 1) (94 2 3)) (bcat-quotation-test--shape result)))
    (should (equal '(section) (bcat-quotation-test--kinds result)))
    (should (equal "IX.7" (plist-get (car (plist-get result :cases)) :empties))))
  ;; a sentence that ends before the first line of the Section is none of
  ;; its lines
  (let ((result (bcat-quotation-divide
                 (bcat-quotation-test--sentences
                  '(834 "IX.81" "དེ་ལྟར་རིག་པར་བྱའོ། །")
                  '(835 "IX.81" "བྱ་བ་སྒྲུབ་པའི་ཡེ་ཤེས་སོ། །")
                  '(836 "IX.82" "མེ་ལོང་ཡེ་ཤེས་ང་ཡིར་མེད། །")
                  '(837 "IX.82" "ཅེས་བྱ་བ་ལ།" "ང་ཡིར་མེད་པའོ། །")))))
    (should (equal '((834 1) (835 2) (836 3 4) (837 5)) (bcat-quotation-test--shape result)))
    (should-not (plist-get result :moved))
    (should-not (plist-get result :cases)))
  ;; analysed sentences on one side: nothing changes
  (let ((result (bcat-quotation-divide
                 (bcat-quotation-test--sentences
                  '(942 "IX.78" "རྙེད་པའི་མཆོག་གོ། །")
                  '(944 "IX.78" "མཚན་མ་དག་གིས་བརྩོན་འགྲུས་མཐོང་། །")
                  '(945 "IX.80" "བྱང་ཆུབ་སེམས་དཔའ་ང་རྒྱལ་ཅན། །")
                  '(947 "IX.80" "ཞེས་སྨོས་ཏེ།" "རིང་པོར་མཐོང་ངོ་། །"))
                 '(945 947))))
    (should (equal '((942 1) (944 2) (945 3) (947 4 5)) (bcat-quotation-test--shape result)))
    (should-not (plist-get result :moved))
    (should (memq 'protected (bcat-quotation-test--kinds result)))))

(ert-deftest bcat-quotation-lines-without-formula ()
  "Lines of a verse with no formula after them (the verse at the end of
a part) stay together: one sentence.  Two sentences of prose that happen
to have the same length are not a verse — named, not joined."
  (let ((result (bcat-quotation-divide
                 (bcat-quotation-test--sentences
                  '(1 "IX.1" "དེ་ལ་འདི་སྐད་ཅེས་བྱ་སྟེ།" "བཟོ་དང་སྐྱེ་དང་བྱང་ཆུབ་ཆེ། །")
                  '(2 "IX.1" "རྟག་ཏུ་མྱ་ངན་འདས་སྟོན་པ། །")
                  '(3 "IX.1" "སངས་རྒྱས་སྤྲུལ་པའི་སྐུ་འདི་ནི། །")
                  '(4 "IX.1" "དེ་ལྟར་བཤད་པ་ཡིན་ནོ་ཞེས་བྱ་བར་སྦྱར་རོ། །")
                  '(5 "IX.2" "སེམས་ཅན་གྱི་ཁམས་ཀྱི་མཐའ་གར་ཐུག་པ་དེར་སངས་རྒྱས་ཀྱི་ཡེ་ཤེས་ཀྱང་ཐུག་གོ། །")
                  '(6 "IX.2" "སེམས་ཅན་གྱི་ཁམས་ཀྱི་མཐའ་གར་མེད་པ་དེར་སངས་རྒྱས་ཀྱི་ཡེ་ཤེས་ཀྱང་མེད་དོ། །")))))
    (should (equal '((1 1 2 3 4) (4 5) (5 6) (6 7)) (bcat-quotation-test--shape result)))
    (should (equal '(lines) (bcat-quotation-test--kinds result)))
    (should (equal 5 (plist-get (car (plist-get result :cases)) :sent-num)))))

(ert-deftest bcat-quotation-protected ()
  "Sentences that are analysed are not divided anew: the place is named,
nothing changes there.  A root verse the source has with it (:VERSE:) is
never part of a quotation sentence."
  (let* ((sentences (apply #'bcat-quotation-test--sentences bcat-quotation-test--ix64))
         (result (bcat-quotation-divide sentences '(800))))
    (should (equal (mapcar (lambda (s) (cons (plist-get s :sent-num) (mapcar #'car (plist-get s :segs))))
                           sentences)
                   (bcat-quotation-test--shape result)))
    (should (equal '(protected) (bcat-quotation-test--kinds result)))
    (should (equal 802 (plist-get (car (plist-get result :cases)) :sent-num))))
  (let* ((sentences (bcat-quotation-test--sentences
                     '(1 "XI.15" "ཇི་ལྟར་སྒྱུ་མ་དེ་བཞིན་དུ། །")
                     '(2 "XI.15" "ཞེས་བྱ་བ་ལ།" "སྒྱུ་མ་ལྟ་བུའོ། །")))
         (verse (cons (append (car sentences) '(:verse "XI.15")) (cdr sentences)))
         (result (bcat-quotation-divide verse)))
    (should (equal '((1 1) (2 2 3)) (bcat-quotation-test--shape result)))))

(ert-deftest bcat-quotation-decided-sentences-stay ()
  "Carsten 3.12. (on the list to check): what he has decided by hand is
his.  A sentence named as DECIDED stays as it is — also where the rule
alone would divide otherwise: „… lta / / zhes bya ba 'am / … zhes bya
ba'i don to / /“ is ONE sentence (the formula leads on, no closing mark
follows: the rule ends the sentence at it) —, and a place in it is not
named again (two sentences of prose of one length; a sentence end one
syllable shorter than the line after it).  What is not decided is
divided and named as ever."
  (let* ((sentences (bcat-quotation-test--sentences
                     '(562 "IX.47" "འདི་ནི་འབྱོར་པ་དམ་པ་ཐོབ་པ་རྣམ་པ་གཅིག་གོ། །")
                     '(563 "IX.47" "བུད་མེད་ཉོན་མོངས་མེད་པ་ལྟ། །" "ཞེས་བྱ་བ་འམ།"
                           "ཉོན་མོངས་པ་མི་སྐྱེ་སྟེ།" "འདོད་ཆགས་མི་སྐྱེའོ་ཞེས་བྱ་བའི་དོན་ཏོ། །")
                     '(565 "IX.47" "འདིས་ནི་འབྱོར་པ་དམ་པ་ཐོབ་པ་རྣམ་པ་གཉིས་སོ། །")
                     '(95 "IX.6" "སེམས་ཅན་གྱི་ཁམས་ཀྱི་མཐའ་གར་ཐུག་པ་དེར་སངས་རྒྱས་ཀྱི་ཡེ་ཤེས་ཀྱང་ཐུག་གོ། །")
                     '(96 "IX.6" "སེམས་ཅན་གྱི་ཁམས་ཀྱི་མཐའ་གར་མེད་པ་དེར་སངས་རྒྱས་ཀྱི་ཡེ་ཤེས་ཀྱང་མེད་དོ། །")
                     '(716 "IX.57" "འདིས་ནི་རྒྱུའི་དོན་བསྟན་ཏོ། །")
                     '(717 "IX.57" "རྣམ་པ་ཀུན་དུ་སེམས་ཅན་དོན། །" "གཉིས་བསྐྱེད་མི་ཟད་འབྲས་བུའོ། །"
                           "ཞེས་བྱ་བ་ལ།")
                     '(719 "IX.57" "འབྲས་བུ་ནི་མི་ཟད་པའོ། །")))
         (as-it-is (mapcar (lambda (s) (cons (plist-get s :sent-num) (mapcar #'car (plist-get s :segs))))
                           sentences))
         (alone (bcat-quotation-divide sentences))
         (decided (bcat-quotation-divide sentences nil '(563 95 716)))
         (one (bcat-quotation-divide sentences nil '(95))))
    ;; the rule alone
    (should (equal '(leads-on number lines uneven) (bcat-quotation-test--kinds alone)))
    (should (equal '(563 2 3) (assq 563 (bcat-quotation-test--shape alone))))
    (should (equal '(720 4 5) (assq 720 (bcat-quotation-test--shape alone))))
    ;; with his decisions
    (should (equal as-it-is (bcat-quotation-test--shape decided)))
    (should-not (plist-get decided :cases))
    (should (= 0 (plist-get decided :changed)))
    (should-not (plist-get decided :removed))
    ;; only what is decided is held
    (should (equal '(leads-on number uneven) (bcat-quotation-test--kinds one)))
    (should (equal '(563 2 3) (assq 563 (bcat-quotation-test--shape one))))))

(ert-deftest bcat-quotation-twice-is-once ()
  "Dividing what is divided changes nothing."
  (let* ((once (bcat-quotation-divide
                (apply #'bcat-quotation-test--sentences bcat-quotation-test--ix64)))
         (twice (bcat-quotation-divide (plist-get once :sentences))))
    (should (equal (bcat-quotation-test--shape once) (bcat-quotation-test--shape twice)))
    (should-not (plist-get twice :cases))
    (should (= 0 (plist-get twice :changed)))
    (should (= 3 (plist-get once :changed))))
  ;; so with a formula that leads on, a unit of formula and explanation,
  ;; a Section that begins inside a quotation
  (let* ((once (bcat-quotation-divide
                (bcat-quotation-test--sentences
                 '(90 "IX.5" "དཔག་མེད་དགེ་བ་བསགས་པ་དང་། །")
                 '(91 "IX.5" "ཞེས་བྱ་བས།" "དགེ་བའི་ཚོགས་ཇི་སྙེད་པ་བསྟན་ཏེ།" "བསགས་སོ། །")
                 '(92 "IX.5" "ཆོས་ནི་གང་ཡང་ཡོད་མ་ཡིན། །")
                 '(93 "IX.5" "ཞེས་བྱ་བ་དང་།" "དེས་ཀྱང་དེ་ནི་བསྟན་མ་ཡིན། །")
                 '(94 "IX.6" "ཞེས་བྱ་བའི་དོན་བསྟན་པའི་ཕྱིར།" "ཡང་ན་ཆོས་ཀུན་བྲལ་བ་སྟེ། །")
                 '(95 "IX.6" "ཞེས་སྨོས་ཏེ།" "ཆོས་ཀུན་དང་བྲལ་བ་ཞེས་བྱའོ། །")
                 '(215 "IX.20" "རི་ཡི་དབང་པོ་ལྟ་བུ་ཡིན། །")
                 '(216 "IX.20" "ཞེས་བྱ་བ་ནི་རིའི་དབང་པོ་ནི་རི་རབ་སྟེ།" "དེ་དང་འདྲའོ། །")
                 '(590 "IX.49" "དགེ་བ་མ་བསགས་དགེ་བ་འཕེལ་བའི་མཆོག་ཏུ་འགྲོ། །")
                 '(591 "IX.49" "ཞེས་བྱ་བ་ལ་བྱང་ཆུབ་སེམས་མ་བསྐྱེད་པས་ན།"
                       "དགེ་བ་འཕེལ་བར་མཆོག་ཏུ་འགྲོ་བ་ཞེས་བྱའོ། །")
                 '(563 "IX.47" "བུད་མེད་ཉོན་མོངས་མེད་པ་ལྟ། །")
                 '(564 "IX.47" "ཞེས་བྱ་བ་འམ།" "ཉོན་མོངས་པ་མི་སྐྱེའོ་ཞེས་བྱ་བའི་དོན་ཏོ། །"))))
         (twice (bcat-quotation-divide (plist-get once :sentences))))
    (should (equal '((90 1 2 3) (91 4) (92 5 6 7 8 9 10) (95 11) (215 12 13) (216 14)
                     (590 15 16 17) (563 18 19) (564 20))
                   (bcat-quotation-test--shape once)))
    (should (equal '(("IX.6" 8 5)) (plist-get once :moved)))
    (should (equal (bcat-quotation-test--shape once) (bcat-quotation-test--shape twice)))
    (should (equal (mapcar (lambda (s) (plist-get s :section-label)) (plist-get once :sentences))
                   (mapcar (lambda (s) (plist-get s :section-label)) (plist-get twice :sentences))))
    (should (= 0 (plist-get twice :changed)))
    (should-not (plist-get twice :moved))
    ;; what is his to check stays named
    (should (equal '(fused leads-on) (bcat-quotation-test--kinds once)))
    (should (equal '(fused leads-on) (bcat-quotation-test--kinds twice))))
  ;; … and is named the first time already: two sentences of prose of one
  ;; length, the first of them a sentence of its own only through the
  ;; division (found 3.12. at Sthiramati IX.6, 243/244: the second run
  ;; named a place the first one had not)
  (let* ((once (bcat-quotation-divide
                (bcat-quotation-test--sentences
                 '(94 "IX.6" "ཡང་ན་ཆོས་ཀུན་བྲལ་བ་སྟེ། །")
                 '(95 "IX.6" "ཞེས་སྨོས་ཏེ།" "ཆོས་ཀུན་དང་བྲལ་བ་ཞེས་བྱ་བའི་དོན་ཏོ། །")
                 '(96 "IX.6" "སངས་རྒྱས་ཀྱི་ཆོས་ཐམས་ཅད་དང་ལྡན་པའོ། །"))))
         (twice (bcat-quotation-divide (plist-get once :sentences))))
    (should (equal '((94 1 2) (95 3) (96 4)) (bcat-quotation-test--shape once)))
    (should (equal (bcat-quotation-test--shape once) (bcat-quotation-test--shape twice)))
    (should (equal '(lines) (bcat-quotation-test--kinds twice)))
    (should (equal '(lines) (bcat-quotation-test--kinds once)))
    (should (equal 3 (plist-get (car (plist-get once :cases)) :segment)))))

;; ----------------------------------------------------------------------------
;; The cascade file
;; ----------------------------------------------------------------------------

(defconst bcat-quotation-test--cascade
  (concat "#+TITLE: Sthiramati — CAT-Quelle\n"
          "#+TIBETAN_LAYOUT: cascade\n"
          "#+CAT_TEMPLATE: commentary\n"
          "#+TIBETAN_TARGET_LANG: en\n\n"
          "# von Hand: eine Anmerkung, die bleibt\n"
          "* Tibetan Text\n"
          "** Section IX.63\n"
          ":PROPERTIES:\n:LOPEZ_SECTION: 63\n:END:\n"
          "*** Sentence 797\n"
          "**** Segment 1880\n:PROPERTIES:\n:FOLIO: D137a7\n:END:\nསྔ་མ་བཤད་ཟིན་ཏོ། །\n\n"
          "** Section IX.64\n"
          ":PROPERTIES:\n:LOPEZ_SECTION: 64\n:END:\n"
          "*** Sentence 798\n"
          "**** Segment 1881\n:PROPERTIES:\n:FOLIO: D137b1\n:END:\nསྤྲུལ་པའི་སྐུ་ལ་གཞན་གྱི་དོན་ཇི་ལྟར་ཉེ་བར་གནས་ཤེ་ན།\n\n"
          "**** Segment 1882\n:PROPERTIES:\n:FOLIO: D137b1\n:END:\nདེའི་ཕྱིར།\n\n"
          "**** Segment 1883\n:PROPERTIES:\n:FOLIO: D137b1\n:END:\nབཟོ་དང་སྐྱེ་དང་བྱང་ཆུབ་ཆེ། །\n\n"
          "*** Sentence 799\n"
          "**** Segment 1884\n:PROPERTIES:\n:FOLIO: D137b1\n:END:\nརྟག་ཏུ་མྱ་ངན་འདས་སྟོན་པ། །\n\n"
          "*** Sentence 800\n"
          "**** Segment 1885\n:PROPERTIES:\n:FOLIO: D137b1\n:END:\nསངས་རྒྱས་སྤྲུལ་པའི་སྐུ་འདི་ནི། །\n\n"
          "*** Sentence 801\n"
          "**** Segment 1886\n:PROPERTIES:\n:FOLIO: D137b1\n:END:\nརྣམ་པར་གྲོལ་བའི་ཐབས་ཆེན་པོ། །\n\n"
          "*** Sentence 802\n"
          "**** Segment 1887\n:PROPERTIES:\n:FOLIO: D137b2\n:END:\nཞེས་སྨོས་ཏེ།\n\n"
          "**** Segment 1888\n:PROPERTIES:\n:FOLIO: D137b2\n:END:\nསྤྲུལ་པའི་སྐུ་འདིས་རྟག་ཏུ་བཟོ་སྟོན་ཏོ། །\n\n"
          "*** Sentence 803\n"
          "**** Segment 1889\n:PROPERTIES:\n:FOLIO: D137b3\n:END:\nརི་ཡི་དབང་པོ་ལྟ་བུ་ཡིན། །\n\n"
          "*** Sentence 804\n"
          "**** Segment 1890\n:PROPERTIES:\n:FOLIO: D137b3\n:END:\nཞེས་བྱ་བ་ནི་རིའི་དབང་པོ་ནི་རི་རབ་སྟེ།\n\n"
          "**** Segment 1891\n:PROPERTIES:\n:FOLIO: D137b3\n:END:\nདེ་དང་འདྲའོ། །\n")
  "A commentary cascade as savbh-prep.py made it: IX.64 pāda by pāda.")

(defmacro bcat-quotation-test--with-cascade (&rest body)
  "FILE: the cascade Sthiramati/savbh-cat.org in the fresh directory DIR."
  (declare (indent 0))
  `(let* ((dir (file-name-as-directory (make-temp-file "bcat-quotation-" t)))
          (file (expand-file-name "Sthiramati/savbh-cat.org" dir))
          (coding-system-for-write 'utf-8-unix))
     (unwind-protect
         (progn
           (make-directory (expand-file-name "Sthiramati" dir) t)
           (with-temp-file file (insert bcat-quotation-test--cascade))
           ,@body)
       (delete-directory dir t))))

(defun bcat-quotation-test--text (file)
  (with-temp-buffer (insert-file-contents file) (buffer-string)))

(defun bcat-quotation-test--without-sentence-headings (text)
  (replace-regexp-in-string "^\\*\\*\\* Sentence [0-9]+\n" "" text))

(ert-deftest bcat-quotation-plan-changes-nothing ()
  "The plan for a cascade file: what would change, the cases — and the
file as it was."
  (bcat-quotation-test--with-cascade
    (let* ((before (bcat-quotation-test--text file))
           (plan (bcat-quotation-plan file)))
      (should (equal before (bcat-quotation-test--text file)))
      (should (equal '((797 1880) (798 1881) (799 1882 1883 1884 1885 1886 1887) (802 1888)
                       (803 1889 1890) (804 1891))
                     (bcat-quotation-test--shape plan)))
      (should-not (plist-get plan :cases))
      (should-not (file-exists-p (expand-file-name "Sthiramati/archiv" dir))))))

(ert-deftest bcat-quotation-resentence-file ()
  "Dividing the cascade anew: only the lines „*** Sentence N“ move — the
segments, their numbers, folios and text, the Sections, his notes stay
byte for byte.  Before anything is written the file is copied to archiv/
beside it, with date and time in the name.  A second time: nothing to
do, nothing written, no second copy."
  (bcat-quotation-test--with-cascade
    (let* ((before (bcat-quotation-test--text file))
           (plan (bcat-quotation-resentence-file file))
           (after (bcat-quotation-test--text file))
           (copies (directory-files (expand-file-name "Sthiramati/archiv" dir) t "\\.org\\'")))
      (should (= 5 (plist-get plan :changed)))
      (should (equal (bcat-quotation-test--without-sentence-headings before)
                     (bcat-quotation-test--without-sentence-headings after)))
      (should (equal '("797" "798" "799" "802" "803" "804")
                     (let ((out '()) (start 0))
                       (while (string-match "^\\*\\*\\* Sentence \\([0-9]+\\)$" after start)
                         (push (match-string 1 after) out)
                         (setq start (match-end 0)))
                       (nreverse out))))
      ;; each heading right before the first segment of its sentence
      (should (string-match-p "^\\*\\*\\* Sentence 798\n\\*\\*\\*\\* Segment 1881$" after))
      (should (string-match-p "^\\*\\*\\* Sentence 799\n\\*\\*\\*\\* Segment 1882$" after))
      (should (string-match-p "^\\*\\*\\* Sentence 802\n\\*\\*\\*\\* Segment 1888$" after))
      (should (string-match-p "^\\*\\*\\* Sentence 803\n\\*\\*\\*\\* Segment 1889$" after))
      (should (string-match-p "^\\*\\*\\* Sentence 804\n\\*\\*\\*\\* Segment 1891$" after))
      (should (string-match-p "སྟོན་པ། །\n\n\\*\\*\\*\\* Segment 1885$" after))
      ;; the copy: the file as it was
      (should (= 1 (length copies)))
      (should (string-match-p "\\`savbh-cat [0-9]\\{4\\}-[0-9]\\{2\\}-[0-9]\\{2\\} [0-9]\\{4\\}\\.org\\'"
                              (file-name-nondirectory (car copies))))
      (should (equal before (bcat-quotation-test--text (car copies))))
      ;; what the tool reads now
      (should (equal '(1882 1883 1884 1885 1886 1887)
                     (mapcar #'car (plist-get (bcat-sentence--sentence 799 file) :segs))))
      (should-not (bcat-sentence--sentence 800 file))
      ;; once more
      (let ((again (bcat-quotation-resentence-file file)))
        (should (= 0 (plist-get again :changed)))
        (should (equal after (bcat-quotation-test--text file)))
        (should (= 1 (length (directory-files (expand-file-name "Sthiramati/archiv" dir) t "\\.org\\'"))))))))

(ert-deftest bcat-quotation-analysed-section-stays ()
  "A Section whose commentary document is analysed is not divided anew
\(its analysis goes by the sentences as they were) — unless it is named:
then it is, and its document has to be fetched again."
  (bcat-quotation-test--with-cascade
    (make-directory (expand-file-name "Sthiramati/analysis" dir) t)
    (with-temp-file (expand-file-name "Sthiramati/analysis/comm-IX.64-savbh.org" dir)
      (insert "#+TITLE: MSA IX.64 Sthiramati\n\n* Text\n* Philology\n** Sentence 798\n"
              "*** Segment 1881\n⟦1881⟧ If one asks how the benefit of others is present in the emanation body:\n"))
    (let ((plan (bcat-quotation-plan file)))
      (should (= 0 (plist-get plan :changed)))
      (should (equal '(protected protected) (bcat-quotation-test--kinds plan)))
      (should (equal '("IX.64") (plist-get plan :protected))))
    (let ((plan (bcat-quotation-plan file '("IX.64"))))
      (should (= 5 (plist-get plan :changed)))
      (should-not (plist-get plan :cases))
      (should (equal '("IX.64") (plist-get plan :refetch))))
    ;; a document without analysis (the rump) protects nothing
    (with-temp-file (expand-file-name "Sthiramati/analysis/comm-IX.64-savbh.org" dir)
      (insert "#+TITLE: MSA IX.64 Sthiramati\n\n* Text\n* Philology\n** Sentence 798\n*** Segment 1881\n"))
    (let ((plan (bcat-quotation-plan file)))
      (should (= 5 (plist-get plan :changed)))
      (should-not (plist-get plan :protected)))))

(defconst bcat-quotation-test--segment
  "**** Segment %d\n:PROPERTIES:\n:FOLIO: D109a5\n:END:\n%s\n"
  "A segment of the cascade: its number, its text.")

(defun bcat-quotation-test--cascade-sections (moved)
  "A cascade in which Section IX.6 begins inside a quotation (Sthiramati
IX.5/IX.6: the formula after the lines is its first segment) — as the
script made it, or with MOVED as it is to be: the Section begins where
the sentence of the quotation begins, sentence 92."
  (let ((seg (lambda (num text) (format bcat-quotation-test--segment num text)))
        (ix6 "\n** Section IX.6\n:PROPERTIES:\n:LOPEZ_SECTION: 6\n:TOPIC: anena tṛtīyena ślokena\n:END:\n"))
    (concat "#+TITLE: Sthiramati — CAT-Quelle\n"
            "#+TIBETAN_LAYOUT: cascade\n"
            "#+CAT_TEMPLATE: commentary\n\n"
            "* Tibetan Text\n"
            "** Section IX.5\n:PROPERTIES:\n:LOPEZ_SECTION: 5\n:END:\n"
            "*** Sentence 91\n"
            (funcall seg 236 "སངས་རྒྱས་ཞེས་བྱའོ། །") "\n"
            (if moved ix6 "")
            "*** Sentence 92\n"
            (funcall seg 237 "ཆོས་ནི་གང་ཡང་ཡོད་མ་ཡིན། །") "\n"
            (if moved "" "*** Sentence 93\n")
            (funcall seg 238 "ཞེས་བྱ་བ་དང་།") "\n"
            (funcall seg 239 "དེས་ཀྱང་དེ་ནི་བསྟན་མ་ཡིན། །") "\n"
            (if moved "" (concat ix6 "*** Sentence 94\n"))
            (funcall seg 240 "ཞེས་བྱ་བའི་དོན་བསྟན་པའི་ཕྱིར།") "\n"
            (funcall seg 241 "ཡང་ན་ཆོས་ཀུན་བྲལ་བ་སྟེ། །") "\n"
            (if moved "" "*** Sentence 95\n")
            (funcall seg 242 "ཞེས་སྨོས་ཏེ།") "\n"
            (if moved "*** Sentence 95\n" "")
            (funcall seg 243 "ཆོས་ཀུན་དང་བྲལ་བ་ཞེས་བྱའོ། །"))))

(ert-deftest bcat-quotation-resentence-moves-the-section ()
  "Where a Section begins inside a quotation, dividing the cascade anew
moves its heading too — the line „** Section …“ with its drawer and the
empty line before it —, to right before the heading of the sentence of
the quotation.  Everything else stays byte for byte; a second time
changes nothing.  The report names the move."
  (bcat-quotation-test--with-cascade
    (let ((coding-system-for-write 'utf-8-unix))
      (with-temp-file file (insert (bcat-quotation-test--cascade-sections nil))))
    (let* ((report (bcat-quotation-report (bcat-quotation-plan file) file))
           (plan (bcat-quotation-resentence-file file))
           (after (bcat-quotation-test--text file)))
      (should (equal '(("Section IX.6" 240 237)) (plist-get plan :moved)))
      (should (equal (bcat-quotation-test--cascade-sections t) after))
      ;; what the tool reads now
      (should (equal '(237 238 239 240 241 242)
                     (mapcar #'car (plist-get (bcat-sentence--sentence 92 file) :segs))))
      (should (equal "Section IX.6" (plist-get (bcat-sentence--sentence 92 file) :section-label)))
      (should (equal "Section IX.5" (plist-get (bcat-sentence--sentence 91 file) :section-label)))
      (should (equal 6 (plist-get (bcat-sentence--sentence 92 file) :lopez)))
      ;; the report
      (should (string-match-p "^\\* Section-Anfänge verschoben (1)$" report))
      (should (string-match-p
               "^- Section IX\\.6 beginnt jetzt bei Segment 237 (Satz 92), vorher bei Segment 240$"
               report))
      ;; once more
      (let ((again (bcat-quotation-resentence-file file)))
        (should (= 0 (plist-get again :changed)))
        (should-not (plist-get again :moved))
        (should (equal after (bcat-quotation-test--text file)))))))

(defun bcat-quotation-test--cascade-decided (&optional head)
  "A cascade with a sentence joined by hand (Sthiramati IX.47, 563: „…
lta / / zhes bya ba 'am / … zhes bya ba'i don to / /“); HEAD: lines at
the end of its head."
  (let ((seg (lambda (num text) (format bcat-quotation-test--segment num text))))
    (concat "#+TITLE: Sthiramati — CAT-Quelle\n"
            "#+TIBETAN_LAYOUT: cascade\n"
            "#+CAT_TEMPLATE: commentary\n"
            (or head "")
            "\n* Tibetan Text\n"
            "** Section IX.47\n:PROPERTIES:\n:LOPEZ_SECTION: 47\n:END:\n"
            "*** Sentence 562\n"
            (funcall seg 1357 "འདི་ནི་འབྱོར་པ་དམ་པ་ཐོབ་པ་རྣམ་པ་གཅིག་གོ། །") "\n"
            "*** Sentence 563\n"
            (funcall seg 1358 "བུད་མེད་ཉོན་མོངས་མེད་པ་ལྟ། །") "\n"
            (funcall seg 1359 "ཞེས་བྱ་བ་འམ།") "\n"
            (funcall seg 1360 "ཉོན་མོངས་པ་མི་སྐྱེ་སྟེ།") "\n"
            (funcall seg 1361 "འདོད་ཆགས་མི་སྐྱེའོ་ཞེས་བྱ་བའི་དོན་ཏོ། །") "\n"
            "*** Sentence 565\n"
            (funcall seg 1362 "འདིས་ནི་འབྱོར་པ་དམ་པ་ཐོབ་པ་རྣམ་པ་གཉིས་སོ། །"))))

(ert-deftest bcat-quotation-decided-in-the-file ()
  "His decisions stand in the head of the cascade, one line each:
„#+CAT_SENTENCE_DECIDED: 563 — why“ (the sentences of one decision on
one line).  The plan holds these sentences — the tool writes nothing
where nothing else changes —, and the report lists them with his words,
apart from what is still to check."
  (bcat-quotation-test--with-cascade
    (let ((coding-system-for-write 'utf-8-unix))
      (with-temp-file file (insert (bcat-quotation-test--cascade-decided))))
    ;; without his word the rule ends the sentence at the formula
    (should-not (bcat-quotation-decided file))
    (let ((plan (bcat-quotation-plan file)))
      (should (= 2 (plist-get plan :changed)))
      (should (equal '(leads-on number) (bcat-quotation-test--kinds plan)))
      (should-not (string-match-p "Von Hand entschieden" (bcat-quotation-report plan file))))
    (let ((coding-system-for-write 'utf-8-unix))
      (with-temp-file file
        (insert (bcat-quotation-test--cascade-decided
                 (concat "#+CAT_SENTENCE_DECIDED: 563 — ein Satz bis „zhes bya ba'i don to“ (Carsten 3.12.2026)\n"
                         "#+CAT_SENTENCE_DECIDED: 562, 565\n")))))
    (should (equal '(((563) . "ein Satz bis „zhes bya ba'i don to“ (Carsten 3.12.2026)")
                     ((562 565)))
                   (bcat-quotation-decided file)))
    (let* ((before (bcat-quotation-test--text file))
           (plan (bcat-quotation-resentence-file file))
           (report (bcat-quotation-report plan file)))
      (should (= 0 (plist-get plan :changed)))
      (should-not (plist-get plan :cases))
      (should (equal (bcat-quotation-decided file) (plist-get plan :decided)))
      ;; nothing written, no copy
      (should (equal before (bcat-quotation-test--text file)))
      (should-not (file-exists-p (expand-file-name "Sthiramati/archiv" dir)))
      ;; the report
      (should (string-match-p "^\\* Zum Prüfen (0)$" report))
      (should (string-match-p "^\\* Von Hand entschieden (2)$" report))
      (should (string-match-p
               "^- Satz 563 (IX\\.47): ein Satz bis „zhes bya ba'i don to“ (Carsten 3\\.12\\.2026)$"
               report))
      (should (string-match-p "^  563: བུད་མེད་ཉོན་མོངས་མེད་པ་ལྟ། ། | ཞེས་བྱ་བ་འམ། | ཉོན་མོངས་པ་མི་སྐྱེ་སྟེ། | " report))
      (should (string-match-p "^- Satz 562, 565 (IX\\.47)$" report))
      (should (string-match-p "^  565: འདིས་ནི་" report)))))

(ert-deftest bcat-quotation-report ()
  "The report for him: the numbers, every case with its sentence, Section
and words — the list to check —, and every sentence that changes with
the old ones it is made of."
  (bcat-quotation-test--with-cascade
    (let ((report (bcat-quotation-report (bcat-quotation-plan file) file)))
      (should (string-match-p "^#\\+TITLE: Satzgrenzen an den Zitaten — savbh-cat\\.org$" report))
      (should (string-match-p "8 Sätze → 6" report))
      (should (string-match-p "^\\* Zum Prüfen (0)$" report))
      (should-not (string-match-p "Section-Anfänge verschoben" report))
      (should (string-match-p "^\\* Geänderte Sätze (5)$" report))
      (should (string-match-p "^- 803 (IX\\.64) ← 803, 804: རི་ཡི་དབང་པོ་ལྟ་བུ་ཡིན། ། | ཞེས་བྱ་བ་ནི་རིའི་དབང་པོ་ནི་རི་རབ་སྟེ།" report))
      (should (string-match-p "^- 799 (IX\\.64) ← 798–802: དེའི་ཕྱིར། | བཟོ་དང་སྐྱེ་དང་བྱང་ཆུབ་ཆེ། །" report))
      (should (string-match-p "^- 798 (IX\\.64) ← 798: " report))
      (should (string-match-p "Nummern, die es nicht mehr gibt: 800, 801" report)))))

(ert-deftest bcat-quotation-report-names-the-sentence-as-it-is-now ()
  "A place to check is named with the sentence its segment stands in
after the division — not with the number it had before, which may be
gone (the unit of formula and explanation was sentence 591, it is part
of 590 now)."
  (let* ((sentences (bcat-quotation-test--sentences
                     '(590 "IX.49" "དགེ་བ་མ་བསགས་དགེ་བ་འཕེལ་བའི་མཆོག་ཏུ་འགྲོ། །")
                     '(591 "IX.49" "ཞེས་བྱ་བ་ལ་བྱང་ཆུབ་སེམས་མ་བསྐྱེད་པས་ན།"
                           "དགེ་བ་འཕེལ་བར་མཆོག་ཏུ་འགྲོ་བ་ཞེས་བྱའོ། །")))
         (report (bcat-quotation-report
                  (append (bcat-quotation-divide sentences) (list :old sentences)))))
    (should (string-match-p "Nummern, die es nicht mehr gibt: 591" report))
    (should (string-match-p "^- Satz 590 (IX\\.49), Segment 2: ཞེས་བྱ་བ་ལ་" report))
    (should-not (string-match-p "^- Satz 591" report))))

(provide 'bcat-quotation-test)
;;; bcat-quotation-test.el ends here
