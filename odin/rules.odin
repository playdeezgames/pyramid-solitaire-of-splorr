package pyramid_solitaire

// The pure game: 28 cards in a pyramid and 24 in a pile. Two free cards that make 13 go; a king goes
// alone. The pile is turned over one card at a time, and gone through PASSES times. No text, no drawing.
//
// A place is 0..27 in the pyramid, row by row from the top, then 28..51 in the pile, in turning order.

ROWS :: 7
PYRAMID :: ROWS * (ROWS + 1) / 2
CARDS :: 52
RANKS :: 13
PILE :: CARDS - PYRAMID
SUM :: 13
PASSES :: 3
MOVES :: 160 // more than a game can hold: 52 cards gone, the pile turned, and turned over

DRAW :: 255 // in a move's first byte: a card off the pile
OVER :: 254 // the pile turned over

// Saved as plain bytes, so every size is spelled out.
Game :: struct {
	deck:   [CARDS]u8, // the card at each place
	moves:  [MOVES][2]u8, // two places (the same twice for a king), or DRAW or OVER
	count:  i32,
	turned: i32, // how much of the pile has been turned this time through, gone cards included
	pass:   i32, // times the pile has been turned over
	gone:   [CARDS]b8,
	dealt:  b32, // false before the first deal
	games:  i32, // won or given up
	won:    i32,
	run:    i32, // won in a row
	best:   i32, // the longest such run
}

value_of :: proc(card: int) -> int {return card % RANKS + 1} // an ace is 1, a king 13
suit_of :: proc(card: int) -> int {return card / RANKS}

row_of :: proc(place: int) -> (row: int) {
	for (row + 1) * (row + 2) / 2 <= place {row += 1}
	return
}

@(private = "file")
rand :: proc(seed: ^u64, n: int) -> int {
	seed^ += 0x9E3779B97F4A7C15
	z := seed^
	z = (z ~ (z >> 30)) * 0xBF58476D1CE4E5B9
	z = (z ~ (z >> 27)) * 0x94D049BB133111EB
	return int((z ~ (z >> 31)) % u64(n))
}

shuffle :: proc(seed: ^u64) -> (deck: [CARDS]u8) {
	for &c, i in deck {c = u8(i)}
	for i in 0 ..< CARDS {
		j := i + rand(seed, CARDS - i)
		deck[i], deck[j] = deck[j], deck[i]
	}
	return
}

@(private)
start :: proc(g: ^Game) {
	g.count, g.turned, g.pass = 0, 0, 0
	g.gone = {}
}

// The pile's face-up card, or -1.
top :: proc(g: ^Game) -> int {
	for i := PYRAMID + int(g.turned) - 1; i >= PYRAMID; i -= 1 {
		if !g.gone[i] {return i}
	}
	return -1
}

// Cards still to turn this time through.
left :: proc(g: ^Game) -> (n: int) {
	for i in PYRAMID + int(g.turned) ..< CARDS {n += int(!g.gone[i])}
	return
}

pyramid_left :: proc(g: ^Game) -> (n: int) {
	for i in 0 ..< PYRAMID {n += int(!g.gone[i])}
	return
}

// Whether a card can be taken: the pile's top, or a pyramid card with neither neighbour below.
is_free :: proc(g: ^Game, place: int) -> bool {
	if place < 0 || place >= CARDS || g.gone[place] {return false}
	if place >= PYRAMID {return place == top(g)}
	row := row_of(place)
	return row == ROWS - 1 || bool(g.gone[place + row + 1]) && bool(g.gone[place + row + 2])
}

won :: proc(g: ^Game) -> bool {return bool(g.dealt) && pyramid_left(g) == 0}

can_take :: proc(g: ^Game, a, b: int) -> bool {
	if !g.dealt || won(g) || !is_free(g, a) || !is_free(g, b) {return false}
	if a == b {return value_of(int(g.deck[a])) == SUM}
	return value_of(int(g.deck[a])) + value_of(int(g.deck[b])) == SUM
}

can_draw :: proc(g: ^Game) -> bool {return bool(g.dealt) && !won(g) && left(g) > 0}

can_turn_over :: proc(g: ^Game) -> bool {
	return bool(g.dealt) && !won(g) && left(g) == 0 && g.pass < PASSES - 1 && top(g) >= 0
}

@(private = "file")
note :: proc(g: ^Game, a, b: int) {
	g.moves[g.count] = {u8(a), u8(b)}
	g.count += 1
}

take :: proc(g: ^Game, a, b: int) -> bool {
	if !can_take(g, a, b) {return false}
	g.gone[a], g.gone[b] = true, true
	note(g, a, b)
	if won(g) {
		g.games += 1
		g.won += 1
		g.run += 1
		g.best = max(g.best, g.run)
	}
	return true
}

draw :: proc(g: ^Game) -> bool {
	if !can_draw(g) {return false}
	for g.gone[PYRAMID + int(g.turned)] {g.turned += 1}
	g.turned += 1
	note(g, DRAW, 0)
	return true
}

turn_over :: proc(g: ^Game) -> bool {
	if !can_turn_over(g) {return false}
	g.turned = 0
	g.pass += 1
	note(g, OVER, 0)
	return true
}

// Plays the moves again without the last. A won game stays won.
take_back :: proc(g: ^Game) -> bool {
	if !g.dealt || g.count == 0 || won(g) {return false}
	n := int(g.count) - 1
	replay(g, n)
	return true
}

@(private)
replay :: proc(g: ^Game, n: int) -> bool {
	start(g)
	for i in 0 ..< n {
		ok: bool
		switch m := g.moves[i]; m[0] {
		case DRAW: ok = draw(g)
		case OVER: ok = turn_over(g)
		case: ok = take(g, int(m[0]), int(m[1]))
		}
		if !ok {return false}
	}
	return true
}

// A new deal, one that can be won. The record stays.
deal :: proc(g: ^Game, seed: ^u64) {
	for _ in 0 ..< 60 {
		g.deck = shuffle(seed)
		if answer, _ := solve(&g.deck, limit = 15_000); answer == .Won {break}
	}
	start(g)
	g.dealt = true
}

// Nothing to take, turn or turn over.
stuck :: proc(g: ^Game) -> bool {
	if !g.dealt || won(g) || can_draw(g) || can_turn_over(g) {return false}
	for a in 0 ..< CARDS {
		if !is_free(g, a) {continue}
		for b in a ..< CARDS {
			if can_take(g, a, b) {return false}
		}
	}
	return true
}

give_up :: proc(g: ^Game) {
	if g.dealt && !won(g) && g.count > 0 {
		g.games += 1
		g.run = 0
	}
}

// Whether kept bytes make a real game: the moves, played again, must lead to where it stands.
sound :: proc(g: ^Game) -> bool {
	if g.count < 0 || g.count > MOVES || g.won < 0 || g.won > g.games || g.run < 0 || g.run > g.best || g.best > g.won {return false}
	if !g.dealt {return g.count == 0}
	seen: [CARDS]bool
	for c in g.deck {
		if c >= CARDS || seen[c] {return false}
		seen[c] = true
	}
	again := g^
	return replay(&again, int(g.count)) && again.gone == g.gone && again.turned == g.turned && again.pass == g.pass
}
