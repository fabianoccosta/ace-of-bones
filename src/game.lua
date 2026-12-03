-- Ace of Bones: game state and flow. No drawing and no LÖVE calls in here.
-- game.S.screen is one of 'title' | 'play' | 'shop' | 'deck' | 'end'.

local core = require('core')

local game = {}

game.meta = { best = 0, unlockedLevel = 0, hauntedDeck = false, gildedDeck = false, bestNight = 1 }
game.onMeta = nil          -- optional callback(meta) so main.lua can save to disk

local S = { screen = 'title' }
game.S = S

local function rng() return core.rng() end

local function has(id)
  if not S.G then return false end
  for _, r in ipairs(S.G.relics) do if r == id then return true end end
  return false
end
game.has = has

local function count(t, fn)
  local n = 0
  for _, v in ipairs(t) do if fn(v) then n = n + 1 end end
  return n
end

local function remove(list, value)
  for i, v in ipairs(list) do if v == value then table.remove(list, i); return true end end
  return false
end

local function contains(list, value)
  for _, v in ipairs(list) do if v == value then return true end end
  return false
end

local function newLevels() local t = {}; for i = 0, 9 do t[i] = 1 end; return t end

function game.maxCurse() return 6 + (has('rope') and 2 or 0) - (S.G.level >= 3 and 1 or 0) end
function game.handSize() return core.BASE_HAND_SIZE + (has('saddle') and 1 or 0) end
function game.price(c) return c + (S.G.level >= 2 and 1 or 0) end
function game.interestCap() return has('tab') and 10 or 5 end
function game.topSuit()
  local best, bv = -1, 0
  for s = 0, 3 do
    if S.G.suitPlayed[s] > bv then bv = S.G.suitPlayed[s]; best = s end
  end
  return best
end
function game.faceOf(index) return core.face(index, S.G.night, S.G.level, game.topSuit()) end

-- ---------------------------------------------------------------- run
function game.newRun(level, deckType, daily)
  level, deckType = level or 0, deckType or 0
  local G = {}
  G.level = math.min(level, game.meta.unlockedLevel)
  G.deckType, G.daily = deckType, daily and true or false
  if daily then
    local seed = tonumber(os.date('%Y%m%d'))
    core.rng = function() seed = (seed * 1664525 + 1013904223) % 4294967296; return seed / 4294967296 end
  else
    core.rng = function() return math.random() end
  end
  G.nextId, G.tempId = 1, 5000
  G.index, G.night, G.stage, G.won = 1, 1, 0, false
  G.gold = math.max(0, core.START_GOLD - (G.level >= 1 and 2 or 0))
  G.curse = deckType == 1 and 1 or 0
  G.deck, G.nextId = core.makeDeck(deckType, G.nextId)
  G.relics, G.charms, G.counters = {}, {}, {}
  G.levels = newLevels()
  G.playedOfType = {}; for i = 0, 9 do G.playedOfType[i] = 0 end
  G.suitPlayed = { [0] = 0, 0, 0, 0 }
  G.shop, G.service, G.returnScreen = nil, nil, 'play'
  S.G, S.over = G, nil
  game.startRound()
end

function game.startRound()
  local G = S.G
  G.foe = game.faceOf(G.index)
  local t = G.foe.twist
  S.R = {
    hands = core.BASE_HANDS + t.hands + (has('horseshoe') and 1 or 0),
    discards = math.max(1, core.BASE_DISCARDS + t.draws + (has('whiskey') and 1 or 0)),
    score = 0, shown = 0,
    deck = core.shuffle({ unpack(G.deck) }), hand = {}, outlawDeck = core.shuffle(core.makeOutlawDeck()),
    outlawHand = {}, played = {}, outlawPlay = {}, sel = {},
    handNo = 0, outlawId = 0, curseMul = t.curseMul, blank = t.blank,
    bet = nil, tell = '', peek = '', phase = 'draw', reveal = false, outlawFolded = false,
    freeDiscardUsed = false, last = nil, sort = 0,
  }
  S.screen = 'play'
  game.refill()
end

local function draw1()
  local R, G = S.R, S.G
  if #R.deck == 0 then
    local inHand = {}
    for _, c in ipairs(R.hand) do inHand[c] = true end
    local fresh = {}
    for _, c in ipairs(G.deck) do if not inHand[c] then fresh[#fresh + 1] = c end end
    if #fresh == 0 then for _, c in ipairs(G.deck) do fresh[#fresh + 1] = c end end
    R.deck = core.shuffle(fresh)
  end
  return table.remove(R.deck)
end

local function applySort()
  local R = S.R
  if R.sort == 1 then
    table.sort(R.hand, function(a, b)
      local ra, rb = a.skull and 99 or a.r, b.skull and 99 or b.r
      if ra ~= rb then return ra > rb end
      local sa, sb = a.skull and 9 or a.s, b.skull and 9 or b.s
      if sa ~= sb then return sa < sb end
      return a.id < b.id
    end)
  elseif R.sort == 2 then
    table.sort(R.hand, function(a, b)
      local sa, sb = a.skull and 9 or a.s, b.skull and 9 or b.s
      if sa ~= sb then return sa < sb end
      local ra, rb = a.skull and 0 or a.r, b.skull and 0 or b.r
      if ra ~= rb then return ra > rb end
      return a.id < b.id
    end)
  end
end

function game.refill()
  local R = S.R
  while #R.hand < game.handSize() do R.hand[#R.hand + 1] = draw1() end
  applySort()
  R.sel = {}
  R.played, R.outlawPlay = {}, {}
  R.phase, R.reveal, R.outlawFolded, R.bet, R.last, R.peek = 'draw', false, false, nil, nil, ''
end

function game.setSort(mode)
  S.R.sort = mode
  applySort()
  S.R.sel = {}
end

local function ctxFor(roll)
  local G, R = S.G, S.R
  return {
    relics = G.relics, counters = G.counters, levels = G.levels, curseMul = R.curseMul, blank = R.blank,
    firstHand = R.handNo == 0, roll = roll or 0, curse = G.curse, handsLeft = R.hands,
  }
end

-- ---------------------------------------------------------------- draw phase
function game.selCount()
  local n = 0
  for i = 1, #S.R.hand do if S.R.sel[i] then n = n + 1 end end
  return n
end

function game.toggle(i)
  local R = S.R
  if R.phase ~= 'draw' or i < 1 or i > #R.hand then return end
  if R.sel[i] then R.sel[i] = nil
  elseif game.selCount() < 5 then R.sel[i] = true end
end

function game.selected()
  local out = {}
  for i, c in ipairs(S.R.hand) do if S.R.sel[i] then out[#out + 1] = c end end
  return out
end

function game.discardIsFree() return has('lantern') and not S.R.freeDiscardUsed end
function game.canDiscard()
  return S.R.phase == 'draw' and game.selCount() > 0 and (S.R.discards > 0 or game.discardIsFree())
end
function game.canPlay() return S.R.phase == 'draw' and game.selCount() > 0 end

-- hand type id and score of the selected cards (no dice roll); nil if nothing is selected
function game.preview()
  local sel = game.selected()
  if #sel == 0 then return nil end
  local id = core.bestHand(sel)
  return id, core.scoreHand(sel, id, ctxFor(0))
end

function game.discard()
  if not game.canDiscard() then return false end
  local R = S.R
  if game.discardIsFree() then R.freeDiscardUsed = true else R.discards = R.discards - 1 end
  for i = 1, #R.hand do
    if R.sel[i] then R.hand[i] = draw1() end
  end
  applySort()
  R.sel = {}
  return true
end

-- ---------------------------------------------------------------- bet phase
function game.play()
  if not game.canPlay() then return false end
  local R, G = S.R, S.G
  R.played = game.selected()
  if #R.outlawDeck < 8 then R.outlawDeck = core.shuffle(core.makeOutlawDeck()) end
  R.outlawHand = {}
  for i = 1, 8 do R.outlawHand[i] = table.remove(R.outlawDeck) end
  R.outlawPlay, R.outlawId = core.bestFive(R.outlawHand)
  R.bet = core.outlawBet(G.foe.bluff, R.outlawId)
  R.tell = core.outlawTell(G.foe.honesty, R.outlawId, has('face'))
  R.phase = 'bet'
  return true
end

function game.act(action)
  local R, G = S.R, S.G
  if R.phase ~= 'bet' then return false end
  local bet = R.bet.amount
  local cards = R.played
  local hid = core.bestHand(cards)
  local sc, ofold, cmp = nil, false, 0
  local pv = core.scoreHand(cards, hid, ctxFor(0))
  if action ~= 'fold' then
    local roll = has('dice') and (1 + math.floor(rng() * 6)) or 0
    sc = core.scoreHand(cards, hid, ctxFor(roll))
    if action == 'raise' then ofold = core.outlawFolds(G.foe.grit, R.outlawId) end
    cmp = core.duel(cards, hid, R.outlawPlay, R.outlawId)
  end
  local st = core.settleHand(action, ofold, cmp, sc and sc.total or pv.total, G.gold, bet, has('sleeve'))
  R.handNo = R.handNo + 1
  R.hands = R.hands - 1
  R.score = R.score + st.scoreAdd
  G.gold = math.max(0, G.gold + st.goldDelta)
  if sc then
    G.curse = math.max(0, G.curse + sc.curse - sc.cleanse)
    G.counters.grave = (G.counters.grave or 0) + sc.skulls
    G.counters.snake = (G.counters.snake or 0) + 1
    G.playedOfType[hid] = G.playedOfType[hid] + 1
    for _, c in ipairs(cards) do if not c.skull then G.suitPlayed[c.s] = G.suitPlayed[c.s] + 1 end end
  end
  if has('bounty') and (st.kind == 'win' or st.kind == 'ofold') then G.gold = G.gold + 1 end
  R.reveal = action ~= 'fold' and not ofold
  R.outlawFolded = ofold
  R.last = {
    kind = st.kind, st = st, cmp = cmp, sc = sc, hname = core.HANDS[hid].name, oname = core.HANDS[R.outlawId].name,
  }
  R.phase = 'done'
  return true
end

-- ---------------------------------------------------------------- charms (single use)
-- Returns a message to show, or nil if the slot is empty.
function game.useCharm(slot)
  local G, R = S.G, S.R
  if S.screen ~= 'play' or not G.charms[slot] then return nil end
  local id = G.charms[slot]
  local msg
  if id == 'voodoo' then
    if R.phase ~= 'draw' or game.selCount() ~= 1 then return 'Select exactly 1 card first.' end
    for i = 1, #R.hand do
      if R.sel[i] then
        R.hand[i] = { id = G.tempId, r = 0, s = 0, skull = true, enh = 0 }
        G.tempId = G.tempId + 1
        R.sel[i] = nil
      end
    end
    msg = 'The card is a skull now.'
  elseif id == 'eye' then
    if R.phase ~= 'bet' then return 'Use it during the bet.' end
    R.peek = core.HANDS[R.outlawId].name
    msg = 'He holds: ' .. R.peek .. '.'
  elseif id == 'holy' then
    if G.curse <= 0 then return 'You carry no curse.' end
    G.curse = math.max(0, G.curse - 3)
    msg = 'The candle burns. Curse lifts by 3.'
  elseif id == 'wind' then
    R.discards = R.discards + 2
    msg = '+2 discards.'
  end
  table.remove(G.charms, slot)
  return msg
end

-- ---------------------------------------------------------------- after a hand
function game.nextHand()
  local R, G = S.R, S.G
  if R.phase ~= 'done' then return false end
  if R.score >= G.foe.target then game.winRound(); return true end
  if G.curse >= game.maxCurse() then game.endRun(false, 'hanged'); return true end
  if R.hands <= 0 then game.endRun(false, 'broke'); return true end
  local played = {}
  for _, c in ipairs(R.played) do played[c] = true end
  local keep = {}
  for _, c in ipairs(R.hand) do if not played[c] then keep[#keep + 1] = c end end
  R.hand = keep
  game.refill()
  return true
end

local function saveMeta() if game.onMeta then game.onMeta(game.meta) end end

function game.winRound()
  local G, R, M = S.G, S.R, game.meta
  local gain = core.WIN_GOLD + R.hands + (has('tooth') and 2 or 0)
  G.gold = G.gold + gain
  local interest = math.min(game.interestCap(), math.floor(G.gold / 5))
  G.gold = G.gold + interest
  G.curse = math.max(0, math.min(G.curse - 1, game.maxCurse() - 1))
  local from = G.foe.name
  G.stage = G.stage + 1
  if G.stage > M.best then M.best = G.stage end
  if G.stage >= 4 and not M.hauntedDeck then M.hauntedDeck = true end
  if G.index == #core.OUTLAWS then
    -- Night cleared: the table never closes, the next Night begins.
    G.won = true
    if G.night == 1 then
      M.gildedDeck = true
      if G.level == M.unlockedLevel and M.unlockedLevel < core.MAX_LEVEL then M.unlockedLevel = M.unlockedLevel + 1 end
    end
    G.night = G.night + 1
    if G.night > M.bestNight then M.bestNight = G.night end
    G.index = 1
  else
    G.index = G.index + 1
  end
  saveMeta()
  game.buildShop(gain, interest, from)
  S.screen = 'shop'
end

-- ---------------------------------------------------------------- shop
local function rollRelics()
  local G = S.G
  local pool = {}
  for _, r in ipairs(core.RELICS) do if not has(r.id) then pool[#pool + 1] = r.id end end
  core.shuffle(pool)
  G.shop.offers = {}
  for i = 1, math.min(3, #pool) do G.shop.offers[i] = pool[i] end
end

function game.buildShop(gain, interest, from)
  local G = S.G
  G.shop = { gain = gain, interest = interest, from = from, rerollCost = 2, used = {} }
  rollRelics()
  local types = {}
  for i = 0, 9 do types[#types + 1] = i end
  core.shuffle(types)
  G.shop.ledgerOffers = { types[1], types[2] }
  local ids = {}
  for _, c in ipairs(core.CHARMS) do ids[#ids + 1] = c.id end
  core.shuffle(ids)
  G.shop.charmOffers = { ids[1], ids[2] }
end

function game.ledgerCost(hid) return game.price(4 + math.max(0, S.G.levels[hid] - 1)) end

local SERVICE_COST = { remove = 3, duplicate = 4, enchant = 4, brand = 5, water = 3 }
function game.serviceCost(what) return game.price(SERVICE_COST[what] or 99) end

local function skullCount() return count(S.G.deck, function(c) return c.skull end) end

function game.canBuy(what)
  local G = S.G
  local sh = G.shop
  if not sh then return false end
  if what == 'reroll' then return G.gold >= sh.rerollCost end
  if what == 'water' then return G.gold >= game.serviceCost('water') and G.curse > 0 and not sh.used.water end
  if what == 'remove' or what == 'duplicate' or what == 'enchant' or what == 'brand' then
    if sh.used[what] or G.gold < game.serviceCost(what) then return false end
    if what == 'remove' then return #G.deck > 20 end
    if what == 'brand' then return skullCount() < core.MAX_SKULLS and count(G.deck, function(c) return not c.skull end) > 0 end
    if what == 'enchant' then return count(G.deck, function(c) return (not c.skull) and c.enh == 0 end) > 0 end
    return true
  end
  local id = what:match('^r:(.+)$')
  if id then
    return contains(sh.offers, id) and G.gold >= game.price(core.relicById(id).cost) and #G.relics < core.MAX_RELICS
  end
  id = what:match('^l:(%d+)$')
  if id then
    local hid = tonumber(id)
    return contains(sh.ledgerOffers, hid) and G.gold >= game.ledgerCost(hid)
  end
  id = what:match('^c:(.+)$')
  if id then
    return contains(sh.charmOffers, id) and G.gold >= game.price(core.charmById(id).cost) and #G.charms < core.MAX_CHARMS
  end
  return false
end

-- Buys directly, or for a deck service switches to the deck screen to pick a card.
function game.buy(what)
  if not game.canBuy(what) then return false end
  local G = S.G
  local sh = G.shop
  if what == 'reroll' then G.gold = G.gold - sh.rerollCost; sh.rerollCost = sh.rerollCost + 1; rollRelics(); return true end
  if what == 'water' then G.gold = G.gold - game.serviceCost('water'); G.curse = math.max(0, G.curse - 2); sh.used.water = true; return true end
  if what == 'remove' or what == 'duplicate' or what == 'enchant' or what == 'brand' then
    G.service = what; S.screen = 'deck'; return true
  end
  local id = what:match('^r:(.+)$')
  if id then
    G.gold = G.gold - game.price(core.relicById(id).cost)
    G.relics[#G.relics + 1] = id
    remove(sh.offers, id)
    return true
  end
  id = what:match('^l:(%d+)$')
  if id then
    local hid = tonumber(id)
    G.gold = G.gold - game.ledgerCost(hid)
    G.levels[hid] = G.levels[hid] + 1
    remove(sh.ledgerOffers, hid)
    return true
  end
  id = what:match('^c:(.+)$')
  if id then
    G.gold = G.gold - game.price(core.charmById(id).cost)
    G.charms[#G.charms + 1] = id
    remove(sh.charmOffers, id)
    return true
  end
  return false
end

function game.cardPickable(c)
  local G = S.G
  local s = G.service
  if s == 'remove' then return #G.deck > 20 end
  if s == 'duplicate' then return true end
  if s == 'enchant' then return (not c.skull) and c.enh == 0 end
  if s == 'brand' then return (not c.skull) and skullCount() < core.MAX_SKULLS end
  return false
end

-- Applies the pending deck service to one card of the deck.
function game.applyService(card)
  local G = S.G
  if not G.service or not G.shop or not contains(G.deck, card) or not game.cardPickable(card) then return false end
  local s = G.service
  if s == 'remove' then remove(G.deck, card)
  elseif s == 'duplicate' then
    G.deck[#G.deck + 1] = { id = G.nextId, r = card.r, s = card.s, skull = card.skull, enh = card.enh }
    G.nextId = G.nextId + 1
  elseif s == 'enchant' then card.enh = rng() < 0.5 and 1 or 2
  elseif s == 'brand' then card.skull = true; card.enh = 0; card.r = 0; card.s = 0 end
  G.gold = G.gold - game.serviceCost(s)
  G.shop.used[s] = true
  G.service = nil
  S.screen = 'shop'
  return true
end

function game.cancelService() S.G.service = nil; S.screen = 'shop' end
function game.viewDeck() S.G.service = nil; S.G.returnScreen = S.screen; S.screen = 'deck' end
function game.closeDeck() S.G.service = nil; S.screen = S.G.returnScreen end

function game.leaveShop()
  if S.screen == 'shop' then S.G.shop = nil; game.startRound() end
end

-- ---------------------------------------------------------------- end
-- Cash out from the shop after clearing a Night.
function game.retire() if S.screen == 'shop' and S.G.won then game.endRun(true, '') end end

function game.endRun(win, why)
  local G, M = S.G, game.meta
  if G.stage > M.best then M.best = G.stage end
  saveMeta()
  S.over = { win = win, why = why, cleared = G.stage, night = G.night }
  S.screen = 'end'
end

function game.toTitle() S.screen = 'title' end

-- score count-up animation
function game.update(dt)
  local R = S.R
  if S.screen ~= 'play' or not R then return end
  if R.shown < R.score then
    local step = math.max(1, (R.score - R.shown) * math.min(1, dt * 7))
    R.shown = math.min(R.score, math.floor(R.shown + step + 0.5))
  end
end

return game
