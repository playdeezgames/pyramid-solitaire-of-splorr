package pyramid_solitaire

// Finds out whether a deal can be won: a search through every way to play it, without going through the
// same position twice. It gives up, and says so, after a set number of positions.

Answer :: enum u8 {
	Lost, // no way to win it
	Won,
	Unknown, // gave up looking
}

@(private = "file")
SLOTS :: 1 << 17
@(private = "file")
seen: [SLOTS]u64

@(private = "file")
Search :: struct {
	value:  [CARDS]int,
	mates:  [CARDS]u64, // the places that could go with this one
	passes: int,
	nodes:  int,
	limit:  int,
	path:   [MOVES][2]u8, // the way to the win, as moves
	steps:  int,
}

PYRAMID_BITS :: u64(1) << PYRAMID - 1

// The two cards lying on a pyramid card.
@(private)
covers :: proc "contextless" (place: int) -> u64 {
	row := 0
	for (row + 1) * (row + 2) / 2 <= place {row += 1}
	return 0 if row == ROWS - 1 else u64(3) << uint(place + row + 1)
}

solve :: proc(deck: ^[CARDS]u8, passes := PASSES, limit := 60_000, way: ^Game = nil) -> (answer: Answer, nodes: int) {
	s := Search{passes = passes, limit = min(limit, SLOTS / 2)}
	seen = {}
	below: [PYRAMID]u64 // every card that has to go before this one
	for i := PYRAMID - 1; i >= 0; i -= 1 {
		below[i] = covers(i)
		for j in i + 1 ..< PYRAMID {
			if covers(i) & (1 << uint(j)) != 0 {below[i] |= below[j]}
		}
	}
	for c, i in deck {s.value[i] = value_of(int(c))}
	for a in 0 ..< CARDS do for b in 0 ..< CARDS {
		if a == b || s.value[a] + s.value[b] != SUM {continue}
		if a < PYRAMID && below[a] & (1 << uint(b)) != 0 || b < PYRAMID && below[b] & (1 << uint(a)) != 0 {continue}
		s.mates[a] |= 1 << uint(b)
	}
	answer = search(&s, 0, 0, 0)
	if answer == .Won && way != nil {way.moves, way.count = s.path, i32(s.steps)}
	return answer, s.nodes
}

@(private = "file")
step_to :: proc(s: ^Search, a, b: int) {
	s.path[s.steps] = {u8(a), u8(b)}
	s.steps += 1
}

@(private = "file")
search :: proc(s: ^Search, was: u64, turned, pass: int) -> (answer: Answer) {
	gone, steps := was, s.steps
	defer if answer != .Won {s.steps = steps}
	free: [ROWS + 2]int
	n, face: int
	// Kings go as soon as they can: they are no use to anything else.
	for again := true; again; {
		again = false
		n, face = 0, -1
		for i in 0 ..< PYRAMID {
			if gone & (1 << uint(i)) != 0 || covers(i) & ~gone != 0 {continue}
			if s.value[i] == SUM {gone |= 1 << uint(i); step_to(s, i, i); again = true; break}
			free[n] = i
			n += 1
		}
		if again {continue}
		for i := PYRAMID + turned - 1; i >= PYRAMID; i -= 1 {
			if gone & (1 << uint(i)) != 0 {continue}
			if s.value[i] == SUM {gone |= 1 << uint(i); step_to(s, i, i); again = true} else {face = i}
			break
		}
	}
	if gone & PYRAMID_BITS == PYRAMID_BITS {return .Won}

	key := gone | u64(turned) << 52 | u64(pass) << 57 | 1 << 63
	h := key * 0x9E3779B97F4A7C15
	slot := int((h ~ (h >> 29)) >> 8 & (SLOTS - 1))
	for seen[slot] != 0 {
		if seen[slot] == key {return .Lost}
		slot = (slot + 1) & (SLOTS - 1)
	}
	if s.nodes >= s.limit {return .Unknown}
	s.nodes += 1
	seen[slot] = key

	// A pyramid card with nothing left to go with is the end of it.
	for i in 0 ..< PYRAMID {
		if gone & (1 << uint(i)) == 0 && s.value[i] != SUM && s.mates[i] & ~gone == 0 {return .Lost}
	}
	if face >= 0 {free[n] = face; n += 1}
	for a in 0 ..< n do for b in a + 1 ..< n {
		if s.value[free[a]] + s.value[free[b]] != SUM {continue}
		mark := s.steps
		step_to(s, free[a], free[b])
		if r := search(s, gone | 1 << uint(free[a]) | 1 << uint(free[b]), turned, pass); r != .Lost {return r}
		s.steps = mark
	}
	for i in turned ..< PILE {
		if gone & (1 << uint(PYRAMID + i)) == 0 {
			step_to(s, DRAW, 0)
			return search(s, gone, i + 1, pass)
		}
	}
	if pass < s.passes - 1 && face >= 0 {
		step_to(s, OVER, 0)
		return search(s, gone, 0, pass + 1)
	}
	return .Lost
}
