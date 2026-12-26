# Design

Pyramid Solitaire: 28 cards in a seven-row pyramid, 24 in a pile. Pairs that make 13 go.

## The user's (December 26, 2026)

- The game, off the 50 Games list ("Start it"). The list has only the name.

## The agent's, told to the user and open to change

- The usual rules: ace 1, jack 11, queen 12, a king goes alone; a card is free when both cards on it are gone. Only the pyramid has to be cleared.
- **Three times through the pile.**
- **Every deal can be won.** A solver throws away the ones it can't win.
- Taking back, as far as the deal. A finished pyramid can't be taken back.
- Games won, wins in a row and the longest run are kept. A deal given up after a move counts as lost; one not touched doesn't.
- The name, the sounds and all wording.

## Yardstick

400 random deals, up to 60,000 positions looked at in each:

| Times through | Can be won | Can't | Not settled |
|---|---|---|---|
| 1 | 16 | 321 | 63 |
| 2 | 168 | 95 | 137 |
| 3 | 256 | 78 | 66 |
| 4 | 263 | 72 | 65 |

To run it again: `odin test odin -o:speed -define:MEASURE=true` (about a minute). In play the solver stops at 15,000 positions a deal, so a new deal took 5 ms at the middle and 44 ms at most over 25 deals in a browser.
