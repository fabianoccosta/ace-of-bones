local core = require('core')
local game = require('game')
local g = love.graphics
local S = game.S

local w = {
  regions = {},
}

local ui, assets
function w.init(uiRef, assetsRef)
  ui, assets = uiRef, assetsRef
end

-- Paleta
function w.hex(h, a)
  return { tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255, a or 1 }
end

local C = {
  wood = w.hex('2b1b16'), wood2 = w.hex('3a251c'), felt = w.hex('1f3a2c'), felt2 = w.hex('27493a'),
  gold = w.hex('d9a441'), goldD = w.hex('8f5a1a'), bone = w.hex('efe6d2'), boneD = w.hex('b9aa8c'),
  blood = w.hex('b8362b'), ink = w.hex('1a0f0c'), muted = w.hex('b8a98c'), good = w.hex('6fbf73'),
  orange = w.hex('e8743b'), white = { 1, 1, 1, 1 }, grey = w.hex('5a4a40'),
}
w.C = C

function w.col(c, a) return { c[1], c[2], c[3], a or c[4] } end

-- Input & Offset
local mouse = { x = -1, y = -1 }
local off = { x = 0, y = 0 }

function w.beginFrame() w.regions = {} end
function w.setMouse(x, y) mouse.x, mouse.y = x, y end

function w.region(x, y, width, height, fn)
  w.regions[#w.regions + 1] = { x = x + off.x, y = y + off.y, w = width, h = height, fn = fn }
end

function w.over(x, y, width, height)
  local mx, my = mouse.x - off.x, mouse.y - off.y
  return mx >= x and mx < x + width and my >= y and my < y + height
end

function w.withOffset(dx, dy, fn)
  local px, py = off.x, off.y
  dx, dy = math.floor(dx), math.floor(dy)
  off.x, off.y = px + dx, py + dy
  g.push(); g.translate(dx, dy)
  fn()
  g.pop()
  off.x, off.y = px, py
end

function w.click(x, y)
  for i = #w.regions, 1, -1 do
    local r = w.regions[i]
    if x >= r.x and x < r.x + r.w and y >= r.y and y < r.y + r.h then
      r.fn()
      return true
    end
  end
  return false
end

-- Primitivas de desenho
function w.text(str, x, y, kind, size, color, align, width)
  g.setFont(assets.font(kind, size))
  g.setColor(color or C.bone)
  g.printf(str, math.floor(x), math.floor(y), width or 2000, align or 'left')
end

function w.para(str, x, y, width, kind, size, color, gap)
  local f = assets.font(kind, size)
  g.setFont(f)
  g.setColor(color or C.bone)
  local _, lines = f:getWrap(str, width)
  g.printf(str, math.floor(x), math.floor(y), width, 'left')
  return #lines * f:getHeight() + (gap or 0)
end

function w.box(x, y, width, height, fill, line, r)
  r = r or 2
  x, y, width, height = math.floor(x), math.floor(y), math.floor(width), math.floor(height)
  if fill then
    g.setColor(fill)
    g.rectangle('fill', x, y, width, height, r, r)
  end
  if line then
    g.setColor(line)
    g.setLineWidth(1)
    g.rectangle('line', x + 0.5, y + 0.5, width - 1, height - 1, r, r)
  end
end

function w.icon(im, x, y, s, color)
  g.setColor(color or C.white)
  g.draw(im, math.floor(x), math.floor(y), 0, s / im:getWidth(), s / im:getHeight())
end

function w.button(x, y, width, height, label, fn, o)
  o = o or {}
  local on = o.enabled ~= false
  local fill = o.fill or C.gold
  local tc = o.textColor or C.ink
  if not on then fill, tc = w.hex('4a3a30'), w.hex('8a7a68') end
  if on and w.over(x, y, width, height) then
    fill = { math.min(1, fill[1] + 0.08), math.min(1, fill[2] + 0.08), math.min(1, fill[3] + 0.08), 1 }
  end
  w.box(x, y, width, height, fill, on and w.col(C.ink, 0.6) or nil, 2)
  local size = o.size or 8
  local f = assets.font('bold', size)
  local lh = f:getHeight()
  if o.sub then
    local fSub = assets.font('sans', 8)
    local totalH = lh + fSub:getHeight()
    local top = y + math.floor((height - totalH) / 2)
    w.text(label, x, top, 'bold', size, tc, 'center', width)
    w.text(o.sub, x, top + lh, 'sans', 8, w.col(tc, 0.8), 'center', width)
  else
    w.text(label, x, y + math.floor((height - lh) / 2), 'bold', size, tc, 'center', width)
  end
  if on and fn then w.region(x, y, width, height, fn) end
end

-- Toast
local toastState = nil

function w.toast(msg, duration)
  toastState = { msg = msg, t = duration or 3.4 }
end

function w.updateToast(dt)
  if toastState then
    toastState.t = toastState.t - dt
    if toastState.t <= 0 then toastState = nil end
  end
end

function w.drawToast()
  local t = toastState
  if not t then return end
  local a = math.min(1, t.t / 0.4)
  local width = 360
  local f = assets.font('sans', 8)
  local _, lines = f:getWrap(t.msg, width - 12)
  local height = #lines * f:getHeight() + 8
  local x, y = (ui.W - width) / 2, ui.H - height - 4
  w.box(x, y, width, height, w.col(C.ink, 0.95 * a), w.col(C.gold, a), 2)
  g.setFont(f)
  g.setColor(w.col(C.bone, a))
  g.printf(t.msg, math.floor(x + 6), math.floor(y + 4), width - 12, 'center')
end

-- Cartas
function w.cardSize(override)
  local k = override or 1
  if k < 1 then
    local div = math.max(2, math.floor(1 / k + 0.5))
    k = 1 / div
  else
    k = math.max(1, math.floor(k + 0.5))
  end
  return math.floor(assets.CW * k), math.floor(assets.CH * k), k
end

function w.drawCard(c, x, y, k, o)
  o = o or {}
  k = k or 1
  x, y = math.floor(x), math.floor(y)
  local cw, ch = math.floor(assets.CW * k), math.floor(assets.CH * k)
  local img = assets.img
  -- o.squash (0..1): largura relativa da carta (animação de virar). Sempre em pixels inteiros.
  local sx = k
  local sq = o.squash
  if sq and sq < 1 then
    local nw = math.max(1, math.floor(cw * sq + 0.5))
    x = x + math.floor((cw - nw) / 2)
    sx = k * nw / cw
    cw = nw
  end
  local sh = ui.CARD_SHADOW

  local function sprite(cc, rr, ox, oy)
    g.draw(img.cards, img.quad(cc, rr), x + (ox or 0), y + (oy or 0), 0, sx, k)
  end

  if o.down then
    if img.cards then
      local backCol = ui.CARD_BACK_COL[ui.CARD_BACK] or 2
      if sh and sh.alpha > 0 then
        g.setColor(0, 0, 0, sh.alpha)
        sprite(backCol, 5, sh.dx, sh.dy)
      end
      g.setColor(C.white)
      sprite(backCol, 5)
    else
      if sh and sh.alpha > 0 then
        g.setColor(0, 0, 0, sh.alpha)
        g.rectangle('fill', x + sh.dx, y + sh.dy, cw, ch, 2, 2)
      end
      g.setColor(C.white)
      g.draw(img.back, x, y, 0, cw / img.back:getWidth(), ch / img.back:getHeight())
    end
    return
  end

  if img.cards then
    local cc = c.skull and ui.CARD_JOKER_COL or (ui.CARD_ACE_FIRST and (c.r == 14 and 1 or c.r) or (c.r - 1))
    local rr = c.skull and 5 or ui.CARD_ROWS[c.s]

    if sh and sh.alpha > 0 then
      g.setColor(0, 0, 0, sh.alpha)
      sprite(cc, rr, sh.dx, sh.dy)
    end

    g.setColor(o.blank and { 0.42, 0.38, 0.34, 1 } or C.white)
    sprite(cc, rr)
  else
    if sh and sh.alpha > 0 then
      g.setColor(0, 0, 0, sh.alpha)
      g.rectangle('fill', x + sh.dx, y + sh.dy, cw, ch, 2, 2)
    end
    if c.skull then
      w.box(x, y, cw, ch, C.ink, C.gold, 2)
      w.icon(img.skull, x + cw * 0.2, y + ch * 0.2, cw * 0.6, C.bone)
      if cw >= 40 then
        w.text('WILD', x, y + ch - 18, 'bold', 8, C.gold, 'center', cw)
        w.text('+30', x + 3, y + 2, 'bold', 8, C.gold, 'left', cw)
      end
    else
      local red = c.s == 1 or c.s == 2
      local blank = o.blank
      w.box(x, y, cw, ch, blank and w.hex('6b6256') or C.bone, C.boneD, 2)
      local ink = blank and w.hex('3b332b') or (red and C.blood or C.ink)
      local tint = blank and w.hex('3b332b') or nil
      if cw >= 40 then
        w.text(core.rankLabel(c.r), x + 3, y + 1, 'bold', 16, ink, 'left', cw)
        w.icon(img.suit[c.s], x + 4, y + 17, 11, tint)
        local big = cw * 0.48
        w.icon(img.suit[c.s], x + (cw - big) / 2, y + ch * 0.42, big, tint)
      else
        w.text(core.rankLabel(c.r), x + 2, y + 1, 'bold', 8, ink, 'left', cw)
        local big = cw * 0.55
        w.icon(img.suit[c.s], x + (cw - big) / 2, y + ch * 0.42, big, tint)
      end
    end
  end

  if c.enh == 1 then
    g.setColor(C.gold); g.setLineWidth(1); g.rectangle('line', x + 0.5, y + 0.5, cw - 1, ch - 1, 2, 2)
    if cw >= 40 then
      g.rectangle('line', x + 1.5, y + 1.5, cw - 3, ch - 3, 2, 2)
      w.text('+25', x, y + ch - 12, 'bold', 8, C.gold, 'right', cw - 3)
    end
  elseif c.enh == 2 then
    g.setColor(C.blood); g.setLineWidth(1); g.rectangle('line', x + 0.5, y + 0.5, cw - 1, ch - 1, 2, 2)
    if cw >= 40 then
      g.rectangle('line', x + 1.5, y + 1.5, cw - 3, ch - 3, 2, 2)
      w.text('+3x', x, y + ch - 12, 'bold', 8, C.blood, 'right', cw - 3)
    end
  end
  if o.dim then
    g.setColor(0, 0, 0, 0.5)
    g.rectangle('fill', x, y, cw, ch, 2, 2)
  end
end

-- Chrome compartilhado (Relíquias e Curse)
function w.pills(items, x, y, width, onTap)
  local f = assets.font('sans', 8)
  g.setFont(f)
  local cx, cy = x, y
  for _, it in ipairs(items) do
    local pw = f:getWidth(it.name) + 10
    if cx + pw > x + width then cx = x; cy = cy + 15 end
    w.box(cx, cy, pw, 13, w.col(C.gold, 0.18), C.gold, 2)
    w.text(it.name, cx, cy + 1, 'sans', 8, C.gold, 'center', pw)
    if onTap then w.region(cx, cy, pw, 13, function() onTap(it) end) end
    cx = cx + pw + 3
  end
  return cy + 15
end

function w.relicItems()
  local out = {}
  for _, id in ipairs(S.G.relics) do out[#out + 1] = core.relicById(id) end
  return out
end

function w.relicTip(r)
  local extra = ''
  local cnt = S.G.counters
  if r.id == 'grave' then extra = ' (now +' .. (cnt.grave or 0) .. ')' end
  if r.id == 'snake' then extra = ' (now +' .. (5 * (cnt.snake or 0)) .. ')' end
  w.toast(r.name .. ': ' .. r.text .. extra)
end

function w.cursePips(x, y, width)
  local G = S.G
  local max = game.maxCurse()
  w.text('CURSE', x, y, 'bold', 8, C.muted, 'left', 60)
  w.text(G.curse .. '/' .. max, x, y, 'bold', 8, G.curse >= max - 1 and C.blood or C.muted, 'right', width)
  local px = x
  for i = 1, max do
    local on = i <= G.curse
    g.setColor(on and C.blood or w.hex('3a2a24'))
    g.rectangle('fill', px, y + 12, 13, 13, 2, 2)
    w.icon(assets.img.skull, px + 1, y + 13, 11, on and C.bone or w.hex('5a4a40'))
    px = px + 16
  end
  local msg, mc
  if G.curse >= core.CURSE_WILD then msg, mc = 'Wild curse: x1.5 mult', C.orange
  elseif G.curse >= core.CURSE_HUNGRY then msg, mc = 'Hungry skulls: +60 chips', C.orange
  else msg, mc = '3: hungry skulls  5: x1.5', C.muted end
  w.text(msg, x, y + 27, 'sans', 8, mc, 'left', width)
end

return w