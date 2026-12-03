-- Ace of Bones (LÖVE 11.x). Run with:  love .   from this folder, or drag the folder onto love.
package.path = 'src/?.lua;' .. package.path

local core = require('core')
local game = require('game')
local ui

local scale, ox, oy = 1, 0, 0
local INTEGER_SCALE = true   -- true: scale in whole steps (1x, 2x...) for crisp pixels, with bars around; false: any size

local function layout()
  local w, h = love.graphics.getDimensions()
  scale = math.min(w / ui.W, h / ui.H)
  if INTEGER_SCALE and scale >= 1 then scale = math.floor(scale) end
  ox, oy = math.floor((w - ui.W * scale) / 2), math.floor((h - ui.H * scale) / 2)
end

local function loadMeta()
  if love.filesystem.getInfo('save.txt') then
    local M = game.meta
    for line in love.filesystem.lines('save.txt') do
      local k, v = line:match('^(%w+)=(%d+)$')
      if k and M[k] ~= nil then
        if type(M[k]) == 'boolean' then M[k] = v == '1' else M[k] = tonumber(v) end
      end
    end
  end
end

local function saveMeta(M)
  local lines = {}
  for k, v in pairs(M) do
    lines[#lines + 1] = k .. '=' .. (type(v) == 'boolean' and (v and '1' or '0') or tostring(v))
  end
  love.filesystem.write('save.txt', table.concat(lines, '\n') .. '\n')
end

function love.load()
  math.randomseed(os.time())
  math.random(); math.random(); math.random()
  ui = require('ui')
  ui.load()
  loadMeta()
  game.onMeta = saveMeta
  layout()
end

function love.resize() layout() end

local function toVirtual(x, y) return (x - ox) / scale, (y - oy) / scale end

function love.update(dt)
  if love.mouse then ui.setMouse(toVirtual(love.mouse.getPosition())) end
  game.update(dt)
  ui.update(dt)
end

function love.draw()
  love.graphics.clear(0.05, 0.03, 0.02, 1)
  love.graphics.push()
  love.graphics.translate(ox, oy)
  love.graphics.scale(scale, scale)
  ui.draw()
  love.graphics.pop()
end

function love.mousepressed(x, y, button)
  if button ~= 1 then return end
  ui.click(toVirtual(x, y))
end

function love.keypressed(key)
  if key == 'escape' then
    if game.S.screen == 'title' then love.event.quit()
    elseif game.S.screen == 'deck' then
      if game.S.G.service then game.cancelService() else game.closeDeck() end
    else game.toTitle() end
  end
end