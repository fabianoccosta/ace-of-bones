local core = require('core')
local game = require('game')
local g = love.graphics
local S = game.S

local scr = {}
local ui, assets, w

function scr.init(uiRef, assetsRef, widgetsRef)
  ui, assets, w = uiRef, assetsRef, widgetsRef
end

function scr.draw()
  local G, O, M, C = S.G, S.over, game.meta, w.C
  local title_ = O.win and 'You cashed out of Boot Hill' or (O.why == 'hanged' and 'Hanged at dawn' or 'Cleaned out')
  local body = O.win and 'The skulls grin and let you walk out, pockets full. The table will wait.'
    or (O.why == 'hanged' and 'The curse filled up and the rope was waiting.'
      or ('You ran out of hands before ' .. G.foe.name .. ' ran out of patience.'))
  local pi = assets.portraits[G.foe.index]
  g.setColor(G.night >= 2 and { 0.78, 0.82, 1, 1 } or C.white)
  g.draw(pi, 24, 56, 0, 96 / pi:getWidth(), 96 / pi:getHeight())
  w.text(title_, 140, 26, 'serif', 16, O.win and C.gold or C.blood, 'left', 480)
  w.para(body, 142, 50, 470, 'sans', 8, C.bone, 0)
  w.box(140, 76, 480, 114, w.col(C.ink, 0.45), C.goldD, 2)
  local y = 84
  local function row(k, v)
    w.text(k, 150, y, 'bold', 8, C.muted, 'left', 150)
    w.text(v, 150, y, 'bold', 8, C.bone, 'right', 460)
    y = y + 15
  end
  row('Showdowns won', tostring(O.cleared))
  row('Reached', 'Night ' .. O.night .. ', showdown ' .. G.index)
  row('Gold left', '$' .. G.gold)
  row('Cards in deck', tostring(#G.deck))
  local names = {}
  for _, id in ipairs(G.relics) do names[#names + 1] = core.relicById(id).name end
  w.text('Relics', 150, y, 'bold', 8, C.muted, 'left', 60)
  w.para(#names > 0 and table.concat(names, ', ') or 'none', 200, y, 410, 'sans', 8, C.bone, 0)
  w.text('Best run: ' .. M.best .. ' showdowns   |   Furthest night: ' .. M.bestNight, 140, 198, 'bold', 8, C.gold, 'left', 480)
  w.button(140, 220, 236, 36, 'Ride again', function() game.newRun(G.level, G.deckType, G.daily) end, { size = 16 })
  w.button(384, 220, 236, 36, 'Main menu', function() game.toTitle() end, { fill = C.wood2, textColor = C.bone, size = 16 })
end

return scr