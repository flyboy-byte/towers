package main

// A headless battle core: fixed ticks, seeded, no viewer needed. Unit numbers are
// copied from game/src (europe-mid). It is not yet a match for the JavaScript
// rules; docs/GO.md lists what is missing.

import (
	"encoding/binary"
	"hash/fnv"
	"math"
)

const (
	TickHz = 60
	dt     = 1.0 / TickHz
	cell   = 4.0
)

type Kind struct {
	Name              string
	Cav               bool
	HP, Speed, Reach  float64
	DmgLo, DmgHi      float64
	Cooldown, AntiCav float64
	Range, Reload     float64 // missiles; Range 0 means none
	ChargeBonus       float64
}

var kinds = map[string]*Kind{
	"knights":   {Name: "knights", Cav: true, HP: 340, Speed: 11.5, Reach: 2.6, DmgLo: 26, DmgHi: 48, Cooldown: 1.15, AntiCav: 0.3, ChargeBonus: 2.2},
	"squires":   {Name: "squires", Cav: true, HP: 200, Speed: 12.5, Reach: 1.8, DmgLo: 22, DmgHi: 45, Cooldown: 1.0, AntiCav: 0.55},
	"infantry":  {Name: "infantry", HP: 160, Speed: 5.0, Reach: 1.8, DmgLo: 22, DmgHi: 45, Cooldown: 1.0, AntiCav: 0.55},
	"crossbows": {Name: "crossbows", HP: 95, Speed: 5.2, Reach: 0.8, DmgLo: 12, DmgHi: 26, Cooldown: 0.9, Range: 150, Reload: 3.2},
	"reserve":   {Name: "reserve", HP: 140, Speed: 5.6, Reach: 0.95, DmgLo: 30, DmgHi: 56, Cooldown: 1.1},
}

type Order struct {
	Do   string  `json:"do"` // hold, advance, charge, fall_back
	Due  uint64  `json:"due"`
	Unit int     `json:"unit"`
	X    float64 `json:"x,omitempty"`
}

type Unit struct {
	ID, Team       int
	Name, Wing     string
	K              *Kind
	Order          string
	Initial, Alive int
	CX, CZ         float64
	Routing        bool
	target         int
	fleeing        int
}

type Man struct {
	Unit                                int
	X, Z, HP, Morale, Cooldown, LanceCd float64
	OffX, OffZ, Nerve, Run              float64
	Dead, Fleeing                       bool
}

type Battle struct {
	Tick    uint64
	Units   []*Unit
	Men     []Man
	Pending []Order
	Winner  int // -1 while fighting
	rng     uint64
	grid    map[[2]int32][]int32 // looked up only, never ranged over
}

// splitmix64: the same seed always gives the same battle
func (b *Battle) rand() float64 {
	b.rng += 0x9e3779b97f4a7c15
	z := b.rng
	z = (z ^ (z >> 30)) * 0xbf58476d1ce4e5b9
	z = (z ^ (z >> 27)) * 0x94d049bb133111eb
	return float64((z^(z>>31))>>11) / (1 << 53)
}

func (b *Battle) add(team int, kind, name, wing string, cols, rows int, x, z float64) {
	m := 1.0
	if team == 1 {
		m = -1
	}
	u := &Unit{ID: len(b.Units), Team: team, Name: name, Wing: wing, K: kinds[kind], Order: "hold", Initial: cols * rows, Alive: cols * rows, CX: x * m, CZ: z * m, target: -1}
	b.Units = append(b.Units, u)
	gap := 1.3
	if u.K.Cav {
		gap = 2.4
	}
	for r := 0; r < rows; r++ {
		for c := 0; c < cols; c++ {
			ox, oz := (float64(c)-float64(cols-1)/2)*gap*m, -float64(r)*gap*m
			b.Men = append(b.Men, Man{Unit: u.ID, X: u.CX + ox, Z: u.CZ + oz, OffX: ox, OffZ: oz, HP: u.K.HP, Morale: 0.7, Nerve: 0.08 + 0.14*b.rand(), Run: 0.9 + 0.2*b.rand(), Cooldown: b.rand()})
		}
	}
}

// NewBattle deploys the mirrored europe-mid field army for both sides.
func NewBattle(seed uint64) *Battle {
	b := &Battle{rng: seed, Winner: -1}
	for t := 0; t < 2; t++ {
		b.add(t, "knights", "Knights right", "right", 8, 3, -60, -52)
		b.add(t, "knights", "Knights left", "left", 8, 3, 60, -52)
		b.add(t, "knights", "Knights centre", "centre", 8, 3, 0, -64)
		b.add(t, "infantry", "Men-at-arms I", "right", 18, 4, -28, -46)
		b.add(t, "infantry", "Men-at-arms II", "left", 18, 4, 28, -46)
		b.add(t, "crossbows", "Crossbowmen", "centre", 18, 2, 0, -58)
		b.add(t, "squires", "Squires right", "right", 8, 3, -118, -66)
		b.add(t, "squires", "Squires left", "left", 8, 3, 118, -66)
		b.add(t, "reserve", "Shieldwall", "centre", 14, 3, 0, -80)
	}
	return b
}

// Issue queues an order; a runner takes 0.15 to 3.15 seconds to deliver it.
func (b *Battle) Issue(unit int, do string) uint64 {
	if unit < 0 || unit >= len(b.Units) {
		return b.Tick
	}
	due := b.Tick + uint64((0.15+3*b.rand())*TickHz)
	for i := 0; i < len(b.Pending); i++ {
		if b.Pending[i].Unit == unit { // a newer order overtakes the old one
			b.Pending = append(b.Pending[:i], b.Pending[i+1:]...)
			i--
		}
	}
	b.Pending = append(b.Pending, Order{Do: do, Due: due, Unit: unit})
	return due
}

func key(x, z float64) [2]int32 {
	return [2]int32{int32(math.Floor(x / cell)), int32(math.Floor(z / cell))}
}

func (b *Battle) nearestMan(i int, radius float64) (int, float64) {
	m := &b.Men[i]
	team := b.Units[m.Unit].Team
	k, span := key(m.X, m.Z), int32(math.Ceil(radius/cell))
	best, bd := -1, radius*radius
	for dx := -span; dx <= span; dx++ {
		for dz := -span; dz <= span; dz++ {
			for _, j := range b.grid[[2]int32{k[0] + dx, k[1] + dz}] {
				o := &b.Men[j]
				if o.Dead || o.Fleeing || b.Units[o.Unit].Team == team {
					continue
				}
				if d := (o.X-m.X)*(o.X-m.X) + (o.Z-m.Z)*(o.Z-m.Z); d < bd {
					best, bd = int(j), d
				}
			}
		}
	}
	return best, math.Sqrt(bd)
}

func (b *Battle) nearestUnit(u *Unit) (*Unit, float64) {
	var best *Unit
	bd := math.Inf(1)
	for _, o := range b.Units {
		if o.Team != u.Team && o.Alive > 0 && !o.Routing {
			if d := math.Hypot(o.CX-u.CX, o.CZ-u.CZ); d < bd {
				best, bd = o, d
			}
		}
	}
	return best, bd
}

func (b *Battle) shake(around int, amount float64) {
	a := b.Men[around]
	k := key(a.X, a.Z)
	team := b.Units[a.Unit].Team
	for dx := int32(-1); dx <= 1; dx++ {
		for dz := int32(-1); dz <= 1; dz++ {
			for _, j := range b.grid[[2]int32{k[0] + dx, k[1] + dz}] {
				if m := &b.Men[j]; !m.Dead && b.Units[m.Unit].Team == team {
					m.Morale -= amount
				}
			}
		}
	}
}

func (b *Battle) hit(j int, dmg float64) {
	m := &b.Men[j]
	if m.Dead {
		return
	}
	m.HP -= dmg
	m.Morale -= 0.003
	if m.HP <= 0 {
		m.Dead = true
		b.shake(j, 0.01)
	}
}

func (b *Battle) Step() {
	if b.Winner >= 0 {
		return
	}
	b.Tick++
	for i := 0; i < len(b.Pending); i++ {
		if o := b.Pending[i]; o.Due <= b.Tick {
			if u := b.Units[o.Unit]; !u.Routing {
				u.Order, u.target = o.Do, -1
			}
			b.Pending = append(b.Pending[:i], b.Pending[i+1:]...)
			i--
		}
	}
	b.grid = make(map[[2]int32][]int32, 512)
	sumX := make([]float64, len(b.Units))
	sumZ := make([]float64, len(b.Units))
	for _, u := range b.Units {
		u.Alive, u.fleeing = 0, 0
	}
	for i := range b.Men {
		m := &b.Men[i]
		if m.Dead {
			continue
		}
		k := key(m.X, m.Z)
		b.grid[k] = append(b.grid[k], int32(i))
		u := b.Units[m.Unit]
		u.Alive++
		if m.Fleeing {
			u.fleeing++
		}
		sumX[u.ID] += m.X
		sumZ[u.ID] += m.Z
	}
	for _, u := range b.Units {
		if u.Alive == 0 {
			continue
		}
		u.CX, u.CZ = sumX[u.ID]/float64(u.Alive), sumZ[u.ID]/float64(u.Alive)
		if !u.Routing && u.fleeing*2 > u.Alive {
			u.Routing, u.Order = true, "rout"
		}
	}
	// where each company is heading this tick
	goalX := make([]float64, len(b.Units))
	goalZ := make([]float64, len(b.Units))
	for _, u := range b.Units {
		goalX[u.ID], goalZ[u.ID] = u.CX, u.CZ
		fwd := 1.0
		if u.Team == 1 {
			fwd = -1
		}
		e, d := b.nearestUnit(u)
		if e == nil || u.Routing {
			continue
		}
		u.target = e.ID
		// common sense: hold or not, they answer an enemy that reaches them
		counter := 16.0
		if u.K.Cav {
			counter = 45
		}
		switch {
		case u.Order == "charge" && !(u.K.Range > 0 && d < u.K.Range):
			goalX[u.ID], goalZ[u.ID] = e.CX, e.CZ
		case u.Order == "advance" && d > 14:
			goalX[u.ID], goalZ[u.ID] = e.CX, e.CZ
		case u.Order == "fall_back":
			goalZ[u.ID] = u.CZ - fwd*20
		case u.K.Range == 0 && d < counter:
			goalX[u.ID], goalZ[u.ID] = e.CX, e.CZ
		}
	}
	for i := range b.Men {
		m := &b.Men[i]
		if m.Dead {
			continue
		}
		u := b.Units[m.Unit]
		m.Cooldown -= dt
		if m.LanceCd > 0 {
			m.LanceCd -= dt
		}
		// nerve: shaken by events, never broken while the company is mostly standing
		casualty := 1 - float64(u.Alive)/float64(u.Initial)
		m.Morale += (0.7 - 0.55*casualty - m.Morale) * dt * 0.06
		if casualty < 0.35 && m.Morale < m.Nerve+0.03 {
			m.Morale = m.Nerve + 0.03
		}
		if m.Morale < m.Nerve {
			m.Fleeing = true
		}
		if m.Fleeing || u.Routing {
			home := -1.0
			if u.Team == 1 {
				home = 1
			}
			m.Z += home * u.K.Speed * m.Run * dt
			continue
		}
		speed := u.K.Speed * m.Run * dt
		if j, d := b.nearestMan(i, 6); j >= 0 {
			o := &b.Men[j]
			if d > u.K.Reach {
				m.X += (o.X - m.X) / d * speed * 0.6
				m.Z += (o.Z - m.Z) / d * speed * 0.6
			} else if m.Cooldown <= 0 {
				dmg := u.K.DmgLo + (u.K.DmgHi-u.K.DmgLo)*b.rand()
				foe := b.Units[o.Unit]
				if foe.K.Cav {
					dmg *= 1 + u.K.AntiCav
				}
				if u.K.ChargeBonus > 0 && u.Order == "charge" && m.LanceCd <= 0 {
					// Couched lance matches combat.js: once per charge, 20 s cooldown.
					dmg *= u.K.ChargeBonus
					m.LanceCd = 20
					b.shake(j, 0.004)
				}
				if b.rand() < 0.35 { // most blows are parried or caught on a shield
					b.hit(j, dmg)
				}
				m.Cooldown = u.K.Cooldown
			}
			continue
		}
		if u.K.Range > 0 && u.target >= 0 && m.Cooldown <= 0 && u.Order != "fall_back" {
			e := b.Units[u.target]
			if math.Hypot(e.CX-m.X, e.CZ-m.Z) < u.K.Range {
				x, z := e.CX+(b.rand()-0.5)*14, e.CZ+(b.rand()-0.5)*10
				near := b.grid[key(x, z)]
				if len(near) > 0 {
					j := int(near[int(b.rand()*float64(len(near)))])
					if b.Units[b.Men[j].Unit].Team != u.Team {
						b.hit(j, u.K.DmgLo+(u.K.DmgHi-u.K.DmgLo)*b.rand())
					}
				}
				m.Cooldown = u.K.Reload
				continue
			}
		}
		gx, gz := goalX[u.ID], goalZ[u.ID]
		if gx != u.CX || gz != u.CZ {
			tx, tz := gx+m.OffX*0.6-m.X, gz+m.OffZ*0.3-m.Z
			if d := math.Hypot(tx, tz); d > speed {
				m.X += tx / d * speed
				m.Z += tz / d * speed
			}
		}
	}
	var standing [2]int
	for _, u := range b.Units {
		if !u.Routing {
			standing[u.Team] += u.Alive
		}
	}
	if standing[0] < 40 || standing[1] < 40 {
		b.Winner = 0
		if standing[1] > standing[0] {
			b.Winner = 1
		}
	}
}

// Digest covers everything that can affect the future, for replay checks.
func (b *Battle) Digest() uint64 {
	h := fnv.New64a()
	put := func(v uint64) { var x [8]byte; binary.LittleEndian.PutUint64(x[:], v); h.Write(x[:]) }
	f := func(v float64) { put(math.Float64bits(v)) }
	put(b.Tick)
	put(b.rng)
	put(uint64(b.Winner + 1))
	for i := range b.Men {
		m := &b.Men[i]
		f(m.X)
		f(m.Z)
		f(m.HP)
		f(m.Morale)
		f(m.Cooldown)
		f(m.LanceCd)
		if m.Dead {
			put(2)
		}
		if m.Fleeing {
			put(1)
		}
	}
	for _, u := range b.Units {
		h.Write([]byte(u.Order))
		if u.Routing {
			put(1)
		}
	}
	for _, o := range b.Pending {
		put(o.Due)
		put(uint64(o.Unit))
		h.Write([]byte(o.Do))
	}
	return h.Sum64()
}
