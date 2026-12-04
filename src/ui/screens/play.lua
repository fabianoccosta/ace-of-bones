local core = require('core')
local game = require('game')
local g = love.graphics
local S = game.S

local scr = {}
local ui, assets, w

-- Estado animado por instância de carta (weak keys para liberar memória ao descartar)
local cardLift   = setmetatable({}, { __mode = 'k' })
local targetLift = setmetatable({}, { __mode = 'k' })
local slideAnim  = setmetatable({}, { __mode = 'k' })

local SLIDE_DURATION = 0.40

local function currentCardX(c)
  local a = slideAnim[c]
  if not a then return nil end
  if a.t >= 1 then return a.to end
  local ease = 1 - (1 - a.t) * (1 - a.t)
  return a.from + (a.to - a.from) * ease
end

-- Virar cartas ---------------------------------------------------------------
-- flipHand[carta] = tempo (s). Negativo = ainda esperando a vez (fica de costas). Some quando termina.
local flipHand = setmetatable({}, { __mode = 'k' })
local seenCard = setmetatable({}, { __mode = 'k' })   -- cartas da mão que já foram mostradas
local flipFoe = {}                                     -- flipFoe[i] = tempo da i-ésima carta do inimigo
local lastRound, lastReveal
local lastX = setmetatable({}, { __mode = 'k' })   -- última posição x desenhada de cada carta da mão
local prevHand = {}                                  -- mão do quadro anterior (para achar as cartas trocadas)

-- t: tempo da animação. Retorna nil se não há animação; senão (de costas?, largura 0..1, subida em px).
local function flipPose(t)
  if not t or t >= ui.FLIP_TIME then return nil end
  local p = math.max(0, t) / ui.FLIP_TIME
  local lift = math.floor((ui.FLIP_LIFT or 0) * math.sin(math.pi * p) + 0.5)
  if p < 0.5 then return true, 1 - 2 * p, lift end
  return false, 2 * p - 1, lift
end

local function updateFlips(dt)
  local R = S.R
  if R then
    local newRound = R ~= lastRound
    if newRound then
      lastRound, lastReveal = R, false
      flipFoe = {}
    end
    -- inimigo revela: vira as 5 cartas, uma depois da outra
    if R.reveal and not lastReveal then
      for i = 1, 5 do flipFoe[i] = -(i - 1) * ui.FLIP_STAGGER end
    elseif not R.reveal then
      flipFoe = {}
    end
    lastReveal = R.reveal
    -- cartas novas na mão (compra depois de descartar ou de jogar) entram de costas e viram
    local n = 0
    local newCards = {}
    for _, c in ipairs(R.hand) do
      if not seenCard[c] then
        seenCard[c] = true
        newCards[#newCards + 1] = c
        if not newRound or ui.FLIP_ON_DEAL then
          flipHand[c] = -n * ui.FLIP_STAGGER
          n = n + 1
        end
      end
    end
    -- cada carta nova vira no lugar exato da carta que ela substituiu (da esquerda para a direita);
    -- só depois de todas virarem é que a mão desliza para a nova ordem
    if not newRound and #newCards > 0 then
      local cur, removed = {}, {}
      for _, c in ipairs(R.hand) do cur[c] = true end
      for _, c in ipairs(prevHand) do
        if not cur[c] and lastX[c] then removed[#removed + 1] = c end
      end
      table.sort(removed, function(a, b) return lastX[a] < lastX[b] end)
      for j, c in ipairs(newCards) do
        local r = removed[j]
        if r then slideAnim[c] = { from = lastX[r], to = lastX[r], t = 1 } end
      end
    end
    prevHand = {}
    for i, c in ipairs(R.hand) do prevHand[i] = c end
  end
  for c, t in pairs(flipHand) do
    t = t + dt
    flipHand[c] = (t < ui.FLIP_TIME) and t or nil
  end
  for i, t in pairs(flipFoe) do flipFoe[i] = t + dt end
end

function scr.init(uiRef, assetsRef, widgetsRef)
  ui, assets, w = uiRef, assetsRef, widgetsRef
end

function scr.update(dt)
  updateFlips(dt)
  local stepDt = math.min(dt, 0.05)
  local liftFactor = 1 - math.exp(-22 * stepDt)

  for c, target in pairs(targetLift) do
    local cur = cardLift[c] or 0
    local nextVal = cur + (target - cur) * liftFactor
    if math.abs(target - nextVal) < 0.05 then nextVal = target end
    cardLift[c] = nextVal
  end

  for _, a in pairs(slideAnim) do
    if a.t < 1 then
      a.t = math.min(1, a.t + stepDt / SLIDE_DURATION)
    end
  end
end

local function sidebarWidth()
  return assets.img.sidebar and assets.img.sidebar:getWidth() or ui.SIDEBAR_DEFAULT_W
end

local function statBox(x, y, width, label, value, tint)
  local C = w.C
  w.box(x, y, width, 24, w.col(C.ink, 0.45), C.goldD, 2)
  w.text(label:upper(), x, y + 2, 'sans', 8, C.muted, 'center', width)
  w.text(tostring(value), x, y + 12, 'bold', 8, tint or C.bone, 'center', width)
end

local function drawPlayLeft()
  local G, R, C = S.G, S.R, w.C
  local o = G.foe
  local sw = sidebarWidth()
  local m = 8
  if not assets.img.sidebar then w.box(0, 0, sw, ui.H, C.wood2, C.goldD, 0) end
  local pi = assets.portraits[o.index]
  g.setColor(G.night >= 2 and { 0.78, 0.82, 1, 1 } or C.white)
  g.draw(pi, math.floor((sw - 64) / 2), 6, 0, 64 / pi:getWidth(), 64 / pi:getHeight())
  w.text(o.name, 0, 72, 'bold', 8, C.gold, 'center', sw)
  w.text('Night ' .. G.night .. ' | Showdown ' .. o.index .. '/' .. #core.OUTLAWS, 0, 84, 'sans', 8, C.muted, 'center', sw)
  local used = w.para('"' .. o.taunt .. '"', m, 97, sw - 2 * m, 'sans', 8, C.bone, 0)
  if o.twistText ~= '' then w.para(o.twistText, m, 97 + used + 3, sw - 2 * m, 'sans', 8, C.orange, 0) end

  w.text('SCORE TO BEAT', 0, 158, 'bold', 8, C.muted, 'center', sw)
  local sc = R.shown .. ' / ' .. o.target
  local big = assets.font('bold', 16):getWidth(sc) <= sw - 8
  w.text(sc, 0, big and 169 or 171, 'bold', big and 16 or 8, C.bone, 'center', sw)
  w.box(m, 190, sw - 2 * m, 6, w.col(C.ink, 0.6), nil, 0)
  local ratio = math.min(1, R.shown / o.target)
  if ratio > 0 then w.box(m, 190, math.max(2, (sw - 2 * m) * ratio), 6, C.gold, nil, 0) end

  local bw = math.floor((sw - 2 * m - 6) / 3)
  statBox(m, 202, bw, 'Hands', R.hands, R.hands <= 1 and C.blood or C.bone)
  statBox(m + bw + 3, 202, bw, 'Disc.', R.discards)
  statBox(m + 2 * (bw + 3), 202, bw, 'Gold', '$' .. G.gold, C.gold)
  w.cursePips(m, 234, sw - 2 * m)

  w.text('CHARMS', m, 276, 'bold', 8, C.muted, 'left', 60)
  local cwid = math.floor((sw - 2 * m - 4) / core.MAX_CHARMS)
  for slot = 1, core.MAX_CHARMS do
    local x = m + (slot - 1) * (cwid + 4)
    local id = G.charms[slot]
    if id then
      local ch = core.charmById(id)
      w.button(x, 288, cwid, 24, ch.name, function()
        local msg = game.useCharm(slot)
        if msg then w.toast(msg) end
      end, { fill = C.felt2, textColor = C.bone, sub = 'use' })
      if w.over(x, 288, cwid, 24) then w.toast(ch.text, 0.2) end
    else
      w.box(x, 288, cwid, 24, w.col(C.ink, 0.3), C.goldD, 2)
      w.text('empty', x, 295, 'sans', 8, C.muted, 'center', cwid)
    end
  end
end

local function turnLabel()
  local G = S.G
  local traits = core.traitsOf(G.foe)
  return G.foe.name:upper() .. "'S HAND  |  " .. table.concat(traits, '  ·  ')
end

local function drawOutlaw(tw)
  local R, C = S.R, w.C
  w.text(turnLabel(), 0, 16, 'sans', 8, C.muted, 'center', tw)
  local status, sc
  if R.phase == 'draw' then status, sc = 'He waits. Choose your cards.', C.bone
  elseif R.phase == 'bet' then
    local calm = R.tell == 'calm'
    status = (calm and 'He looks calm.' or 'He looks nervous.') .. '  Bets $' .. R.bet.amount .. '. A tell can lie.'
    sc = calm and C.good or C.orange
    if R.peek ~= '' then status = status .. '  (Crystal Eye: ' .. R.peek .. ')' end
  elseif R.outlawFolded then status, sc = 'He folded.', C.good
  elseif R.reveal then status, sc = R.last.oname, C.bone
  else status, sc = 'His hand stays hidden.', C.muted end
  w.text(status, 0, 27, 'bold', 8, sc, 'center', tw)
  local cw, _, k = w.cardSize(ui.CARD_SCALE_FOE)
  local gap = 4
  local x0 = math.floor((tw - (5 * cw + 4 * gap)) / 2)
  for i = 1, 5 do
    local c = R.outlawPlay[i]
    local down, squash, lift = (not R.reveal) or c == nil, nil, 0
    local fd, fs, fl = flipPose(flipFoe[i])
    if fd ~= nil and c then down, squash, lift = fd, fs, fl end
    w.drawCard(c or { r = 2, s = 0 }, x0 + (i - 1) * (cw + gap), 39 - lift, k, { down = down, squash = squash })
  end
end

local function infoPanel(x, y, width, height)
  local R, C = S.R, w.C
  w.box(x, y, width, height, w.col(C.ink, 0.45), C.goldD, 2)
  local px, pw, ty = x + 6, width - 12, y + 3
  if R.phase == 'draw' then
    local id, sc = game.preview()
    if id then
      w.text('SELECTED: ' .. core.HANDS[id].name:upper(), px, ty, 'bold', 8, C.gold, 'left', pw)
      if sc.curse > 0 then w.text('+' .. sc.curse .. ' curse if played', px, ty, 'bold', 8, C.orange, 'right', pw) end
      w.text(sc.chips .. ' chips  x  ' .. (math.floor(sc.mult * 100 + 0.5) / 100) .. ' mult  =  ' .. sc.total, px, ty + 11, 'bold', 8, C.bone, 'left', pw)
      ty = ty + 23
      for i = 1, math.min(#sc.notes, 2) do w.text(sc.notes[i], px, ty, 'sans', 8, C.muted, 'left', pw); ty = ty + 11 end
    else
      w.text('PICK UP TO 5 CARDS', px, ty, 'bold', 8, C.gold, 'left', pw)
      ty = ty + 12
      ty = ty + w.para('Click cards to select them. Play them as a hand, or discard them to draw new cards. ' .. R.discards ..
        ' discard' .. (R.discards == 1 and '' or 's') .. ' and ' .. R.hands .. ' hand' .. (R.hands == 1 and '' or 's') .. ' left.', px, ty, pw, 'sans', 8, C.bone, 2)
      w.para('Straights, flushes and full houses need all 5 cards.', px, ty, pw, 'sans', 8, C.muted, 0)
    end
  elseif R.phase == 'bet' then
    local hd = core.HANDS[core.bestHand(R.played)]
    w.text('YOU PLAY: ' .. hd.name:upper(), px, ty, 'bold', 8, C.gold, 'left', pw)
    ty = ty + 11
    ty = ty + w.para('He bets $' .. R.bet.amount .. '. Fold: -$' .. core.FOLD_COST .. ', your score x0.25.', px, ty, pw, 'sans', 8, C.bone, 1)
    ty = ty + w.para('Call: win x1.0, lose x0.5 and you pay the bet.', px, ty, pw, 'sans', 8, C.bone, 1)
    w.para('Raise: +$' .. core.BET_RAISE .. '. Win x1.5, lose x0.4. He may fold, and you win at once.', px, ty, pw, 'sans', 8, C.bone, 0)
  else
    local L = R.last
    local head = ({ win = 'YOU WIN THE HAND', lose = 'HE TAKES IT', tie = 'A TIE', fold = 'YOU FOLDED', ofold = 'HE FOLDED' })[L.kind]
    w.text(head .. '   +' .. L.st.scoreAdd, px, ty, 'bold', 8, L.kind == 'lose' and C.blood or C.gold, 'left', pw)
    local d = L.st.goldDelta
    w.text((d >= 0 and '+$' or '-$') .. math.abs(d), px, ty, 'bold', 8, d >= 0 and C.good or C.blood, 'right', pw)
    local line = L.hname .. (L.sc == nil and ' (not played out)' or '')
    if R.reveal then line = line .. '  vs  ' .. L.oname end
    w.text(line, px, ty + 11, 'sans', 8, C.muted, 'left', pw)
    ty = ty + 23
    local notes = L.sc and L.sc.notes or {}
    for i = 1, math.min(#notes, 2) do w.text(notes[i], px, ty, 'sans', 8, C.bone, 'left', pw); ty = ty + 11 end
    if L.sc and L.sc.curse > 0 then w.text('+' .. L.sc.curse .. ' curse', px, ty - (#notes > 0 and 11 or 0), 'bold', 8, C.orange, 'right', pw) end
  end
end

local function drawPlayHand(tw)
  local R, C = S.R, w.C
  local n = #R.hand
  local cw, ch, k = w.cardSize(ui.CARD_SCALE_HAND)
  local avail = ui.HAND_WIDTH or (tw - 16)
  local step = cw + ui.HAND_GAP
  if n > 1 and cw + step * (n - 1) > avail then step = math.floor((avail - cw) / (n - 1)) end
  local total = cw + step * math.max(0, n - 1)
  local x0 = math.floor((tw - total) / 2)
  local baseY = 189
  local rest, hoverLift = 10, 5
  local played = {}
  for _, c in ipairs(R.played) do played[c] = true end

  -- Enquanto alguma carta ainda está virando, a mão não desliza e não aceita cliques
  local busy = next(flipHand) ~= nil

  -- Atualiza os alvos horizontais e calcula posições atuais antes do hit-test
  local drawXs = {}
  for i = 1, n do
    local c = R.hand[i]
    local goalX = x0 + (i - 1) * step
    local a = slideAnim[c]
    if not a then
      slideAnim[c] = { from = goalX, to = goalX, t = 1 }
    elseif a.to ~= goalX and not busy then
      slideAnim[c] = { from = currentCardX(c), to = goalX, t = 0 }
    end
    drawXs[i] = math.floor(currentCardX(c) + 0.5)
    lastX[c] = drawXs[i]
  end

  local hovI
  if R.phase == 'draw' and not busy then
    for i = 1, n do
      local x = drawXs[i]
      local hitTop = R.sel[i] and baseY or (baseY + rest - hoverLift)
      if w.over(x, hitTop, cw, ch + (baseY + rest - hitTop)) then hovI = i end
    end
  end

  for i = 1, n do
    local c = R.hand[i]
    local x = drawXs[i]
    local up, dim
    if R.phase == 'draw' then up = R.sel[i] else up = played[c]; dim = not played[c] end

    local goal = 0
    if up then
      goal = rest
    elseif hovI == i then
      goal = hoverLift
    end
    targetLift[c] = goal

    local currentLift = cardLift[c] or goal
    local y = math.floor(baseY + rest - currentLift + 0.5)

    if up and R.phase == 'draw' then
      g.setColor(w.col(C.gold, 0.4)); g.rectangle('fill', x - 2, y - 2, cw + 4, ch + 4, 2, 2)
    end
    local down, squash, lift = flipPose(flipHand[c])
    w.drawCard(c, x, y - (lift or 0), k, { blank = (not c.skull) and R.blank == c.s, dim = dim, down = down, squash = squash })
    if R.phase == 'draw' and not busy then
      w.region(x, baseY, cw, ch + rest, function() game.toggle(i) end)
    end
  end

  w.text('SORT', 8, 174, 'bold', 8, C.muted, 'left', 45)
  w.button(42, 172, 38, 13, 'Rank', function() game.setSort(1) end, { fill = R.sort == 1 and C.gold or C.felt2, textColor = R.sort == 1 and C.ink or C.bone })
  w.button(83, 172, 38, 13, 'Suit', function() game.setSort(2) end, { fill = R.sort == 2 and C.gold or C.felt2, textColor = R.sort == 2 and C.ink or C.bone })
  w.text('Draw pile: ' .. #R.deck, 0, 174, 'sans', 8, C.muted, 'right', tw - 52)
  w.button(tw - 46, 172, 40, 13, 'Deck', function() game.viewDeck() end, { fill = C.felt2, textColor = C.bone })
end

local function playButtons(mid, y)
  local R, C = S.R, w.C
  local h = 32
  if R.phase == 'draw' then
    local n = game.selCount()
    local dsub
    if game.discardIsFree() then dsub = 'free (Grave Lantern)'
    elseif R.discards > 0 then dsub = n > 0 and ('toss ' .. n .. ' card' .. (n > 1 and 's' or '')) or (R.discards .. ' left')
    else dsub = 'no discards left' end
    w.button(mid - 118, y, 112, h, 'Discard', function() game.discard() end,
      { enabled = game.canDiscard(), fill = C.felt2, textColor = C.bone, size = 16, sub = dsub })
    w.button(mid + 6, y, 112, h, 'Play hand', function() game.play() end,
      { enabled = game.canPlay(), size = 16, sub = n > 0 and (n .. ' card' .. (n > 1 and 's' or '') .. ' selected') or 'select 1 to 5 cards' })
  elseif R.phase == 'bet' then
    w.button(mid - 122, y, 72, h, 'Fold', function() game.act('fold') end, { fill = C.grey, textColor = C.bone, size = 16, sub = '-$' .. core.FOLD_COST })
    w.button(mid - 46, y, 92, h, 'Call', function() game.act('call') end, { size = 16, sub = '$' .. R.bet.amount })
    w.button(mid + 50, y, 72, h, 'Raise', function() game.act('raise') end, { fill = C.blood, textColor = C.bone, size = 16, sub = '$' .. (R.bet.amount + core.BET_RAISE) })
  else
    local final = R.score >= S.G.foe.target
    w.button(mid - 90, y, 180, h, final and 'Collect winnings' or 'Next hand', function() game.nextHand() end,
      { size = 16, sub = (not final) and (R.hands .. ' hand' .. (R.hands == 1 and '' or 's') .. ' left') or nil })
  end
end

function scr.draw()
  local C = w.C
  local img = assets.img
  local sw = sidebarWidth()
  local tx = img.felt and (ui.W - img.felt:getWidth()) or sw
  local tw = ui.W - tx
  if img.felt then
    g.setColor(C.white)
    g.draw(img.felt, tx, 0)
  else
    w.box(tx, 0, tw, ui.H, C.felt, nil, 0)
  end
  if img.sidebar then
    g.setColor(C.white)
    g.draw(img.sidebar, ui.SIDEBAR_X, ui.SIDEBAR_Y)
  end
  w.withOffset(ui.SIDEBAR_X, ui.SIDEBAR_Y, drawPlayLeft)
  w.withOffset(tx + ui.TABLE_OFFSET_X, ui.TABLE_OFFSET_Y, function()
    w.text('RELICS', 6, 4, 'bold', 8, C.muted, 'left', 45)
    local items = w.relicItems()
    if #items == 0 then w.text('None yet. Win a showdown to shop.', 52, 4, 'sans', 8, C.muted, 'left', tw - 58)
    else w.pills(items, 52, 2, tw - 58, w.relicTip) end
    drawOutlaw(tw)
    infoPanel(8, 121, tw - 16, 48)
    drawPlayHand(tw)
    playButtons(math.floor(tw / 2), 288)
    w.text('Esc: main menu', 8, 346, 'sans', 8, C.muted, 'left', 200)
  end)
end

return scr