# christmas-tree 🎄

터미널에 코드가 쳐지는 만큼 그려지는 크리스마스트리.

## 실행

macOS / Linux / WSL — 설치할 것 없이 bash와 기본 awk만 써요:

```sh
curl -fsSL https://raw.githubusercontent.com/posimind/christmas-tree/main/run.sh | sh
```

- 끝내기: `Ctrl+C`
- 터미널 창: 가로 96칸 × 세로 64줄 권장, 트루컬러 지원 터미널(iTerm2, VS Code 등)

### 더 짧게

`~/.bashrc`나 `~/.zshrc`에 추가하면 `tree-xmas`만 치면 돼요:

```sh
alias tree-xmas='curl -fsSL https://raw.githubusercontent.com/posimind/christmas-tree/main/run.sh | sh'
```

## Python 판 (원본)

[uv](https://docs.astral.sh/uv/)가 있으면 이렇게도 돼요 (Windows 포함). Python과 numpy는 uv가 준비해요:

```sh
uv run https://raw.githubusercontent.com/posimind/christmas-tree/main/christmas-tree.py
```

## 파일

| 파일 | 내용 |
|---|---|
| `christmas-tree.sh` | bash + awk 판 |
| `christmas-tree.py` | 원본 Python 판 |
| `run.sh` | bash 판을 내려받아 실행 |
