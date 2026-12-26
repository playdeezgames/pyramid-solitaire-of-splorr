#+build !js
package pyramid_solitaire

import "core:fmt"
import "core:strings"
import "core:testing"

PAGE :: #load("../web/index.html", string)

expect :: testing.expect
expect_value :: testing.expect_value

// Card i at place i: aces to kings, spades first. Place 12 is a king, 21 to 27 are 9 to K, then A and 2.
@(private = "file")
plain :: proc() -> (g: Game) {
	for &c, i in g.deck {c = u8(i)}
	g.dealt = true
	return
}

@(test)
a_pyramid_card_waits_for_the_two_on_it :: proc(t: ^testing.T) {
	g := plain()
	for p in 0 ..< PYRAMID {expect_value(t, is_free(&g, p), p >= 21)}
	g.gone[21] = true
	expect(t, !is_free(&g, 15))
	g.gone[22] = true
	expect(t, is_free(&g, 15))
	expect(t, !is_free(&g, 16))
	expect(t, !is_free(&g, 21)) // gone
	expect(t, !is_free(&g, -1) && !is_free(&g, CARDS))
	for p in 1 ..< PYRAMID {g.gone[p] = true}
	expect(t, is_free(&g, 0))
	g.gone[2] = false
	expect(t, !is_free(&g, 0))
}

@(test)
the_solver_and_the_rules_agree_on_what_lies_on_what :: proc(t: ^testing.T) {
	for p in 0 ..< PYRAMID {
		g := plain()
		for q in 0 ..< PYRAMID {g.gone[q] = covers(p) & (1 << uint(q)) != 0}
		expect(t, is_free(&g, p))
	}
}

@(test)
two_that_make_13_go_and_a_king_goes_alone :: proc(t: ^testing.T) {
	g := plain()
	expect_value(t, value_of(int(g.deck[25])), 13)
	expect(t, take(&g, 25, 25))
	expect(t, !take(&g, 25, 25))
	expect(t, !take(&g, 21, 21)) // a nine
	expect(t, !take(&g, 21, 22)) // nine and ten
	expect(t, take(&g, 27, 23)) // two and jack
	expect_value(t, pyramid_left(&g), 25)
}

@(test)
the_pile_is_turned_three_times_and_no_more :: proc(t: ^testing.T) {
	g := plain()
	expect_value(t, top(&g), -1)
	for pass in 0 ..< PASSES {
		for i in 0 ..< PILE {
			expect_value(t, left(&g), PILE - i)
			expect(t, !turn_over(&g))
			expect(t, draw(&g))
			expect_value(t, top(&g), PYRAMID + i)
		}
		expect(t, !draw(&g))
		expect_value(t, turn_over(&g), pass < PASSES - 1)
	}
}

@(test)
taking_the_top_shows_the_one_under_it :: proc(t: ^testing.T) {
	g := plain()
	for _ in 0 ..< 11 {draw(&g)} // places 28 to 38; 38 is a king of diamonds
	expect_value(t, value_of(int(g.deck[38])), 13)
	expect(t, take(&g, 38, 38))
	expect_value(t, top(&g), 37)
	expect(t, !is_free(&g, 36))
	for left(&g) > 0 {draw(&g)}
	expect(t, turn_over(&g))
	for _ in 0 ..< 11 {draw(&g)}
	expect_value(t, top(&g), 39) // the gone king is passed by
}

@(test)
taking_back_goes_all_the_way_to_the_deal :: proc(t: ^testing.T) {
	seed: u64 = 5
	g: Game
	deal(&g, &seed)
	fresh := g
	expect(t, !take_back(&g))
	steps: [MOVES]Game
	n := 0
	for !stuck(&g) && !won(&g) {
		steps[n] = g
		n += 1
		play_anything(&g)
	}
	expect(t, n > 30)
	if won(&g) {n -= 1; g = steps[n]}
	for n > 0 {
		n -= 1
		expect(t, take_back(&g))
		expect(t, g.gone == steps[n].gone && g.turned == steps[n].turned && g.pass == steps[n].pass && g.count == steps[n].count)
	}
	expect(t, g.gone == fresh.gone && g.count == 0)
}

@(private = "file")
play_anything :: proc(g: ^Game) {
	for a in 0 ..< CARDS do for b in a ..< CARDS {
		if take(g, a, b) {return}
	}
	if !draw(g) {turn_over(g)}
}

// The solver's own way to win, played by the rules.
@(test)
what_the_solver_wins_is_won :: proc(t: ^testing.T) {
	seed: u64 = 9
	wins := 0
	for _ in 0 ..< 60 {
		g := Game{deck = shuffle(&seed), dealt = true}
		way: Game
		if answer, _ := solve(&g.deck, limit = 15_000, way = &way); answer != .Won {continue}
		wins += 1
		g.moves = way.moves
		expect(t, replay(&g, int(way.count)))
		expect(t, won(&g))
		expect(t, sound(&g))
	}
	expect(t, wins > 25)
}

@(test)
a_deal_that_cannot_be_won_is_seen :: proc(t: ^testing.T) {
	// A seven can only go with a six, and here every seven lies on the top six.
	g := plain()
	sevens := 0
	put := proc(g: ^Game, place, card: int) {
		for c, i in g.deck {
			if int(c) == card {g.deck[i], g.deck[place] = g.deck[place], g.deck[i]; return}
		}
	}
	put(&g, 0, 5)
	for s in 0 ..< 4 {put(&g, 1 + s, s * RANKS + 6); sevens += 1}
	answer, _ := solve(&g.deck)
	expect_value(t, answer, Answer.Lost)
	expect_value(t, sevens, 4)
}

@(test)
every_deal_can_be_won :: proc(t: ^testing.T) {
	seed: u64 = 77
	for _ in 0 ..< 25 {
		g: Game
		deal(&g, &seed)
		answer, _ := solve(&g.deck)
		expect_value(t, answer, Answer.Won)
		seen: [CARDS]bool
		for c in g.deck {seen[c] = true}
		for s in seen {expect(t, s)}
	}
}

@(test)
the_record_counts_wins_and_games_given_up :: proc(t: ^testing.T) {
	a := App{seed = 3, picked = -1}
	click(&a, .Play)
	g := &a.game
	for round in 1 ..= 2 {
		way: Game
		solve(&g.deck, way = &way)
		for m in way.moves[:way.count] {
			if m[0] >= OVER {click(&a, .Pile); continue}
			click(&a, .Pick, int(m[0]))
			if m[0] != m[1] {
				expect_value(t, a.picked, int(m[0]))
				click(&a, .Pick, int(m[1]))
			}
		}
		expect(t, won(g))
		expect_value(t, a.noise, Noise.Won)
		expect_value(t, g.run, i32(round))
		click(&a, .Take_Back) // too late
		expect(t, won(g))
		click(&a, .Deal)
		expect_value(t, g.count, 0)
	}
	click(&a, .Deal) // nothing done yet, so nothing lost
	expect_value(t, g.games, 2)
	click(&a, .Pile)
	click(&a, .Deal) // has to be asked first
	expect_value(t, g.count, 1)
	click(&a, .Give_Up)
	expect_value(t, a.screen, Screen.Give_Up)
	click(&a, .Deal)
	expect_value(t, a.screen, Screen.Play)
	expect(t, g.games == 3 && g.won == 2 && g.run == 0 && g.best == 2 && g.count == 0)
	free_all(context.temp_allocator)
}

@(test)
picking_changes_its_mind :: proc(t: ^testing.T) {
	a := App{game = plain(), screen = .Play, picked = -1}
	click(&a, .Pick, 0) // buried
	expect_value(t, a.picked, -1)
	click(&a, .Pick, 21)
	expect_value(t, a.picked, 21)
	click(&a, .Pick, 21)
	expect_value(t, a.picked, -1)
	click(&a, .Pick, 21)
	click(&a, .Pick, 22) // doesn't make 13: that one instead
	expect(t, a.picked == 22 && a.noise == .Wrong)
	click(&a, .Pick, 25) // a king goes at once
	expect(t, a.picked == -1 && bool(a.game.gone[25]) && a.noise == .King)
}

@(test)
only_real_saves_are_kept :: proc(t: ^testing.T) {
	seed: u64 = 12
	g: Game
	expect(t, sound(&g))
	deal(&g, &seed)
	for _ in 0 ..< 20 {play_anything(&g)}
	expect(t, sound(&g))
	bad := g
	bad.deck[3] = bad.deck[4]
	expect(t, !sound(&bad))
	bad = g
	bad.gone[0] = true
	expect(t, !sound(&bad))
	bad = g
	bad.count = MOVES + 1
	expect(t, !sound(&bad))
	bad = g
	bad.moves[0] = {0, 1}
	expect(t, !sound(&bad))
}

@(test)
every_screen_fits_and_says_something :: proc(t: ^testing.T) {
	a := App{seed = 1, picked = -1}
	for action in ([?]Action{.Menu, .How_To_Play, .Menu, .Play, .Pile, .Give_Up}) {
		click(&a, action)
		v := make_view(&a)
		expect(t, v.count > 1 && v.count < len(v.elems))
		for e in v.elems[:v.count] {expect(t, len(e.text) > 0 && (e.kind == .Button) == (e.action != .None))}
	}
	free_all(context.temp_allocator)
}

@(test)
the_page_tables_match :: proc(t: ^testing.T) {
	has :: proc(t: ^testing.T, text: string) {expect(t, strings.contains(PAGE, text), text)}
	has(t, `const KIND = ["h1", "text", "stat", "good", "button"];`)
	expect_value(t, len(Elem_Kind), 5)
	b := strings.builder_make(context.temp_allocator)
	strings.write_string(&b, "const RANK = [")
	for r, i in RANK_NAME {fmt.sbprintf(&b, "%s\"%s\"", i > 0 ? ", " : "", r)}
	strings.write_string(&b, "];")
	has(t, strings.to_string(b))
	has(t, fmt.tprintf("DEAL = %d, PICK = %d, PILE = %d, BACK = %d;", int(Action.Deal), int(Action.Pick), int(Action.Pile), int(Action.Take_Back)))
	has(t, fmt.tprintf("const NOISE = [%s];", `null, "deal", "pick", "wrong", "pair", "king", "turn", "over", "back", "stuck", "won"`))
	expect_value(t, len(Noise), 11)
	free_all(context.temp_allocator)
}
