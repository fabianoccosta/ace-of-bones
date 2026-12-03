local core = require('core')
local game = require('game')
local S = game.S

local scr = {}
local ui, assets, w

function scr.init(uiRef, assetsRef, widgetsRef)
  ui, assets, w = uiRef, assetsRef, widgetsRef
end

local function offer(x, y, width, height, name, price, desc, what, label)
  local C = w.C
  w.box(x, y, width, height, C.wood2, C.goldD, 2)
  w.text(name, x + 4, y + 3, 'bold', 8, C.gold, 'left', width - 32)
  w.icon(assets.img.coin, x + width - 12, y + 3, 9)
  w.text(tostring(price), x + width - 38, y + 3, 'bold', 8, C.gold, 'right', 24)
  w.para(desc, x + 4, y + 15, width - 8, 'sans', 8, C.bone, 0)
  w.button(x + 4, y + height - 16, width - 8, 13, label, function() game.buy(what) end, { enabled = game.canBuy(what) })
end

function scr.draw()
  local G, C = S.G, w.C
  local sh = G.shop
  w.text('THE GENERAL STORE', 0, 2, 'serif', 16, C.gold, 'center', ui.W)
  w.text('You took $' .. sh.gain .. ' off ' .. sh.from .. (sh.interest > 0 and (' and earned $' .. sh.interest .. ' interest') or '') ..
    '. You hold $' .. G.gold .. '. Curse is ' .. G.curse .. ' of ' .. game.maxCurse() .. '.', 0, 21, 'sans', 8, C.muted, 'center', ui.W)
  local full = #G.relics >= core.MAX_RELICS

  w.text('RELICS', 8, 33, 'bold', 8, C.muted, 'left', 200)
  local x = 8
  for _, id in ipairs(sh.offers) do
    local r = core.relicById(id)
    offer(x, 44, 160, 62, r.name, game.price(r.cost), r.text, 'r:' .. id, full and 'Slots full' or 'Buy')
    x = x + 164
  end
  if #sh.offers == 0 then w.text('The relic shelf is empty.', 8, 66, 'sans', 8, C.muted, 'left', 300) end
  w.box(504, 44, 128, 62, C.wood2, C.goldD, 2)
  w.text('Reroll relics', 504, 49, 'bold', 8, C.gold, 'center', 128)
  w.text('$' .. sh.rerollCost, 504, 63, 'bold', 16, C.bone, 'center', 128)
  w.button(516, 87, 104, 15, 'Reroll', function() game.buy('reroll') end, { enabled = game.canBuy('reroll') })

  w.text('HAND LEDGERS (permanent)   |   CHARMS (single use, 2 slots)', 8, 110, 'bold', 8, C.muted, 'left', 500)
  x = 8
  for _, hid in ipairs(sh.ledgerOffers) do
    local h = core.HANDS[hid]
    local lv = G.levels[hid]
    offer(x, 121, 122, 62, h.name, game.ledgerCost(hid),
      'Hand ledger. Level ' .. lv .. ' to ' .. (lv + 1) .. ': +' .. h.lc .. ' chips, +' .. h.lm .. ' mult.', 'l:' .. hid, 'Buy')
    x = x + 126
  end
  for _, id in ipairs(sh.charmOffers) do
    local c = core.charmById(id)
    offer(x, 121, 122, 62, c.name, game.price(c.cost), c.text, 'c:' .. id, #G.charms >= core.MAX_CHARMS and 'Slots full' or 'Buy')
    x = x + 126
  end
  local nextFoe = game.faceOf(G.index)
  w.button(516, 121, 116, 62, 'Face ' .. nextFoe.name, function() game.leaveShop() end,
    { sub = 'Night ' .. G.night .. ' | target ' .. nextFoe.target })

  w.text('DECK WORK (once per shop, you pick the card)', 8, 187, 'bold', 8, C.muted, 'left', 500)
  local svc = {
    { 'remove', 'Remove', 'Remove a card. Keeps at least 20.' },
    { 'duplicate', 'Duplicate', 'Add a copy of any card.' },
    { 'enchant', 'Enchant', 'Gilded (+25 chips) or wicked (+3 mult).' },
    { 'brand', 'Brand skull', 'Turn a card into a wild skull (max 6).' },
    { 'water', 'Holy water', 'Lifts 2 curse.' },
  }
  x = 8
  for _, s in ipairs(svc) do
    local lbl = s[1] == 'water' and (G.curse < 1 and 'No curse' or 'Buy') or 'Pick card'
    offer(x, 198, 100, 56, s[2], game.serviceCost(s[1]), s[3], s[1], lbl)
    x = x + 104
  end
  w.button(532, 198, 100, 26, 'View deck (' .. #G.deck .. ')', function() game.viewDeck() end, { fill = C.felt2, textColor = C.bone })
  if G.won then
    w.button(532, 228, 100, 26, 'Retire (cash out)', function() game.retire() end, { fill = C.grey, textColor = C.bone })
  end

  w.text('YOUR RELICS', 8, 260, 'bold', 8, C.muted, 'left', 200)
  local items = w.relicItems()
  if #items == 0 then w.text('None yet.', 8, 272, 'sans', 8, C.muted, 'left', 300) else w.pills(items, 8, 272, 400, w.relicTip) end
  w.text('YOUR CHARMS', 430, 260, 'bold', 8, C.muted, 'left', 200)
  local names = {}
  for _, id in ipairs(G.charms) do names[#names + 1] = core.charmById(id) end
  if #names == 0 then w.text('None yet.', 430, 272, 'sans', 8, C.muted, 'left', 200)
  else w.pills(names, 430, 272, 200, function(it) w.toast(it.name .. ': ' .. it.text) end) end
  local lv = {}
  for hid = 0, 9 do if G.levels[hid] > 1 then lv[#lv + 1] = core.HANDS[hid].name .. ' L' .. G.levels[hid] end end
  w.para('Hand levels: ' .. (#lv > 0 and table.concat(lv, '   ') or 'all at level 1'), 8, 318, 620, 'sans', 8, C.muted, 0)
end

return scr