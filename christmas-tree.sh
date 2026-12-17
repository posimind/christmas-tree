#!/usr/bin/env bash
# 크리스마스트리 코드 아트 — bash 판 (설치할 것 없음: bash + OS 기본 awk만 써요)
#     ./christmas-tree.sh      # 실행 (끝낼 때 Ctrl+C)
# 터미널 창은 가로 96칸 · 세로 64줄이 딱 좋아요 (세로가 모자라면 트리를 줄여 맞춰요)
#
# bash는 소수 계산을 못 해서 그림은 awk가 그리고, bash는 터미널을 준비하고 되돌려요.
export LC_ALL=C                       # 소수점은 늘 '.', 글자 처리는 바이트로 (빨라요)

size=$( { stty size </dev/tty; } 2>/dev/null )
LINES_NOW=${size%% *}
case $LINES_NOW in ''|0|*[!0-9]*) LINES_NOW=64 ;; esac

# GNU date는 소수점 아래 초까지 알려줘요. 안 되면 정수 초로 시간을 맞춰요
case $(date +%N 2>/dev/null) in ''|*[!0-9]*) FINE=0 ;; *) FINE=1 ;; esac

trap 'printf "\033[0m\033[?7h\033[?25h\n"' EXIT
trap 'exit 0' INT TERM
printf '\033[2J\033[?25l\033[?7l'     # 화면 지우기, 커서 숨기기, 줄바꿈 끄기

awk -v LINES_NOW="$LINES_NOW" -v FINE="$FINE" -f /dev/fd/3 3<<'AWK'
function clip(v, a, b) { return v < a ? a : (v > b ? b : v) }
function ease(v) { v = clip(v, 0, 1); return 1 - (1 - v) ^ 3 }
function uni(a, b) { return a + (b - a) * rand() }
function gauss() { return sqrt(-2 * log(1 - rand())) * cos(2 * PI * rand()) }
function color(name, r, g, b) { R[name] = r; G[name] = g; B[name] = b }

# 그 부분이 얼마나 생겼나 0~1 — 원본에서 그 코드가 쳐지는 동안 자라요
function grown(k) { return clip((LINE - AT[k]) / (AT[k + 1] - AT[k]), 0, 1) }

# 높이 y에서 트리 바깥 반지름
function silhouette(y,    i, h, r) {
    r = 0
    for (i = 1; i <= 4; i++) {
        h = (y - Y0[i]) / (Y1[i] - Y0[i])
        if (h >= 0 && h <= 1 && RB[i] * (1 - h) > r) r = RB[i] * (1 - h)
    }
    return r
}

# ── 화면에 옮기기 — 칸 번호를 돌려줘요 (화면 밖이면 -1). ZC는 카메라까지 거리
function cell(x, y, z,    c, r) {
    ZC = CAM - z
    c = COLS / 2 + x * FX / ZC
    r = VIEW / 2 - (y - YC) * FY / ZC
    if (c < 0 || c >= COLS || r < 0 || r >= ROWS) return -1
    return int(r) * COLS + int(c)
}
function solid(x, y, z, r, g, b,    i) {         # 가까운 점이 먼 점을 가려요
    i = cell(x, y, z)
    if (i >= 0 && ZC < D[i]) { D[i] = ZC; IR[i] = r; IG[i] = g; IB[i] = b }
}
function glow(x, y, z, r, g, b,    i) {          # 빛은 겹칠수록 더 밝아져요
    i = cell(x, y, z)
    if (i >= 0 && ZC < D[i] + .03) { IR[i] += r; IG[i] += g; IB[i] += b }
}
function heart(x, y, z, k,    i) {
    i = cell(x, y, z)
    if (i >= 0 && ZC < D[i]) put(i, "♥", R["PINK"] * k, G["PINK"] * k, B["PINK"] * k)
}
function put(i, ch, r, g, b) { CH[i] = ch; CR[i] = r; CG[i] = g; CB[i] = b }
function text(r, c, ch, cr, cg, cb) {
    if (r >= 0 && r < ROWS && c >= 0 && c < COLS) put(int(r) * COLS + int(c), ch, cr, cg, cb)
}

# ── 준비 — 안 변하는 것은 미리 계산해 둬요 ─────────────
function setup(    i, j, k, n, a, h, r, x, y, z, u, v, w, f, q, s, rows, row, t) {
    PI = atan2(0, -1); srand(1225)
    COLS = 96; LOOP = 17.5
    FIT = clip((LINES_NOW - 14) / 50, .4, 1)
    VIEW = 54 * FIT; TOP = int(50 * FIT); ROWS = TOP + 13; N = ROWS * COLS
    CAM = 4.6; FX = 140 * FIT; FY = 70 * FIT; YC = -.04
    split(". , : ; - = + * # % @", SHADE, " "); SHADE[0] = " "

    color("RED", 235, 45, 55);    color("GOLD", 255, 190, 60);   color("WHITE", 255, 248, 235)
    color("GREEN", 90, 230, 110); color("PINE", 30, 150, 75);    color("SNOW", 190, 215, 255)
    color("PINK", 255, 95, 175);  color("BLUE", 60, 110, 255);   color("SILVER", 215, 220, 235)
    color("WARM", 255, 225, 160); color("WOOD", 120, 70, 45)
    WR = R["WHITE"]; WG = G["WHITE"]; WB = B["WHITE"]
    SR = R["SNOW"]; SG = G["SNOW"]; SB = B["SNOW"]
    k = sqrt(.45 ^ 2 + .55 ^ 2 + .7 ^ 2); LX = -.45 / k; LYY = .55 / k; LZ = .7 / k

    # 순서: 땅 트리 장식 전구 별 하트 선물 눈 문구 실행 (원본의 줄 번호)
    split("214 247 292 315 339 363 409 431 478 513 542", AT, " ")
    GND = 1; TRE = 2; ORN = 3; LIT = 4; STA = 5; HRT = 6; GFT = 7; SNO = 8; MSG = 9; RUN = 10

    # 별과 은하수
    for (i = 0; i < 520; i++) {
        KC[i] = cell(uni(-2.6, 2.6), uni(-.7, 2.7), -2.5)
        r = rand(); KB[i] = r < .4 ? .18 : r < .72 ? .3 : r < .92 ? .48 : .7
        KP[i] = uni(0, 6.3); KS[i] = uni(.8, 2.6)
    }
    for (i = 0; i < 2600; i++) {
        u = gauss(); x = uni(-2.8, 2.8)
        j = cell(x, 1.25 + .3 * u + x * .35 + .25 * sin(x * 1.3), -2.6)
        if (j >= 0) MILK[j] += .055 * exp(-u * u / 2)
    }
    # 행성: 자리 x y, 크기, 색, 고리
    split("-1.55 1.9 .3 200 212 240 1  1.7 1.65 .3 90 135 255 0  -1.9 .55 .16 175 150 255 0", PL, " ")
    for (i = 0; i < 534; i++) {
        a = uni(0, 2 * PI); r = uni(1.5, 2) * .3
        RX[i] = r * cos(a); RZ[i] = r * sin(a); RY[i] = RZ[i] * .35 + RX[i] * .12
    }

    # 땅: 칸마다 눈밭의 어디가 보이는지
    NG = 0
    for (j = int(VIEW / 2) + 1; j < ROWS; j++) {
        w = (YC + .98) * FY / (j + .5 - VIEW / 2); z = CAM - w
        for (i = 0; i < COLS; i++) {
            x = (i + .5 - COLS / 2) / FX * w; r = sqrt(x * x + z * z)
            if (r < 1.6) { GC[NG] = j * COLS + i; GR[NG] = r; GA[NG] = atan2(x, z); GZ[NG++] = w }
        }
    }

    # 트리: 원뿔 네 층
    split("-.86 -.5 -.12 .28", Y0, " "); split("-.1 .3 .66 1.02", Y1, " "); split(".98 .8 .6 .4", RB, " ")
    NT = 0
    for (i = 1; i <= 4; i++) {
        n = int(5200 * RB[i]); k = RB[i] / (Y1[i] - Y0[i]); w = sqrt(1 + k * k)
        for (j = 0; j < n; j++) {
            h = 1 - sqrt(1 - (j + rand()) / n)           # 아래가 넓으니 점도 많이
            a = j * 2.39996                              # 해바라기 씨 배치라 골고루
            r = RB[i] * (1 - h) * (1 + .09 * sin(a * 11 + h * 25))
            TY[NT] = Y0[i] + (Y1[i] - Y0[i]) * h - .06 * (1 - h) * (sin(a * 7) > .3)
            TX[NT] = r * sin(a); TZ[NT] = r * cos(a)
            NX[NT] = sin(a) / w; NY[NT] = k / w * LYY; NZ[NT] = cos(a) / w
            u = rand()
            TR[NT] = 30 + 60 * u; TG[NT] = 150 + 80 * u; TB[NT] = 75 + 35 * u
            if (h < .12 && rand() < .35) { TR[NT] = SR * .9; TG[NT] = SG * .9; TB[NT] = SB * .9 }
            NT++
        }
    }
    for (i = 0; i < 180; i++) SW[i] = rand()             # 회오리 알갱이

    # 장식 볼 (공은 돌아도 공이라 앞면 점만)
    for (i = 0; i < 34; i++) {
        y = -.78 + 1.63 * i / 33; a = i * 2.39996; r = silhouette(y) * 1.02 + .04
        OX[i] = r * sin(a); OY[i] = y; OZ[i] = r * cos(a)
        OC[i] = i % 3 == 0 ? "RED" : i % 3 == 1 ? "GOLD" : "SILVER"
    }
    for (i = 0; i < 24; i++) {
        r = sqrt((i + .5) / 24); a = i * 2.39996
        DX[i] = r * cos(a); DY[i] = r * sin(a); DZ[i] = sqrt(1 - r * r)
        k = clip(DX[i] * LX + DY[i] * LYY + DZ[i] * LZ, 0, 1)
        DL[i] = .25 + .75 * k; DS[i] = 255 * k ^ 12
    }
    # 전구 줄
    for (i = 0; i < 170; i++) {
        s = i / 169; y = -.82 + 1.72 * s; a = s * 11 * PI; r = silhouette(y) * 1.03 + .03
        BX[i] = r * sin(a); BY[i] = y; BZ[i] = r * cos(a)
        BC[i] = i % 4 == 0 ? "WARM" : i % 4 == 1 ? "RED" : i % 4 == 2 ? "GOLD" : "GREEN"
    }
    # 꼭대기 별
    for (i = 0; i < 900; i++) {
        j = i % 10; u = rand(); v = rand(); if (u + v > 1) { u = 1 - u; v = 1 - v }
        r = (j % 2 ? .11 : .26) * u; q = (j % 2 ? .26 : .11) * v
        a = PI / 2 + j * PI / 5; h = a + PI / 5
        SX[i] = r * cos(a) + q * cos(h); SY[i] = r * sin(a) + q * sin(h)
        SE[i] = 1.25 - .5 * sqrt(SX[i] ^ 2 + SY[i] ^ 2) / .26
    }
    split("1 -1 0 0 .6 -.6 .6 -.6", VX, " "); split("0 0 1 -1 .6 .6 -.6 -.6", VY, " ")
    # 하트
    split("-.55 -.2 .12 .45 .72", HY, " "); split(".4 2.6 4.6 1.5 3.6", HA, " ")
    for (i = 1; i <= 5; i++) {
        r = silhouette(HY[i]) * 1.04 + .06; HX[i] = r * sin(HA[i]); HZ[i] = r * cos(HA[i])
    }
    # 선물: 각도 거리 가로 높이 세로 상자색 리본색
    gift(0, .8, 1.12, .36, .28, .36, "WHITE", "PINK");  gift(1, -.4, 1.08, .44, .32, .38, "RED", "GOLD")
    gift(2, 1.75, 1, .3, .22, .3, "GREEN", "RED");      gift(3, 2.8, 1.1, .48, .36, .4, "GOLD", "RED")
    gift(4, -1.7, 1.05, .36, .42, .32, "BLUE", "WHITE"); gift(5, -2.6, .98, .28, .2, .28, "RED", "WHITE")
    # 눈
    for (i = 0; i < 420; i++) {
        FXX[i] = uni(-2.6, 2.6); FZ[i] = uni(-2, 2.6); FP[i] = uni(0, 3); FV[i] = uni(.18, .32)
    }
    words()
}

# 상자 하나: 면 다섯 개(윗면 + 옆면 넷)와 리본 매듭
function gift(b, a, dist, w, h, d, c1, c2,    f, i, j, p, q, x, y, z, nx, ny, nz, c, s, m, col) {
    c = cos(a); s = sin(a)
    for (f = 0; f < 6; f++) {
        nx = (f == 1) - (f == 2); ny = (f == 0 || f == 5); nz = (f == 3) - (f == 4)
        PX[b, f] = nx * c + nz * s; PY[b, f] = ny; PZ[b, f] = nz * c - nx * s
        m = 0
        if (f == 5) for (i = 0; i < 120; i++) {
            p = 2 * PI * i / 119; q = sin(p) > 0 ? 1 : -1
            facet(b, f, m++, (.07 * cos(p) + .06) * q, h + .05 + .04 * sin(2 * p), 0, c, s, dist, c2, 1.1)
        } else for (i = 0; i < 22; i++) for (j = 0; j < 14; j++) {
            p = (i + rand()) / 22 - .5; q = (j + rand()) / 14 - .5
            x = f == 0 || f > 2 ? p * w : nx * w / 2
            z = f == 0 ? q * d : f < 3 ? p * d : nz * d / 2
            y = f == 0 ? h : (q + .5) * h
            col = (x < .03 && x > -.03) || (z < .03 && z > -.03) ? c2 : c1
            facet(b, f, m++, x, y, z, c, s, dist, col, 1)
        }
        PN[b, f] = m
    }
    PD[b, "x"] = dist * s; PD[b, "z"] = dist * c; PW[b] = w; PH[b] = h; PV[b] = d
}
function facet(b, f, m, x, y, z, c, s, dist, col, k,    i) {
    i = (b * 6 + f) * 400 + m
    QX[i] = x * c + z * s + dist * s; QY[i] = y; QZ[i] = z * c - x * s + dist * c
    QR[i] = R[col] * k; QG[i] = G[col] * k; QB[i] = B[col] * k
}

function words(    rows, n, i, j, w, l, line, art, nth, on) {
    ART[0] = "##   ## ##### #####  #####  ##  ##     #### ##  ## #####  ##  #### ###### ##   ##  ####   ####|### ### ##    ##  ## ##  ## ##  ##    ##    ##  ## ##  ## ## ##      ##   ### ### ##  ## ##|####### ####  #####  #####   ####     ##    ###### #####  ##  ###    ##   ####### ######  ###|## # ## ##    ## ##  ## ##    ##      ##    ##  ## ## ##  ##    ##   ##   ## # ## ##  ##    ##|##   ## ##### ##  ## ##  ##   ##       #### ##  ## ##  ## ## ####    ##   ##   ## ##  ## ####"
    ART[1] = "##  ##  ##  ##  ##  ##  ##   ##  #####    ####   ##     ##   ##   ####   #####   ##   ####|##  ##  ##  ##  ##  ##  ###  ##  ##  ##  ##  ##  ##     ### ###  ##  ##  ##  ##  ##  ##|######   ####   ##  ##  ## # ##  ##  ##  ######  ##     #######  ##  ##  #####   ##   ###|##  ##    ##    ##  ##  ##  ###  ##  ##  ##  ##  ##     ## # ##  ##  ##  ##  ##  ##     ##|##  ##    ##     ####   ##   ##  #####   ##  ##  ##     ##   ##   ####   #####   ##  ####"
    NM = 0; LATE = 0
    for (art = 0; art < 2; art++) {
        n = split(ART[art], rows, "|"); w = 0
        for (i = 1; i <= n; i++) if (length(rows[i]) > w) w = length(rows[i])
        nth = 0; on = 0
        for (j = 1; j <= w; j++) {
            l = 0
            for (i = 1; i <= n; i++) if (substr(rows[i], j, 1) == "#") l = 1
            if (l && !on) nth++                          # 몇 번째 글자
            on = l
            for (i = 1; i <= n; i++) if (substr(rows[i], j, 1) == "#") {
                MR[NM] = i - 1; MX[NM] = j - 1 + int((COLS - w) / 2); MN[NM] = nth; MI[NM] = art
                MS[NM] = substr(rows[i], j + 1, 1) != "#"        # 획의 오른쪽 끝은 그늘
                MY[NM] = TOP + art * 7 + i - 1
                MW[NM] = 1.3 * MX[NM] / COLS + .5 * art + .7 * rand()
                if (MW[NM] > LATE) LATE = MW[NM]
                MA[NM] = uni(16, 40); MB[NM] = uni(-8, 8)
                MP[NM] = uni(0, 6.3); MV[NM] = uni(1.2, 3)
                MF[NM] = substr(".+**", int(rand() * 4) + 1, 1); NM++
            }
        }
    }
    LAMP[0] = "RED"; LAMP[1] = "WHITE"; LAMP[2] = "GREEN"
}

# ── 한 장면 그리기 ───────────────────────────────
function frame(t,    i) {
    TH = 2 * PI * t / LOOP; CO = cos(TH); SI = sin(TH)
    LA = CO * LX - SI * LZ; LB = SI * LX + CO * LZ       # 돌아간 만큼 되돌린 빛 방향
    for (i = 0; i < N; i++) { D[i] = 99; IR[i] = IG[i] = IB[i] = 0 }
    split("", CH)
    planets(t); ground(); tree(t); ornaments(); gifts(); star(t)     # 단단한 것
    sky(t); rings(t); swirl(t); lights(t); rays(t)                   # 빛나는 것
    hearts(t); snow(t); message(t)                                   # 글자
    show(t)
}

function planets(t,    p, o, r, cy, cx, i, j, x, y, z, k, i0, i1, j0, j1) {
    for (p = 0; p < 3; p++) {
        o = p * 7; cx = PL[o + 1]; cy = PL[o + 2] + .03 * sin(t * .6 + p); r = PL[o + 3]
        j0 = int(VIEW / 2 - (cy + r - YC) * FY / 7); j1 = int(VIEW / 2 - (cy - r - YC) * FY / 7)
        i0 = int(COLS / 2 + (cx - r) * FX / 7); i1 = int(COLS / 2 + (cx + r) * FX / 7)
        if (j0 < 0) j0 = 0
        for (j = j0; j <= j1; j++) for (i = i0; i <= i1; i++) {
            x = ((i + .5 - COLS / 2) * 7 / FX - cx) / r
            y = (YC - (j + .5 - VIEW / 2) * 7 / FY - cy) / r
            z = 1 - x * x - y * y
            if (z < 0 || i < 0 || i >= COLS) continue
            z = sqrt(z); k = clip(-.4 * x + .3 * y + .87 * z, 0, 1)
            k = .3 + .65 * k ^ 1.5 * (1 + .12 * sin(y * 9 + t * .5))
            z = j * COLS + i; D[z] = 7 - r
            IR[z] = PL[o + 4] * k; IG[z] = PL[o + 5] * k; IB[z] = PL[o + 6] * k
        }
    }
}
function rings(t,    i, y, k) {
    y = PL[2] + .03 * sin(t * .6)
    for (i = 0; i < 534; i++) {
        k = RZ[i] > 0 ? .2 : .1
        glow(RX[i] + PL[1], RY[i] + y, RZ[i] - 2.4 + (RZ[i] > 0) * .3, 200 * k, 212 * k, 240 * k)
    }
}
function sky(t,    i, c, w, k) {
    for (c in MILK) if (D[c] > 7.1) { IR[c] += SR * MILK[c]; IG[c] += SG * MILK[c]; IB[c] += SB * MILK[c] }
    for (i = 0; i < 520; i++) {
        c = KC[i]; if (c < 0 || D[c] < 7.1) continue
        w = .6 + .4 * sin(t * KS[i] + KP[i]); k = KB[i] * w * .6
        IR[c] += SR * k; IG[c] += SG * k; IB[c] += SB * k
        if (KB[i] > .4 && w > .6)                        # 밝을 때만 + 와 * 로
            put(c, KB[i] > .6 && w > .9 ? "*" : "+", WR * KB[i] * w, WG * KB[i] * w, WB * KB[i] * w)
    }
}
function ground(    e, g, i, c, k, w) {
    e = 1.6 * ease(grown(GND)); g = .4 * grown(LIT)      # 가운데부터 퍼져요, 전구 불빛이 비침
    if (e <= 0) return
    for (i = 0; i < NG; i++) if (GR[i] < e) {
        c = GC[i]; D[c] = GZ[i]
        k = .28 * (.45 + .55 * sin((GA[i] - TH) * 5 + GR[i] * 4) ^ 2)
        w = g ? g * exp(-GR[i] * 1.8) : 0
        IR[c] = SR * k + 255 * w; IG[c] = SG * k + 190 * w; IB[c] = SB * k + 60 * w
    }
}
function tree(t,    g, i, x, y, z, w, c, r, k, p, top) {
    for (i = 0; i < 160; i++)                            # 기둥
        solid(.11 * sin(i), -1 + .2 * i / 160, .11 * cos(i), 72, 42, 27)
    g = grown(TRE); top = -1 + 2.1 * g                   # 여기까지 자랐어요
    if (g <= 0) return
    for (i = 0; i < NT; i++) {
        y = TY[i]; if (y >= top) continue
        z = TZ[i] * CO - TX[i] * SI
        if (z < -.3) continue                            # 뒤쪽은 어차피 안 보여요
        w = CAM - z
        c = int(VIEW / 2 - (y - YC) * FY / w) * COLS + int(COLS / 2 + (TX[i] * CO + TZ[i] * SI) * FX / w)
        if (w >= D[c]) continue
        D[c] = w
        k = NX[i] * LA + NY[i] + NZ[i] * LB
        k = k > 0 ? .5 + .75 * k : .5
        if (top - y < .1) {                              # 방금 생긴 곳은 하얗게
            p = 1 - (top - y) / .1; k *= 1 - p; p *= 1.1
            IR[c] = TR[i] * k + WR * p; IG[c] = TG[i] * k + WG * p; IB[c] = TB[i] * k + WB * p
        } else { IR[c] = TR[i] * k; IG[c] = TG[i] * k; IB[c] = TB[i] * k }
    }
}
function swirl(t,    g, top, arm, tail, i, k, y, r, a, b, fade, over, f, q, L, dx, dy) {
    g = grown(TRE); top = -1 + 2.1 * g
    if (g > 0 && g < 1) {                                # 흰 회오리가 감아 올라가요
        fade = (1 - g) / .1; if (fade > 1) fade = 1
        for (i = 0; i < 180; i++) {
            k = SW[i]; y = top + .06 - .32 * k
            if (y <= -.97) continue
            r = silhouette(clip(y, -.86, 1)) * 1.05 + .06
            for (arm = 0; arm < 2; arm++) for (tail = 0; tail < .3; tail += .12) {
                a = y * 15 - t * 9 + arm * PI + tail
                b = (.2 + .8 * (1 - k) ^ 1.3) * (1 - tail * 2.5) * fade
                glow(r * sin(a), y, r * cos(a), WR * b, WG * b, WB * b)
            }
        }
    }
    over = LINE - AT[ORN]                                # 꼭대기에 닿으면 반짝
    if (over < 0 || over >= 10) return
    f = 1 - over / 10
    for (i = 0; i < 8; i++) {
        L = i < 4 ? .5 : .25; dx = i < 4 ? VX[i + 1] : VX[i + 1] * 7 / 6; dy = i < 4 ? VY[i + 1] : VY[i + 1] * 7 / 6
        for (q = 0; q < 30; q++) {
            k = q / 29; b = f * (1 - k)
            glow(dx * k * L * f, 1.08 + dy * k * L * f, .1, WR * b, WG * b, WB * b)
        }
    }
    glow(0, 1.08, .1, WR * 4 * f, WG * 4 * f, WB * 4 * f)
}
function ornaments(    g, k, s, x, z, i, l, p, c) {
    g = grown(ORN) * 34
    for (k = 0; k < 34 && k < g; k++) {                  # 하나씩 톡톡 생겨요
        s = ease(g - k) * .055; c = OC[k]
        x = OX[k] * CO + OZ[k] * SI; z = OZ[k] * CO - OX[k] * SI
        if (z < -.2) continue
        for (i = 0; i < 24; i++) {
            l = DL[i]; p = DS[i]                         # 반짝 하이라이트
            solid(x + DX[i] * s, OY[k] + DY[i] * s, z + DZ[i] * s, R[c] * l + p, G[c] * l + p, B[c] * l + p)
        }
    }
}
function lights(t,    g, fin, i, b, x, z, c, r, gg, bb) {
    g = grown(LIT); fin = grown(RUN)                     # 아래부터 켜지고, 다 그리면 줄줄이 반짝
    for (i = 0; i < 170 && i / 169 < g; i++) {
        b = (i - t * 40) % 24; if (b < 0) b += 24
        b = (.55 + .45 * sin(t * 3 + i * 1.7) + 1.2 * exp(-b / 3) * fin) * 1.1
        x = BX[i] * CO + BZ[i] * SI; z = BZ[i] * CO - BX[i] * SI; c = BC[i]
        r = R[c] * b; gg = G[c] * b; bb = B[c] * b
        glow(x, BY[i], z, r, gg, bb)
        glow(x - .025, BY[i], z, r * .35, gg * .35, bb * .35)        # 살짝 번지게
        glow(x + .025, BY[i], z, r * .35, gg * .35, bb * .35)
    }
}
function star(t,    s, i) {
    s = ease(grown(STA) * 1.4); if (s <= 0) return
    for (i = 0; i < 900; i++)
        solid(SX[i] * s, 1.17 + SY[i] * s, .05, 255 * SE[i], 190 * SE[i], 60 * SE[i])
}
function rays(t,    s, f, i, q, k, L) {
    s = ease(grown(STA) * 1.4); if (s <= 0) return
    f = .6 + .4 * sin(t * 5) ^ 2                         # 반짝반짝
    for (i = 1; i <= 8; i++) {
        L = (i < 5 ? .42 : .26) * s * f
        for (q = 0; q < 30; q++) {
            k = q / 29
            glow(VX[i] * k * L, 1.17 + VY[i] * k * L / 2, .1, 255 * (1 - k), 225 * (1 - k), 160 * (1 - k))
        }
    }
}
function hearts(t,    g, fin, k, b, x, z) {
    g = grown(HRT) * 5; fin = grown(RUN)
    for (k = 1; k <= 5 && g > k - 1; k++) {
        b = .7 + .3 * sin(t * 4 + k - 1) ^ 2 + .3 * fin
        x = HX[k] * CO + HZ[k] * SI; z = HZ[k] * CO - HX[k] * SI
        heart(x, HY[k], z, b > 1.25 ? 1.25 : b)
        glow(x, HY[k] + .03, z + .02, 127 * b, 47 * b, 87 * b)
    }
}
function gifts(    g, b, s, f, nx, nz, x, z, i, e, k, w, c, r) {
    g = grown(GFT) * 6
    for (b = 0; b < 6 && b < g; b++) {
        s = ease(g - b)                                  # 땅에서 쑥 올라와요
        for (f = 0; f < 6; f++) {
            nx = PX[b, f] * CO + PZ[b, f] * SI; nz = PZ[b, f] * CO - PX[b, f] * SI
            x = PD[b, "x"] * CO + PD[b, "z"] * SI; z = PD[b, "z"] * CO - PD[b, "x"] * SI
            w = f < 3 ? PW[b] / 2 : PV[b] / 2
            if (!PY[b, f] && nx * (x + nx * w) + nz * (z + nz * w - CAM) > 0) continue   # 등 돌린 면
            k = nx * LX + PY[b, f] * LYY + nz * LZ; k = .35 + .65 * (k > 0 ? k : 0)
            i = (b * 6 + f) * 400; e = i + PN[b, f]
            for (; i < e; i++) {
                w = CAM - QZ[i] * CO + QX[i] * SI
                r = int(VIEW / 2 - (QY[i] * s - 1 - YC) * FY / w)
                c = int(COLS / 2 + (QX[i] * CO + QZ[i] * SI) * FX / w)
                if (r >= ROWS || c < 0 || c >= COLS) continue
                c += r * COLS
                if (w < D[c]) { D[c] = w; IR[c] = QR[i] * k; IG[c] = QG[i] * k; IB[c] = QB[i] * k }
            }
        }
    }
}
function snow(t,    n, k, x, y, b) {
    n = int(grown(SNO) * 420)
    for (k = 0; k < n; k++) {
        y = 2 - (FP[k] + t * FV[k]) % 3; x = FXX[k] + .06 * sin(t * 1.3 + k)
        if (k % 60 == 7) { heart(x, y, FZ[k], 1); continue }         # 눈 사이 작은 하트
        b = k % 5 ? .3 : .7
        glow(x, y, FZ[k], WR * b, WG * b, WB * b)
    }
}
# 문구 — 눈송이가 내려앉아 글자가 돼요
function message(t,    base, i, age, k, f, p, q, c1, c2, r, g, b, s, w, h, tw, ch, all) {
    base = (LINE - AT[MSG]) / 20; if (base <= 0) return
    for (i = 0; i < NM; i++) {                           # 내려오는 중
        age = base - MW[i]; if (age <= 0 || age >= 1.2) continue
        k = age / 1.2; f = (1 - k) ^ 1.5; s = .4 + .6 * k
        text(MY[i] - f * MA[i], MX[i] + f * MB[i] * sin(t * 2 + MP[i]), MF[i], SR * s, SG * s, SB * s)
    }
    p = int(t * .9); f = clip((t * .9 - p - .65) / .35, 0, 1); all = base - LATE > 1.2
    for (i = 0; i < NM; i++) {
        age = base - MW[i]; if (age < 1.2) continue
        if (MI[i] == 0) {                                # 첫 줄은 꼬마전구처럼 색이 흘러요
            q = ((MN[i] - p) % 3 + 3) % 3; c1 = LAMP[q]; c2 = LAMP[(q + 2) % 3]
            r = R[c1] * (1 - f) + R[c2] * f; g = G[c1] * (1 - f) + G[c2] * f; b = B[c1] * (1 - f) + B[c2] * f
        } else {                                         # 둘째 줄은 금빛에 하얀 광택이 쓱
            s = ((t * 50 % 160 - 20 - MX[i] - MR[i] * 2) / 6) ^ 2; s = s < 20 ? exp(-s) : 0
            k = (1.1 - .06 * MR[i]) * (1 - s); s *= 1.1
            r = 255 * k + WR * s; g = 190 * k + WG * s; b = 60 * k + WB * s
        }
        w = clip(1.4 - age / 1.2, 0, .4) / .4            # 막 도착하면 하얗게
        if (MR[i] == 0) { h = clip(age / 5 - 1, 0, 1) * .9; if (h > w) w = h }       # 위에 눈이 소복
        r = r * (1 - w) + WR * w; g = g * (1 - w) + WG * w; b = b * (1 - w) + WB * w
        tw = sin(t * MV[i] + MP[i])
        k = (MS[i] ? .8 : 1) * (.95 + .05 * tw); ch = k < .82 ? "#" : k < .94 ? "%" : "@"
        if (tw > .996) { ch = "*"; r = g = b = 255; k = 1 }          # 가끔 칸 하나가 반짝
        h = 0
        if (all) { h = (t - MN[i] * .09 - MI[i] * .35) % 3; if (h < 0) h += 3; h = h < .24 }    # 폴짝
        text(MY[i] - h, MX[i], ch, r * k, g * k, b * k)
    }
}

# 칸마다 밝기를 글자로, 색은 24비트로
function show(t,    r, c, i, out, b, k, m, h, ch, x, y, z, code, last, done) {
    printf "\033[H"
    i = 0
    for (r = 0; r < ROWS; r++) {
        out = ""; last = ""
        for (c = 0; c < COLS; c++) {
            if (i in CH) { ch = CH[i]; x = CR[i]; y = CG[i]; z = CB[i] }
            else {
                x = IR[i]; y = IG[i]; z = IB[i]
                b = x > y ? x : y; if (z > b) b = z
                b /= 255; k = int(b * 11 + .35)
                if (k < 1) { out = out " "; i++; continue }
                ch = SHADE[k > 11 ? 11 : k]
                m = b < .45 ? .45 / b : b > 1 ? 1 / b : 1
                h = b > 1 ? (b > 2 ? 255 : 255 * (b - 1)) : 0            # 아주 밝으면 하얗게
                if (h) m *= 1 - h / 255
                x = x * m + h; y = y * m + h; z = z * m + h
            }
            code = (x > 255 ? 255 : int(x)) ";" (y > 255 ? 255 : int(y)) ";" (z > 255 ? 255 : int(z))
            if (code == last) out = out ch
            else { out = out "\033[38;2;" code "m" ch; last = code }
            i++
        }
        print out "\033[0m"
    }
    done = 0; for (k = 1; k <= 9; k++) done += grown(k)
    printf "spin %05.1f°  built %3.0f%%", 360 * t / LOOP % 360, done / 9 * 100
    fflush()
}

# ── 시간 맞추기 ────────────────────────────────
function clock(nap,    cmd, s) {
    cmd = (nap > .004 ? sprintf("sleep %.3f; ", nap) : "") (FINE ? "date +%s.%N" : "date +%s")
    cmd | getline s; close(cmd)
    return s - EPOCH
}
BEGIN {
    setup()
    EPOCH = clock(0); t = 0; dt = .04; sec = 0; cnt = 0
    SHOW = (543 - AT[GND]) / 20 + 10                     # 다 그리면 10초쯤 반짝이다 다시
    while (1) {
        LINE = AT[GND] + (t % SHOW) * 20                 # 1초에 20줄씩 지어요
        frame(t)
        if (FINE) { prev = t; t = clock(nap); nap = clip(nap + .04 - (t - prev), 0, .04) }
        else {                                           # 정수 초만 알 때: 초가 바뀔 때마다 걸음을 맞춰요
            now = clock(.01); t += dt; cnt++
            if (now > sec) {
                if (!synced) { off = now - t; synced = 1 }           # 첫 초는 중간부터라 기준만 잡아요
                else dt = clip((now - sec + (now - off - t) * .5) / cnt, .01, 1)
                sec = now; cnt = 0
            }
        }
    }
}
AWK
