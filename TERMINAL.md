# rex-kanban in 38 columns

These are earlier text captures from a private test server running a synthetic board.
They illustrate navigation, not the current approval screen. The writer now
frames the signed text between `[BEGIN]` and `[END]`, marks continuations
with `>`, and requires **H** after full display to start a web hold.
The same cards appear in English and Traditional Chinese; switching languages
does not rewrite what a script posted. Only color and trailing spaces are removed.

## board-en-38

```text
rex-kanban j/k Move Enter Open q Quit
Needs you (1)
▸ Local backup
  Keep a second copy?
Ready to review (1)
  Review notes
  Two changes to read
In progress (1)
  Build preview
  Check the new layout at three width…
On hold (1)
  Translations
  Waiting for review
▸ Done (1)
```

## board-zh-TW-38

```text
rex-kanban j/k 移動 Enter 開啟 q 離開
等你 (1)
▸ Local backup
  Keep a second copy?
可以看了 (1)
  Review notes
  Two changes to read
在做 (1)
  Build preview
  Check the new layout at three width…
等別人 (1)
  Translations
  Waiting for review
▸ 做完了 (1)
```

## card-en-38

```text
← b Back  Local backup
Question (#13 local)
  Keep a second copy?
Proposed action
  Save the draft in the same folder. K
  eep the original until the new copy
  has been checked.
  Kanban records your answer only.
  [ y Yes ]

  [ n No ]

  [ d Dismiss ]
```

## card-zh-TW-38

```text
← b 回清單  Local backup
給你的話 (#13 改那台電腦上的檔案)
  Keep a second copy?
提問者打算這樣做：
  Save the draft in the same folder. K
  eep the original until the new copy
  has been checked.
  看板只會記錄你的回答。
  [ y 同意 ]

  [ n 不同意 ]

  [ d 不用問了 ]
```

## Try the in-memory board

`kanban demo` sends the Yes key. `kanban demo no` sends No. Neither uses your ledger.

```text
rex-kanban j/k Move Enter Open q Quit
Needs you (0)
  No questions right now.
In progress (1)
▸ Release notes
  Agent: checking links

← b Back  Release notes
Next
  Agent: checking links
Question (#9 local)
  Keep a second copy?
Proposed action
  Save a copy in this folder.
  Kanban records your answer only.
  [ y Yes ]

  [ n No ]

  [ d Dismiss ]



Agent received: yes
```

<!-- SPDX-License-Identifier: CC0-1.0 -->
