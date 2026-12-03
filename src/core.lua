-- Ace of Bones: rules and data.
-- Pure Lua 5.1 / LuaJIT. Nothing here calls LÖVE, so it can be tested with plain `lua`.
-- Suits are numbered 0..3 (spades, hearts, diamonds, clubs). Hand type ids are 0..9.
-- Cards are tables: { id, r, s, skull, enh }. enh: 0 none, 1 gilded (+25 chips), 2 wicked (+3 mult).

local core = {}

core.rng = function() return math.random() end
local function rng() return core.rng() end

local function floor(x) return math.floor(x) end
local function round(x) return math.floor(x + 0.5) end
local function roundEven(x)               -- banker's rounding, like .NET Math.Round
  local f = math.floor(x)
  local d = x - f
  if d < 0.5 then return f elseif d > 0.5 then return f + 1 end
  return (f % 2 == 0) and f or f + 1
end

-- ---------------------------------------------------------------- data
core.HANDS = {
  [0] = { name = 'High card',       chips = 5,   mult = 1,  lc = 10, lm = 1 },
  [1] = { name = 'Pair',            chips = 10,  mult = 2,  lc = 15, lm = 1 },
  [2] = { name = 'Two pair',        chips = 20,  mult = 2,  lc = 20, lm = 1 },
  [3] = { name = 'Three of a kind', chips = 30,  mult = 3,  lc = 20, lm = 2 },
  [4] = { name = 'Straight',        chips = 30,  mult = 4,  lc = 30, lm = 3 },
  [5] = { name = 'Flush',           chips = 35,  mult = 4,  lc = 15, lm = 2 },
  [6] = { name = 'Full house',      chips = 40,  mult = 4,  lc = 25, lm = 2 },
  [7] = { name = 'Four of a kind',  chips = 60,  mult = 7,  lc = 30, lm = 3 },
  [8] = { name = 'Straight flush',  chips = 100, mult = 8,  lc = 40, lm = 4 },
  [9] = { name = 'Five of a kind',  chips = 120, mult = 10, lc = 35, lm = 3 },
}
core.RANKS = { [11] = 'J', [12] = 'Q', [13] = 'K', [14] = 'A' }
function core.rankLabel(r) return core.RANKS[r] or tostring(r) end
core.SUIT_NAMES = { [0] = 'spades', [1] = 'hearts', [2] = 'diamonds', [3] = 'clubs' }

core.MAX_SKULLS, core.MAX_RELICS, core.MAX_CHARMS, core.MAX_LEVEL = 6, 5, 2, 5
core.SMALL_BET, core.BIG_BET, core.BET_RAISE, core.FOLD_COST = 2, 4, 3, 1
core.START_GOLD, core.WIN_GOLD, core.BASE_HANDS, core.BASE_DISCARDS, core.BASE_HAND_SIZE = 5, 3, 4, 3, 8
core.STRONG_MIN = 2
core.FOLD_MULT, core.CALL_WIN, core.CALL_LOSE, core.RAISE_WIN, core.RAISE_LOSE = 0.25, 1.0, 0.5, 1.5, 0.4
core.CURSE_HUNGRY, core.CURSE_WILD, core.CURSE_WILD_MULT = 3, 5, 1.5
core.NIGHT_MULT = 3.5
core.TARGETS = { 120, 300, 560, 950, 1500, 2300, 3300, 4600, 6300, 8500, 11500 }

core.RELICS = {
  { id = 'spur', name = 'Cursed Spur', cost = 6, text = '+4 mult for every skull you play.' },
  { id = 'whiskey', name = 'Ghost Whiskey', cost = 5, text = '+1 discard each showdown.' },
  { id = 'horseshoe', name = 'Lucky Horseshoe', cost = 8, text = '+1 hand each showdown.' },
  { id = 'dice', name = 'Bone Dice', cost = 5, text = 'Roll a die with every hand and add it to your mult.' },
  { id = 'chip', name = "Gambler's Chip", cost = 4, text = 'Pair, two pair and three of a kind get +30 chips.' },
  { id = 'star', name = 'Tin Star', cost = 6, text = 'Straights and flushes get +5 mult.' },
  { id = 'badge', name = 'Rusty Badge', cost = 4, text = '+25 chips on every hand.' },
  { id = 'rope', name = "Hangman's Rope", cost = 5, text = 'You can carry 2 more curse before you hang.' },
  { id = 'bell', name = 'Funeral Bell', cost = 7, text = 'Skulls add no curse on your first hand of each showdown.' },
  { id = 'tooth', name = 'Gold Tooth', cost = 5, text = 'Win $2 extra after each showdown.' },
  { id = 'face', name = 'Poker Face', cost = 5, text = "The outlaw's tell is always honest." },
  { id = 'sleeve', name = 'Ace Up the Sleeve', cost = 7, text = 'Ties in a showdown count as wins.' },
  { id = 'sixgun', name = 'Six-Gun', cost = 8, text = 'x1.5 mult on your last hand of each showdown.' },
  { id = 'widow', name = "Widow's Veil", cost = 7, text = 'x1.5 mult if you play no skulls.' },
  { id = 'grave', name = 'Grave Dirt', cost = 6, text = 'Grows: +1 mult for every skull you have played this run.' },
  { id = 'snake', name = "Rattler's Tail", cost = 5, text = 'Grows: +5 chips for every hand you have played this run.' },
  { id = 'pocket', name = 'Pocket Watch', cost = 5, text = '+20 chips for every hand you still have left.' },
  { id = 'bounty', name = 'Bounty Poster', cost = 5, text = 'Win $1 every time you win a hand.' },
  { id = 'lantern', name = 'Grave Lantern', cost = 5, text = 'Your first discard each showdown is free.' },
  { id = 'coffin', name = 'Coffin Nail', cost = 6, text = '+1 mult for every point of curse you carry.' },
  { id = 'candle', name = 'Black Candle', cost = 7, text = 'x2 mult while your curse is 5 or more.' },
  { id = 'twins', name = 'Twin Pistols', cost = 5, text = 'Pair and two pair get +6 mult.' },
  { id = 'trio', name = 'Three Amigos', cost = 7, text = 'Three of a kind and full house get x1.5 mult.' },
  { id = 'lone', name = 'Lone Rider', cost = 4, text = 'High card gets +40 chips and +5 mult.' },
  { id = 'ring', name = "Gambler's Ring", cost = 4, text = '+2 mult for every heart or diamond you play.' },
  { id = 'cross', name = 'Black Cross', cost = 4, text = '+15 chips for every spade or club you play.' },
  { id = 'tab', name = 'Saloon Tab', cost = 6, text = 'Gold interest after a showdown caps at $10 instead of $5.' },
  { id = 'fingers', name = 'Quick Fingers', cost = 7, text = 'x2 mult when you play 2 cards or fewer.' },
  { id = 'saddle', name = 'Saddlebag', cost = 6, text = '+1 hand size (9 cards in hand).' },
}
function core.relicById(id) for _, r in ipairs(core.RELICS) do if r.id == id then return r end end end

core.CHARMS = {
  { id = 'voodoo', name = 'Voodoo Doll', cost = 3, text = 'Select 1 card and turn it into a skull for this showdown.' },
  { id = 'eye', name = 'Crystal Eye', cost = 3, text = "During the bet, learn the outlaw's hand type." },
  { id = 'holy', name = 'Holy Candle', cost = 3, text = 'Lift 3 curse.' },
  { id = 'wind', name = 'Second Wind', cost = 4, text = '+2 discards this showdown.' },
}
function core.charmById(id) for _, c in ipairs(core.CHARMS) do if c.id == id then return c end end end

core.OUTLAWS = {
  { name = 'Dusty Pete', portrait = '01-dusty-pete', bluff = 0.15, grit = 0.35, honesty = 0.80,
    taunt = "Sit down, stranger. The pot's thin but my patience is thinner.",
    rematch = 'Back again? The chair kept your shape.' },
  { name = 'The Undertaker', portrait = '02-the-undertaker', bluff = 0.25, grit = 0.5, honesty = 0.70,
    twist = { curseMul = 2, text = 'Every skull you play costs 2 curse.' },
    taunt = "I've already measured you for a box.", rematch = 'I kept the box. Funny how it still fits.' },
  { name = 'Madame Marrow', portrait = '03-madame-marrow', bluff = 0.5, grit = 0.45, honesty = 0.45,
    twist = { blank = 1, text = 'Hearts are blanked and score 0 chips.' },
    taunt = 'Darling, I never lose my heart. I take yours.', rematch = 'Oh, you came back for more. How flattering.' },
  { name = 'Sheriff Graves', portrait = '04-sheriff-graves', bluff = 0.1, grit = 0.75, honesty = 0.95,
    twist = { hands = -1, text = 'Only 3 hands this showdown.' },
    taunt = "Law's simple here. The house wins and you hang.", rematch = 'Second offense. The sentence just got longer.' },
  { name = 'Old Bones McGraw', portrait = '05-old-bones-mcgraw', bluff = 0.3, grit = 0.85, honesty = 0.75,
    twist = { draws = -1, text = 'One fewer discard this showdown.' },
    taunt = 'Boot Hill is full of players like you. Deal.', rematch = 'I counted the graves. Room for one more.' },
  { name = 'Deacon Dread', portrait = '06-deacon-dread', bluff = 0.2, grit = 0.6, honesty = 0.85,
    twist = { blank = 0, text = 'Spades are blanked and score 0 chips.' },
    taunt = 'Bow your head, friend. The pot is already mine.', rematch = 'Confess it, friend. You missed us.' },
  { name = 'Doc Hollow', portrait = '07-doc-hollow', bluff = 0.1, grit = 0.7, honesty = 0.60,
    twist = { curseMul = 2, blank = 2, text = 'Skulls cost 2 curse. Diamonds are blanked.' },
    taunt = "I've seen your insides. You're holding nothing.", rematch = 'Your pulse is up. Interesting symptoms.' },
  { name = 'Lazarus Pike', portrait = '08-lazarus-pike', bluff = 0.35, grit = 0.8, honesty = 0.70,
    twist = { hands = -1, blank = 3, text = 'Only 3 hands. Clubs are blanked.' },
    taunt = "I died rich in '49 and I'm not about to die poor now.", rematch = 'Still here? Then you owe me interest.' },
  { name = 'Rattlesnake Rosie', portrait = '09-rattlesnake-rosie', bluff = 0.55, grit = 0.85, honesty = 0.50,
    twist = { draws = -1, curseMul = 2, text = 'One fewer discard. Skulls cost 2 curse.' },
    taunt = 'Careful, honey. The snake is friendlier than I am.', rematch = 'The snake missed you. I pretended not to.' },
  { name = 'Judge Rotwell', portrait = '10-judge-rotwell', bluff = 0.1, grit = 0.9, honesty = 0.85,
    twist = { hands = -1, blank = 1, text = 'Only 3 hands. Hearts are blanked.' },
    taunt = 'Court is in session. The verdict was in before you sat down.', rematch = 'A retrial? Denied. Proceed anyway.' },
  { name = 'Conductor Cinder', portrait = '11-conductor-cinder', bluff = 0.4, grit = 0.9, honesty = 0.65,
    twist = { draws = -1, hands = -1, text = 'One fewer discard and only 3 hands.' },
    taunt = 'All aboard the last train out of Boot Hill. One way only.', rematch = 'Another lap, another ticket. The line never ends.' },
}

core.LEVEL_NAMES = {
  [0] = 'Level 0: Greenhorn',
  'Level 1: Thin Pockets (start with $2 less)',
  'Level 2: Tight Fist (everything costs $1 more)',
  'Level 3: Bad Omen (1 less curse before you hang)',
  'Level 4: Sharp Eyes (outlaws bluff and hold harder)',
  'Level 5: Dead of Night (targets x1.25)',
}
core.DECK_NAMES = { [0] = 'Standard deck', 'Haunted deck', 'Gilded deck' }
core.DECK_TEXTS = {
  [0] = '52 cards and 3 skulls.',
  '52 cards and 5 skulls, but you start with 1 curse.',
  '8 random cards are gilded (+25 chips) and only 1 skull.',
}

function core.traitsOf(f)
  return {
    f.bluff < 0.2 and 'Rarely bluffs' or (f.bluff < 0.35 and 'Bluffs sometimes' or 'Loves to bluff'),
    f.grit < 0.4 and 'Folds easily' or (f.grit < 0.7 and 'Average nerve' or 'Hard to scare'),
    f.honesty >= 0.8 and 'Tell: reliable' or (f.honesty >= 0.6 and 'Tell: so-so' or 'Tell: a liar'),
  }
end

local function roundTarget(v)
  local step = v >= 5000 and 100 or (v >= 1000 and 50 or 10)
  return math.max(step, roundEven(v / step) * step)
end

-- The outlaw at index (1-based) on a given Night and difficulty level.
-- topSuit = suit you played most (-1 for none): the grudge from Night 2 on.
function core.face(index, night, level, topSuit)
  local o = core.OUTLAWS[index]
  local tw = { curseMul = 1, blank = -1, hands = 0, draws = 0 }
  if o.twist then
    tw.curseMul = o.twist.curseMul or 1
    tw.blank = o.twist.blank or -1
    tw.hands = o.twist.hands or 0
    tw.draws = o.twist.draws or 0
  end
  local extra = {}
  if night >= 2 and tw.blank < 0 and topSuit >= 0 then
    tw.blank = topSuit
    extra[#extra + 1] = 'Grudge: your favourite suit, ' .. core.SUIT_NAMES[topSuit] .. ', is blanked.'
  end
  if night >= 3 then tw.curseMul = tw.curseMul + 1; extra[#extra + 1] = 'Haunted: skulls cost 1 more curse.' end
  if night >= 4 then tw.draws = tw.draws - 1; extra[#extra + 1] = 'Moonless: one fewer discard.' end
  local nb = 0.04 * (night - 1) + (level >= 4 and 0.1 or 0)
  local target = core.TARGETS[index] * (core.NIGHT_MULT ^ (night - 1)) * (level >= 5 and 1.25 or 1.0)
  local parts = {}
  if o.twist and o.twist.text and #o.twist.text > 0 then parts[#parts + 1] = o.twist.text end
  for _, e in ipairs(extra) do parts[#parts + 1] = e end
  return {
    index = index, name = o.name, portrait = o.portrait, taunt = night >= 2 and o.rematch or o.taunt,
    target = roundTarget(target),
    bluff = math.min(0.9, o.bluff + nb), grit = math.min(0.95, o.grit + nb * 0.75),
    honesty = math.max(0.3, o.honesty - 0.02 * (night - 1)),
    twist = tw, twistText = table.concat(parts, ' '),
  }
end

-- ---------------------------------------------------------------- deck
function core.shuffle(list)
  for i = #list, 2, -1 do
    local j = floor(rng() * i) + 1
    list[i], list[j] = list[j], list[i]
  end
  return list
end

-- The run deck: 52 cards plus skulls. deckType 0 standard, 1 haunted, 2 gilded. Returns deck, nextId.
function core.makeDeck(deckType, nextId)
  local skulls = deckType == 1 and 5 or (deckType == 2 and 1 or 3)
  local d = {}
  for r = 2, 14 do
    for s = 0, 3 do d[#d + 1] = { id = nextId, r = r, s = s, skull = false, enh = 0 }; nextId = nextId + 1 end
  end
  for _ = 1, skulls do d[#d + 1] = { id = nextId, r = 0, s = 0, skull = true, enh = 0 }; nextId = nextId + 1 end
  if deckType == 2 then
    local real = {}
    for _, c in ipairs(d) do if not c.skull then real[#real + 1] = c end end
    core.shuffle(real)
    for i = 1, 8 do real[i].enh = 1 end
  end
  return d, nextId
end

function core.makeOutlawDeck()
  local d, id = {}, 1000
  for r = 2, 14 do
    for s = 0, 3 do d[#d + 1] = { id = id, r = r, s = s, skull = false, enh = 0 }; id = id + 1 end
  end
  return d
end

function core.cardChips(r)
  if r == 14 then return 11 end
  if r >= 11 then return 10 end
  return r
end

-- ---------------------------------------------------------------- hands (1 to 5 cards)
-- Hand type of 1..5 real cards. Straights, flushes and full houses need all 5 cards.
function core.eval(cs)
  local n = #cs
  local rc, flush, s0 = {}, true, cs[1].s
  for r = 2, 14 do rc[r] = 0 end
  for _, c in ipairs(cs) do
    rc[c.r] = rc[c.r] + 1
    if c.s ~= s0 then flush = false end
  end
  local c0, c1, distinct, lo, hi = 0, 0, 0, 99, 0
  for r = 2, 14 do
    local v = rc[r]
    if v > 0 then
      distinct = distinct + 1
      if r < lo then lo = r end
      if r > hi then hi = r end
      if v > c0 then c1 = c0; c0 = v elseif v > c1 then c1 = v end
    end
  end
  local straight = n == 5 and distinct == 5 and
    (hi - lo == 4 or (rc[14] > 0 and rc[2] > 0 and rc[3] > 0 and rc[4] > 0 and rc[5] > 0))
  if n == 5 then
    if c0 == 5 then return 9 end
    if straight and flush then return 8 end
  end
  if c0 == 4 then return 7 end
  if n == 5 then
    if c0 == 3 and c1 == 2 then return 6 end
    if flush then return 5 end
    if straight then return 4 end
  end
  if c0 == 3 then return 3 end
  if c0 == 2 and c1 == 2 then return 2 end
  if c0 == 2 then return 1 end
  return 0
end

local function nkind(n)
  if n == 5 then return 9 elseif n == 4 then return 7 elseif n == 3 then return 3 elseif n == 2 then return 1 end
  return 0
end

-- Best hand type. Skulls are wild: try every rank for each skull.
function core.bestHand(cards)
  local n = #cards
  if n == 0 then return 0 end
  local real, k = {}, 0
  for _, c in ipairs(cards) do
    if c.skull then k = k + 1 else real[#real + 1] = c end
  end
  if k == 0 then return core.eval(real) end
  if n == 1 then return 0 end
  if k >= n - 1 then return nkind(n) end
  local suit, best, base = real[1].s, -1, #real
  local hand = {}
  for i, c in ipairs(real) do hand[i] = c end
  local function rec(start, left)
    if best == 9 then return end
    if left == 0 then
      local id = core.eval(hand)
      if id > best then best = id end
      return
    end
    for r = start, 14 do
      if best == 9 then return end
      hand[base + (k - left) + 1] = { r = r, s = suit }
      rec(r, left - 1)
    end
  end
  rec(2, k)
  return best
end

function core.isDeadMan(cards)
  local a, b, c, d = false, false, false, false
  for _, x in ipairs(cards) do
    if not x.skull then
      local key = x.r * 4 + x.s
      if key == 56 then a = true elseif key == 59 then b = true elseif key == 32 then c = true elseif key == 35 then d = true end
    end
  end
  return a and b and c and d
end

local function has(list, id)
  for _, r in ipairs(list) do if r == id then return true end end
  return false
end

-- ctx = { relics, counters, levels[0..9], curseMul, blank (-1 none), firstHand, roll, curse, handsLeft }
function core.scoreHand(cards, id, ctx)
  local h = core.HANDS[id]
  local lvl = math.max(1, ctx.levels and ctx.levels[id] or 1)
  local chips = h.chips + (lvl - 1) * h.lc
  local mult = h.mult + (lvl - 1) * h.lm
  local notes = {}
  local function note(s) notes[#notes + 1] = s end
  local rel = ctx.relics or {}
  local cnt = ctx.counters or {}
  local blank = ctx.blank or -1
  local curseNow = ctx.curse or 0
  local handsLeft = ctx.handsLeft or 1
  if lvl > 1 then note(h.name .. ' level ' .. lvl .. ': +' .. ((lvl - 1) * h.lc) .. ' chips, +' .. ((lvl - 1) * h.lm) .. ' mult') end
  local skullChips = curseNow >= core.CURSE_HUNGRY and 60 or 30
  local skulls, gild, wick, red, black = 0, 0, 0, 0, 0
  for _, c in ipairs(cards) do
    if c.skull then
      skulls = skulls + 1; chips = chips + skullChips
    else
      if not (blank >= 0 and blank == c.s) then chips = chips + core.cardChips(c.r) end
      if c.s == 1 or c.s == 2 then red = red + 1 else black = black + 1 end
    end
    if c.enh == 1 then gild = gild + 1; chips = chips + 25 end
    if c.enh == 2 then wick = wick + 1; mult = mult + 3 end
  end
  if skulls > 0 then
    note(skulls .. (skulls > 1 and ' skulls' or ' skull') .. ': +' .. (skullChips * skulls) .. ' chips' .. (curseNow >= core.CURSE_HUNGRY and ' (hungry skulls)' or ''))
  end
  if gild > 0 then note('Gilded: +' .. (25 * gild) .. ' chips') end
  if wick > 0 then note('Wicked: +' .. (3 * wick) .. ' mult') end
  if has(rel, 'badge') then chips = chips + 25; note('Rusty Badge: +25 chips') end
  if has(rel, 'chip') and id >= 1 and id <= 3 then chips = chips + 30; note("Gambler's Chip: +30 chips") end
  if has(rel, 'lone') and id == 0 then chips = chips + 40; mult = mult + 5; note('Lone Rider: +40 chips, +5 mult') end
  if has(rel, 'cross') and black > 0 then chips = chips + 15 * black; note('Black Cross: +' .. (15 * black) .. ' chips') end
  if has(rel, 'pocket') and handsLeft > 1 then
    local b = 20 * (handsLeft - 1); chips = chips + b; note('Pocket Watch: +' .. b .. ' chips')
  end
  if has(rel, 'snake') and (cnt.snake or 0) > 0 then
    local b = 5 * cnt.snake; chips = chips + b; note("Rattler's Tail: +" .. b .. ' chips')
  end
  if has(rel, 'spur') and skulls > 0 then mult = mult + 4 * skulls; note('Cursed Spur: +' .. (4 * skulls) .. ' mult') end
  if has(rel, 'star') and (id == 4 or id == 5 or id == 8) then mult = mult + 5; note('Tin Star: +5 mult') end
  if has(rel, 'twins') and (id == 1 or id == 2) then mult = mult + 6; note('Twin Pistols: +6 mult') end
  if has(rel, 'ring') and red > 0 then mult = mult + 2 * red; note("Gambler's Ring: +" .. (2 * red) .. ' mult') end
  if has(rel, 'coffin') and curseNow > 0 then mult = mult + curseNow; note('Coffin Nail: +' .. curseNow .. ' mult') end
  if has(rel, 'grave') and (cnt.grave or 0) > 0 then mult = mult + cnt.grave; note('Grave Dirt: +' .. cnt.grave .. ' mult') end
  local roll = ctx.roll or 0
  if roll > 0 then mult = mult + roll; note('Bone Dice rolled ' .. roll .. ': +' .. roll .. ' mult') end
  local dead = core.isDeadMan(cards)
  local cleanse = 0
  if dead then mult = mult + 6; cleanse = 3; note("Dead man's hand: +6 mult and the curse lifts by 3") end
  -- multipliers
  if has(rel, 'sixgun') and handsLeft == 1 then mult = mult * 1.5; note('Six-Gun: x1.5 mult') end
  if has(rel, 'widow') and skulls == 0 then mult = mult * 1.5; note("Widow's Veil: x1.5 mult") end
  if has(rel, 'trio') and (id == 3 or id == 6) then mult = mult * 1.5; note('Three Amigos: x1.5 mult') end
  if has(rel, 'fingers') and #cards <= 2 then mult = mult * 2; note('Quick Fingers: x2 mult') end
  if curseNow >= core.CURSE_WILD then mult = mult * core.CURSE_WILD_MULT; note('Wild curse: x1.5 mult') end
  if has(rel, 'candle') and curseNow >= core.CURSE_WILD then mult = mult * 2; note('Black Candle: x2 mult') end
  local curse = skulls * (ctx.curseMul or 1)
  if has(rel, 'bell') and ctx.firstHand and curse > 0 then curse = 0; note('Funeral Bell: the skulls add no curse') end
  return {
    chips = chips, mult = mult, total = floor(chips * mult + 0.5),
    skulls = skulls, curse = curse, cleanse = cleanse, dead = dead, notes = notes,
  }
end

-- ---------------------------------------------------------------- duel
function core.handTotal(cards)
  local t = 0
  for _, c in ipairs(cards) do t = t + (c.skull and 11 or core.cardChips(c.r)) end
  return t
end

-- 1 = player wins, -1 = outlaw wins, 0 = tie
function core.duel(pc, pid, oc, oid)
  if pid ~= oid then return pid > oid and 1 or -1 end
  local a, b = core.handTotal(pc), core.handTotal(oc)
  if a > b then return 1 elseif a < b then return -1 end
  return 0
end

-- The outlaw's best 5 of his cards (he has no skulls). Returns list, handTypeId.
function core.bestFive(cards)
  local m = #cards
  if m <= 5 then
    local l = {}
    for i, c in ipairs(cards) do l[i] = c end
    return l, core.eval(l)
  end
  local bestId, bestTot, best = -1, -1, nil
  local pick = {}
  local function rec(start, depth)
    if depth == 5 then
      local hand = {}
      for i = 1, 5 do hand[i] = cards[pick[i]] end
      local e, t = core.eval(hand), core.handTotal(hand)
      if e > bestId or (e == bestId and t > bestTot) then bestId, bestTot, best = e, t, hand end
      return
    end
    for i = start, m do pick[depth + 1] = i; rec(i + 1, depth + 1) end
  end
  rec(1, 0)
  return best, bestId
end

function core.outlawBet(bluff, id, rand)
  rand = rand or rng
  local strong = id >= core.STRONG_MIN
  local big, bl = strong, false
  if strong and rand() < 0.15 then big = false end
  if (not strong) and rand() < bluff then big = true; bl = true end
  return { amount = big and core.BIG_BET or core.SMALL_BET, big = big, bluff = bl }
end

-- 'calm' or 'nervous'. honesty = how often this outlaw's tell is true.
function core.outlawTell(honesty, id, alwaysHonest, rand)
  rand = rand or rng
  local strong = id >= core.STRONG_MIN
  local truthful = alwaysHonest or rand() < honesty
  local looksStrong
  if truthful then looksStrong = strong else looksStrong = not strong end
  return looksStrong and 'calm' or 'nervous'
end

local FOLD_BASE = { [0] = 0.8, 0.6, 0.3, 0.12, 0.05, 0.04, 0.03, 0.02, 0.01, 0 }
function core.outlawFolds(grit, id, rand)
  rand = rand or rng
  local p = math.max(0, math.min(0.95, FOLD_BASE[math.min(id, 9)] * (1.25 - grit)))
  return rand() < p
end

-- action: 'fold' | 'call' | 'raise'. cmp comes from core.duel.
function core.settleHand(action, outlawFolded, cmp, total, gold, bet, sleeve)
  if action == 'fold' then
    local lose = math.min(core.FOLD_COST, gold)
    return { kind = 'fold', stake = lose, goldDelta = -lose, mult = core.FOLD_MULT, scoreAdd = round(total * core.FOLD_MULT) }
  end
  local raise = action == 'raise'
  if raise and outlawFolded then
    return { kind = 'ofold', stake = bet, goldDelta = bet, mult = core.RAISE_WIN, scoreAdd = round(total * core.RAISE_WIN) }
  end
  local stake = math.min(bet + (raise and core.BET_RAISE or 0), gold)
  if cmp == 0 and sleeve then cmp = 1 end
  if cmp > 0 then
    local m = raise and core.RAISE_WIN or core.CALL_WIN
    return { kind = 'win', stake = stake, goldDelta = stake, mult = m, scoreAdd = round(total * m) }
  elseif cmp < 0 then
    local m = raise and core.RAISE_LOSE or core.CALL_LOSE
    return { kind = 'lose', stake = stake, goldDelta = -stake, mult = m, scoreAdd = round(total * m) }
  end
  return { kind = 'tie', stake = stake, goldDelta = 0, mult = 1, scoreAdd = total }
end

return core
