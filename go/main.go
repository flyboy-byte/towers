// towers-core runs a battle with no viewer. One JSON object per line:
//
//	{"cmd":"start","seed":7,"realtime":true}
//	{"cmd":"order","team":0,"who":"knights","do":"charge"}
//	{"cmd":"run","ticks":600}      (when not realtime)
//	{"cmd":"snapshot"}   {"cmd":"quit"}
package main

import (
	"bufio"
	"encoding/json"
	"flag"
	"fmt"
	"os"
	"slices"
	"strings"
	"time"
)

type command struct {
	Cmd      string `json:"cmd"`
	Seed     uint64 `json:"seed"`
	Realtime bool   `json:"realtime"`
	Team     int    `json:"team"`
	Who      string `json:"who"`
	Do       string `json:"do"`
	Ticks    int    `json:"ticks"`
}

type unitView struct {
	ID    int     `json:"id"`
	Team  int     `json:"team"`
	Name  string  `json:"name"`
	Men   int     `json:"men"`
	Order string  `json:"order"`
	X     float64 `json:"x"`
	Z     float64 `json:"z"`
}

func snapshot(b *Battle) map[string]any {
	units := []unitView{}
	for _, u := range b.Units {
		units = append(units, unitView{u.ID, u.Team, u.Name, u.Alive, u.Order, u.CX, u.CZ})
	}
	return map[string]any{"event": "snapshot", "tick": b.Tick, "winner": b.Winner, "digest": fmt.Sprintf("%016x", b.Digest()), "units": units}
}

// matches "all", a type, a wing, or one company such as knights_left
func matches(u *Unit, who string) bool {
	kind, wing, one := strings.Cut(who, "_")
	if one {
		return u.K.Name == kind && u.Wing == wing
	}
	return who == "all" || who == u.K.Name || who == u.Wing || (who == "horse" && u.K.Cav)
}

func main() {
	bench := flag.Int("bench", 0, "run this many seconds of battle, print timing and digest, exit")
	seed := flag.Uint64("seed", 7, "seed for -bench")
	flag.Parse()
	if *bench > 0 {
		b := NewBattle(*seed)
		for i := range b.Units {
			b.Issue(i, "charge")
		}
		start := time.Now()
		for i := 0; i < *bench*TickHz; i++ {
			b.Step()
		}
		var alive [2]int
		for _, u := range b.Units {
			alive[u.Team] += u.Alive
		}
		fmt.Printf("men=%d ticks=%d ms/tick=%.3f alive=%d,%d winner=%d digest=%016x\n", len(b.Men), b.Tick,
			time.Since(start).Seconds()*1000/float64(max(b.Tick, 1)), alive[0], alive[1], b.Winner, b.Digest())
		return
	}

	lines := make(chan string)
	go func() {
		in := bufio.NewScanner(os.Stdin)
		in.Buffer(make([]byte, 4096), 1<<16)
		for in.Scan() {
			lines <- in.Text()
		}
		close(lines)
	}()
	out := json.NewEncoder(os.Stdout)
	var b *Battle
	realtime := false
	clock := time.NewTicker(time.Second / TickHz)
	defer clock.Stop()
	reported := false
	for {
		select {
		case <-clock.C:
			// the battle goes on whether or not anyone is asking about it
			if b != nil && realtime {
				b.Step()
			}
		case line, open := <-lines:
			if !open {
				return
			}
			var c command
			if err := json.Unmarshal([]byte(line), &c); err != nil {
				out.Encode(map[string]any{"event": "error", "error": err.Error()})
				continue
			}
			switch {
			case c.Cmd == "quit":
				return
			case c.Cmd == "start":
				b, realtime, reported = NewBattle(c.Seed), c.Realtime, false
				out.Encode(map[string]any{"event": "started", "seed": c.Seed, "men": len(b.Men)})
			case b == nil:
				out.Encode(map[string]any{"event": "error", "error": "send start first"})
			case c.Cmd == "order":
				if c.Team < 0 || c.Team > 1 || !slices.Contains([]string{"hold", "advance", "charge", "fall_back"}, c.Do) {
					out.Encode(map[string]any{"event": "error", "error": "team is 0 or 1; do is hold, advance, charge or fall_back"})
					continue
				}
				sent := []int{}
				for _, u := range b.Units {
					if u.Team == c.Team && matches(u, c.Who) && !u.Routing {
						b.Issue(u.ID, c.Do)
						sent = append(sent, u.ID)
					}
				}
				out.Encode(map[string]any{"event": "ordered", "tick": b.Tick, "units": sent})
			case c.Cmd == "run":
				if realtime {
					out.Encode(map[string]any{"event": "error", "error": "run is only valid when realtime is false"})
					continue
				}
				for i := 0; i < min(max(c.Ticks, 0), 3600*TickHz); i++ {
					b.Step()
				}
				out.Encode(snapshot(b))
			case c.Cmd == "snapshot":
				out.Encode(snapshot(b))
			default:
				out.Encode(map[string]any{"event": "error", "error": "unknown command"})
			}
		}
		if b != nil && b.Winner >= 0 && !reported {
			reported = true
			out.Encode(map[string]any{"event": "result", "winner": b.Winner, "tick": b.Tick})
		}
	}
}
