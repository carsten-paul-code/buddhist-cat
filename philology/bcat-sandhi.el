;;; bcat-sandhi.el --- External sandhi worked out from text and padapāṭha -*- lexical-binding: t -*-

;;; Commentary:
;; 5.12.2026 (Prüfung der Handouts MSA IX.64/65, Ursache 2): the „Sandhi“
;; lines of the Sanskrit segments were the model's — rules stated wrongly
;; („visarga before v stays“ beside the text's mahāmāyo vimocane), the
;; junctions the text has missing, „no change“ at every other one.
;; External sandhi is deterministic: this module works the line out from
;; the transmitted text of a segment (saṃhitā) and its padapāṭha.
;;
;;   (bcat-sandhi-join LEFT RIGHT &optional COMPOUND)
;;       what the rules make of two pausa forms (or of two members of a
;;       compound): ((JOINED RULE) …), the regular form first, permitted
;;       variants after it; RULE :none where nothing changes.
;;   (bcat-sandhi-junctions SAMHITA PADAPATHA)
;;       the junctions at which the text shows a change — plists
;;       (:left :right :joined :rule :compound) — and those the text does
;;       not bear out (:left :right :unverified t), in the order of the
;;       text.  A junction the text leaves as it is has no entry.
;;   (bcat-sandhi-line SAMHITA PADAPATHA &optional LANG)
;;       the line for the reader, or nil.
;;   (bcat-sandhi-unverified SAMHITA PADAPATHA)
;;       „L + R“ for every junction that is not found in the text.
;;
;; Nothing is guessed: a change no rule here accounts for (the s of
;; saṃskṛta, the ṇ of rāmāyaṇa, a stem final whose pausa form depends on
;; the word) is unverified, not described.  IAST throughout; the members
;; of a compound are joined by hyphens in the padapāṭha.

;;; Code:

(require 'cl-lib)
(require 'subr-x)
(require 'ucs-normalize)

;; ----------------------------------------------------------------------------
;; Sounds
;; ----------------------------------------------------------------------------

(defconst bcat-sandhi--long '(("a" . "ā") ("i" . "ī") ("u" . "ū") ("ṛ" . "ṝ") ("ḷ" . "ḹ"))
  "The simple vowels, short and long.")

(defconst bcat-sandhi--vowels '("a" "ā" "i" "ī" "u" "ū" "ṛ" "ṝ" "ḷ" "ḹ" "e" "ai" "o" "au"))

(defconst bcat-sandhi--classes
  '(("k" "kh" "g" "gh" "ṅ") ("c" "ch" "j" "jh" "ñ") ("ṭ" "ṭh" "ḍ" "ḍh" "ṇ")
    ("t" "th" "d" "dh" "n") ("p" "ph" "b" "bh" "m"))
  "The five classes of stops: voiceless, aspirate, voiced, voiced
aspirate, nasal.")

(defconst bcat-sandhi--original-r '("punaḥ" "prātaḥ")
  "Words in -aḥ that are known to end in original -r (punar, prātar).
antaḥ is not among them: it is also the nominative of anta.")

(defun bcat-sandhi--first (s)
  "The first sound of S (an aspirate and a diphthong are one sound)."
  (cond ((string-empty-p s) "")
        ((and (> (length s) 1)
              (or (member (substring s 0 2) '("ai" "au"))
                  (and (eq (aref s 1) ?h) (memq (aref s 0) '(?k ?g ?c ?j ?ṭ ?ḍ ?t ?d ?p ?b)))))
         (substring s 0 2))
        (t (substring s 0 1))))

(defun bcat-sandhi--last (s)
  "The last sound of S (an aspirate and a diphthong are one sound)."
  (let ((n (length s)))
    (cond ((zerop n) "")
          ((and (> n 1)
                (or (member (substring s (- n 2)) '("ai" "au"))
                    (and (eq (aref s (1- n)) ?h)
                         (memq (aref s (- n 2)) '(?k ?g ?c ?j ?ṭ ?ḍ ?t ?d ?p ?b)))))
           (substring s (- n 2)))
          (t (substring s (1- n))))))

(defun bcat-sandhi--vowel-p (sound) (member sound bcat-sandhi--vowels))
(defun bcat-sandhi--short-p (sound) (assoc sound bcat-sandhi--long))
(defun bcat-sandhi--simple (vowel)
  "The short form of the simple vowel VOWEL, nil for a diphthong."
  (cond ((assoc vowel bcat-sandhi--long) vowel)
        ((car (rassoc vowel bcat-sandhi--long)))))
(defun bcat-sandhi--lengthened (vowel)
  (or (cdr (assoc vowel bcat-sandhi--long)) vowel))

(defun bcat-sandhi--class (sound)
  "The class of stops SOUND belongs to, or nil."
  (cl-find-if (lambda (c) (member sound c)) bcat-sandhi--classes))

(defun bcat-sandhi--voiced-p (sound)
  "Non-nil when SOUND is voiced: a vowel, a voiced stop, a nasal, a
semivowel or h."
  (or (bcat-sandhi--vowel-p sound)
      (member sound '("y" "r" "l" "v" "h"))
      (let ((class (bcat-sandhi--class sound)))
        (and class (>= (cl-position sound class :test #'equal) 2)))))

(defun bcat-sandhi--sibilant-follows-p (word sound)
  "Non-nil when in WORD a sibilant follows its first sound SOUND (tsaruḥ)."
  (let ((rest (substring word (length sound))))
    (and (not (string-empty-p rest)) (memq (aref rest 0) '(?ś ?ṣ ?s)))))

;; ----------------------------------------------------------------------------
;; The rules
;; ----------------------------------------------------------------------------
;; A candidate is (KEEP REPL DROP RULE EN DE): the first KEEP characters
;; of the left form stay, REPL stands for its end and the beginning of
;; the right form, whose first DROP characters go.

(defun bcat-sandhi--plain (left sep)
  (list (length left) sep 0 :none nil nil))

(defun bcat-sandhi--vowel-rules (left right sep compound)
  "The candidates for LEFT ending in a vowel before RIGHT beginning with
one."
  (let* ((v1 (bcat-sandhi--last left)) (v2 (bcat-sandhi--first right))
         (keep (- (length left) (length v1))) (drop (length v2))
         (s1 (bcat-sandhi--simple v1)) (s2 (bcat-sandhi--simple v2))
         (fuse (lambda (to rule)
                 (let ((d (format "%s + %s → %s" v1 v2 to)))
                   (list (list keep to drop rule d d)))))
         (glide (lambda (to rule)
                  (list keep (concat to sep) 0 rule
                        (format "-%s before %s → -%s" v1 v2 to)
                        (format "-%s vor %s → -%s" v1 v2 to))))
         (hiatus (lambda (to)
                   (list keep (concat to " ") 0 :diphthong-hiatus
                         (format "-%s before %s → -%s, hiatus" v1 v2 to)
                         (format "-%s vor %s → -%s, Hiat" v1 v2 to)))))
    (cond
     ((and s1 (equal s1 s2)) (funcall fuse (bcat-sandhi--lengthened s1) :similar-vowels))
     ((equal s1 "a")
      (cond ((equal s2 "i") (funcall fuse "e" :guna))
            ((equal s2 "u") (funcall fuse "o" :guna))
            ((equal s2 "ṛ") (funcall fuse "ar" :guna))
            ((equal s2 "ḷ") (funcall fuse "al" :guna))
            ((member v2 '("e" "ai")) (funcall fuse "ai" :vrddhi))
            (t (funcall fuse "au" :vrddhi))))
     (s1 (list (funcall glide (cdr (assoc s1 '(("i" . "y") ("u" . "v") ("ṛ" . "r") ("ḷ" . "l"))))
                        :semivowel)))
     ((and (member v1 '("e" "o")) (equal v2 "a") (not compound))
      (list (list (length left) " '" 1 :a-elided
                  (format "a- elided after -%s" v1) (format "a- nach -%s elidiert" v1))))
     (t
      (let ((semi (funcall glide (cdr (assoc v1 '(("e" . "ay") ("o" . "av") ("ai" . "āy") ("au" . "āv"))))
                           :diphthong-semivowel)))
        (cond (compound (list semi))
              ((equal v1 "au") (list semi (funcall hiatus "ā")))
              (t (list (funcall hiatus (if (equal v1 "ai") "ā" "a")) semi))))))))

(defun bcat-sandhi--ch-rules (left sep)
  "The candidates for LEFT ending in a vowel before ch-."
  (let ((doubled (lambda (rule en de)
                   (list (length left) (concat sep "c") 0 rule en de))))
    (if (or (bcat-sandhi--short-p (bcat-sandhi--last left)) (member left '("mā" "ā")))
        (list (funcall doubled :ch-doubled "ch- after a short vowel → cch-"
                       "ch- nach kurzem Vokal → cch-"))
      (list (bcat-sandhi--plain left sep)
            (funcall doubled :ch-doubled-long "ch- after a long vowel → cch- (permitted)"
                     "ch- nach langem Vokal → cch- (zulässig)")))))

(defun bcat-sandhi--sibilant-for (sound)
  "The sibilant of the class of the voiceless stop SOUND, or nil."
  (cond ((member sound '("c" "ch")) "ś") ((member sound '("ṭ" "ṭh")) "ṣ")
        ((member sound '("t" "th")) "s")))

(defun bcat-sandhi--r-rules (left right sep)
  "The candidates for LEFT in original -r (punar) before RIGHT."
  (let* ((c (bcat-sandhi--first right)) (n (length left))
         (pv (bcat-sandhi--last (substring left 0 (1- n))))
         (sib (and (not (bcat-sandhi--sibilant-follows-p right c)) (bcat-sandhi--sibilant-for c))))
    (cond
     ((equal c "r")
      (list (list (- n 1 (length pv)) (concat (bcat-sandhi--lengthened pv) sep) 0 :r-dropped-before-r
                  (format "-%sr before r- → -%s" pv (bcat-sandhi--lengthened pv))
                  (format "-%sr vor r- → -%s" pv (bcat-sandhi--lengthened pv)))))
     ((bcat-sandhi--voiced-p c) (list (bcat-sandhi--plain left sep)))
     (sib (list (list (1- n) (concat sib sep) 0 :visarga-sibilant
                      (format "-r before %s → -%s" c sib) (format "-r vor %s → -%s" c sib))))
     (t (list (list (1- n) (concat "ḥ" sep) 0 :final-visarga
                    (format "-r before %s → -ḥ" c) (format "-r vor %s → -ḥ" c)))))))

(defun bcat-sandhi--visarga-rules (left right sep compound pronoun)
  "The candidates for LEFT in -ḥ before RIGHT; PRONOUN non-nil when LEFT
may be the pronoun saḥ or eṣaḥ."
  (let* ((n (length left)) (c (bcat-sandhi--first right))
         (pv (bcat-sandhi--last (substring left 0 (1- n))))
         (vowel (bcat-sandhi--vowel-p c))
         (ah-o (lambda ()
                 (list (- n 2) (concat "o" sep) 0 :ah-o
                       "-aḥ before a voiced consonant → -o" "-aḥ vor stimmhaftem Konsonanten → -o")))
         (aah (lambda ()
                (list (1- n) sep 0 :aah-aa
                      "-āḥ before a voiced sound → -ā" "-āḥ vor stimmhaftem Laut → -ā")))
         (to-r (lambda ()
                 (list (1- n) (concat "r" sep) 0 :visarga-r
                       (format "-%sḥ before a voiced sound → -%sr" pv pv)
                       (format "-%sḥ vor stimmhaftem Laut → -%sr" pv pv)))))
    (cond
     ((and pronoun (not vowel) (member left '("saḥ" "eṣaḥ")))
      (list (list (1- n) sep 0 :sah-visarga-dropped
                  (format "%s loses -ḥ before a consonant" left)
                  (format "%s verliert -ḥ vor Konsonant" left))))
     ((and vowel (equal pv "a"))
      (if (equal c "a")
          (list (list (- n 2) (if compound "o'" "o '") 1 :ah-o-avagraha
                      "-aḥ before a- → -o, a- elided" "-aḥ vor a- → -o, a- elidiert"))
        (list (list (1- n) " " 0 :ah-hiatus
                    (format "-aḥ before %s- → -a, hiatus" c) (format "-aḥ vor %s- → -a, Hiat" c)))))
     ((and vowel (equal pv "ā")) (list (funcall aah)))
     (vowel (list (funcall to-r)))
     ((member c '("k" "kh" "p" "ph"))
      (let ((kept (bcat-sandhi--plain left sep))
            (sib (lambda (to)
                   (list (1- n) to 0 :compound-sibilant
                         (format "-ḥ before %s → -%s (in a compound)" c to)
                         (format "-ḥ vor %s → -%s (im Kompositum)" c to)))))
        (cond ((not compound) (list kept))
              ((member pv '("a" "ā")) (list kept (funcall sib "s")))
              (t (list (funcall sib "ṣ") kept)))))
     ((and (bcat-sandhi--sibilant-for c) (not (bcat-sandhi--sibilant-follows-p right c)))
      (let ((sib (bcat-sandhi--sibilant-for c)))
        (list (list (1- n) (concat sib sep) 0 :visarga-sibilant
                    (format "-ḥ before %s → -%s" c sib) (format "-ḥ vor %s → -%s" c sib)))))
     ((member c '("ś" "ṣ" "s"))
      (list (bcat-sandhi--plain left sep)
            (list (1- n) (concat c sep) 0 :visarga-assimilated
                  (format "-ḥ before %s → -%s (permitted)" c c)
                  (format "-ḥ vor %s → -%s (zulässig)" c c))))
     ((not (bcat-sandhi--voiced-p c)) (list (bcat-sandhi--plain left sep)))
     ((equal pv "a") (list (funcall ah-o)))
     ((equal pv "ā") (list (funcall aah)))
     ((equal c "r")
      (list (list (- n 1 (length pv)) (concat (bcat-sandhi--lengthened pv) sep) 0
                  :visarga-dropped-before-r
                  (format "-%sḥ before r- → -%s" pv (bcat-sandhi--lengthened pv))
                  (format "-%sḥ vor r- → -%s" pv (bcat-sandhi--lengthened pv)))))
     (t (list (funcall to-r))))))

(defun bcat-sandhi--m-rules (left right sep)
  "The candidates for LEFT in -m before RIGHT."
  (let* ((n (length left)) (c (bcat-sandhi--first right)))
    (if (bcat-sandhi--vowel-p c)
        (list (bcat-sandhi--plain left sep))
      (let ((nasal (car (last (bcat-sandhi--class c)))))
        (delq nil
              (list (list (1- n) (concat "ṃ" sep) 0 :m-anusvara
                          "-m before a consonant → -ṃ" "-m vor Konsonant → -ṃ")
                    (and nasal
                         (list (1- n) (concat nasal sep) 0 :m-class-nasal
                               (format "-m before %s → -%s (permitted)" c nasal)
                               (format "-m vor %s → -%s (zulässig)" c nasal)))))))))

(defun bcat-sandhi--nasal-rules (left right sep)
  "The candidates for LEFT in -n, -ṅ or -ṇ before RIGHT."
  (let* ((n (length left)) (final (substring left (1- n)))
         (c (bcat-sandhi--first right))
         (pv (bcat-sandhi--last (substring left 0 (1- n))))
         (to (lambda (repl rule &optional drop en de)
               (list (1- n) repl (or drop 0) rule
                     (or en (format "-n before %s → -%s" c (string-trim repl)))
                     (or de (format "-n vor %s → -%s" c (string-trim repl))))))
         (sib (and (not (bcat-sandhi--sibilant-follows-p right c)) (bcat-sandhi--sibilant-for c))))
    (cond
     ((bcat-sandhi--vowel-p c)
      (if (bcat-sandhi--short-p pv)
          (list (list n (concat final sep) 0 :nasal-doubled
                      (format "-%s after a short vowel before a vowel → -%s%s" final final final)
                      (format "-%s nach kurzem Vokal vor Vokal → -%s%s" final final final)))
        (list (bcat-sandhi--plain left sep))))
     ((not (equal final "n")) (list (bcat-sandhi--plain left sep)))
     (sib (list (funcall to (concat "ṃ" sib sep) :n-sibilant)))
     ((member c '("j" "jh")) (list (funcall to (concat "ñ" sep) :n-palatal)))
     ((member c '("ḍ" "ḍh")) (list (funcall to (concat "ṇ" sep) :n-retroflex)))
     ((equal c "ś")
      (list (funcall to (concat "ñ" sep) :n-palatal)
            (funcall to (concat "ñ" sep "ch") :n-s-to-ch 1
                     "-n + ś- → -ñ ch- (permitted)" "-n + ś- → -ñ ch- (zulässig)")))
     ((equal c "l")
      (list (funcall to (concat "ṃl" sep) :n-before-l nil
                     "-n before l- → nasalized l" "-n vor l- → nasaliertes l")
            (funcall to (concat "l̐" sep) :n-before-l nil
                     "-n before l- → nasalized l" "-n vor l- → nasaliertes l")))
     (t (list (bcat-sandhi--plain left sep))))))

(defun bcat-sandhi--stop-rules (left right sep compound)
  "The candidates for LEFT in a final stop (k, ṭ, t, p) before RIGHT."
  (let* ((n (length left)) (final (substring left (1- n)))
         (class (bcat-sandhi--class final))
         (voiced (nth 2 class)) (nasal (nth 4 class))
         (c (bcat-sandhi--first right))
         (to (lambda (repl rule &optional drop en de)
               (list (1- n) repl (or drop 0) rule
                     (or en (format "-%s before %s → -%s" final c (string-trim repl)))
                     (or de (format "-%s vor %s → -%s" final c (string-trim repl))))))
         (voice (lambda ()
                  (funcall to (concat voiced sep) :stop-voiced nil
                           (format "-%s before a voiced sound → -%s" final voiced)
                           (format "-%s vor stimmhaftem Laut → -%s" final voiced)))))
    (cond
     ((bcat-sandhi--vowel-p c) (list (funcall voice)))
     ((member c '("n" "m" "ṅ" "ñ" "ṇ"))
      (list (funcall to (concat nasal sep) :stop-nasal) (funcall voice)))
     ((equal c "h")
      (let ((aspirated (funcall to (concat voiced sep voiced "h") :stop-h 1
                                (format "-%s + h- → -%s %sh-" final voiced voiced)
                                (format "-%s + h- → -%s %sh-" final voiced voiced))))
        (if compound (list aspirated) (list aspirated (funcall voice)))))
     ((and (equal final "t") (member c '("c" "ch" "j" "jh" "ṭ" "ṭh" "ḍ" "ḍh" "l")))
      (list (funcall to (concat (cond ((member c '("c" "ch")) "c") ((member c '("j" "jh")) "j")
                                      ((member c '("ṭ" "ṭh")) "ṭ") ((member c '("ḍ" "ḍh")) "ḍ")
                                      (t "l"))
                                sep)
                     :t-assimilated)))
     ((and (equal final "t") (equal c "ś"))
      (list (funcall to (concat "c" sep "ch") :t-s-to-cch 1 "-t + ś- → -c ch-" "-t + ś- → -c ch-")
            (funcall to (concat "c" sep) :t-assimilated)))
     ((equal c "ś")
      (list (bcat-sandhi--plain left sep)
            (list n (concat sep "ch") 1 :s-to-ch
                  "ś- after a stop → ch- (permitted)" "ś- nach Verschlusslaut → ch- (zulässig)")))
     ((bcat-sandhi--voiced-p c) (list (funcall voice)))
     (t (list (bcat-sandhi--plain left sep))))))

(defun bcat-sandhi--word-rules (left right sep compound pronoun)
  "The candidates for the pausa form LEFT before RIGHT."
  (let ((final (bcat-sandhi--last left)) (c (bcat-sandhi--first right)))
    (cond
     ((member left bcat-sandhi--original-r)
      ;; punaḥ is punar: the r-rules on that form, their r written out
      (let* ((n (length left)) (as-r (concat (substring left 0 (1- n)) "r")))
        (mapcar (lambda (cand)
                  (if (= (car cand) n)
                      (append (list (1- n) (concat "r" (nth 1 cand))) (nthcdr 2 cand))
                    cand))
                (bcat-sandhi--r-rules as-r right sep))))
     ((bcat-sandhi--vowel-p final)
      (cond ((bcat-sandhi--vowel-p c) (bcat-sandhi--vowel-rules left right sep compound))
            ((equal c "ch") (bcat-sandhi--ch-rules left sep))
            (t (list (bcat-sandhi--plain left sep)))))
     ((equal final "ḥ") (bcat-sandhi--visarga-rules left right sep compound pronoun))
     ((equal final "r") (bcat-sandhi--r-rules left right sep))
     ((equal final "m") (bcat-sandhi--m-rules left right sep))
     ((member final '("n" "ṅ" "ṇ")) (bcat-sandhi--nasal-rules left right sep))
     ((member final '("k" "ṭ" "t" "p")) (bcat-sandhi--stop-rules left right sep compound))
     (t (list (bcat-sandhi--plain left sep))))))

(defun bcat-sandhi--pausa (stem)
  "The prior member STEM of a compound as the form the rules start from:
\(FORM . KIND) — KIND nil (as it is), `stop' (a final stop in its pausa
form: vāc → vāk, tad → tat), `visarga' (-s → -ḥ) or `n' (the -n of a
stem in -an or -in dropped) —, or nil when the pausa form depends on
the word (diś: dik, viś: viṭ; budh: bhut)."
  (let* ((final (bcat-sandhi--last stem))
         (base (substring stem 0 (- (length stem) (length final))))
         (class (bcat-sandhi--class final)))
    (cond
     ((string-empty-p base) (cons stem nil))
     ((member final '("ś" "ṣ" "h" "j" "jh" "ch")) nil)
     ((equal final "s") (cons (concat base "ḥ") 'visarga))
     ((and (equal final "n") (member (bcat-sandhi--last base) '("a" "i"))) (cons base 'n))
     ((equal final "c") (cons (concat base "k") 'stop))
     ((and class (not (equal final (car class))) (not (equal final (nth 4 class))))
      ;; an aspirate that would throw its breath back (budh → bhut)
      (if (and (equal final (nth 3 class))
               (string-match "\\([gdb]\\)\\(?:[aāiīuūṛṝḷeo]\\|ai\\|au\\)\\'" base))
          nil
        (cons (concat base (car class)) 'stop)))
     (t (cons stem nil)))))

(defun bcat-sandhi--candidates (left right &optional compound member)
  "The candidates for LEFT before RIGHT, each (KEEP REPL DROP RULE EN DE)
on LEFT as given — two words, or with COMPOUND two members of a compound
\(LEFT then a stem).  MEMBER non-nil: LEFT is the last member of a
compound, not a word of its own (haṃ-saḥ is not the pronoun)."
  (let* ((sep (if compound "" " "))
         (pausa (if compound (bcat-sandhi--pausa left) (cons left nil))))
    (when pausa
      (let* ((form (car pausa)) (kind (cdr pausa))
             (n (length left))
             (raw (bcat-sandhi--word-rules form right sep compound (not (or compound member))))
             (plain (concat left sep right))
             (seen '()) (out '()))
        (dolist (cand raw)
          (pcase-let ((`(,keep ,repl ,drop ,rule ,en ,de) cand))
            (pcase kind
              ('n (setq en (concat "stem-final -n dropped in the compound" (if en (concat "; " en) ""))
                        de (concat "stammauslautendes -n fällt im Kompositum" (if de (concat "; " de) ""))
                        rule :stem-n-dropped))
              ((or 'stop 'visarga)
               (when (= keep (length form))
                 ;; the pausa final stays: against the stem it is a change
                 (setq keep (- n (length (bcat-sandhi--last left)))
                       repl (concat (bcat-sandhi--last form) repl))
                 (when (eq rule :none)
                   (setq rule (if (eq kind 'stop) :stop-devoiced :final-visarga)
                         en (format "-%s before %s → -%s" (bcat-sandhi--last left)
                                    (bcat-sandhi--first right) (bcat-sandhi--last form))
                         de (format "-%s vor %s → -%s" (bcat-sandhi--last left)
                                    (bcat-sandhi--first right) (bcat-sandhi--last form)))))
               (when (and (eq kind 'visarga) en)
                 (setq en (replace-regexp-in-string "ḥ before" "s before" en t t)
                       de (replace-regexp-in-string "ḥ vor" "s vor" de t t)))))
            (let ((joined (concat (substring left 0 (min keep n)) repl (substring right drop))))
              (unless (member joined seen)
                (push joined seen)
                (push (if (equal joined plain)
                          (list keep repl drop :none nil nil)
                        (list keep repl drop rule en de))
                      out)))))
        (nreverse out)))))

(defun bcat-sandhi--norm (text)
  "TEXT composed (NFC), in lower case, ṁ as ṃ."
  (string-replace "ṁ" "ṃ" (downcase (ucs-normalize-NFC-string text))))

(defun bcat-sandhi-join (left right &optional compound)
  "What the rules of external sandhi make of LEFT before RIGHT, both in
pausa form: ((JOINED RULE) …) — the regular form first, permitted
variants after it; RULE a keyword, :none where nothing changes.  With
COMPOUND the two are members of a compound: LEFT a stem, the result one
word.  nil for a blank form and where the pausa form of a stem's final
depends on the word."
  (when (and (stringp left) (stringp right)
             (not (string-blank-p left)) (not (string-blank-p right)))
    (let ((left (bcat-sandhi--norm (string-trim left)))
          (right (bcat-sandhi--norm (string-trim right))))
      (mapcar (lambda (cand)
                (list (concat (substring left 0 (min (car cand) (length left)))
                              (nth 1 cand) (substring right (nth 2 cand)))
                      (nth 3 cand)))
              (bcat-sandhi--candidates left right compound)))))

;; ----------------------------------------------------------------------------
;; The junctions of a text
;; ----------------------------------------------------------------------------

(defconst bcat-sandhi--letters "a-zāīūṛṝḷḹṅñṭḍṇśṣḥṃ"
  "The letters of IAST, for a character class.")

(defun bcat-sandhi--stream (text)
  "The letters of TEXT in a row: no brackets with what they hold, no
spaces, daṇḍas, numbers, hyphens, marks of the avagraha or of nasality."
  (replace-regexp-in-string
   (format "[^%s]+" bcat-sandhi--letters) ""
   (replace-regexp-in-string "\\[[^]\n]*\\]" " " (bcat-sandhi--norm text))))

(defun bcat-sandhi--units (padapatha)
  "The members of PADAPATHA's words in order, each (FORM SEAM MEMBER):
SEAM non-nil when the next unit is a member of the same compound, MEMBER
when the word has more than one.  A word's final -ṃ is its -m, punaḥ and
prātaḥ are the words in -r they are, an avagraha at a word's beginning
is its a-; brackets and what is no word are left out."
  (let ((out '()))
    (dolist (word (split-string (replace-regexp-in-string "\\[[^]\n]*\\]" " " (bcat-sandhi--norm padapatha))
                                "[ \t\n]+" t))
      (let* ((word (replace-regexp-in-string "\\`['’ऽ]" "a" word))
             (members (delete "" (mapcar (lambda (m)
                                           (replace-regexp-in-string
                                            (format "[^%s]+" bcat-sandhi--letters) "" m))
                                         (split-string word "-"))))
             (several (cdr members))
             ;; the word's own ending: -ṃ is -m, punaḥ is punar
             (members (append (butlast members)
                              (mapcar (lambda (m)
                                        (let ((m (replace-regexp-in-string "ṃ\\'" "m" m)))
                                          (if (and (not several) (member m bcat-sandhi--original-r))
                                              (concat (substring m 0 -1) "r")
                                            m)))
                                      (last members)))))
        (cl-loop for rest on members
                 do (push (list (car rest) (and (cdr rest) t) (and several t)) out))))
    (nreverse out)))

(defun bcat-sandhi--junction-candidates (unit next)
  "The candidates to look for in the text between UNIT and NEXT (entries
of `bcat-sandhi--units'): the two forms as they are first, then what the
rules give, last — for a form in -aḥ before a voiced sound — the r the
text may show (antar from antaḥ)."
  (let* ((left (car unit)) (right (car next)) (seam (nth 1 unit))
         (sep (if seam "" " "))
         (rules (bcat-sandhi--candidates left right seam (nth 2 unit)))
         (plain (bcat-sandhi--plain left sep))
         (extra (and (not seam) (string-suffix-p "aḥ" left)
                     (bcat-sandhi--voiced-p (bcat-sandhi--first right))
                     (not (equal (bcat-sandhi--first right) "r"))
                     (list (list (1- (length left)) "r " 0 :original-r
                                 "-aḥ from original -r: -ar before a voiced sound"
                                 "-aḥ aus ursprünglichem -r: -ar vor stimmhaftem Laut")))))
    (cons plain (append (cl-remove-if (lambda (c) (and (= (car c) (car plain)) (equal (nth 1 c) sep)
                                                       (zerop (nth 2 c))))
                                      rules)
                        extra))))

(defun bcat-sandhi--repl-stream (repl)
  "The letters of the replacement REPL."
  (replace-regexp-in-string (format "[^%s]+" bcat-sandhi--letters) "" repl))

(defun bcat-sandhi--stable (units index)
  "How many characters at the beginning of the unit INDEX of the vector
UNITS no junction after it changes."
  (let* ((unit (aref units index)) (n (length (car unit))))
    (if (= index (1- (length units)))
        (max 1 (1- n))
      (let ((cands (bcat-sandhi--junction-candidates unit (aref units (1+ index)))))
        (if (cdr cands)
            (apply #'min (mapcar #'car cands))
          ;; no rule knows this final: its last sound may be anything
          (max 0 (- n (length (bcat-sandhi--last (car unit))))))))))

(defun bcat-sandhi--bound (units index)
  "How far the unit INDEX of the vector UNITS is compared with the text
when it stands on the right of a junction: not the sounds a junction
after it may change, and not its ending — a word with the wrong ending
is the text's word at the junction before it.  The last word as far as
its last sound (punar may stand as punaḥ)."
  (let ((n (length (car (aref units index)))))
    (if (= index (1- (length units)))
        (max 1 (1- n))
      (min (bcat-sandhi--stable units index) (max 1 (- n 2))))))

(defun bcat-sandhi--same-p (a b loose)
  "Non-nil when the characters A and B are the same — with LOOSE also ṃ
and a nasal (inside a word saṃgraha is saṅgraha)."
  (or (eq a b)
      (and loose
           (or (and (eq a ?ṃ) (memq b '(?ṅ ?ñ ?ṇ ?n ?m)))
               (and (eq b ?ṃ) (memq a '(?ṅ ?ñ ?ṇ ?n ?m)))))))

(defun bcat-sandhi--fits (text pos left drop cand right stable &optional loose)
  "The number of characters of TEXT the candidate CAND covers from POS —
what is left of LEFT (its first DROP characters gone) with the
candidate's replacement — when TEXT has them there and after them the
beginning of RIGHT, as far as STABLE; else nil.  Inside the two forms ṃ
and the class nasal are one spelling; at the junction they are not —
unless LOOSE (the seam after a member in -ṃ: saṃ-graha is saṅgraha)."
  (pcase-let ((`(,keep ,repl ,rdrop . ,_) cand))
    (when (<= drop keep)
      (let* ((head (substring left drop keep))
             (mid (bcat-sandhi--repl-stream repl))
             (tail (if (> stable rdrop) (substring right rdrop stable) ""))
             (expected (concat head mid tail))
             (strict-from (max 0 (1- (length head))))
             (strict-to (+ (length head) (length mid) 1))
             (ok (<= (+ pos (length expected)) (length text)))
             (i 0))
        (while (and ok (< i (length expected)))
          (unless (bcat-sandhi--same-p (aref expected i) (aref text (+ pos i))
                                       (or loose (not (and (>= i strict-from) (< i strict-to)))))
            (setq ok nil))
          (setq i (1+ i)))
        (and ok (+ (length head) (length mid)))))))

(defun bcat-sandhi--blank-p (text)
  (not (and (stringp text) (not (string-blank-p text)))))

(defun bcat-sandhi--walk (samhita padapatha)
  "The junctions of PADAPATHA followed through the text SAMHITA: a list
of (UNIT NEXT CAND) for every junction found in the text — CAND the
candidate the text has — and (UNIT NEXT) for every one that is not."
  (unless (or (bcat-sandhi--blank-p samhita) (bcat-sandhi--blank-p padapatha))
    (let* ((text (bcat-sandhi--stream samhita))
           (units (vconcat (bcat-sandhi--units padapatha)))
           (pos 0) (drop 0) (located t) (out '()))
      (dotimes (i (max 0 (1- (length units))))
        (let* ((unit (aref units i)) (next (aref units (1+ i)))
               (left (car unit)) (right (car next))
               (stable (bcat-sandhi--bound units (1+ i)))
               (loose (and (nth 1 unit) (string-suffix-p "ṃ" left)))
               (hit nil) (covered nil))
          (when located
            (cl-loop for cand in (bcat-sandhi--junction-candidates unit next)
                     for len = (bcat-sandhi--fits text pos left drop cand right stable loose)
                     when len do (setq hit cand covered len) and return nil))
          (if hit
              (progn (push (list unit next hit) out)
                     (setq pos (+ pos covered) drop (nth 2 hit)))
            (push (list unit next) out)
            ;; take the text up again at the next word
            (let* ((whole (< stable 4))
                   (core (substring right (if whole 0 1) stable))
                   (at (string-search core text pos)))
              (if at
                  (setq located t pos at drop (if whole 0 1))
                (setq located nil))))))
      (nreverse out))))

(defun bcat-sandhi--joined (left cand right)
  "LEFT and RIGHT as the candidate CAND joins them."
  (concat (substring left 0 (min (car cand) (length left))) (nth 1 cand) (substring right (nth 2 cand))))

(defun bcat-sandhi--entries (samhita padapatha lang)
  "The changed and the unverified junctions of the text as plists, the
changed ones with :text, the rule in the words of LANG."
  (delq nil
        (mapcar (lambda (j)
                  (pcase-let ((`(,unit ,next ,cand) j))
                    (cond
                     ((null cand) (list :left (car unit) :right (car next) :unverified t))
                     ((eq (nth 3 cand) :none) nil)
                     (t (list :left (car unit) :right (car next)
                              :joined (bcat-sandhi--joined (car unit) cand (car next))
                              :rule (nth 3 cand) :compound (nth 1 unit)
                              :text (if (equal lang "de") (nth 5 cand) (nth 4 cand)))))))
                (bcat-sandhi--walk samhita padapatha))))

(defun bcat-sandhi-junctions (samhita padapatha)
  "The junctions of the transmitted text SAMHITA as its padapāṭha
PADAPATHA gives the words (the members of a compound joined by hyphens):
for every junction at which the text shows a change a plist (:left L
:right R :joined FORM :rule RULE :compound SEAM) — the two forms, what
the text has made of them, the rule as in `bcat-sandhi-join', SEAM
non-nil inside a compound —, for every junction that is not found in
the text (:left L :right R :unverified t).  In the order of the text; a
junction the text leaves as it is has no entry.  nil for a blank text
or padapāṭha."
  (mapcar (lambda (entry)
            (if (plist-get entry :unverified)
                entry
              (list :left (plist-get entry :left) :right (plist-get entry :right)
                    :joined (plist-get entry :joined) :rule (plist-get entry :rule)
                    :compound (plist-get entry :compound))))
          (bcat-sandhi--entries samhita padapatha nil)))

(defun bcat-sandhi-line (samhita padapatha &optional lang)
  "The sandhi of the text SAMHITA for the reader, worked out with its
padapāṭha PADAPATHA: the junctions at which the text shows a change,
each as „L + R → FORM (rule)“, joined by „ · “ — the rules in English,
with LANG \"de\" in German.  nil when there is none."
  (let ((parts (delq nil
                     (mapcar (lambda (entry)
                               (and (not (plist-get entry :unverified))
                                    (format "%s + %s → %s (%s)"
                                            (plist-get entry :left) (plist-get entry :right)
                                            (plist-get entry :joined) (plist-get entry :text))))
                             (bcat-sandhi--entries samhita padapatha lang)))))
    (and parts (string-join parts " · "))))

(defun bcat-sandhi-unverified (samhita padapatha)
  "„L + R“ for every junction of PADAPATHA that is not found in the text
SAMHITA — the padapāṭha has another word or ending there, or the text a
change no rule here accounts for; nil when every junction is found."
  (delq nil (mapcar (lambda (entry)
                      (and (plist-get entry :unverified)
                           (format "%s + %s" (plist-get entry :left) (plist-get entry :right))))
                    (bcat-sandhi--entries samhita padapatha nil))))

(provide 'bcat-sandhi)
;;; bcat-sandhi.el ends here
