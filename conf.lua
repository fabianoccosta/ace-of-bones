function love.conf(t)
  t.identity = 'ace-of-bones'
  t.version = '11.4'
  t.window.title = 'Ace of Bones'
  t.window.icon = 'assets/icon.png'
  t.window.width = 1280
  t.window.height = 720
  t.window.resizable = true
  t.window.minwidth = 640
  t.window.minheight = 360
  t.modules.physics = false
  t.modules.joystick = false
  t.modules.video = false
end
