local game = require('game')
local assets = require('ui.assets')
local widgets = require('ui.widgets')

local screens = {
  title = require('ui.screens.title'),
  play  = require('ui.screens.play'),
  shop  = require('ui.screens.shop'),
  deck  = require('ui.screens.deck'),
  ['end'] = require('ui.screens.end_screen'),
}

local ui = {}
ui.W, ui.H = 640, 360

-- Layout & Card controls (lidos dinamicamente pelos submódulos)
ui.SIDEBAR_X = 0
ui.SIDEBAR_Y = 0
ui.SIDEBAR_DEFAULT_W = 135

ui.TABLE_OFFSET_X = 0
ui.TABLE_OFFSET_Y = 0

ui.CARD_SCALE_HAND = 1
ui.CARD_SCALE_FOE  = 1
ui.CARD_SCALE_DECK = 0.5

ui.HAND_WIDTH = nil
ui.HAND_GAP = 4

ui.CARD_SHADOW = { dx = 2, dy = 3, alpha = 0.35 }

-- Animação de virar carta (largura encolhe até 0 no verso, troca a face e abre de novo)
ui.FLIP_TIME = 0.30        -- segundos que cada carta leva para virar
ui.FLIP_STAGGER = 0.07     -- atraso entre uma carta e a próxima (esquerda para direita)
ui.FLIP_LIFT = 3           -- pixels que a carta sobe no meio da virada (0 = não sobe)
ui.FLIP_ON_DEAL = false    -- true: também vira as cartas da mão inicial ao começar a rodada

ui.CARD_SHEET = 'cards/cardsAll.png'
ui.CARD_BACK = 'red'
ui.CARD_ROWS = { [2] = 1, [3] = 2, [1] = 3, [0] = 4 }
ui.CARD_ACE_FIRST = false
ui.CARD_BACK_COL = { red = 2, blue = 3 }
ui.CARD_JOKER_COL = 1

-- Injeta a referência de config nos módulos
assets.init(ui)
widgets.init(ui, assets)
for _, scr in pairs(screens) do
  if scr.init then scr.init(ui, assets, widgets) end
end

function ui.load()
  assets.load()
end

function ui.draw()
  widgets.beginFrame()
  local C = widgets.C
  love.graphics.clear(C.wood)

  local sc = game.S.screen
  if sc ~= 'play' then
    love.graphics.setColor(widgets.col(C.ink, 0.18))
    for yy = 0, ui.H, 32 do
      love.graphics.rectangle('fill', 0, yy, ui.W, 1)
    end
  end

  if screens[sc] then
    screens[sc].draw()
  end

  widgets.drawToast()
end

function ui.update(dt)
  widgets.updateToast(dt)
  local sc = game.S.screen
  if screens[sc] and screens[sc].update then
    screens[sc].update(dt)
  end
end

function ui.setMouse(x, y)
  widgets.setMouse(x, y)
end

function ui._regions()
  return widgets.regions
end

function ui.click(x, y)
  return widgets.click(x, y)
end

return ui