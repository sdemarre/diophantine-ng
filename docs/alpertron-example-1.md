 5 ⁢x² - 13 ⁢x⁢y + y² - 4 ⁢x - 4 ⁢y - 15 ⁢ = 0

The discriminant is D = b² − 4⁢a⁢c = 149

We apply the transformation of Legendre Dx = X + α, Dy = Y + β, and we obtain:

α = 2⁢c⁢d - b⁢e = -60

β = 2⁢a⁢e - b⁢d = -92

5 X² − 13 X⁢Y + Y² = 287719 (1)

where the right-hand side equals −D (a⁢e² − b⁢e⁢d + c⁢d² + f⁢D)

We will have to solve several quadratic modular equations. To do this we have to factor the modulus and find the solution modulo the powers of the prime factors. Then we combine them by using the Chinese Remainder Theorem.

The different moduli are divisors of the right-hand side, so we only have to factor it once.

287719 = 149 × 1931

Searching for solutions X and Y coprime.

We have to solve: 5 T² − 13 T + 1 ≡ 0 (mod 287719 = 149 × 1931)

Solutions modulo 149: 46

Solutions modulo 1931: 1235 and 1471

    T = -143590

    The transformation X = - 143590 ⁢Y - 287719 ⁢k (2) converts 5 X² − 13 X⁢Y + Y² = 287719 to P⁢Y² + Q⁢Yk + R⁢ k² = 1 (3)
    where: P = (a⁢T² + b⁢T + c) / n = 358309, Q = −(2⁢a⁢T + b) = 1 435913, R = a⁢n = 1 438595

    The continued fraction expansion of (Q + D) / (2R) = (1 435913 + 149) / 2 877190 is:
    0+ // 2, 268, 1, 11, 1, 1, 1// (4)

    Solution of (3) found using the convergent Y / (−k) = 539 / 269 of (4)

    X = 1401, Y = 539

    X + α = 1341, Y + β = 447

    Dividing these numbers by D = 149:

    x = 9
    y = 3

    X = -1401, Y = -539

    X + α = -1461, Y + β = -631

    These numbers are not multiple of D = 149.

    The continued fraction expansion of (−Q + D) / (−2R) = (-1 435913 + 149) / (-2 877190) is:
    0+ // 2, 266, 2, 11, 1, 1, 1, 1// (5)

    Solution of (3) found using the convergent Y / (−k) = 64609 / 32244 of (5)

    X = 5126, Y = 64609

    X + α = 5066, Y + β = 64517

    Dividing these numbers by D = 149:

    x = 34
    y = 433

    X = -5126, Y = -64609

    X + α = -5186, Y + β = -64701

    These numbers are not multiple of D = 149.

    x = 9
    y = 3
    T = 28505

    The transformation X = 28505 ⁢Y - 287719 ⁢k (6) converts 5 X² − 13 X⁢Y + Y² = 287719 to P⁢Y² + Q⁢Yk + R⁢ k² = 1 (7)
    where: P = (a⁢T² + b⁢T + c) / n = 14119, Q = −(2⁢a⁢T + b) = -285037, R = a⁢n = 1 438595

    The continued fraction expansion of (Q + D) / (2R) = (-285037 + 149) / 2 877190 is:
    -1+ // 1, 9, 10, 1, 1, 2, 1, 1, 1, 11, 1// (8)

    Solution of (7) found using the convergent Y / (−k) = 2029 / -201 of (8)

    X = 5126, Y = 2029

    X + α = 5066, Y + β = 1937

    Dividing these numbers by D = 149:

    x = 34
    y = 13

    X = -5126, Y = -2029

    X + α = -5186, Y + β = -2121

    These numbers are not multiple of D = 149.

    The continued fraction expansion of (−Q + D) / (−2R) = (285037 + 149) / (-2 877190) is:
    -1+ // 1, 9, 10, 1, 2, 10, 1, 1, 1, 1, 11// (9)

    Solution of (7) found using the convergent Y / (−k) = 17674 / -1751 of (9)

    X = 1401, Y = 17674

    X + α = 1341, Y + β = 17582

    Dividing these numbers by D = 149:

    x = 9
    y = 118

    X = -1401, Y = -17674

    X + α = -1461, Y + β = -17766

    These numbers are not multiple of D = 149.

    x = 34
    y = 13

Recursive solutions:

xn+1 = - 3844 ⁢xn + 305 ⁢yn - 1360 ⁢
yn+1 = - 1525 ⁢xn + 121 ⁢yn - 540 ⁢

and also:
xn+1 = 121 ⁢xn - 305 ⁢yn - 140 ⁢
yn+1 = 1525 ⁢xn - 3844 ⁢yn - 1760 ⁢

