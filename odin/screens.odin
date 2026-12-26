package pyramid_solitaire

import "core:fmt"

// The screens as a view model: `make_view` lists what the page shows beside the cards, and `click` runs
// an action. All wording is here, a first draft for the user to approve.

TITLE :: "Pyramid Solitaire of SPLORR!!"

HOW_TO_PLAY := [?]string {
	"Somebody's built a pyramid out of cards. Take it apart.",
	"Two cards that make 13 go together. An ace is 1, a jack 11, a queen 12. A king is 13 already, so he goes by himself.",
	"Ye can only take a card with nothing lying on it. When both of the cards on top of it are gone, it's free.",
	"The pile's there to help. Turn over one card at a time, and use the one that's showing. Ye get to go through it three times, and then it's just a pile.",
	"Ye only have to clear the pyramid. Nobody cares about the pile.",
	"D turns over a card, Z takes one back, and the mouse does the rest.",
	"Every deal can be won. I checked. So if it goes wrong, take some back.",
}

RANK_NAME := [RANKS]string{"A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"}

Screen :: enum u8 {
	Title,
	How_To_Play,
	Give_Up, // are ye sure?
	Play,
}

// web/index.html has these in the same order.
Elem_Kind :: enum u8 {
	Title,
	Text,
	Stat,
	Good,
	Button,
}

// web/index.html names some of these by number; a test pins them.
Action :: enum u8 {
	None,
	Play,
	How_To_Play,
	Menu,
	Deal,
	Pick, // the card at a place
	Pile, // turn a card, or the pile over
	Take_Back,
	Give_Up,
}

// web/index.html has these in the same order.
Noise :: enum u8 {
	None,
	Deal,
	Pick,
	Wrong,
	Pair,
	King,
	Turn,
	Turn_Over,
	Back,
	Stuck,
	Won,
}

Elem :: struct {
	kind:   Elem_Kind,
	action: Action,
	text:   string,
}

View :: struct {
	elems: [16]Elem,
	count: int,
}

App :: struct {
	game:   Game,
	screen: Screen,
	picked: int, // a place, or -1
	seed:   u64,
	noise:  Noise, // from the last click
}

@(private = "file")
add :: proc(v: ^View, kind: Elem_Kind, text: string, action := Action.None) {
	v.elems[v.count] = {kind, action, text}
	v.count += 1
}

@(private = "file")
add_record :: proc(v: ^View, g: ^Game) {
	if g.games > 0 {add(v, .Stat, fmt.tprintf("Won: %d of %d · In a row: %d · Best run: %d", g.won, g.games, g.run, g.best))}
}

make_view :: proc(a: ^App) -> (v: View) {
	g := &a.game
	add(&v, .Title, TITLE)
	switch a.screen {
	case .Title:
		add(&v, .Text, "Twenty-eight cards in a pyramid, and every one of them is in the way of another one.")
		add_record(&v, g)
		add(&v, .Button, bool(g.dealt) && !won(g) ? "Carry on" : "Deal", .Play)
		add(&v, .Button, "How to Play", .How_To_Play)
	case .How_To_Play:
		for line in HOW_TO_PLAY {add(&v, .Text, line)}
		add(&v, .Button, "Back", .Menu)
	case .Give_Up:
		add(&v, .Text, fmt.tprintf("There's %s still standing, and it can be done. Deal again and this one counts as lost.", cards_text(pyramid_left(g))))
		add(&v, .Button, "Deal again", .Deal)
		add(&v, .Button, "Go back to it", .Play)
	case .Play:
		if won(g) {
			add(&v, .Good, "That's the pyramid gone. Somebody spent ages on that.")
			add_record(&v, g)
			add(&v, .Button, "Deal again (N)", .Deal)
		} else {
			add(&v, .Stat, fmt.tprintf("%s to clear", cards_text(pyramid_left(g))))
			if stuck(g) {
				add(&v, .Good, "There's nothing left to do. Take some back, or let it win.")
			} else if a.picked >= 0 {
				need := SUM - value_of(int(g.deck[a.picked]))
				add(&v, .Text, fmt.tprintf("That one needs %s %s.", need == 1 || need == 8 ? "an" : "a", need == 1 ? "ace" : need == 11 ? "jack" : need == 12 ? "queen" : fmt.tprint(need)))
			} else if g.count == 0 {
				add(&v, .Text, "Pick two cards that make 13. Kings go by themselves.")
			}
			if g.count > 0 {add(&v, .Button, "Take it back (Z)", .Take_Back)}
			add(&v, .Button, stuck(g) || g.count == 0 ? "Deal again (N)" : "Give up on this one", stuck(g) || g.count == 0 ? .Deal : .Give_Up)
		}
		add(&v, .Button, "Menu", .Menu)
	}
	return
}

@(private = "file")
cards_text :: proc(n: int) -> string {return fmt.tprintf("%d %s", n, n == 1 ? "card" : "cards")}

show_cards :: proc(a: ^App) -> bool {return a.screen == .Play}

// Times the pile can still be turned over.
overs_left :: proc(g: ^Game) -> int {return PASSES - 1 - int(g.pass)}

click :: proc(a: ^App, action: Action, arg := 0) {
	g := &a.game
	a.noise = .None
	#partial switch action {
	case .How_To_Play:
		a.screen = .How_To_Play
	case .Menu:
		a.screen = .Title
	case .Play:
		if !g.dealt || won(g) {new_deal(a)}
		a.screen = .Play
	case .Give_Up:
		if a.screen == .Play && !won(g) {a.screen = .Give_Up}
	case .Deal:
		// A game under way is only thrown away from the screen that asks.
		if a.screen == .Give_Up || a.screen == .Play && (won(g) || stuck(g) || g.count == 0) {
			give_up(g)
			new_deal(a)
			a.screen = .Play
		}
	case .Pick:
		if a.screen == .Play {pick(a, arg)}
	case .Pile:
		if a.screen != .Play {return}
		if draw(g) {a.noise = .Turn} else if turn_over(g) {a.noise = .Turn_Over} else {return}
		a.picked = -1
	case .Take_Back:
		if a.screen == .Play && take_back(g) {
			a.noise = .Back
			a.picked = -1
		}
	}
	if a.noise > .Wrong && a.noise < .Back && stuck(g) {a.noise = .Stuck}
}

@(private = "file")
new_deal :: proc(a: ^App) {
	deal(&a.game, &a.seed)
	a.picked = -1
	a.noise = .Deal
}

@(private = "file")
pick :: proc(a: ^App, place: int) {
	g := &a.game
	if won(g) || !is_free(g, place) {return}
	was := a.picked
	a.picked = -1
	if take(g, place, place) {
		a.noise = .Won if won(g) else .King
	} else if was == place {
		a.noise = .Pick // put down again
	} else if was >= 0 && take(g, was, place) {
		a.noise = .Won if won(g) else .Pair
	} else {
		a.picked = place
		a.noise = .Wrong if was >= 0 else .Pick
	}
}
