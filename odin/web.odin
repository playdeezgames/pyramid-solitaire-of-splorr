#+build js
package pyramid_solitaire

import "base:runtime"

// The browser side: hands the view and the cards to web/index.html and takes clicks back.
// The game is saved after every click, as the plain bytes of Save.

foreign import host "env"

@(default_calling_convention = "contextless")
foreign host {
	now_ms :: proc() -> f64 --- // Date.now(); only seeds the generator
	load_game :: proc(ptr: rawptr, len: i32) -> bool --- // false unless exactly len bytes were kept
	save_game :: proc(ptr: rawptr, len: i32) ---
	dom_clear :: proc() ---
	dom_add :: proc(kind, action: i32, ptr: [^]u8, len: i32) ---
	dom_card :: proc(place, card: i32, free, picked: bool) ---
	dom_pile :: proc(left, overs: i32, usable: bool) ---
	dom_end :: proc(noise: i32) ---
}

// Change VERSION whenever Game or the meaning of its numbers changes: old saves are then dropped,
// unless main can bring them up to date.
VERSION :: 1

Save :: struct {
	version: i32,
	game:    Game,
}

@(private = "file")
app: App
@(private = "file")
kept: Save

main :: proc() {
	app.seed = u64(now_ms())
	app.picked = -1
	if load_game(&kept, size_of(Save)) && kept.version == VERSION && sound(&kept.game) {app.game = kept.game}
	redraw()
}

// Kept so odin.js does not call _end straight after main; the page has no frame loop.
@(export)
step :: proc(dt: f64, c: runtime.Context) -> bool {
	return true
}

@(export)
on_click :: proc "c" (action, arg: i32) {
	context = runtime.default_context()
	if action <= 0 || action > i32(max(Action)) {return}
	click(&app, Action(action), int(arg))
	kept = {VERSION, app.game}
	save_game(&kept, size_of(Save))
	redraw()
}

@(private = "file")
redraw :: proc() {
	v := make_view(&app)
	dom_clear()
	for e in v.elems[:v.count] {
		dom_add(i32(e.kind), i32(e.action), raw_data(e.text), i32(len(e.text)))
	}
	if show_cards(&app) {
		g := &app.game
		face := top(g)
		for p in 0 ..< CARDS {
			if g.gone[p] || p >= PYRAMID && p != face {continue}
			dom_card(i32(p), i32(g.deck[p]), is_free(g, p) && !won(g), p == app.picked)
		}
		dom_pile(i32(left(g)), i32(overs_left(g)), can_draw(g) || can_turn_over(g))
	}
	dom_end(i32(app.noise))
	free_all(context.temp_allocator)
}
