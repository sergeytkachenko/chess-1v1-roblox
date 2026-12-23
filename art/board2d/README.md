# Картинки плоскої дошки (2D)

Дошку й фігури ми не малювали: це відкриті файли з [lichess](https://github.com/lichess-org/lila),
тому плоска дошка виглядає як на lichess.org.

| Що | Файли | Автор | Ліцензія |
| --- | --- | --- | --- |
| Фігури cburnett | `lichess/wP.svg` … `lichess/bK.svg` | Colin M.L. Burnett | GPLv2+ у lichess; у Wikimedia Commons ті самі фігури ще й під BSD та CC BY-SA 3.0 |
| Дошка «brown» | `lichess/brown.png` | автори lila (lichess) | AGPLv3+ |

Файли в папці `lichess` лежать без змін, як у сховищі lichess (`public/piece/cburnett`, `public/images/board`).

## Як зібрати

```powershell
powershell -ExecutionPolicy Bypass -File art\board2d\build.ps1
```

Скрипт знімає дві сторінки браузером Chrome або Edge:

- `board.html` → `board.png`, 1024 x 1024: дошка, зменшена до найбільшого розміру, який зберігає Roblox;
- `pieces.html` → `pieces.png`, 768 x 1024 з прозорим тлом: усі дванадцять фігур на одному аркуші.

Обидві картинки завантажено в Roblox, а їхні номери записано в `Config.FLAT` (`src/shared/Config.lua`).
Якщо картинки змінилися, їх треба завантажити заново й оновити номери.

## Що вимагають ліцензії

- Згадати авторів: Colin M.L. Burnett (фігури) та lichess.org (дошка). Найпростіше — рядком в описі гри.
- Картинки лишаються вільними: хто попросить, тому треба дати ці самі файли (вони лежать тут і в lichess).

На код гри ці ліцензії не поширюються: картинки — окремі файли, гра лише показує їх.
