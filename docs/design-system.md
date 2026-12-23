# Дизайн-система Traitor Chess

Дизайн-система гри лежить не в цьому репозиторії, а в Claude, як артефакт типу Design System:

https://claude.ai/artifact/HDgih8EvvGSjSbpALuC2VN

Посилання відкривається лише у власника артефакту, доки він не поділиться ним з іншими.

Спершу зміну малюють там, потім переносять у код гри.

## Що там є

- Токени оформлення (`tokens.json`), зокрема кольори.
- Фігури: дванадцять картинок групи Pieces.
- Дошка: ChessBoard.
- Вікна гри: LobbyWindow, PickWindow, MatchWindow, PromotionWindow, ResultWindow, HiredWindow.
- Частини вікон: Button, ToggleKey, MatchKeys, ModeSwitch, Timer, Toast, MoveList, PlayerCard, PieceCard,
  PieceTile, TraitorPanel, TraitorSplit.
- Обличчя суперника: Face, FaceCard, Animal, BotCard.
- Розбір партії: ReviewWindow, ReviewKeys, ReviewTogether, ReviewPartner, CoachBubble, EvalBar, MoveMark.

## Де це в коді

- Фігури й дошка: `art/board2d` (картинки) і `src/client/Board2D.lua`.
- Кнопки «Classic chess» і 2D/3D (`src/client/Hud.lua`) та вибір часу (`src/client/HudTime.lua`) є поки що лише в коді, у дизайн-системі їх ще немає.
- Вікна та їхні частини: `src/client/Hud.lua`, `src/client/HudKit.lua` (кольори — `Kit.colors`).
- Звірята ботів: `src/client/Animals.lua`.
- Розбір партії: `src/client/HudReview.lua`.
- Вікно задач: `src/client/HudPuzzle.lua`, поки що лише в коді.
- Гра з тренером: `src/client/HudLesson.lua`.
