#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.12"
# dependencies = ["numpy>=2.5.5"]
# ///
"""크리스마스트리 코드 아트 — 코드가 쳐지는 만큼 글자로 트리가 그려져요.
    ./art.py            # 실행 (끝낼 때 Ctrl+C) — 이 파일 하나만 있으면 돼요
    uv run art.py       # 윈도우거나 ./art.py 가 안 되면 이렇게
iTerm2나 VS Code 터미널에서 돌려요 (맥 기본 터미널은 색이 다르게 나올 수 있어요)
필요한 것: uv 하나  (맨 위에 적힌 파이썬과 numpy는 uv가 알아서 준비해요)
터미널 창은 가로 96칸 · 세로 64줄이 딱 좋아요 (세로가 모자라면 트리를 줄여 맞춰요)
"""
import shutil
import sys
import time
import numpy as np

COLS = 96                      # 그림 가로 칸
FIT = (shutil.get_terminal_size((COLS, 64)).lines - 14) / 50
FIT = min(1, max(.4, FIT))     # 터미널 세로가 모자라면 트리를 줄여요
VIEW, TOP = 54 * FIT, int(50 * FIT)     # 트리 자리, 문구가 시작하는 줄
ROWS = TOP + 13                # 그림 세로 줄 (트리 + 문구)
SHADE = " .,:;-=+*#%@"         # 어두운 글자 → 밝은 글자
LOOP = 17.5                    # 트리가 한 바퀴 도는 시간 (초)
rng = np.random.default_rng(1225)
C = lambda *rgb: np.array(rgb, float)

# 색 — 숫자 세 개가 빨강·초록·파랑 (0~255)
RED, GOLD, WHITE = C(235, 45, 55), C(255, 190, 60), C(255, 248, 235)
GREEN, PINE, SNOW = C(90, 230, 110), C(30, 150, 75), C(190, 215, 255)
PINK, BLUE, SILVER = C(255, 95, 175), C(60, 110, 255), C(215, 220, 235)
WARM, WOOD = C(255, 225, 160), C(120, 70, 45)
LIGHT = np.array([-.45, .55, .7]) / np.linalg.norm([-.45, .55, .7])

# 코드가 쳐지는 만큼 그림이 생겨요
# 「▶ 이름」 표시가 붙은 줄을 커서가 지나가면 그 부분이 생겨요
SRC = open(__file__, encoding="utf-8").read().split("\n")
MARK = "# " + "▶ "
WHERE = {l.split(MARK)[1].split()[0]: i
         for i, l in enumerate(SRC) if MARK in l}
ORDER = sorted(WHERE, key=WHERE.get)
LINE = 1e9            # 지금 몇 번째 줄까지 쳤는지


def grown(name):
    """그 부분이 얼마나 생겼나 0~1 — 자기 코드가 쳐지는 동안 자라요"""
    a = WHERE[name]
    b = min([WHERE[n] for n in ORDER if WHERE[n] > a] or [len(SRC) - 1])
    return float(np.clip((LINE - a) / (b - a), 0, 1))


def ease(v):
    v = np.clip(v, 0, 1)
    return 1 - (1 - v) ** 3


def spin(P, t):
    """돌림판처럼 y축으로 빙글 — 트리랑 선물이 같이 돌아요"""
    a = 2 * np.pi * t / LOOP
    c, s = np.cos(a), np.sin(a)
    return np.c_[P[:, 0] * c + P[:, 2] * s, P[:, 1],
                 -P[:, 0] * s + P[:, 2] * c]


def shade(N, t, base, amb=.3):
    """면이 빛을 받는 만큼 밝게 — 빛은 왼쪽 위 앞에서 와요"""
    lit = np.clip(spin(N, t) @ LIGHT, 0, 1)
    return base * (amb + (1 - amb) * lit)[:, None]


def silhouette(y):
    """높이 y에서 트리 바깥 반지름"""
    r = np.zeros_like(y)
    for y0, y1, rb in TIERS:
        h = (y - y0) / (y1 - y0)
        r = np.maximum(r, np.where((h >= 0) & (h <= 1), rb * (1 - h), 0))
    return r


# ── 화면에 옮기기 ───────────────────────────────
CAM, FX, FY, YC = 4.6, 140 * FIT, 70 * FIT, -.04


def project(P):
    z = CAM - P[:, 2]
    x = np.floor(COLS / 2 + P[:, 0] * FX / z).astype(int)
    y = np.floor(VIEW / 2 - (P[:, 1] - YC) * FY / z).astype(int)
    ok = (x >= 0) & (x < COLS) & (y >= 0) & (y < ROWS)
    return y * COLS + x, z, ok


class Canvas:
    """한 장면에 쌓이는 것 — 단단한 점 · 빛나는 점 · 글자"""
    def __init__(self):
        self.solid, self.glow, self.marks, self.text = [], [], [], []


LAYERS = []


def layer(f):
    LAYERS.append(f)
    return f


def frame(t):
    cv = Canvas()
    for draw in LAYERS:
        draw(t, cv)
    N = ROWS * COLS
    img, depth = np.zeros((N, 3)), np.full(N, 99.0)
    if cv.solid:                       # 가까운 점이 먼 점을 가려요
        P = np.concatenate([p for p, _ in cv.solid])
        col = np.concatenate([np.broadcast_to(c, (len(p), 3))
                              for p, c in cv.solid])
        i, z, ok = project(P)
        i, z, col = i[ok], z[ok], col[ok]
        o = np.lexsort((z, i))
        first = o[np.unique(i[o], return_index=True)[1]]
        img[i[first]], depth[i[first]] = col[first], z[first]
    for P, col in cv.glow:             # 빛은 겹칠수록 더 밝아져요
        i, z, ok = project(P)
        ok &= z < depth[np.clip(i, 0, N - 1)] + .03
        c = np.broadcast_to(col, (len(P), 3))
        np.add.at(img, i[ok], c[ok])
    B = img.max(1) / 255
    k = np.clip((B * (len(SHADE) - 1) + .35).astype(int), 0, 11)
    chars = np.array(list(SHADE))[k]
    hot = np.clip(B - 1, 0, 1)[:, None]             # 아주 밝으면 하얗게
    rgb = img / np.maximum(B, 1e-3)[:, None] * np.clip(B, .45, 1)[:, None]
    rgb = rgb * (1 - hot) + 255 * hot
    for P, ch, col in cv.marks:        # 글자 하나로 찍는 것 (하트)
        i, z, ok = project(P)
        for j in np.flatnonzero(ok & (z < depth[np.clip(i, 0, N - 1)])):
            chars[i[j]], rgb[i[j]] = ch, col[j]
    for r, c, ch, col in cv.text:      # 화면에 바로 쓰는 글자들
        r, c = np.floor(r).astype(int), np.floor(c).astype(int)
        ok = (r >= 0) & (r < ROWS) & (c >= 0) & (c < COLS)
        i = r[ok] * COLS + c[ok]
        chars[i], rgb[i] = ch[ok], col[ok]
    rgb = np.clip(rgb, 0, 255).astype(np.uint8).reshape(ROWS, COLS, 3)
    done = sum(grown(n) for n in ORDER[:-1]) / (len(ORDER) - 1)
    info = {"spin": f"{360 * t / LOOP % 360:05.1f}°",
            "built": f"{done * 100:3.0f}%"}
    return chars.reshape(ROWS, COLS), rgb, info


# ── 0. 우주처럼 반짝이는 별 (처음부터 깔려 있어요) ──
sr = np.random.default_rng(7)
NSKY = 520
SKY = np.c_[sr.uniform(-2.6, 2.6, NSKY), sr.uniform(-.7, 2.7, NSKY),
            np.full(NSKY, -2.5)]
SKY_B = sr.choice([.18, .3, .48, .7], NSKY, p=[.4, .32, .2, .08])
SKY_PH = sr.uniform(0, 6.3, NSKY)                  # 깜빡이는 때가 제각각
SKY_SP = sr.uniform(.8, 2.6, NSKY)


@layer
def sky(t, cv):
    tw = .6 + .4 * np.sin(t * SKY_SP + SKY_PH)
    cv.glow.append((SKY, SNOW * (SKY_B * tw * .6)[:, None]))
    for ch, m in (("+", (SKY_B > .4) & (tw > .6)),  # 밝을 때만 + 와 * 로
                  ("*", (SKY_B > .6) & (tw > .9))):
        cv.marks.append((SKY[m], ch, WHITE * (SKY_B[m] * tw[m])[:, None]))


# 은하수 — 옅은 별빛 띠가 비스듬히 지나가요
u = sr.normal(0, 1, 2600)
MILKY = np.c_[sr.uniform(-2.8, 2.8, 2600), 1.25 + .3 * u, np.full(2600, -2.6)]
MILKY[:, 1] += MILKY[:, 0] * .35 + .25 * np.sin(MILKY[:, 0] * 1.3)
MILKY_B = .055 * np.exp(-u ** 2 / 2)


def planet(r, n=2600):
    """공 모양 점들 — 행성 하나"""
    d = sr.normal(size=(n, 3))
    return d / np.linalg.norm(d, axis=1, keepdims=True) * r


# (자리 x, y, 크기, 색, 고리 있음?)  — 트리 뒤 가장자리에 둬요
PLANETS = [(-1.55, 1.9, .3, C(200, 212, 240), True),      # 고리 달린 별
           (1.7, 1.65, .3, C(90, 135, 255), False),        # 푸른 별
           (-1.9, .55, .16, C(175, 150, 255), False)]      # 보랏빛 별
BALLP = {r: planet(r) for _, _, r, _, _ in PLANETS}
k = sr.random(1600) * 2 * np.pi
RINGP = np.c_[np.cos(k), np.zeros(1600), np.sin(k)] * sr.uniform(1.5, 2.0, 1600)[:, None]
RINGP = RINGP[::3]


@layer
def space(t, cv):
    cv.glow.append((MILKY, SNOW * MILKY_B[:, None]))
    for i, (x, y, r, col, ring) in enumerate(PLANETS):
        c = np.array([x, y + .03 * np.sin(t * .6 + i), -2.4])   # 천천히 둥실
        D = BALLP[r]
        lit = np.clip(D @ [-.4, .3, .87] / r, 0, 1)            # 한쪽만 밝게
        band = 1 + .12 * np.sin(D[:, 1] / r * 9 + t * .5)       # 줄무늬
        cv.solid.append((D + c, col * (.3 + .65 * lit ** 1.5 * band)[:, None]))
        if ring:                                    # 기울어진 고리
            R = RINGP * r
            R = np.c_[R[:, 0], R[:, 2] * .35 + R[:, 0] * .12, R[:, 2]]
            front = R[:, 2] > 0
            cv.glow.append((R[front] + c + [0, 0, .3], col * .2))
            cv.glow.append((R[~front] + c, col * .1))


# ── 1. 눈 쌓인 땅 ────────────────────────────────
GR = 1.6 * np.sqrt(rng.random(9000))
GA = rng.uniform(0, 2 * np.pi, 9000)
GROUND = np.c_[GR * np.sin(GA), np.full(9000, -1.0), GR * np.cos(GA)]
DRIFT = .45 + .55 * np.sin(GA * 5 + GR * 4) ** 2     # 눈 더미 결


@layer
def ground(t, cv):                                  # ▶ 땅
    m = GR < 1.6 * ease(grown("땅")) + .001         # 가운데부터 퍼져요
    P = spin(GROUND[m], t)
    P[:, 1] += .04 * DRIFT[m]
    glow = np.exp(-GR[m] * 1.8) * grown("전구")     # 전구 불빛이 비침
    col = SNOW * (.28 * DRIFT[m])[:, None] + GOLD * (.4 * glow)[:, None]
    cv.solid.append((P, col))


# ── 2. 트리 — 원뿔 네 층을 아래부터 쌓아요 ────────
TIERS = [(-.86, -.1, .98), (-.5, .3, .8), (-.12, .66, .6), (.28, 1.02, .4)]
parts = []
for y0, y1, rb in TIERS:
    n = 7000
    h = 1 - np.sqrt(1 - rng.random(n))             # 아래가 넓으니 점도 많이
    a = rng.uniform(0, 2 * np.pi, n)
    r = rb * (1 - h) * (1 + .09 * np.sin(a * 11 + h * 25))  # 가지 끝 결
    y = y0 + (y1 - y0) * h - .06 * (1 - h) * (np.sin(a * 7) > .3)
    nrm = np.c_[np.sin(a), np.full(n, rb / (y1 - y0)), np.cos(a)]
    parts.append(np.c_[r * np.sin(a), y, r * np.cos(a), nrm, h])
TREE = np.concatenate(parts)
DUST = (TREE[:, 6] < .12) & (rng.random(len(TREE)) < .35)  # 가지 끝 눈
TREE_N = TREE[:, 3:6] / np.linalg.norm(TREE[:, 3:6], axis=1, keepdims=True)
TREE_C = PINE + (GREEN - PINE) * rng.random(len(TREE))[:, None]
TREE_C[DUST] = SNOW * .9
TRUNK = np.c_[.11 * np.sin(np.arange(900)), rng.uniform(-1, -.8, 900),
              .11 * np.cos(np.arange(900))]


SWIRL = np.sort(sr.random(180))                     # 회오리 알갱이 자리


@layer
def tree(t, cv):                                    # ▶ 트리
    g = grown("트리")
    top = -1 + 2.1 * g                              # 여기까지 자랐어요
    m = TREE[:, 1] < top
    col = shade(TREE_N[m], t, TREE_C[m], .4) * 1.25
    tip = np.clip(1 - (top - TREE[m, 1]) / .1, 0, 1)    # 방금 생긴 곳은 하얗게
    col = col * (1 - tip[:, None]) + WHITE * (1.1 * tip)[:, None]
    cv.solid.append((spin(TREE[m, :3], t), col))
    cv.solid.append((spin(TRUNK, t), WOOD * .6))
    if 0 < g < 1:                                   # 흰 회오리가 감아 올라가요
        k = SWIRL                                   # 0~1, 앞쪽일수록 밝게
        fade = min(1, (1 - g) / .1)                 # 꼭대기에 다 오면 사그라짐
        for arm in range(2):
            y = top + .06 - .32 * k
            r = silhouette(np.clip(y, -.86, 1.0)) * 1.05 + .06
            for tail in (0, .12, .24):              # 꼬리를 끌며 돌아요
                a = y * 15 - t * 9 + arm * np.pi + tail
                P = np.c_[r * np.sin(a), y, r * np.cos(a)]
                b = (.2 + .8 * (1 - k) ** 1.3) * (1 - tail * 2.5) * fade
                up = y > -.97                       # 땅 밑으로는 안 내려가요
                cv.glow.append((P[up], WHITE * b[up, None]))
    over = LINE - WHERE["장식"]                     # 꼭대기에 닿으면 반짝
    if 0 <= over < 10:
        f = 1 - over / 10
        q = np.linspace(0, 1, 30)
        for dx, dy, L in ((1, 0, .5), (-1, 0, .5), (0, 1, .5), (0, -1, .5),
                          (.7, .7, .25), (-.7, .7, .25),
                          (.7, -.7, .25), (-.7, -.7, .25)):
            ray = np.c_[dx * q * L * f, dy * q * L * f, np.zeros(30)]
            cv.glow.append((ray + [0, 1.08, .1], WHITE * (f * (1 - q))[:, None]))
        cv.glow.append((np.array([[0, 1.08, .1]]), WHITE * 4 * f))


# ── 3. 장식 볼 — 빨강 · 금색 · 은색 ─────────────
K = 34
OY = np.linspace(-.78, .85, K)
OA = np.arange(K) * 2.39996                        # 해바라기 씨 배치
OR = silhouette(OY) * 1.02 + .04
BALLS = np.c_[OR * np.sin(OA), OY, OR * np.cos(OA)]
BALL_C = np.array([RED, GOLD, SILVER])[np.arange(K) % 3]
DOT = rng.normal(size=(60, 3))
DOT /= np.linalg.norm(DOT, axis=1, keepdims=True)


@layer
def ornaments(t, cv):                               # ▶ 장식
    g = grown("장식") * K
    for k in range(K):
        s = ease(g - k) * .055                      # 하나씩 톡톡 생겨요
        if s <= 0:
            continue
        col = shade(DOT, t, np.broadcast_to(BALL_C[k], (60, 3)), .25)
        spec = np.clip(spin(DOT, t) @ LIGHT, 0, 1) ** 12
        col = col + 255 * spec[:, None]             # 반짝 하이라이트
        cv.solid.append((spin(BALLS[k] + DOT * s, t), col))


# ── 4. 전구 줄 — 트리를 빙글빙글 감아요 ───────────
NB = 170
S = np.linspace(0, 1, NB)
LY = -.82 + 1.72 * S
LA = S * 2 * np.pi * 5.5
LR = silhouette(LY) * 1.03 + .03
BULBS = np.c_[LR * np.sin(LA), LY, LR * np.cos(LA)]
BULB_C = np.array([WARM, RED, GOLD, GREEN])[np.arange(NB) % 4]


@layer
def lights(t, cv):                                  # ▶ 전구
    on = S < grown("전구")                          # 아래부터 켜져요
    fin = grown("실행")                             # 다 그리면 줄줄이 반짝
    tw = .55 + .45 * np.sin(t * 3 + np.arange(NB) * 1.7)
    chase = np.exp(-((np.arange(NB) - t * 40) % 24) / 3) * fin
    b = (tw + 1.2 * chase)[on, None] * 1.1
    P = spin(BULBS[on], t)
    cv.glow.append((P, BULB_C[on] * b))
    for dx in (-.025, .025):                        # 불빛이 살짝 번지게
        cv.glow.append((P + [dx, 0, 0], BULB_C[on] * b * .35))


# ── 5. 꼭대기 별 ──────────────────────────────
ang = np.pi / 2 + np.arange(10) * np.pi / 5
rad = np.where(np.arange(10) % 2 == 0, .26, .11)
TIPS = np.c_[rad * np.cos(ang), rad * np.sin(ang)]
u, v = rng.random((2, 4000))
flip = u + v > 1
u, v = np.where(flip, 1 - u, u), np.where(flip, 1 - v, v)
tri = rng.integers(0, 10, 4000)
STAR = TIPS[tri] * u[:, None] + TIPS[(tri + 1) % 10] * v[:, None]


@layer
def star(t, cv):                                    # ▶ 별
    s = ease(grown("별") * 1.4)
    if s <= 0:
        return
    P = np.c_[STAR * s, np.zeros(len(STAR))] + [0, 1.17, .05]
    edge = np.linalg.norm(STAR, axis=1) / .26
    cv.solid.append((P, GOLD * (1.25 - .5 * edge)[:, None]))
    fl = .6 + .4 * np.sin(t * 5) ** 2               # 반짝반짝
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1),
                   (.6, .6), (-.6, .6), (.6, -.6), (-.6, -.6)):
        k = np.linspace(0, 1, 30)
        L = (.42 if dx * dy == 0 else .26) * s * fl
        ray = np.c_[dx * k * L, dy * k * L / 2, np.zeros(30)]
        cv.glow.append((ray + [0, 1.17, .1], WARM * (1 - k)[:, None]))


# ── 6. 분홍 하트 — 설레는 장식 다섯 개 ────────────
HY = np.array([-.55, -.2, .12, .45, .72])
HA = np.array([.4, 2.6, 4.6, 1.5, 3.6])
HR = silhouette(HY) * 1.04 + .06
HEARTS = np.c_[HR * np.sin(HA), HY, HR * np.cos(HA)]


@layer
def hearts(t, cv):                                  # ▶ 하트
    g = grown("하트") * 5
    fin = grown("실행")
    for k in range(5):
        if g > k:
            beat = .7 + .3 * np.sin(t * 4 + k) ** 2 + .3 * fin
            P = spin(HEARTS[k:k + 1], t)
            cv.marks.append((P, "♥", [PINK * min(1.25, beat)]))
            cv.glow.append((P + [0, .03, .02], PINK * .5 * beat))


# ── 7. 선물 상자 — 크기도 색도 다르게 ─────────────
# (자리 각도, 거리, 가로, 높이, 세로, 상자 색, 리본 색)
GIFTS = [(.8, 1.12, .36, .28, .36, WHITE, PINK),
         (-.4, 1.08, .44, .32, .38, RED, GOLD),
         (1.75, 1.0, .3, .22, .3, GREEN, RED),
         (2.8, 1.1, .48, .36, .4, GOLD, RED),
         (-1.7, 1.05, .36, .42, .32, BLUE, WHITE),
         (-2.6, .98, .28, .2, .28, RED, WHITE)]
BOX = []
for a, dist, w, h, d, c1, c2 in GIFTS:
    n = 2600
    f = rng.integers(0, 5, n)[:, None]              # 윗면 + 옆면 넷
    p, q = rng.uniform(-.5, .5, (2, n, 1))
    loc = np.select([f == 0, f == 1, f == 2, f == 3],
                    [np.c_[p * w, np.full(n, h), q * d],
                     np.c_[np.full(n, w / 2), (p + .5) * h, q * d],
                     np.c_[np.full(n, -w / 2), (p + .5) * h, q * d],
                     np.c_[p * w, (q + .5) * h, np.full(n, d / 2)]],
                    np.c_[p * w, (q + .5) * h, np.full(n, -d / 2)])
    nrm = np.select([f == 0, f == 1, f == 2, f == 3],
                    [[0, 1, 0], [1, 0, 0], [-1, 0, 0], [0, 0, 1]],
                    [0, 0, -1]).astype(float)
    rib = (np.abs(loc[:, 0]) < .03) | (np.abs(loc[:, 2]) < .03)
    col = np.where(rib[:, None], c2, c1)
    k = np.linspace(0, 2 * np.pi, 120)              # 위에 리본 매듭 두 개
    bow = np.c_[.07 * np.cos(k) * np.sign(np.sin(k)) + .06 * np.sign(np.sin(k)),
                h + .05 + .04 * np.sin(2 * k), np.zeros(120)]
    loc = np.r_[loc, bow]
    nrm = np.r_[nrm, np.tile([0, 1, 0], (120, 1))]
    col = np.r_[col, np.tile(c2 * 1.1, (120, 1))]
    lid = loc[:, 1] > h * .8
    BOX.append((a, dist, loc, nrm, col, lid))


@layer
def gifts(t, cv):                                   # ▶ 선물
    g = grown("선물") * len(BOX)
    for k, (a, dist, loc, nrm, col, lid) in enumerate(BOX):
        s = ease(g - k)                             # 땅에서 쑥 올라와요
        if s <= 0:
            continue
        P = loc * [1, s, 1]
        c, sn = np.cos(a), np.sin(a)
        P = np.c_[P[:, 0] * c + P[:, 2] * sn + dist * np.sin(a), P[:, 1] - 1,
                  -P[:, 0] * sn + P[:, 2] * c + dist * np.cos(a)]
        N = np.c_[nrm[:, 0] * c + nrm[:, 2] * sn, nrm[:, 1],
                  -nrm[:, 0] * sn + nrm[:, 2] * c]
        cv.solid.append((spin(P, t), shade(N, t, col, .35)))


# ── 8. 눈 — 하늘에서 사르르 (가끔 하트도) ─────────
NS = 420
SX, SZ = rng.uniform(-2.6, 2.6, NS), rng.uniform(-2, 2.6, NS)
SPH, SSP = rng.random(NS) * 3, rng.uniform(.18, .32, NS)


@layer
def snow(t, cv):                                    # ▶ 눈
    n = int(grown("눈") * NS)
    if n == 0:
        return
    k = np.arange(n)
    y = 2.0 - (SPH[:n] + t * SSP[:n]) % 3.0
    x = SX[:n] + .06 * np.sin(t * 1.3 + k)
    P = np.c_[x, y, SZ[:n]]
    heart = k % 60 == 7                             # 눈 사이 작은 하트
    cv.glow.append((P[~heart], WHITE * (.3 + .4 * (k[~heart] % 5 == 0))[:, None]))
    cv.marks.append((P[heart], "♥", np.tile(PINK, (heart.sum(), 1))))


# ── 9. 문구 — 눈송이가 내려앉아 글자가 돼요 ─────────
WORDS = ["""
##   ## ##### #####  #####  ##  ##     #### ##  ## #####  ##  #### ###### ##   ##  ####   ####
### ### ##    ##  ## ##  ## ##  ##    ##    ##  ## ##  ## ## ##      ##   ### ### ##  ## ##
####### ####  #####  #####   ####     ##    ###### #####  ##  ###    ##   ####### ######  ###
## # ## ##    ## ##  ## ##    ##      ##    ##  ## ## ##  ##    ##   ##   ## # ## ##  ##    ##
##   ## ##### ##  ## ##  ##   ##       #### ##  ## ##  ## ## ####    ##   ##   ## ##  ## ####
""", """
##  ##  ##  ##  ##  ##  ##   ##  #####    ####   ##     ##   ##   ####   #####   ##   ####
##  ##  ##  ##  ##  ##  ###  ##  ##  ##  ##  ##  ##     ### ###  ##  ##  ##  ##  ##  ##
######   ####   ##  ##  ## # ##  ##  ##  ######  ##     #######  ##  ##  #####   ##   ###
##  ##    ##    ##  ##  ##  ###  ##  ##  ##  ##  ##     ## # ##  ##  ##  ##  ##  ##     ##
##  ##    ##     ####   ##   ##  #####   ##  ##  ##     ##   ##   ####   #####   ##  ####
"""]
parts = []
for i, art in enumerate(WORDS):
    rows = art.strip("\n").split("\n")
    w = max(map(len, rows))
    g = np.array([list(l.ljust(w)) for l in rows]) == "#"
    r, c = np.nonzero(g)
    nth = np.cumsum(g.any(0) & ~np.r_[False, g.any(0)[:-1]])[c]     # 몇 번째 글자
    side = ~np.c_[g, np.zeros(len(g), bool)][r, c + 1]      # 획의 오른쪽 끝
    parts.append(np.c_[r, c + (COLS - w) // 2, nth, np.full(len(r), i), side])
# 글자 속 줄, 칸, 글자 번호, 몇째 문구, 그늘진 쪽?
WR, WX, WN, WI, WS = np.concatenate(parts).T
WY, NW = TOP + WI * 7 + WR, len(WX)
WAIT = 1.3 * WX / COLS + .5 * WI + .7 * sr.random(NW)       # 왼쪽부터 차례로 (초)
WFALL = np.c_[sr.uniform(16, 40, NW), sr.uniform(-8, 8, NW)]
WPH, WSP = sr.uniform(0, 6.3, NW), sr.uniform(1.2, 3, NW)
WFLAKE = sr.choice(list(".+**"), NW)
LAMP = np.array([RED, WHITE, GREEN])


@layer
def message(t, cv):                                 # ▶ 문구
    age = (LINE - WHERE["문구"]) / 20 - WAIT         # 칸마다 출발한 뒤 몇 초
    k = np.clip(age / 1.2, 0, 1)                    # 0 하늘 → 1 제자리
    far = (1 - k) ** 1.5
    fly, done = (age > 0) & (k < 1), k >= 1
    y = WY - far * WFALL[:, 0]
    x = WX + far * WFALL[:, 1] * np.sin(t * 2 + WPH)
    cv.text.append((y[fly], x[fly], WFLAKE[fly], SNOW * (.4 + .6 * k[fly, None])))

    # 첫 줄은 꼬마전구처럼 색이 글자를 타고 흘러요
    p = t * .9
    f = np.clip((p % 1 - .65) / .35, 0, 1)
    lamp = LAMP[(WN - int(p)) % 3] * (1 - f) + LAMP[(WN - int(p) - 1) % 3] * f
    # 둘째 줄은 금빛에 하얀 광택이 쓱 지나가요
    s = np.exp(-((t * 50 % 160 - 20 - WX - WR * 2) / 6) ** 2)[:, None]
    gold = GOLD * (1.1 - .06 * WR)[:, None] * (1 - s) + WHITE * 1.1 * s
    col = np.where(WI[:, None] == 0, lamp, gold)
    white = np.clip(1.4 - age / 1.2, 0, .4) / .4            # 막 도착하면 하얗게
    heap = np.clip(age / 5 - 1, 0, 1) * np.where(WR == 0, .9, 0)    # 위에 눈이 소복
    white = np.maximum(white, heap)[:, None]
    col = col * (1 - white) + WHITE * white

    # 빛이 왼쪽 위에서 오니까 획의 오른쪽은 그늘 — 입체 글자
    tw = np.sin(t * WSP + WPH)
    b = np.where(WS, .8, 1) * (.95 + .05 * tw)
    ch = np.array(list("#%@"))[np.digitize(b, [.82, .94])]
    spark = tw > .996                               # 가끔 칸 하나가 반짝
    ch = np.where(spark, "*", ch)
    col = np.where(spark[:, None], 255, col * b[:, None])
    # 다 쓰이면 글자가 차례로 폴짝 — 왼쪽에서 오른쪽으로 파도
    hop = ((t - WN * .09 - WI * .35) % 3 < .24) & (age.min() > 1.2)
    cv.text.append(((WY - hop)[done], WX[done], ch[done], col[done]))


# ── 터미널에서 돌리기 ──────────────────────────
if __name__ == "__main__":                          # ▶ 실행
    # 다 그리면 10초쯤 반짝이다가 처음부터 다시 그려요
    SHOW = (len(SRC) - WHERE["땅"]) / 20 + 10
    sys.stdout.write("\x1b[2J\x1b[?25l")
    t0 = time.time()
    try:
        while True:
            t = time.time() - t0
            LINE = WHERE["땅"] + (t % SHOW) * 20     # 1초에 20줄씩 지어요
            chars, rgb, info = frame(t)
            chars, rgb = chars.tolist(), rgb.tolist()   # 리스트가 훨씬 빨라요
            out = ["\x1b[H"]
            for r in range(ROWS):
                for c in range(COLS):
                    ch = chars[r][c]
                    if ch == " ":                   # 빈칸은 색 없이
                        out.append(" ")
                        continue
                    R, G, B = rgb[r][c]
                    out.append(f"\x1b[38;2;{R};{G};{B}m{ch}")
                out.append("\x1b[0m\n")
            out.append(f"spin {info['spin']}  built {info['built']}")
            sys.stdout.write("".join(out))
            sys.stdout.flush()
            time.sleep(max(0, 1 / 30 - (time.time() - t0 - t)))
    except KeyboardInterrupt:
        pass
    finally:
        sys.stdout.write("\x1b[0m\x1b[?25h\n")
