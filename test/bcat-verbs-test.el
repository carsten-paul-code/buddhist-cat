;;; bcat-verbs-test.el --- Tests for bcat-verbs  -*- lexical-binding: t -*-

;;; Commentary:
;; 5.12.2026 (Prüfung der Handouts MSA IX.64/65, Ursache 3): „V pf.“ stood
;; at ston pa, byed pa'i and bsdu ba, and bsten te was given to rten pa.
;; The stems of a verb are in Hill's lexicon (the table „Verbinator“ of
;; the Steinert database); the tests carry a few of its entries as the
;; database has them.

;;; Code:

(require 'ert)
(require 'bcat-verbs)

(defconst bcat-verbs-test--rows
  '(("ston" "Present: {ston} KYT, KYN, LZ, CD, ND, DK, DS, TC. \nPast: {bstan} KYT, KYNZ, CD, DS, TC. {bstand} KYNCW, LZ, ND, DK.\nFuture: {bstan} KYT, KYN, LZ, CD, ND, DK, DS, TC.\nImperative: {ston} KYT,CD, DS, TC. {stond} KYN, LZ, ND, DK.\nVoluntary: KYT, KYN.\nTransitive: DS, TC.\nMeaning: To show CD.")
    ("bstan" "see {ston}")
    ("sten" "Present: {sten} TD, LZ, CD, ND, DK, DS, TC. \nPast: {bsten} TD, CD, DS, TC. {bstend} LZ, ND, DK.\nFuture: {bsten} TD, LZ, CD, ND, DK, DS, TC.\nImperative: {stend} TD, LZ, ND, DK. {sten} CD, DS, TC.\nMeaning: To rely on.")
    ("rten" "Present: {rten} KYN,CD, DK, DS, TC. {rtend} LZ. \nPast: {brtend} KYN,LZ, DK. {brten} CD, DS, TC.\nFuture: {brten} KYN,LZ, CD, DK, DS, TC.\nImperative: {rtend} KYN,LZ, DK. {rton} CD. {rten} DK, DS, TC.")
    ("byed" "Present: {byed} CD, ND, DK, DS, TC. \nPast: {byas} CD, ND, DK, DS, TC.\nFuture: {bya} CD, ND, DK, DS, TC.\nImperative: {byo} (Zeisler 2004: 348).{byos} CD, ND, DS, TC. {byed} (CD), DK.\nMeaning:To do, to make CD.")
    ("sdud" "Present: {sdud} KYN,TD, LZ, CD, ND, DK, DS, TC. {sdu} (DS). \nPast: {bsdus} KYN,TD, LZ.\nFuture: {bsdu} KYN,TD, LZ.\nImperative: {sdus} KYN,TD, LZ.\nCausative of: {'du} CD.")
    ("sdud" "see {'thu}")
    ("sprul" "Present: {sprul} LZ, CD, ND, DK, DS, TC. \nPast: {spruld} LZ, ND, DK. {sprul} [DS], TC.\nFuture: {sprul} LZ, ND, DK, [DS], TC.\nImperative: {spruld} LZ, ND, DK. {sprul} TC. - ND.")
    ("myong" "Present: {myong} KYN, LZ. \nPast: {myangs} KYN, LZ.\nFuture: {myang} KYN, LZ.\nImperative: {myongs} KYN, LZ.")
    ("myong" "Present: {myong} LZ, TC. \nPast: {myong} LZ, TC.\nFuture: {myong} LZ, TC.\nImperative: {myong} LZ. - TC.")
    ("yin" "Present: {yin} [CD], DK. \nPast: {yind} DK.\nFuture: {yin} DK.\nImperative: {yind} DK.")
    ("krang" "Auxiliary: {krang} (Gyurme 1992: 150-152).\nFunction: (archaic) Signifies the successful execution of an action.")
    ("kud" "{kud} ND.gives as the present of {bku}."))
  "Entries of Hill's lexicon as the Steinert database has them (wylie,
gloss), shortened.")

(defmacro bcat-verbs-test--with-table (&rest body)
  "Run BODY with the entries of `bcat-verbs-test--rows' as the table."
  (declare (indent 0) (debug t))
  `(let ((bcat-verbs--index nil))
     (bcat-verbs-load bcat-verbs-test--rows)
     ,@body))

(ert-deftest bcat-verbs-forms-of-a-stem ()
  "A form is found under every verb that has it, with the stems it is:
bstan the perfect and future of ston, ston its present and imperative;
a form of two verbs under both; an auxiliary or a note is no paradigm."
  (bcat-verbs-test--with-table
    (let ((bstan (bcat-verbs-forms "bstan")))
      (should (= 1 (length bstan)))
      (should (equal "ston" (plist-get (car bstan) :lemma)))
      (should (equal '(pf fut) (plist-get (car bstan) :tenses))))
    (should (equal '(pres imp) (plist-get (car (bcat-verbs-forms "ston")) :tenses)))
    (should (equal '(fut) (plist-get (car (bcat-verbs-forms "bsdu")) :tenses)))
    (should (equal '("sten") (mapcar (lambda (e) (plist-get e :lemma)) (bcat-verbs-forms "bsten"))))
    (should (= 2 (length (bcat-verbs-forms "myong"))))
    (should-not (bcat-verbs-forms "krang"))
    (should-not (bcat-verbs-forms "kud"))
    (should-not (bcat-verbs-forms "chos"))
    (should-not (bcat-verbs-forms nil))))

(ert-deftest bcat-verbs-word-stem ()
  "The verb of a word of the table: its last syllable before the
nominaliser and the particles, without a particle written onto it."
  (should (equal "ston" (bcat-verbs-word-stem "mya ngan las 'das pa ston pa'i")))
  (should (equal "ston" (bcat-verbs-word-stem "byang chub chen po ston pa ni")))
  (should (equal "bsdu" (bcat-verbs-word-stem "bsdu ba ni")))
  (should (equal "bstan" (bcat-verbs-word-stem "bstan te")))
  (should (equal "byas" (bcat-verbs-word-stem "ma byas pa")))
  (should (equal "bya" (bcat-verbs-word-stem "rig par bya'o")))
  (should (equal "gyur" (bcat-verbs-word-stem "rten du gyur pa'i")))
  (should (equal "ston" (bcat-verbs-word-stem "ston")))
  (should-not (bcat-verbs-word-stem ""))
  (should-not (bcat-verbs-word-stem nil)))

(ert-deftest bcat-verbs-check-function-corrects-the-stem ()
  "5.12., MSA IX.64 Sthiramati: „V pf.“ at ston pa, byed pa'i, bsdu ba —
the label of the stem is set by the table where the table excludes it;
the rest of the function stays word for word."
  (bcat-verbs-test--with-table
    (let ((r (bcat-verbs-check-function "ston pa" "V pf. · participial agent noun")))
      (should (equal "V pres. · participial agent noun" (plist-get r :function)))
      (should (string-match-p "ston pa: „V pf\\.“ → „V pres\\.“ (ston: Präsens/Imperativ von ston pa)"
                              (plist-get r :finding))))
    (should (equal "V pres. · genitive participle"
                   (plist-get (bcat-verbs-check-function "byed pa'i" "V pf. · genitive participle") :function)))
    (should (equal "V pres. · ERG (instrumental)"
                   (plist-get (bcat-verbs-check-function "mya ngan las 'das pa ston pas" "V pf. · ERG (instrumental)")
                              :function)))
    (should (equal "V fut. · verbal noun (TOP)"
                   (plist-get (bcat-verbs-check-function "bsdu ba ni" "V pf. · verbal noun (TOP)") :function)))
    ;; a form of two stems: both are named
    (should (equal "V pf./fut." (plist-get (bcat-verbs-check-function "bstan pa" "V pres.") :function)))
    (should (equal "NEG + V pres. (byed pa)"
                   (plist-get (bcat-verbs-check-function "mi byed pa" "NEG + V pf. (byed pa)") :function)))))

(ert-deftest bcat-verbs-check-function-leaves-what-the-table-allows ()
  "Nothing is said where the table has the form in the stem named —
under any verb —, where the function names no stem, where the word is
no verb of the table, or without a table."
  (bcat-verbs-test--with-table
    (should-not (bcat-verbs-check-function "bstan te" "V pf."))
    (should-not (bcat-verbs-check-function "bstan pa" "V pf. · nominalized, 1st item"))
    (should-not (bcat-verbs-check-function "sprul pa'i" "V pf. · GEN (modifying sku)"))
    ;; the second verb myong has myong in every stem
    (should-not (bcat-verbs-check-function "myong ba'i" "V pf. · genitive participle"))
    (should-not (bcat-verbs-check-function "byas pa" "V pf. (byed pa)"))
    (should-not (bcat-verbs-check-function "ston pa'o" "V · main predicate"))
    (should-not (bcat-verbs-check-function "chos" "N · agent"))
    (should-not (bcat-verbs-check-function "rtogs pa" "V pf."))
    (should-not (bcat-verbs-check-function nil "V pf."))
    (should-not (bcat-verbs-check-function "ston pa" nil)))
  (let ((bcat-verbs--index nil))
    (bcat-verbs-load nil)
    (should-not (bcat-verbs-check-function "ston pa" "V pf."))))

(ert-deftest bcat-verbs-check-function-corrects-the-verb ()
  "5.12., MSA IX.65: bsten te stood as „V pf. (rten pa)“ — bsten is of
sten pa, the perfect of rten pa is brten.  The dictionary form is set
right where the form is of one verb only."
  (bcat-verbs-test--with-table
    (let ((r (bcat-verbs-check-function "bsten te" "V pf. (rten pa) · CONV")))
      (should (equal "V pf. (sten pa) · CONV" (plist-get r :function)))
      (should (string-match-p "bsten te: „(rten pa)“ → „(sten pa)“" (plist-get r :finding))))
    (should (equal "V fut. (sdud pa) · verbal noun"
                   (plist-get (bcat-verbs-check-function "bsdu ba" "V pf. (sdud pa) · verbal noun") :function)))))

(ert-deftest bcat-verbs-context-lines ()
  "The stems of the verbs of a text for the request: one line per verb
whose stems differ, in the order of the text — a verb once, whichever of
its forms the text has; none for a verb with one form (sprul, yin) and
none for a syllable that does not stand as a verb."
  (bcat-verbs-test--with-table
    (should (equal '("ston: pres. ston · pf. bstan · fut. bstan · imp. ston"
                     "byed: pres. byed · pf. byas · fut. bya · imp. byo/byos/byed")
                   (bcat-verbs-context-lines '("sprul pa'i sku 'dis rtag tu bzo ston pa dang"
                                               "bstan pa yin no /"
                                               "byas pa'i phyir"))))
    (should-not (bcat-verbs-context-lines '("sprul pa'i sku yin no")))
    ;; a noun that looks like a stem: „ston zla“, the autumn month
    (should-not (bcat-verbs-context-lines '("ston zla ra ba'i tshes")))
    ;; the verb at the end of its line, and with the particle written on
    (should (equal '("byed: pres. byed · pf. byas · fut. bya · imp. byo/byos/byed")
                   (bcat-verbs-context-lines '("rig par bya'o"))))
    (should (equal '("ston: pres. ston · pf. bstan · fut. bstan · imp. ston")
                   (bcat-verbs-context-lines '("chos bstan /"))))
    (should-not (bcat-verbs-context-lines nil))))

(ert-deftest bcat-verbs-check-claims-corrects-the-verb-in-a-text ()
  "6.12., MSA IX.65 neu abgerufen: the notes said „/bstan/ (pf. of /'chad
pa/)“ and „/bsten te/ (perfect of /rten/)“ — what the word tables are
set right for (`bcat-verbs-check-function') stood wrong in the running
text.  Where a text says of which verb a form is — in a parenthesis
after the form, or „is the perfect of“ — and the form is of one verb
only, that verb is named: with its nominaliser where the text cites the
verb with one, the words before the verb as they are, the rest of the
text word for word."
  (bcat-verbs-test--with-table
    (let ((r (bcat-verbs-check-claims
              "the Tibetan verse (507) uses /bstan/ (pf. of /'chad pa/ / 'to show'). The choice")))
      (should (equal "the Tibetan verse (507) uses /bstan/ (pf. of /ston pa/ / 'to show'). The choice"
                     (plist-get r :text)))
      (should (equal '("bstan: „pf. of /'chad pa/“ → „pf. of /ston pa/“ (bstan: Perfekt/Futur von ston pa)")
                     (plist-get r :findings))))
    (should (equal "uses /bsten te/ (perfect of /sten/, 'is based/established') rather than"
                   (plist-get (bcat-verbs-check-claims
                               "uses /bsten te/ (perfect of /rten/, 'is based/established') rather than")
                              :text)))
    (should (equal "/bsten te/ is the perfect of /sten pa/ 'to rely on'; /bstan/ is the passive perfect of /ston/."
                   (plist-get (bcat-verbs-check-claims
                               "/bsten te/ is the perfect of /rten pa/ 'to rely on'; /bstan/ is the passive perfect of /ston/.")
                              :text)))
    (should (equal "/yang dag par bstan pa/ (Perfekt von /yang dag par ston pa/)"
                   (plist-get (bcat-verbs-check-claims
                               "/yang dag par bstan pa/ (Perfekt von /yang dag par rten pa/)")
                              :text)))))

(ert-deftest bcat-verbs-check-claims-corrects-the-stem-in-a-text ()
  "The stem a text names is set like the label of a word table — where
the form is under no verb in that stem —, written as the text writes
stems: the label for a label, the word for a word."
  (bcat-verbs-test--with-table
    (let ((r (bcat-verbs-check-claims "/bsdu ba/ (pf. of /sdud pa/) and /ston pa/ (perfect of /ston pa/)")))
      (should (equal "/bsdu ba/ (fut. of /sdud pa/) and /ston pa/ (present of /ston pa/)"
                     (plist-get r :text)))
      (should (equal '("bsdu ba: „pf. of /sdud pa/“ → „fut. of /sdud pa/“ (bsdu: Futur von sdud pa)"
                       "ston pa: „perfect of /ston pa/“ → „present of /ston pa/“ (ston: Präsens/Imperativ von ston pa)")
                     (plist-get r :findings))))
    (should (equal "/bstan pa/ (Perfekt/Futur von /ston pa/)"
                   (plist-get (bcat-verbs-check-claims "/bstan pa/ (Präsens von /ston pa/)") :text)))))

(ert-deftest bcat-verbs-check-claims-leaves-what-the-table-allows ()
  "Nothing is said where the table has nothing against the text: the
verb and the stem are right, the form is not in the table (a Sanskrit
form, a noun), the form is of two verbs and the text names one of them,
the text names no verb for a form — and without a table."
  (bcat-verbs-test--with-table
    (dolist (text '("/bstan/ (pf. of /ston pa/ 'to show')"
                    "/bsten te/ is the perfect of /sten pa/"
                    "/veda/ (perfect of /vid/)"
                    "/chos/ (present of /ston pa/)"
                    "/myong ba/ (pf. of /myong ba/)"
                    "/rig par bya'o/ ('should be known', deontic future of byed pa)"
                    "the Tibetan /bstan/ renders /nidarśitaḥ/"
                    ""))
      (should-not (bcat-verbs-check-claims text)))
    (should-not (bcat-verbs-check-claims nil)))
  (let ((bcat-verbs--index nil))
    (bcat-verbs-load nil)
    (should-not (bcat-verbs-check-claims "/bstan/ (pf. of /'chad pa/)"))))

(provide 'bcat-verbs-test)
;;; bcat-verbs-test.el ends here
