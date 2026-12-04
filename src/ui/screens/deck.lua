local game = require('game')
local g = love.graphics
local S = game.S

local scr = {}
local ui, assets, w

local cardLift = setmetatable({}, { __mode = 'k' })
local targetLift = setmetatable({}, { __mode = 'k' })

local function rankWeight(r)
  if r == 1 or r == 14 then return 14 end
  return r
end

function scr.init(uiRef, assetsRef, widgetsRef)
  ui, assets, w = uiRef, assetsRef, widgetsRef
end

function scr.update(dt)
  local factor = 1 - math.exp(-22 * math.min(dt, 0.05))
  for c, target in pairs(targetLift) do
    local cur = cardLift[c] or 0
    local nextVal = cur + (target - cur) * factor
    if math.abs(target - nextVal) < 0.05 then nextVal = target end
    cardLift[c] = nextVal
  end
end

local SERVICE_TEXT = {
  remove = 'Choose a card to REMOVE', duplicate = 'Choose a card to DUPLICATE',
  enchant = 'Choose a card to ENCHANT', brand = 'Choose a card to BRAND as a skull',
}

function scr.draw()
  local G, C = S.G, w.C
  local groups = { {}, {}, {}, {}, {} }
  local sk, gl, wk = 0, 0, 0
  for _, c in ipairs(G.deck) do
    local gi = c.skull and 5 or (c.s + 1)
    table.insert(groups[gi], c)
    if c.skull then sk = sk + 1 end
    if c.enh == 1 then gl = gl + 1 elseif c.enh == 2 then wk = wk + 1 end
  end
  for _, list in ipairs(groups) do
    table.sort(list, function(a, b)
      local ra, rb = rankWeight(a.r), rankWeight(b.r)
      if ra ~= rb then return ra > rb end
      return a.id < b.id
    end)
  end
  w.text(G.service and SERVICE_TEXT[G.service] or 'YOUR DECK', 0, 2, 'serif', 16, C.gold, 'center', ui.W)
  w.text(#G.deck .. ' cards   |   ' .. sk .. ' skulls   |   ' .. gl .. ' gilded   |   ' .. wk .. ' wicked' ..
    (G.service and ('   |   cost $' .. game.serviceCost(G.service)) or ''), 0, 21, 'sans', 8, C.muted, 'center', ui.W)

  local cw, ch, k = w.cardSize(ui.CARD_SCALE_DECK)
  local rowStep = ch + 6
  local top = 40
  local hovered
  local slots = {}
  local rowI = 0
  for _, list in ipairs(groups) do
    local n = #list
    if n > 0 then
      local step = math.min(cw + 3, n > 1 and math.floor((ui.W - 24 - cw) / (n - 1)) or cw)
      local total = cw + step * (n - 1)
      local x0 = math.floor((ui.W - total) / 2)
      for i, c in ipairs(list) do
        local x, y = x0 + (i - 1) * step, top + rowI * rowStep
        slots[#slots + 1] = { c = c, x = x, y = y }
        if G.service and game.cardPickable(c) and w.over(x, y - 4, cw, ch + 4) then hovered = #slots end
      end
      rowI = rowI + 1
    end
  end
  for idx, s in ipairs(slots) do
    local pick = G.service and game.cardPickable(s.c)
    local hov = hovered == idx
    targetLift[s.c] = hov and 4 or 0
    local lift = cardLift[s.c] or 0
    local y = math.floor(s.y - lift + 0.5)

    w.drawCard(s.c, s.x, y, k, { dim = G.service and not pick })
    if hov then
      g.setColor(C.gold); g.setLineWidth(1)
      g.rectangle('line', s.x - 0.5, y - 0.5, cw + 1, ch + 1, 2, 2)
    end
    if pick then w.region(s.x, s.y - 4, cw, ch + 4, function() game.applyService(s.c) end) end
  end
  if G.service then
    w.button(280, 336, 80, 18, 'Cancel', function() game.cancelService() end, { fill = C.grey, textColor = C.bone })
  else
    w.button(280, 336, 80, 18, 'Back', function() game.closeDeck() end)
  end
end

return scr