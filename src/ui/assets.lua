local g = love.graphics

local assets = {
  img = {},
  fonts = {},
  portraits = {},
  CW = 57,
  CH = 79,
}

local ui
function assets.init(uiRef) ui = uiRef end

local PORTRAITS = {
  '01-dusty-pete', '02-the-undertaker', '03-madame-marrow', '04-sheriff-graves', '05-old-bones-mcgraw',
  '06-deacon-dread', '07-doc-hollow', '08-lazarus-pike', '09-rattlesnake-rosie', '10-judge-rotwell', '11-conductor-cinder',
}

function assets.load()
  g.setDefaultFilter('nearest', 'nearest')
  g.setLineStyle('rough')
  local img = assets.img

  local function im(p) return g.newImage('assets/' .. p) end
  local function smooth(p)
    local i = g.newImage('assets/' .. p, { mipmaps = true })
    i:setFilter('linear', 'linear')
    if i.setMipmapFilter then i:setMipmapFilter('linear', 0) end
    return i
  end
  local function opt(p)
    if love.filesystem.getInfo('assets/' .. p) then return im(p) end
  end

  img.suit = {
    [0] = smooth('icons/spade.png'),
    smooth('icons/heart.png'),
    smooth('icons/diamond.png'),
    smooth('icons/club.png'),
  }
  img.skull, img.coin, img.back = smooth('icons/skull.png'), smooth('icons/coin.png'), smooth('icons/card_back.png')
  img.table = smooth('splash/table.png')
  img.felt = opt('ui/felt.png')
  img.sidebar = opt('ui/sidebar.png')
  img.cards = opt(ui.CARD_SHEET)

  if img.cards then
    local iw, ih = img.cards:getDimensions()
    img.cw, img.ch = iw / 13, ih / 5
    assets.CW, assets.CH = math.floor(img.cw), math.floor(img.ch)
    img.quads = {}
    function img.quad(col, row)
      local k = col * 10 + row
      if not img.quads[k] then
        img.quads[k] = g.newQuad((col - 1) * img.cw, (row - 1) * img.ch, img.cw, img.ch, iw, ih)
      end
      return img.quads[k]
    end
  end

  for i, f in ipairs(PORTRAITS) do
    assets.portraits[i] = smooth('portraits/' .. f .. '.png')
  end
end

function assets.font(kind, size)
  local realSize = size
  if size <= 8 then
    realSize = 9
  elseif size == 16 then
    realSize = (kind == 'serif') and 15 or 13
  end

  local key = kind .. realSize
  if not assets.fonts[key] then
    local file = ({ sans = 'DejaVuSans', bold = 'DejaVuSans-Bold', serif = 'DejaVuSerif-Bold' })[kind]
    local f = g.newFont('assets/fonts/' .. file .. '.ttf', realSize)
    f:setFilter('nearest', 'nearest')
    assets.fonts[key] = f
  end
  return assets.fonts[key]
end

return assets