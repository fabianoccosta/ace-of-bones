-- Run from the project folder:  lua tests/run_tests.lua   (or luajit)
package.path = 'src/?.lua;' .. package.path
local core = require('core')
local game = require('game')
unpack = unpack or table.unpack

local n, fails = 0, 0
local function eq(name, got, want)
  n = n + 1
  if got ~= want then fails = fails + 1; print('FAIL ' .. name .. ' -> ' .. tostring(got) .. ' (want ' .. tostring(want) .. ')') end
end
local function C(r, s) return { id = r * 4 + s, r = r, s = s, skull = false, enh = 0 } end
local SK = { id = 100, r = 0, s = 0, skull = true, enh = 0 }
local function ctx(t) t = t or {}; t.relics = t.relics or {}; t.levels = t.levels or {}; for i = 0, 9 do t.levels[i] = t.levels[i] or 1 end; return t end

-- hand types, including fewer than 5 cards
eq('pair', core.bestHand({ C(7,0), C(7,1), C(2,2), C(5,3), C(9,0) }), 1)
eq('pair of 2', core.bestHand({ C(7,0), C(7,1) }), 1)
eq('trips of 3', core.bestHand({ C(7,0), C(7,1), C(7,2) }), 3)
eq('quads of 4', core.bestHand({ C(7,0), C(7,1), C(7,2), C(7,3) }), 7)
eq('4 cards cannot be a straight', core.bestHand({ C(4,0), C(5,1), C(6,2), C(7,3) }), 0)
eq('ace-low straight', core.bestHand({ C(14,0), C(2,1), C(3,2), C(4,3), C(5,0) }), 4)
eq('no wrap straight', core.bestHand({ C(13,0), C(14,1), C(2,2), C(3,3), C(4,0) }), 0)
eq('flush', core.bestHand({ C(2,1), C(5,1), C(9,1), C(11,1), C(13,1) }), 5)
eq('skull makes trips', core.bestHand({ SK, C(7,0), C(7,1), C(2,2), C(5,3) }), 3)
eq('four skulls = five of a kind', core.bestHand({ SK, SK, SK, SK, C(2,0) }), 9)
eq('straight flush with skull', core.bestHand({ SK, C(5,2), C(6,2), C(7,2), C(8,2) }), 8)
eq('skull + 1 card = pair', core.bestHand({ SK, C(9,0) }), 1)

-- scoring
local s = core.scoreHand({ C(7,0), C(7,1), C(2,2), C(5,3), C(9,0) }, 1, ctx())
eq('pair chips', s.chips, 10 + 7 + 7 + 2 + 5 + 9)
eq('pair total', s.total, s.chips * 2)
local lv = ctx(); lv.levels[1] = 3
local s3 = core.scoreHand({ C(7,0), C(7,1) }, 1, lv)
eq('level 3 pair chips', s3.chips, 10 + 30 + 14); eq('level 3 pair mult', s3.mult, 2 + 2)
eq('gilded +25', core.scoreHand({ { id = 1, r = 9, s = 0, skull = false, enh = 1 } }, 0, ctx()).chips, 5 + 9 + 25)
eq('wicked +3 mult', core.scoreHand({ { id = 1, r = 9, s = 0, skull = false, enh = 2 } }, 0, ctx()).mult, 4)
eq('hungry skulls at curse 3', core.scoreHand({ SK }, 0, ctx({ curse = 3 })).chips, 5 + 60)
eq('wild curse x1.5 at 5', core.scoreHand({ C(9,0) }, 0, ctx({ curse = 5 })).mult, 1.5)
eq('quick fingers x2', core.scoreHand({ C(9,0), C(9,1) }, 1, ctx({ relics = { 'fingers' } })).mult, 4)
eq('six-gun last hand', core.scoreHand({ C(9,0) }, 0, ctx({ relics = { 'sixgun' }, handsLeft = 1 })).mult, 1.5)
eq('six-gun not last', core.scoreHand({ C(9,0) }, 0, ctx({ relics = { 'sixgun' }, handsLeft = 2 })).mult, 1)
local dm = { C(14,0), C(14,3), C(8,0), C(8,3), C(2,1) }
eq('dead man', core.scoreHand(dm, 2, ctx()).dead, true)
eq('dead man cleanse', core.scoreHand(dm, 2, ctx()).cleanse, 3)
eq('undertaker doubles curse', core.scoreHand({ SK, SK, C(2,0), C(3,1), C(4,2) }, 1, ctx({ curseMul = 2 })).curse, 4)
eq('bell skips first hand', core.scoreHand({ SK, C(2,0) }, 1, ctx({ relics = { 'bell' }, firstHand = true })).curse, 0)
eq('marrow blanks hearts', core.scoreHand({ C(9,1), C(2,0) }, 0, ctx({ blank = 1 })).chips, 5 + 2)

-- settle
local st = core.settleHand('call', false, 1, 100, 10, 2, false)
eq('call win', st.scoreAdd, 100); eq('call win gold', st.goldDelta, 2)
st = core.settleHand('call', false, -1, 100, 10, 2, false); eq('call lose', st.scoreAdd, 50)
st = core.settleHand('raise', false, 1, 100, 10, 2, false); eq('raise win', st.scoreAdd, 150); eq('raise stake', st.goldDelta, 5)
st = core.settleHand('raise', false, -1, 100, 10, 2, false); eq('raise lose', st.scoreAdd, 40)
st = core.settleHand('fold', false, 0, 100, 0, 2, false); eq('fold broke costs 0', st.goldDelta, 0); eq('fold score', st.scoreAdd, 25)
eq('sleeve ties win', core.settleHand('call', false, 0, 100, 10, 2, true).kind, 'win')

-- Night targets grow, outlaws get a grudge
eq('night 1 target', core.face(1, 1, 0, -1).target, 120)
eq('night 2 target grows', core.face(1, 2, 0, -1).target, 420)
eq('grudge blanks top suit', core.face(1, 2, 0, 3).twist.blank, 3)
eq('level 5 harder', core.face(1, 1, 5, -1).target, 150)

-- full bot runs
math.randomseed(1)
local function botRun(seed, level, deckType, daily)
  math.randomseed(seed)
  game.meta = { best = 0, unlockedLevel = 5, hauntedDeck = false, gildedDeck = false, bestNight = 1 }
  game.newRun(level, deckType, daily)
  local S = game.S
  local guard = 0
  while S.screen ~= 'end' do
    guard = guard + 1
    if guard > 6000 then error('run did not finish') end
    if S.screen == 'play' then
      local R = S.R
      if R.phase == 'draw' then
        if R.discards > 0 and math.random() < 0.6 then
          for i = 1, math.random(1, 4) do game.toggle(math.random(#R.hand)) end
          game.discard()
          R.sel = {}
        end
        R.sel = {}
        for i = 1, math.random(1, 5) do game.toggle(math.random(#R.hand)) end
        game.play()
      elseif R.phase == 'bet' then
        if math.random() < 0.2 and S.G.charms[1] then game.useCharm(1) end
        game.act(({ 'fold', 'call', 'raise' })[math.random(3)])
      else
        game.nextHand()
      end
    elseif S.screen == 'shop' then
      local sh = S.G.shop
      for _, id in ipairs({ unpack(sh.offers) }) do game.buy('r:' .. id) end
      for _, h in ipairs({ unpack(sh.ledgerOffers) }) do game.buy('l:' .. h) end
      for _, id in ipairs({ unpack(sh.charmOffers) }) do game.buy('c:' .. id) end
      for _, what in ipairs({ 'remove', 'duplicate', 'enchant', 'brand' }) do
        if game.canBuy(what) and math.random() < 0.5 then
          game.buy(what)
          local pick
          for _, c in ipairs(S.G.deck) do if game.cardPickable(c) then pick = c; break end end
          if pick then game.applyService(pick) else game.cancelService() end
        end
      end
      game.buy('water'); game.buy('reroll')
      if S.G.won and math.random() < 0.3 then game.retire() else game.leaveShop() end
    elseif S.screen == 'deck' then
      game.cancelService()
    end
    local G = S.G
    if S.screen ~= 'end' then
      assert(G.gold >= 0 and G.curse >= 0 and #G.relics <= core.MAX_RELICS and #G.charms <= core.MAX_CHARMS, 'invariant')
      assert(#G.deck >= 20, 'deck too small')
      local sk = 0
      for _, c in ipairs(G.deck) do if c.skull then sk = sk + 1 end end
      assert(sk <= core.MAX_SKULLS, 'too many skulls')
      if S.screen == 'play' then for _, c in ipairs(S.R.hand) do assert(c, 'nil card') end end
    end
  end
  return S.over
end

local runs = 0
for seed = 1, 300 do
  botRun(seed, seed % 6, seed % 3, seed % 7 == 0)
  runs = runs + 1
end
print(runs .. ' bot runs finished (all levels, decks, daily seed)')
n = n + runs

print(n .. ' checks, ' .. fails .. ' failures')
os.exit(fails == 0 and 0 or 1)
