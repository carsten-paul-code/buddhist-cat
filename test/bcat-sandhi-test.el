;;; bcat-sandhi-test.el --- External sandhi worked out from text and padapāṭha -*- lexical-binding: t -*-

;;; Commentary:
;; A Sanskritist's review of MSA IX.64–65 (5.12.2026) found the „Sandhi“
;; lines of the segments unreliable: rules stated wrongly („visarga
;; before v stays“ although the text reads mahāmāyo vimocane), junctions
;; described on the pausa forms instead of the transmitted text, „no
;; change“ at every junction.  External sandhi is deterministic, so the
;; line is worked out: from the transmitted text of a segment (saṃhitā)
;; and its padapāṭha.  What is said here must hold at the text: a
;; junction the text leaves as it is gets no entry, a junction that is
;; not found in the text is named as unverified and not described.
;;
;; The six real lines are MSA IX.64–65 with the Bhāṣya as the e-text has
;; them (sandhi written fused).  No file, no network.

;;; Code:

(require 'ert)
(require 'cl-lib)

(let ((root (expand-file-name ".." (file-name-directory
                                    (or load-file-name buffer-file-name
                                        default-directory)))))
  (add-to-list 'load-path (expand-file-name "philology" root)))

(require 'bcat-sandhi)

(defun bcat-sandhi-test--changed (samhita padapatha)
  "The junctions of SAMHITA the text shows a change at, each as
\(LEFT RIGHT JOINED), in the order of the text; PADAPATHA gives the
words."
  (delq nil (mapcar (lambda (j)
                      (and (plist-get j :joined)
                           (list (plist-get j :left) (plist-get j :right)
                                 (plist-get j :joined))))
                    (bcat-sandhi-junctions samhita padapatha))))

(defun bcat-sandhi-test--forms (left right &optional compound)
  "What `bcat-sandhi-join' writes for LEFT and RIGHT, the forms alone."
  (mapcar #'car (bcat-sandhi-join left right compound)))

(defconst bcat-sandhi-test--ix65ab
  '("tribhiḥ kāyaistu vijñeyo buddhānāṃ kāyasaṃgrahaḥ /"
    . "tribhiḥ kāyaiḥ tu vijñeyaḥ buddhānām kāya-saṃgrahaḥ /")
  "MSA IX.65ab: (SAṂHITĀ . PADAPĀṬHA).")

;;;; The six real lines

(ert-deftest bcat-sandhi-verse-line-visarga-and-final-m ()
  "IX.65ab: -ḥ before t is -s, -aḥ before b is -o, -m before k is -ṃ.
-ḥ before k stays (tribhiḥ kāyaiḥ) and nothing happens between kāya and
saṃgrahaḥ: no entry for either.  A junction with the first member of a
compound names that member."
  (let ((s (car bcat-sandhi-test--ix65ab)) (p (cdr bcat-sandhi-test--ix65ab)))
    (should (equal '(("kāyaiḥ" "tu" "kāyais tu")
                     ("vijñeyaḥ" "buddhānām" "vijñeyo buddhānām")
                     ("buddhānām" "kāya" "buddhānāṃ kāya"))
                   (bcat-sandhi-test--changed s p)))
    (should-not (bcat-sandhi-unverified s p))))

(ert-deftest bcat-sandhi-verse-line-compound-seam-and-word-seam ()
  "IX.65cd: the seam inside sva-para-arthaḥ (a + a → ā) and the seams
between the words.  The last member of a compound stands with the ending
of the word (arthaḥ), on the right of its seam and on the left of the
next one; a seam inside a compound says so."
  (let* ((s "sāśrayaḥ svaparārtho yastribhiḥ kāyairnidarśitaḥ // 65")
         (p "sāśrayaḥ sva-para-arthaḥ yaḥ tribhiḥ kāyaiḥ nidarśitaḥ // 65")
         (junctions (bcat-sandhi-junctions s p)))
    (should (equal '(("para" "arthaḥ" "parārthaḥ")
                     ("arthaḥ" "yaḥ" "artho yaḥ")
                     ("yaḥ" "tribhiḥ" "yas tribhiḥ")
                     ("kāyaiḥ" "nidarśitaḥ" "kāyair nidarśitaḥ"))
                   (bcat-sandhi-test--changed s p)))
    (should (equal '(t nil nil nil)
                   (mapcar (lambda (j) (plist-get j :compound)) junctions)))
    (should (equal '(:similar-vowels :ah-o :visarga-sibilant :visarga-r)
                   (mapcar (lambda (j) (plist-get j :rule)) junctions)))
    (should-not (bcat-sandhi-unverified s p))))

(ert-deftest bcat-sandhi-avagraha-and-bracketed-variant ()
  "IX.64cd: -aḥ before a- is -o with the a- elided (kāyo \\='yam), and
the editor's variant in brackets after mahāmāyo is not part of the text:
māyaḥ + vimocane is found across it — -aḥ before v is -o, the junction
the review found described the other way round."
  (let ((s "buddhanirmāṇakāyo 'yaṃ mahāmāyo[mahopāyo] vimocane // 64")
        (p "buddha-nirmāṇa-kāyaḥ ayam mahā-māyaḥ vimocane // 64"))
    (should (equal '(("kāyaḥ" "ayam" "kāyo 'yam")
                     ("ayam" "mahā" "ayaṃ mahā")
                     ("māyaḥ" "vimocane" "māyo vimocane"))
                   (bcat-sandhi-test--changed s p)))
    (should-not (bcat-sandhi-unverified s p))))

(ert-deftest bcat-sandhi-prose-vowels-fuse-across-words-and-members ()
  "Bhāṣya on IX.64: vowels fuse between words (ca + abhisaṃbodheḥ) and
between members (mahā + upāya, para + artha); a word that has fused at
its beginning still shows its own ending at the next junction
\(abhisaṃbodheś ca)."
  (let ((s (concat "janmanaścābhisaṃbodheśca nirvāṇasya ca darśanairvimocane "
                   "mahopāyatvātparārthasaṃpattilakṣaṇo veditavyaḥ /"))
        (p (concat "janmanaḥ ca abhisaṃbodheḥ ca nirvāṇasya ca darśanaiḥ vimocane "
                   "mahā-upāya-tvāt para-artha-saṃpatti-lakṣaṇaḥ veditavyaḥ /")))
    (should (equal '(("janmanaḥ" "ca" "janmanaś ca")
                     ("ca" "abhisaṃbodheḥ" "cābhisaṃbodheḥ")
                     ("abhisaṃbodheḥ" "ca" "abhisaṃbodheś ca")
                     ("darśanaiḥ" "vimocane" "darśanair vimocane")
                     ("mahā" "upāya" "mahopāya")
                     ("para" "artha" "parārtha")
                     ("lakṣaṇaḥ" "veditavyaḥ" "lakṣaṇo veditavyaḥ"))
                   (bcat-sandhi-test--changed s p)))
    (should-not (bcat-sandhi-unverified s p))))

(ert-deftest bcat-sandhi-pause-and-fused-spelling-are-no-change ()
  "Bhāṣya on IX.65: where the text keeps the pausa form although a rule
would apply (prabhāvitatvāt dvayoś, a pause) there is no entry, and none
where only the spelling is fused (pūrvamuktam for pūrvam uktam) or the
padapāṭha has the stem as the text has it (tad-āśritatvāt)."
  (let ((s (concat "dvayoḥ svaparārthaprabhāvitatvāt dvayośca "
                   "tadāśritatvādyathā pūrvamuktam /"))
        (p (concat "dvayoḥ sva-para-artha-prabhāvitatvāt dvayoḥ ca "
                   "tad-āśritatvāt yathā pūrvam uktam /")))
    (should (equal '(("para" "artha" "parārtha")
                     ("dvayoḥ" "ca" "dvayoś ca")
                     ("āśritatvāt" "yathā" "āśritatvād yathā"))
                   (bcat-sandhi-test--changed s p)))
    (should-not (bcat-sandhi-unverified s p))))

(ert-deftest bcat-sandhi-sah-and-original-r-in-a-line ()
  "Bhāṣya on IX.64: saḥ loses its -ḥ before a consonant (sa punar); punar
keeps its r before a voiced sound — no change, whether the padapāṭha
writes punar or punaḥ."
  (let ((s "sa punarnirmāṇakāyaḥ sadā vineyārthaṃ śilpasya vīṇāvādanādibhiḥ /")
        (expected '(("saḥ" "punar" "sa punar")
                    ("vineya" "artham" "vineyārtham")
                    ("artham" "śilpasya" "arthaṃ śilpasya")
                    ("vādana" "ādibhiḥ" "vādanādibhiḥ"))))
    (dolist (punar '("punar" "punaḥ"))
      (let ((p (concat "saḥ " punar " nirmāṇa-kāyaḥ sadā vineya-artham "
                       "śilpasya vīṇā-vādana-ādibhiḥ /")))
        (should (equal expected (bcat-sandhi-test--changed s p)))
        (should-not (bcat-sandhi-unverified s p))))))

;;;; The line for the reader

(ert-deftest bcat-sandhi-line-names-form-and-rule ()
  "The line for the reader: the changed junctions joined by „ · “, each
with the pausa forms, the form of the text and the rule in a few words."
  (should (equal (concat "kāyaiḥ + tu → kāyais tu (-ḥ before t → -s) · "
                         "vijñeyaḥ + buddhānām → vijñeyo buddhānām "
                         "(-aḥ before a voiced consonant → -o) · "
                         "buddhānām + kāya → buddhānāṃ kāya "
                         "(-m before a consonant → -ṃ)")
                 (bcat-sandhi-line (car bcat-sandhi-test--ix65ab)
                                   (cdr bcat-sandhi-test--ix65ab)))))

(ert-deftest bcat-sandhi-line-in-german ()
  "With LANG „de“ the rules are worded in German; the forms stay."
  (should (equal (concat "kāyaiḥ + tu → kāyais tu (-ḥ vor t → -s) · "
                         "vijñeyaḥ + buddhānām → vijñeyo buddhānām "
                         "(-aḥ vor stimmhaftem Konsonanten → -o) · "
                         "buddhānām + kāya → buddhānāṃ kāya "
                         "(-m vor Konsonant → -ṃ)")
                 (bcat-sandhi-line (car bcat-sandhi-test--ix65ab)
                                   (cdr bcat-sandhi-test--ix65ab) "de")))
  (should (equal "ca + eva → caiva (a + e → ai)"
                 (bcat-sandhi-line "caiva" "ca eva" "de"))))

(ert-deftest bcat-sandhi-line-names-the-sounds-of-the-junction ()
  "The rule is worded with the sounds of this junction: which vowels
fuse into which, what is elided, what a stop becomes before what."
  (should (equal "ca + abhisaṃbodheḥ → cābhisaṃbodheḥ (a + a → ā)"
                 (bcat-sandhi-line "cābhisaṃbodheḥ" "ca abhisaṃbodheḥ")))
  (should (equal "mahā + upāya → mahopāya (ā + u → o)"
                 (bcat-sandhi-line "mahopāya" "mahā-upāya")))
  (should (equal "kāyaḥ + ayam → kāyo 'yam (-aḥ before a- → -o, a- elided)"
                 (bcat-sandhi-line "kāyo 'yam" "kāyaḥ ayam")))
  (should (equal "tat + śrutvā → tac chrutvā (-t + ś- → -c ch-)"
                 (bcat-sandhi-line "tacchrutvā" "tat śrutvā")))
  (should (equal "iti + āha → ity āha (-i before ā → -y)"
                 (bcat-sandhi-line "ityāha" "iti āha")))
  (should (equal "kāyaiḥ + nidarśitaḥ → kāyair nidarśitaḥ (-aiḥ before a voiced sound → -air)"
                 (bcat-sandhi-line "kāyairnidarśitaḥ" "kāyaiḥ nidarśitaḥ")))
  (should (equal "saḥ + punar → sa punar (saḥ loses -ḥ before a consonant)"
                 (bcat-sandhi-line "sa punaḥ" "saḥ punar"))))

(ert-deftest bcat-sandhi-nothing-to-say-is-nil ()
  "A text without a changed junction has no line, and a blank text or a
blank padapāṭha has neither line nor junctions nor unverified ones."
  ;; the control: there is a line where there is a change
  (should (bcat-sandhi-line "kāyaistu" "kāyaiḥ tu"))
  (should-not (bcat-sandhi-line "tribhiḥ kāyaiḥ" "tribhiḥ kāyaiḥ"))
  (should-not (bcat-sandhi-junctions "tribhiḥ kāyaiḥ" "tribhiḥ kāyaiḥ"))
  (dolist (blank '(nil "" "  \n"))
    (should-not (bcat-sandhi-line blank "kāyaiḥ tu"))
    (should-not (bcat-sandhi-line "kāyaistu" blank))
    (should-not (bcat-sandhi-junctions blank "kāyaiḥ tu"))
    (should-not (bcat-sandhi-junctions "kāyaistu" blank))
    (should-not (bcat-sandhi-unverified blank "kāyaiḥ tu"))
    (should-not (bcat-sandhi-unverified "kāyaistu" blank))))

;;;; A padapāṭha that does not fit the text

(ert-deftest bcat-sandhi-wrong-padapatha-word-is-unverified ()
  "A word of the padapāṭha that the text does not have (vijñātaḥ for
vijñeyo): its two junctions are named as unverified and not described,
and the junctions before and after it are still found."
  (let ((s (car bcat-sandhi-test--ix65ab))
        (p "tribhiḥ kāyaiḥ tu vijñātaḥ buddhānām kāya-saṃgrahaḥ /"))
    (should (equal '("tu + vijñātaḥ" "vijñātaḥ + buddhānām")
                   (bcat-sandhi-unverified s p)))
    (should (equal '(("kāyaiḥ" "tu" "kāyais tu")
                     ("buddhānām" "kāya" "buddhānāṃ kāya"))
                   (bcat-sandhi-test--changed s p)))
    (should (equal '(:left "tu" :right "vijñātaḥ" :unverified t)
                   (cl-find-if (lambda (j) (plist-get j :unverified))
                               (bcat-sandhi-junctions s p))))
    (should (equal (concat "kāyaiḥ + tu → kāyais tu (-ḥ before t → -s) · "
                           "buddhānām + kāya → buddhānāṃ kāya "
                           "(-m before a consonant → -ṃ)")
                   (bcat-sandhi-line s p)))))

(ert-deftest bcat-sandhi-wrong-ending-is-unverified-at-its-junction-only ()
  "A word with the wrong ending (vijñeyam for vijñeyo): the junction
after it is unverified — the text has no vijñeyaṃ —, the one before it
is the text's and stays without a remark."
  (let ((s (car bcat-sandhi-test--ix65ab))
        (p "tribhiḥ kāyaiḥ tu vijñeyam buddhānām kāya-saṃgrahaḥ /"))
    (should (equal '("vijñeyam + buddhānām") (bcat-sandhi-unverified s p)))
    (should (equal '(("kāyaiḥ" "tu" "kāyais tu")
                     ("buddhānām" "kāya" "buddhānāṃ kāya"))
                   (bcat-sandhi-test--changed s p)))))

(ert-deftest bcat-sandhi-missing-padapatha-word-is-unverified ()
  "A padapāṭha that leaves a word out (tu): the junction it claims
\(kāyaiḥ + vijñeyaḥ) is not in the text; after it the text is taken up
again."
  (let ((s (car bcat-sandhi-test--ix65ab))
        (p "tribhiḥ kāyaiḥ vijñeyaḥ buddhānām kāya-saṃgrahaḥ /"))
    (should (equal '("kāyaiḥ + vijñeyaḥ") (bcat-sandhi-unverified s p)))
    (should (equal '(("vijñeyaḥ" "buddhānām" "vijñeyo buddhānām")
                     ("buddhānām" "kāya" "buddhānāṃ kāya"))
                   (bcat-sandhi-test--changed s p)))))

(ert-deftest bcat-sandhi-unknown-change-is-unverified-not-guessed ()
  "A change no rule here accounts for (the s of saṃskṛta, the ṇ of
rāmāyaṇa) is not described: the seam is unverified."
  (should (equal '("sam + kṛta") (bcat-sandhi-unverified "saṃskṛta" "sam-kṛta")))
  (should-not (bcat-sandhi-line "saṃskṛta" "sam-kṛta"))
  (should (equal '("rāma + ayana") (bcat-sandhi-unverified "rāmāyaṇa" "rāma-ayana"))))

;;;; What the text may look like

(ert-deftest bcat-sandhi-dandas-numbers-and-capitals-do-not-disturb ()
  "Daṇḍas of every kind, verse numbers, punctuation and capitals are not
part of the words, in the text and in the padapāṭha."
  (let ((expected '(("kāyaiḥ" "tu" "kāyais tu")
                    ("vijñeyaḥ" "buddhānām" "vijñeyo buddhānām")
                    ("buddhānām" "kāya" "buddhānāṃ kāya"))))
    (dolist (s '("Tribhiḥ kāyaistu vijñeyo buddhānāṃ kāyasaṃgrahaḥ || 9.65 ||"
                 "tribhiḥ kāyais tu vijñeyo, buddhānāṃ kāya-saṃgrahaḥ | 65"
                 "tribhiḥ kāyaistu vijñeyo buddhānāṃ kāyasaṃgrahaḥ ॥ ६५ ॥"
                 "// tribhiḥ kāyaistu vijñeyo buddhānāṃ kāyasaṃgrahaḥ."))
      (should (equal expected
                     (bcat-sandhi-test--changed
                      s "Tribhiḥ kāyaiḥ tu vijñeyaḥ buddhānām kāya-saṃgrahaḥ || 65 ||")))
      (should-not (bcat-sandhi-unverified s (cdr bcat-sandhi-test--ix65ab))))))

(ert-deftest bcat-sandhi-avagraha-in-any-spelling-or-none ()
  "The elided a- is found whether the text marks it with \\=', ’ or ऽ or
not at all."
  (dolist (s '("kāyo 'yaṃ mahān" "kāyo ’yaṃ mahān" "kāyo ऽyaṃ mahān"
               "kāyo'yaṃ mahān" "kāyo yaṃ mahān"))
    (should (equal '(("kāyaḥ" "ayam" "kāyo 'yam") ("ayam" "mahān" "ayaṃ mahān"))
                   (bcat-sandhi-test--changed s "kāyaḥ ayam mahān")))))

(ert-deftest bcat-sandhi-bracket-in-the-padapatha-is-ignored ()
  "A bracketed variant is no word of the padapāṭha either."
  (should (equal '(("māyaḥ" "vimocane" "māyo vimocane"))
                 (bcat-sandhi-test--changed
                  "mahāmāyo[mahopāyo] vimocane"
                  "mahā-māyaḥ [mahā-upāyaḥ] vimocane"))))

(ert-deftest bcat-sandhi-anusvara-or-class-nasal-inside-a-word ()
  "Inside a word ṃ and the class nasal are one spelling: saṅgraha in the
text is the padapāṭha's saṃgrahaḥ, and the other way round.  At the end
of a word they are not: there -ṃ is the change of -m."
  (should (equal '(("buddhānām" "kāya" "buddhānāṃ kāya"))
                 (bcat-sandhi-test--changed "buddhānāṃ kāyasaṅgrahaḥ"
                                            "buddhānām kāya-saṃgrahaḥ")))
  (should-not (bcat-sandhi-unverified "buddhānāṃ kāyasaṅgrahaḥ"
                                      "buddhānām kāya-saṃgrahaḥ"))
  (should-not (bcat-sandhi-unverified "buddhānāṃ kāyasaṃgrahaḥ"
                                      "buddhānām kāya-saṅgrahaḥ"))
  ;; the padapāṭha keeps the text's -ṃ: it is read as -m
  (should (equal '(("buddhānām" "kāyaḥ" "buddhānāṃ kāyaḥ"))
                 (bcat-sandhi-test--changed "buddhānāṃ kāyaḥ" "buddhānāṃ kāyaḥ")))
  (should-not (bcat-sandhi-test--changed "aham iti" "ahaṃ iti")))

(ert-deftest bcat-sandhi-decomposed-diacritics-are-the-same-letters ()
  "A text typed with combining marks (a + macron) is read like one with
the composed letters."
  (should (equal '(("kāyaiḥ" "tu" "kāyais tu"))
                 (bcat-sandhi-test--changed "kāyaistu"
                                            "kāyaiḥ tu"))))

(ert-deftest bcat-sandhi-padapatha-that-keeps-the-avagraha ()
  "A padapāṭha word still written with the avagraha (\\='yam) is the
word with its a- (ayam)."
  (should (equal '(("kāyaḥ" "ayam" "kāyo 'yam"))
                 (bcat-sandhi-test--changed "kāyo 'yam" "kāyaḥ 'yam"))))

;;;; The rules, pair by pair

(ert-deftest bcat-sandhi-visarga-before-voiced ()
  "-aḥ before a voiced consonant is -o — what the review found stated
the other way round (mahāmāyo vimocane) —, -āḥ before every voiced sound
-ā, after another vowel -r."
  (should (equal '(("māyo vimocane" :ah-o)) (bcat-sandhi-join "māyaḥ" "vimocane")))
  (should (equal '(("vijñeyo buddhānām" :ah-o))
                 (bcat-sandhi-join "vijñeyaḥ" "buddhānām")))
  (should (equal '(("devā gacchanti" :aah-aa)) (bcat-sandhi-join "devāḥ" "gacchanti")))
  (should (equal '(("devā iha" :aah-aa)) (bcat-sandhi-join "devāḥ" "iha")))
  (should (equal '(("agnir atra" :visarga-r)) (bcat-sandhi-join "agniḥ" "atra")))
  (should (equal '(("kāyair nidarśitaḥ" :visarga-r))
                 (bcat-sandhi-join "kāyaiḥ" "nidarśitaḥ")))
  (should (equal '(("dvayor api" :visarga-r)) (bcat-sandhi-join "dvayoḥ" "api"))))

(ert-deftest bcat-sandhi-ah-before-vowels ()
  "-aḥ before a- is -o and the a- is elided; before every other vowel
the -ḥ falls and the hiatus stays."
  (should (equal '(("devo 'sti" :ah-o-avagraha)) (bcat-sandhi-join "devaḥ" "asti")))
  (should (equal '(("kāyo 'yam" :ah-o-avagraha)) (bcat-sandhi-join "kāyaḥ" "ayam")))
  (should (equal '(("deva iti" :ah-hiatus)) (bcat-sandhi-join "devaḥ" "iti")))
  (should (equal '(("deva āgacchati" :ah-hiatus))
                 (bcat-sandhi-join "devaḥ" "āgacchati"))))

(ert-deftest bcat-sandhi-visarga-before-voiceless-stops ()
  "-ḥ becomes the sibilant of the class before c/ch, ṭ/ṭh and t/th —
not where that stop is followed by a sibilant (tsaruḥ)."
  (should (equal '(("kāyais tu" :visarga-sibilant)) (bcat-sandhi-join "kāyaiḥ" "tu")))
  (should (equal '(("janmanaś ca" :visarga-sibilant))
                 (bcat-sandhi-join "janmanaḥ" "ca")))
  (should (equal '(("devaś chinatti" :visarga-sibilant))
                 (bcat-sandhi-join "devaḥ" "chinatti")))
  (should (equal '(("rāmaṣ ṭīkate" :visarga-sibilant))
                 (bcat-sandhi-join "rāmaḥ" "ṭīkate")))
  (should (equal '(("yas tribhiḥ" :visarga-sibilant))
                 (bcat-sandhi-join "yaḥ" "tribhiḥ")))
  (should (equal '(("puruṣaḥ tsaruḥ" :none)) (bcat-sandhi-join "puruṣaḥ" "tsaruḥ"))))

(ert-deftest bcat-sandhi-visarga-stays-before-k-p-and-sibilants ()
  "-ḥ stays before k, kh, p, ph and before a sibilant; before a
sibilant the assimilated -ś ś- is a permitted variant, never the rule."
  (should (equal '(("tribhiḥ kāyaiḥ" :none)) (bcat-sandhi-join "tribhiḥ" "kāyaiḥ")))
  (should (equal '(("devaḥ patati" :none)) (bcat-sandhi-join "devaḥ" "patati")))
  (should (equal '(("kāyaḥ sadā" :none) ("kāyas sadā" :visarga-assimilated))
                 (bcat-sandhi-join "kāyaḥ" "sadā")))
  (should (equal '(("devaḥ śete" :none) ("devaś śete" :visarga-assimilated))
                 (bcat-sandhi-join "devaḥ" "śete"))))

(ert-deftest bcat-sandhi-visarga-before-r ()
  "Before r- the -ḥ after a vowel other than a/ā falls and a short vowel
is lengthened; -aḥ is -o as before every voiced consonant."
  (should (equal '(("agnī rocate" :visarga-dropped-before-r))
                 (bcat-sandhi-join "agniḥ" "rocate")))
  (should (equal '(("tai rakṣitaḥ" :visarga-dropped-before-r))
                 (bcat-sandhi-join "taiḥ" "rakṣitaḥ")))
  (should (equal '(("rāmo rājā" :ah-o)) (bcat-sandhi-join "rāmaḥ" "rājā"))))

(ert-deftest bcat-sandhi-sah-and-esah-lose-visarga-before-consonants ()
  "saḥ and eṣaḥ lose -ḥ before every consonant, voiced or not; before
vowels they follow the rule of -aḥ.  As a member of a compound word the
syllables are not the pronoun."
  (should (equal '(("sa punar" :sah-visarga-dropped)) (bcat-sandhi-join "saḥ" "punar")))
  (should (equal '(("sa gacchati" :sah-visarga-dropped))
                 (bcat-sandhi-join "saḥ" "gacchati")))
  (should (equal '(("eṣa kāyaḥ" :sah-visarga-dropped))
                 (bcat-sandhi-join "eṣaḥ" "kāyaḥ")))
  (should (equal '(("so 'yam" :ah-o-avagraha)) (bcat-sandhi-join "saḥ" "ayam")))
  (should (equal '(("sa iti" :ah-hiatus)) (bcat-sandhi-join "saḥ" "iti")))
  ;; … and what it shows there is the rule of -aḥ
  (should (equal '(("saḥ" "gacchati" "so gacchati" :ah-o))
                 (mapcar (lambda (j) (list (plist-get j :left) (plist-get j :right)
                                           (plist-get j :joined) (plist-get j :rule)))
                         (bcat-sandhi-junctions "haṃso gacchati" "haṃ-saḥ gacchati")))))

(ert-deftest bcat-sandhi-original-r ()
  "A word in original -r keeps the r before voiced sounds also after a
\(punar api, not puno): punar, antar, prātar and whatever is written
with -r; punaḥ is that word.  Before voiceless sounds the -r goes the
way of -ḥ, before r- it falls and the vowel is lengthened."
  (should (equal '(("punar api" :none)) (bcat-sandhi-join "punar" "api")))
  (should (equal '(("punar api" :none)) (bcat-sandhi-join "punaḥ" "api")))
  (should (equal '(("punar nirmāṇa" :none)) (bcat-sandhi-join "punar" "nirmāṇa")))
  (should (equal '(("prātar gacchati" :none)) (bcat-sandhi-join "prātaḥ" "gacchati")))
  (should (equal '(("antar gacchati" :none)) (bcat-sandhi-join "antar" "gacchati")))
  (should (equal '(("punaś ca" :visarga-sibilant)) (bcat-sandhi-join "punar" "ca")))
  (should (equal '(("punaḥ kāyaḥ" :final-visarga)) (bcat-sandhi-join "punar" "kāyaḥ")))
  (should (equal '(("punā ramate" :r-dropped-before-r))
                 (bcat-sandhi-join "punar" "ramate")))
  (should (equal '(("antarātman" :none)) (bcat-sandhi-join "antar" "ātman" t))))

(ert-deftest bcat-sandhi-original-r-shown-by-the-text ()
  "Whether a word in -aḥ has original r cannot be seen from the form
\(antaḥ: antar, or the nominative of anta).  The pair alone goes by the
rule of -aḥ; where the text shows the r, the junction is described as
what it is."
  (should (equal '(("anto gacchati" :ah-o)) (bcat-sandhi-join "antaḥ" "gacchati")))
  (should (equal "antaḥ + gacchati → antar gacchati (-aḥ from original -r: -ar before a voiced sound)"
                 (bcat-sandhi-line "antargacchati" "antaḥ gacchati")))
  (should (equal "antaḥ + gacchati → anto gacchati (-aḥ before a voiced consonant → -o)"
                 (bcat-sandhi-line "anto gacchati" "antaḥ gacchati"))))

(ert-deftest bcat-sandhi-similar-vowels-fuse-long ()
  "Two similar simple vowels fuse into the long one, written as one
word."
  (should (equal '(("aśaktāpi" :similar-vowels)) (bcat-sandhi-join "aśaktā" "api")))
  (should (equal '(("cābhisaṃbodheḥ" :similar-vowels))
                 (bcat-sandhi-join "ca" "abhisaṃbodheḥ")))
  (should (equal '(("sādhūktam" :similar-vowels)) (bcat-sandhi-join "sādhu" "uktam")))
  (should (equal '(("itīva" :similar-vowels)) (bcat-sandhi-join "iti" "iva")))
  (should (equal '(("pitṝṇam" :similar-vowels)) (bcat-sandhi-join "pitṛ" "ṛṇam" t))))

(ert-deftest bcat-sandhi-a-with-other-vowels ()
  "a/ā with i/ī is e, with u/ū o, with ṛ ar (guṇa); with e/ai it is ai,
with o/au au (vṛddhi)."
  (should (equal '(("ceti" :guna)) (bcat-sandhi-join "ca" "iti")))
  (should (equal '(("coktam" :guna)) (bcat-sandhi-join "ca" "uktam")))
  (should (equal '(("yatheṣṭam" :guna)) (bcat-sandhi-join "yathā" "iṣṭam")))
  (should (equal '(("maharṣiḥ" :guna)) (bcat-sandhi-join "mahā" "ṛṣiḥ" t)))
  (should (equal '(("caiva" :vrddhi)) (bcat-sandhi-join "ca" "eva")))
  (should (equal '(("tathaiva" :vrddhi)) (bcat-sandhi-join "tathā" "eva")))
  (should (equal '(("caiśvaryam" :vrddhi)) (bcat-sandhi-join "ca" "aiśvaryam")))
  (should (equal '(("cauṣadhiḥ" :vrddhi)) (bcat-sandhi-join "ca" "oṣadhiḥ")))
  (should (equal '(("cautsukyam" :vrddhi)) (bcat-sandhi-join "ca" "autsukyam"))))

(ert-deftest bcat-sandhi-vowel-to-semivowel ()
  "i/ī, u/ū and ṛ before a dissimilar vowel are y, v and r; the two
words stay two."
  (should (equal '(("ity āha" :semivowel)) (bcat-sandhi-join "iti" "āha")))
  (should (equal '(("nady atra" :semivowel)) (bcat-sandhi-join "nadī" "atra")))
  (should (equal '(("madhv atra" :semivowel)) (bcat-sandhi-join "madhu" "atra")))
  (should (equal '(("sādhv iti" :semivowel)) (bcat-sandhi-join "sādhu" "iti")))
  (should (equal '(("pitrartha" :semivowel)) (bcat-sandhi-join "pitṛ" "artha" t)))
  (should (equal '(("abhyukta" :semivowel)) (bcat-sandhi-join "abhi" "ukta" t))))

(ert-deftest bcat-sandhi-diphthongs-before-vowels ()
  "-e and -o stay before a-, which is elided; before another vowel they
are -a with hiatus (-ay, -av permitted), -ai is -ā with hiatus, -au is
-āv."
  (should (equal '(("te 'pi" :a-elided)) (bcat-sandhi-join "te" "api")))
  (should (equal '(("prabho 'tra" :a-elided)) (bcat-sandhi-join "prabho" "atra")))
  (should (equal '(("vana āste" :diphthong-hiatus) ("vanay āste" :diphthong-semivowel))
                 (bcat-sandhi-join "vane" "āste")))
  (should (equal '(("prabha ehi" :diphthong-hiatus) ("prabhav ehi" :diphthong-semivowel))
                 (bcat-sandhi-join "prabho" "ehi")))
  (should (equal '(("tasmā adāt" :diphthong-hiatus) ("tasmāy adāt" :diphthong-semivowel))
                 (bcat-sandhi-join "tasmai" "adāt")))
  (should (equal '(("tāv ubhau" :diphthong-semivowel) ("tā ubhau" :diphthong-hiatus))
                 (bcat-sandhi-join "tau" "ubhau"))))

(ert-deftest bcat-sandhi-kept-hiatus-is-no-change ()
  "A dual in -ī, -ū, -e (pragṛhya) cannot be known from its form: the
pair alone gets the rule, the text that keeps the hiatus gets no entry
and no warning."
  (should (equal "ity"
                 (car (split-string (car (bcat-sandhi-test--forms "iti" "atra"))))))
  (should-not (bcat-sandhi-junctions "kavī imau" "kavī imau"))
  (should-not (bcat-sandhi-junctions "late ete" "late ete")))

(ert-deftest bcat-sandhi-stop-voiced-before-voiced ()
  "A final stop is voiced before a vowel or a voiced consonant."
  (should (equal '(("vāg aśaktā" :stop-voiced)) (bcat-sandhi-join "vāk" "aśaktā")))
  (should (equal '(("āśritatvād yathā" :stop-voiced))
                 (bcat-sandhi-join "āśritatvāt" "yathā")))
  (should (equal '(("tad eva" :stop-voiced)) (bcat-sandhi-join "tat" "eva")))
  (should (equal '(("samrāḍ asti" :stop-voiced)) (bcat-sandhi-join "samrāṭ" "asti")))
  (should (equal '(("kakub atra" :stop-voiced)) (bcat-sandhi-join "kakup" "atra")))
  (should (equal '(("tad gacchati" :stop-voiced)) (bcat-sandhi-join "tat" "gacchati")))
  (should (equal '(("tat karoti" :none)) (bcat-sandhi-join "tat" "karoti")))
  (should (equal '(("tvāt para" :none)) (bcat-sandhi-join "tvāt" "para"))))

(ert-deftest bcat-sandhi-stop-before-nasal ()
  "A final stop before a nasal is the nasal of its class; the voiced
stop is the permitted variant."
  (should (equal '(("yan niyantraṇam" :stop-nasal) ("yad niyantraṇam" :stop-voiced))
                 (bcat-sandhi-join "yat" "niyantraṇam")))
  (should (equal '(("tan mama" :stop-nasal) ("tad mama" :stop-voiced))
                 (bcat-sandhi-join "tat" "mama")))
  (should (equal '(("vāṅ me" :stop-nasal) ("vāg me" :stop-voiced))
                 (bcat-sandhi-join "vāk" "me")))
  (should (equal "jagannātha" (car (bcat-sandhi-test--forms "jagat" "nātha" t)))))

(ert-deftest bcat-sandhi-final-t-assimilates ()
  "-t becomes c before c/ch, j before j, ṭ/ḍ before ṭ/ḍ, l before l."
  (should (equal '(("tac ca" :t-assimilated)) (bcat-sandhi-join "tat" "ca")))
  (should (equal '(("tac chāyā" :t-assimilated)) (bcat-sandhi-join "tat" "chāyā")))
  (should (equal '(("taj jalam" :t-assimilated)) (bcat-sandhi-join "tat" "jalam")))
  (should (equal '(("taṭ ṭīkā" :t-assimilated)) (bcat-sandhi-join "tat" "ṭīkā")))
  (should (equal '(("taḍ ḍayate" :t-assimilated)) (bcat-sandhi-join "tat" "ḍayate")))
  (should (equal '(("tal labhate" :t-assimilated)) (bcat-sandhi-join "tat" "labhate")))
  (should (equal '(("saccit" :t-assimilated)) (bcat-sandhi-join "sat" "cit" t)))
  ;; a dental before ṣ stays
  (should (equal '(("tat ṣaṣṭham" :none)) (bcat-sandhi-join "tat" "ṣaṣṭham"))))

(ert-deftest bcat-sandhi-final-t-before-palatal-sibilant ()
  "-t + ś- is -c ch-; leaving the ś is the permitted variant.  After
another stop ś- may become ch-, the rule leaves it."
  (should (equal '(("tac chrutvā" :t-s-to-cch) ("tac śrutvā" :t-assimilated))
                 (bcat-sandhi-join "tat" "śrutvā")))
  (should (equal "sacchāstra" (car (bcat-sandhi-test--forms "sat" "śāstra" t))))
  (should (equal '(("vāk śūraḥ" :none) ("vāk chūraḥ" :s-to-ch))
                 (bcat-sandhi-join "vāk" "śūraḥ"))))

(ert-deftest bcat-sandhi-stop-before-h ()
  "A final stop + h- is the voiced stop + its aspirate; between words
the unchanged h is the permitted variant."
  (should (equal '(("tad dhi" :stop-h) ("tad hi" :stop-voiced))
                 (bcat-sandhi-join "tat" "hi")))
  (should (equal '(("vāg ghariḥ" :stop-h) ("vāg hariḥ" :stop-voiced))
                 (bcat-sandhi-join "vāk" "hariḥ")))
  (should (equal '(("taddhita" :stop-h)) (bcat-sandhi-join "tat" "hita" t))))

(ert-deftest bcat-sandhi-final-m ()
  "-m before a consonant is -ṃ (the class nasal the permitted variant);
before a vowel it stays, and fused spelling is no change."
  (should (equal '(("buddhānāṃ kāya" :m-anusvara) ("buddhānāṅ kāya" :m-class-nasal))
                 (bcat-sandhi-join "buddhānām" "kāya")))
  (should (equal '(("arthaṃ śilpasya" :m-anusvara))
                 (bcat-sandhi-join "artham" "śilpasya")))
  (should (equal '(("ayaṃ mahā" :m-anusvara) ("ayam mahā" :none))
                 (bcat-sandhi-join "ayam" "mahā")))
  (should (equal '(("taṃ ca" :m-anusvara) ("tañ ca" :m-class-nasal))
                 (bcat-sandhi-join "tam" "ca")))
  (should (equal '(("pūrvam uktam" :none)) (bcat-sandhi-join "pūrvam" "uktam")))
  (should (equal '(("saṃgraha" :m-anusvara) ("saṅgraha" :m-class-nasal))
                 (bcat-sandhi-join "sam" "graha" t))))

(ert-deftest bcat-sandhi-final-n-before-stops ()
  "-n before c/ch is -ṃś, before ṭ/ṭh -ṃṣ, before t/th -ṃs — not where
a sibilant follows that stop —; before j it is -ñ, before ḍ -ṇ."
  (should (equal '(("tāṃś ca" :n-sibilant)) (bcat-sandhi-join "tān" "ca")))
  (should (equal '(("tāṃs tān" :n-sibilant)) (bcat-sandhi-join "tān" "tān")))
  (should (equal '(("tāṃṣ ṭīkākārān" :n-sibilant))
                 (bcat-sandhi-join "tān" "ṭīkākārān")))
  (should (equal '(("mahān tsaruḥ" :none)) (bcat-sandhi-join "mahān" "tsaruḥ")))
  (should (equal '(("tāñ janān" :n-palatal)) (bcat-sandhi-join "tān" "janān")))
  (should (equal '(("tāṇ ḍimbhān" :n-retroflex)) (bcat-sandhi-join "tān" "ḍimbhān")))
  (should (equal '(("tān kāyān" :none)) (bcat-sandhi-join "tān" "kāyān")))
  (should (equal '(("tān dharmān" :none)) (bcat-sandhi-join "tān" "dharmān"))))

(ert-deftest bcat-sandhi-final-n-before-s-and-l ()
  "-n before ś- is -ñ, the ś- then ch- as the permitted variant; before
l- it is the nasalized l, written -ṃl or with the candrabindu."
  (should (equal '(("tāñ śatrūn" :n-palatal) ("tāñ chatrūn" :n-s-to-ch))
                 (bcat-sandhi-join "tān" "śatrūn")))
  (should (equal '(("tāṃl lokān" :n-before-l) ("tāl̐ lokān" :n-before-l))
                 (bcat-sandhi-join "tān" "lokān")))
  ;; the text may write either, or leave the nasality unmarked
  (dolist (s '("tāṃl lokān" "tāl̐ lokān" "tāllokān"))
    (should (equal 1 (length (bcat-sandhi-test--changed s "tān lokān"))))
    (should-not (bcat-sandhi-unverified s "tān lokān"))))

(ert-deftest bcat-sandhi-final-nasal-doubled-before-vowel ()
  "-n, -ṅ and -ṇ after a short vowel are doubled before a vowel; after a
long vowel they are not."
  (should (equal '(("tasminn eva" :nasal-doubled)) (bcat-sandhi-join "tasmin" "eva")))
  (should (equal '(("pratyaṅṅ āste" :nasal-doubled))
                 (bcat-sandhi-join "pratyaṅ" "āste")))
  (should (equal '(("sugaṇṇ iti" :nasal-doubled)) (bcat-sandhi-join "sugaṇ" "iti")))
  (should (equal '(("tān api" :none)) (bcat-sandhi-join "tān" "api"))))

(ert-deftest bcat-sandhi-initial-ch-doubled ()
  "Initial ch- after a short vowel is cch-, also after mā and the
preposition ā; after another long vowel that is permitted only."
  (should (equal '(("na cchidyate" :ch-doubled)) (bcat-sandhi-join "na" "chidyate")))
  (should (equal '(("vṛkṣacchāyā" :ch-doubled)) (bcat-sandhi-join "vṛkṣa" "chāyā" t)))
  (should (equal '(("mā cchidaḥ" :ch-doubled)) (bcat-sandhi-join "mā" "chidaḥ")))
  (should (equal '(("sā chāyā" :none) ("sā cchāyā" :ch-doubled-long))
                 (bcat-sandhi-join "sā" "chāyā"))))

(ert-deftest bcat-sandhi-compound-seams-have-no-space ()
  "At the seam of a compound the same rules hold and the result is one
word; the members are stems, so a final that is no pausa form is read
as its pausa form first (vāc: k, tad: t)."
  (should (equal '(("parārtha" :similar-vowels)) (bcat-sandhi-join "para" "artha" t)))
  (should (equal '(("mahopāya" :guna)) (bcat-sandhi-join "mahā" "upāya" t)))
  (should (equal '(("vineyārtham" :similar-vowels))
                 (bcat-sandhi-join "vineya" "artham" t)))
  (should (equal '(("kāyasaṃgrahaḥ" :none)) (bcat-sandhi-join "kāya" "saṃgrahaḥ" t)))
  (should (equal '(("tadāśritatvāt" :none)) (bcat-sandhi-join "tad" "āśritatvāt" t)))
  (should (equal '(("tatkāla" :stop-devoiced)) (bcat-sandhi-join "tad" "kāla" t)))
  (should (equal '(("vāgīśa" :stop-voiced)) (bcat-sandhi-join "vāc" "īśa" t)))
  (should (equal '(("samidādhāna" :stop-voiced)) (bcat-sandhi-join "samidh" "ādhāna" t)))
  (should (equal '(("gavīśa" :diphthong-semivowel)) (bcat-sandhi-join "go" "īśa" t))))

(ert-deftest bcat-sandhi-compound-seams-with-s-stems ()
  "A member in -s or -ḥ goes by the rules of the visarga: manoratha,
nirguṇa, nīrasa, tapaścaryā; before k and p, after i and u, the
compound has -ṣ (niṣkāma), with -ḥ as the other spelling."
  (should (equal '(("manoratha" :ah-o)) (bcat-sandhi-join "manas" "ratha" t)))
  (should (equal '(("tapovana" :ah-o)) (bcat-sandhi-join "tapaḥ" "vana" t)))
  (should (equal '(("nirguṇa" :visarga-r)) (bcat-sandhi-join "nis" "guṇa" t)))
  (should (equal '(("nīrasa" :visarga-dropped-before-r))
                 (bcat-sandhi-join "nis" "rasa" t)))
  (should (equal '(("tapaścaryā" :visarga-sibilant))
                 (bcat-sandhi-join "tapas" "caryā" t)))
  (should (equal '(("niṣkāma" :compound-sibilant) ("niḥkāma" :final-visarga))
                 (bcat-sandhi-join "nis" "kāma" t)))
  (should (equal '(("manaḥkāra" :final-visarga) ("manaskāra" :none))
                 (bcat-sandhi-join "manas" "kāra" t)))
  ;; the text that keeps the stem's -s is described by no rule
  (should-not (bcat-sandhi-junctions "namaskāra" "namas-kāra"))
  (should (equal "namaḥ + kāra → namaskāra (-ḥ before k → -s (in a compound))"
                 (bcat-sandhi-line "namaskāra" "namaḥ-kāra"))))

(ert-deftest bcat-sandhi-compound-drops-stem-final-n ()
  "A stem in -an or -in loses its n as the prior member of a compound;
what is left fuses with a following vowel."
  (should (equal '(("rājaputra" :stem-n-dropped)) (bcat-sandhi-join "rājan" "putra" t)))
  (should (equal '(("rājendra" :stem-n-dropped)) (bcat-sandhi-join "rājan" "indra" t)))
  (should (equal '(("yogīśvara" :stem-n-dropped))
                 (bcat-sandhi-join "yogin" "īśvara" t)))
  (should (equal "rājan + indra → rājendra (stem-final -n dropped in the compound; a + i → e)"
                 (bcat-sandhi-line "rājendra" "rājan-indra"))))

(ert-deftest bcat-sandhi-unpredictable-final-is-not-guessed ()
  "A stem final whose pausa form depends on the word (diś: dik, viś:
viṭ; budh: bhut) gets no candidate — and no entry where the text has
changed it."
  ;; the control: a predictable final has its candidate
  (should (bcat-sandhi-join "vāc" "īśa" t))
  (should-not (bcat-sandhi-join "diś" "gaja" t))
  (should-not (bcat-sandhi-join "budh" "gaṇa" t))
  (should-not (bcat-sandhi-join "" "ca"))
  (should-not (bcat-sandhi-join "ca" nil))
  (should (equal '("diś + gaja") (bcat-sandhi-unverified "diggaja" "diś-gaja"))))

(provide 'bcat-sandhi-test)
;;; bcat-sandhi-test.el ends here
