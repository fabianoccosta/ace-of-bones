local core = require('core')
local game = require('game')
local g = love.graphics

local scr = {}
local ui, assets, w
local title = { level = 0, deck = 0 }

function scr.init(uiRef, assetsRef, widgetsRef)
  ui, assets, w = uiRef, assetsRef, widgetsRef
end

local function lockReason()
  local M = game.meta
  if title.deck == 1 and not M.hauntedDeck then return 'Locked: win 4 showdowns in one run.' end
  if title.deck == 2 and not M.gildedDeck then return 'Locked: clear Night 1.' end
  if title.level > M.unlockedLevel then return 'Locked: clear Night 1 on the previous level.' end
  return nil
end

local function selector(y, label, value, sub, onLeft, onRight)
  local C = w.C
  w.text(label, 22, y, 'bold', 8, C.muted, 'left', 240)
  w.button(20, y + 12, 18, 18, '<', onLeft, { fill = C.wood2, textColor = C.bone })
  w.box(42, y + 12, 196, 18, w.col(C.ink, 0.45), C.goldD, 2)
  w.text(value, 42, y + 15, 'bold', 8, C.bone, 'center', 196)
  w.button(242, y + 12, 18, 18, '>', onRight, { fill = C.wood2, textColor = C.bone })
  w.text(sub, 22, y + 32, 'sans', 8, C.muted, 'left', 250)
end

function scr.draw()
  local M, C = game.meta, w.C
  local tbl = assets.img.table
  g.setColor(C.white)
  g.draw(tbl, 470, 8, 0, 150 / tbl:getWidth(), 150 / tbl:getHeight())
  w.text('ACE OF', 20, 6, 'serif', 32, C.gold, 'left', 400)
  w.text('BONES', 20, 40, 'serif', 32, C.bone, 'left', 400)
  w.text('Poker with the dead. Eleven outlaws. One rope. Endless nights.', 22, 82, 'sans', 8, C.muted, 'left', 440)

  selector(100, 'STARTING DECK', core.DECK_NAMES[title.deck], core.DECK_TEXTS[title.deck],
    function() title.deck = (title.deck + 2) % 3 end, function() title.deck = (title.deck + 1) % 3 end)
  selector(152, 'DIFFICULTY', core.LEVEL_NAMES[title.level], title.level == 0 and 'The standard game.' or 'Each level adds to the ones before it.',
    function() title.level = (title.level + core.MAX_LEVEL) % (core.MAX_LEVEL + 1) end,
    function() title.level = (title.level + 1) % (core.MAX_LEVEL + 1) end)

  local lock = lockReason()
  if lock then w.text(lock, 22, 206, 'bold', 8, C.orange, 'left', 250) end
  w.button(20, 220, 160, 36, 'Play', function() game.newRun(title.level, title.deck, false) end,
    { fill = C.blood, textColor = C.bone, size = 16, enabled = lock == nil, sub = 'Night 1, showdown 1' })
  w.button(186, 220, 74, 36, 'Daily run', function() game.newRun(title.level, title.deck, true) end,
    { fill = C.felt2, textColor = C.bone, enabled = lock == nil, sub = os.date('%Y-%m-%d') })

  w.text('Best run: ' .. M.best .. ' showdowns   |   Furthest night: ' .. M.bestNight, 22, 268, 'bold', 8, C.gold, 'left', 300)
  w.text('Esc returns to this menu', 22, 340, 'sans', 8, C.muted, 'left', 250)

  w.box(290, 164, 332, 178, w.col(C.ink, 0.35), nil, 2)
  local y = 170
  y = y + w.para('Each hand you hold 8 cards. Pick up to 5 and play them, or discard some to draw new ones.', 298, y, 316, 'sans', 8, C.bone, 4)
  y = y + w.para('Skulls are wild and add +30 chips, but every skull played fills your curse. Fill it and you hang. A little curse makes skulls hungrier; a lot makes your mult wilder.', 298, y, 316, 'sans', 8, C.bone, 4)
  y = y + w.para('Then read the outlaw: Fold, Call or Raise. The bigger hand wins the bet.', 298, y, 316, 'sans', 8, C.bone, 4)
  y = y + w.para('Win gold, then shop: relics, hand ledgers, charms and deck work. Clear all 11 and the next Night begins, harder, forever.', 298, y, 316, 'sans', 8, C.bone, 4)
end

return scr