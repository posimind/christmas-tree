# christmas-tree 🎄

터미널에 코드가 쳐지는 만큼 그려지는 크리스마스트리.

## 실행

macOS / Linux / WSL:

```sh
curl -fsSL https://raw.githubusercontent.com/posimind/christmas-tree/main/run.sh | sh
```

[uv](https://docs.astral.sh/uv/)가 이미 있으면 (Windows 포함):

```sh
uv run https://raw.githubusercontent.com/posimind/christmas-tree/main/christmas-tree.py
```

- 끝내기: `Ctrl+C`
- 터미널 창: 가로 96칸 × 세로 64줄 권장, 트루컬러 지원 터미널(iTerm2, VS Code 등)
- Python과 numpy는 uv가 준비해요. uv가 없으면 `run.sh`가 `~/.cache/christmas-tree`에만 받아요.

### 더 짧게

`~/.bashrc`나 `~/.zshrc`에 추가하면 `tree-xmas`만 치면 돼요:

```sh
alias tree-xmas='curl -fsSL https://raw.githubusercontent.com/posimind/christmas-tree/main/run.sh | sh'
```
