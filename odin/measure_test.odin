#+build !js
package pyramid_solitaire

@(require) import "core:fmt"
import "core:testing"
@(require) import "core:time"

// How many deals can be won, by times through the pile. Slow, so only with -define:MEASURE=true.
MEASURE :: #config(MEASURE, false)

@(test)
how_many_deals_can_be_won :: proc(t: ^testing.T) {
	when MEASURE {
		for passes in 1 ..= 4 {
			seed: u64 = 1
			count: [Answer]int
			most, total: int
			began := time.tick_now()
			for _ in 0 ..< 400 {
				deck := shuffle(&seed)
				answer, nodes := solve(&deck, passes)
				count[answer] += 1
				most = max(most, nodes)
				total += nodes
			}
			fmt.printfln("%d through: %v, nodes average %d, most %d, %v a deal", passes, count, total / 400, most, time.tick_since(began) / 400)
		}
	}
}
