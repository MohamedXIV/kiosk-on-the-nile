-- Aseprite Lua script: builds editable .aseprite files and exports crisp animated pixel-art spritesheets
-- for Kiosk on the Nile's Top-Down Tea Workbench.
local out_dir = app.params["out_dir"]
local src_dir = app.params["src_dir"]

local function rgba(r, g, b, a)
  return app.pixelColor.rgba(r, g, b, a or 255)
end

-- 1. Animated 6-frame Pixel-Art Gas Burner Flame Ring (48x48)
do
  local spr = Sprite(48, 48, ColorMode.RGB)
  spr.filename = src_dir .. "/tea_flame.aseprite"
  local layer = spr.layers[1]
  layer.name = "Flame"
  for f = 1, 6 do
    local frame = (f == 1) and spr.frames[1] or spr:newEmptyFrame()
    frame.duration = 0.11
    local img = Image(48, 48, ColorMode.RGB)
    local cx, cy = 24, 24
    local blue_outer = rgba(48, 148, 255, 225)
    local cyan_core  = rgba(135, 224, 255, 245)
    local amber_tip  = rgba(255, 192, 64, 240)
    local glow_halo  = rgba(255, 128, 32, 95)

    -- Soft pixel halo around ring
    for y = 10, 38 do
      for x = 10, 38 do
        local dx = (x - cx) / 14.0
        local dy = (y - cy) / 13.0
        local d = math.sqrt(dx*dx + dy*dy)
        if d > 0.62 and d < 1.05 and ((x + y + f) % 2 == 0) then
          img:drawPixel(x, y, glow_halo)
        end
      end
    end

    -- 10 dancing pixel flame petals around the burner ring
    for i = 0, 9 do
      local ang = (i / 10.0) * math.pi * 2.0 + (f * 0.25)
      local wobble = ((i + f) % 2 == 0) and 1 or 0
      local r = 11.5 + wobble * 1.2
      local px = math.floor(cx + math.cos(ang) * r + 0.5)
      local py = math.floor(cy + math.sin(ang) * (r * 0.92) + 0.5)
      for dy = -1, 1 do
        for dx = -1, 1 do
          if math.abs(dx) + math.abs(dy) <= 1 then
            img:drawPixel(px + dx, py + dy, blue_outer)
          end
        end
      end
      img:drawPixel(px, py, cyan_core)
      img:drawPixel(px, py - 2 - wobble, amber_tip)
    end
    spr:newCel(layer, frame, img, Point(0, 0))
  end
  spr:saveAs(src_dir .. "/tea_flame.aseprite")
  app.command.ExportSpriteSheet{
    ui = false,
    type = SpriteSheetType.HORIZONTAL,
    textureFilename = out_dir .. "/tea_flame_sheet.png",
    dataFilename = out_dir .. "/tea_flame_sheet.json",
    splitLayers = false,
  }
  spr:close()
end

-- 2. Animated 6-frame Pixel-Art Cozy Steam Wisps (32x48)
do
  local spr = Sprite(32, 48, ColorMode.RGB)
  spr.filename = src_dir .. "/tea_steam.aseprite"
  local layer = spr.layers[1]
  layer.name = "Steam"
  for f = 1, 6 do
    local frame = (f == 1) and spr.frames[1] or spr:newEmptyFrame()
    frame.duration = 0.14
    local img = Image(32, 48, ColorMode.RGB)
    local c1 = rgba(255, 249, 239, 175)
    local c2 = rgba(255, 249, 239, 110)
    for wisp = 0, 2 do
      local bx = 9 + wisp * 7
      for step = 0, 14 do
        local y = 42 - ((step * 3 + (f - 1) * 4 + wisp * 11) % 38)
        local x = bx + math.floor(math.sin((y + f * 4) * 0.25) * 2.2 + 0.5)
        if y >= 3 and y <= 44 and x >= 2 and x <= 29 then
          local col = (y < 14) and c2 or c1
          img:drawPixel(x, y, col)
          img:drawPixel(x + 1, y, col)
          if step % 3 == 0 then
            img:drawPixel(x, y - 1, c2)
          end
        end
      end
    end
    spr:newCel(layer, frame, img, Point(0, 0))
  end
  spr:saveAs(src_dir .. "/tea_steam.aseprite")
  app.command.ExportSpriteSheet{
    ui = false,
    type = SpriteSheetType.HORIZONTAL,
    textureFilename = out_dir .. "/tea_steam_sheet.png",
    dataFilename = out_dir .. "/tea_steam_sheet.json",
    splitLayers = false,
  }
  spr:close()
end

-- 3. Animated 4-frame Pixel-Art Brass Kettle Sheet (from tea_kettle_base.png, 96x96)
do
  local spr = app.open(src_dir .. "/tea_kettle_base.png")
  local base_img = spr.cels[1].image:clone()
  local layer = spr.layers[1]
  layer.name = "Kettle"
  spr.frames[1].duration = 0.20

  -- Frame 2: gentle simmer 1px lift
  local f2 = spr:newEmptyFrame()
  f2.duration = 0.16
  local img2 = base_img:clone()
  spr:newCel(layer, f2, img2, Point(0, -1))

  -- Frame 3: boiling rattle (+1px x, -2px y) + pixel steam puff at spout
  local f3 = spr:newEmptyFrame()
  f3.duration = 0.14
  local img3 = base_img:clone()
  local steam_c = rgba(255, 249, 239, 210)
  for _, pt in ipairs({{9,34},{10,33},{11,34},{8,30},{9,29},{12,26},{13,25}}) do
    img3:drawPixel(pt[1], pt[2], steam_c)
  end
  spr:newCel(layer, f3, img3, Point(1, -2))

  -- Frame 4: boiling shimmer (-1px x, -1px y) + sparkle
  local f4 = spr:newEmptyFrame()
  f4.duration = 0.16
  local img4 = base_img:clone()
  local glint = rgba(255, 242, 180, 240)
  img4:drawPixel(42, 42, glint)
  img4:drawPixel(41, 42, glint)
  img4:drawPixel(43, 42, glint)
  img4:drawPixel(42, 41, glint)
  img4:drawPixel(42, 43, glint)
  spr:newCel(layer, f4, img4, Point(-1, -1))

  spr:saveAs(src_dir .. "/tea_kettle.aseprite")
  app.command.ExportSpriteSheet{
    ui = false,
    type = SpriteSheetType.HORIZONTAL,
    textureFilename = out_dir .. "/tea_kettle_sheet.png",
    dataFilename = out_dir .. "/tea_kettle_sheet.json",
    splitLayers = false,
  }
  spr:close()
end

-- 4. Animated 5-frame Pixel-Art Ribbed Glass Tea Cup Sheet (from tea_cup_base.png, 64x64)
do
  local spr = app.open(src_dir .. "/tea_cup_base.png")
  local base_img = spr.cels[1].image:clone()
  local layer = spr.layers[1]
  layer.name = "Cup"
  spr.frames[1].duration = 0.25

  -- Helper to tint interior glass pixels with rich Egyptian amber tea up to y_top
  local function make_filled(y_top, add_mint)
    local img = base_img:clone()
    local tea_r, tea_g, tea_b = 178, 72, 18
    local foam_col = rgba(242, 169, 59, 235)
    for y = y_top, 44 do
      -- Tapered glass interior width matching the 64x64 kobbaya sprite
      local t = (y - 16.0) / 28.0
      local half_w = math.floor(14.0 - t * 3.5)
      for x = 32 - half_w, 32 + half_w do
        local px = img:getPixel(x, y)
        local a = app.pixelColor.rgbaA(px)
        local r = app.pixelColor.rgbaR(px)
        local g = app.pixelColor.rgbaG(px)
        local b = app.pixelColor.rgbaB(px)
        -- Preserve dark ink outlines (low luminance), tint translucent glass pixels!
        local lum = 0.299 * r + 0.587 * g + 0.114 * b
        if a > 120 and lum > 68 then
          if y == y_top or y == y_top + 1 then
            local nr = math.floor(r * 0.35 + 242 * 0.65)
            local ng = math.floor(g * 0.35 + 169 * 0.65)
            local nb = math.floor(b * 0.35 + 59 * 0.65)
            img:drawPixel(x, y, rgba(nr, ng, nb, a))
          else
            -- Keep glass vertical highlights gleaming through the amber tea
            local blend = (lum > 210) and 0.45 or 0.72
            local nr = math.floor(r * (1.0 - blend) + tea_r * blend)
            local ng = math.floor(g * (1.0 - blend) + tea_g * blend)
            local nb = math.floor(b * (1.0 - blend) + tea_b * blend)
            img:drawPixel(x, y, rgba(nr, ng, nb, a))
          end
        end
      end
    end
    if add_mint then
      -- Cute pixel mint leaf floating on top!
      local leaf_dk = rgba(32, 92, 48, 255)
      local leaf_md = rgba(82, 168, 96, 255)
      local leaf_hi = rgba(142, 214, 132, 255)
      local pts = {
        {29, y_top, leaf_dk}, {30, y_top-1, leaf_dk}, {31, y_top-1, leaf_hi}, {32, y_top-1, leaf_md},
        {33, y_top, leaf_md}, {34, y_top, leaf_dk}, {30, y_top, leaf_md}, {31, y_top, leaf_hi},
        {32, y_top, leaf_md}, {30, y_top+1, leaf_dk}, {31, y_top+1, leaf_md}, {32, y_top+1, leaf_dk}
      }
      for _, p in ipairs(pts) do
        img:drawPixel(p[1], p[2], p[3])
      end
    end
    return img
  end

  local fill_specs = {
    {36, false}, -- Frame 2: 30%
    {30, false}, -- Frame 3: 60%
    {23, false}, -- Frame 4: 85%
    {23, true},  -- Frame 5: 85% + Mint leaf!
  }
  for _, spec in ipairs(fill_specs) do
    local fr = spr:newEmptyFrame()
    fr.duration = 0.25
    spr:newCel(layer, fr, make_filled(spec[1], spec[2]), Point(0, 0))
  end

  spr:saveAs(src_dir .. "/tea_cup.aseprite")
  app.command.ExportSpriteSheet{
    ui = false,
    type = SpriteSheetType.HORIZONTAL,
    textureFilename = out_dir .. "/tea_cup_sheet.png",
    dataFilename = out_dir .. "/tea_cup_sheet.json",
    splitLayers = false,
  }
  spr:close()
end

-- 5. Animated 4-frame Pixel-Art Electric Kettle Sheet (from electric_kettle_base.png, 96x96)
--    Frame 1: Idle | Frame 2: Heating (glowing amber/red LED + bubbles) | Frame 3: Boiling (shake + spout steam) | Frame 4: Ready (Mint LED)
do
  local p = src_dir .. "/electric_kettle_base.png"
  local spr = app.open(p)
  if spr then
    local base_img = spr.cels[1].image:clone()
    local layer = spr.layers[1]
    layer.name = "ElectricKettle"
    spr.frames[1].duration = 0.22

    local led_hot   = rgba(255, 86, 42, 255)
    local led_glow  = rgba(255, 168, 56, 220)
    local led_ready = rgba(91, 214, 138, 255)
    local bubble_c  = rgba(240, 252, 255, 240)
    local steam_c   = rgba(255, 249, 239, 220)

    local function draw_led(img, core_c, halo_c)
      -- Power switch sits at approx (73, 62) on the 96x96 electric kettle sprite
      for dy = -1, 1 do
        for dx = -1, 1 do
          img:drawPixel(73 + dx, 62 + dy, halo_c)
        end
      end
      img:drawPixel(73, 62, core_c)
      img:drawPixel(74, 62, core_c)
    end

    -- Frame 2: Heating (glowing orange/red LED + rising bubbles in water window at x=60..62, y=54..68)
    local f2 = spr:newEmptyFrame()
    f2.duration = 0.16
    local img2 = base_img:clone()
    draw_led(img2, led_hot, led_glow)
    img2:drawPixel(61, 66, bubble_c)
    img2:drawPixel(60, 62, bubble_c)
    img2:drawPixel(62, 58, bubble_c)
    spr:newCel(layer, f2, img2, Point(0, 0))

    -- Frame 3: Rolling boil (1px rattle + bubbles + pixel steam at spout)
    local f3 = spr:newEmptyFrame()
    f3.duration = 0.14
    local img3 = base_img:clone()
    draw_led(img3, led_hot, led_glow)
    img3:drawPixel(60, 64, bubble_c)
    img3:drawPixel(62, 60, bubble_c)
    img3:drawPixel(61, 56, bubble_c)
    for _, pt in ipairs({{18,36},{17,33},{19,31},{16,28}}) do
      img3:drawPixel(pt[1], pt[2], steam_c)
    end
    spr:newCel(layer, f3, img3, Point(1, -1))

    -- Frame 4: Boiled & Ready! (crisp Mint green LED + sparkle)
    local f4 = spr:newEmptyFrame()
    f4.duration = 0.22
    local img4 = base_img:clone()
    draw_led(img4, led_ready, rgba(160, 245, 190, 210))
    img4:drawPixel(36, 36, rgba(255, 250, 210, 255))
    img4:drawPixel(35, 36, rgba(255, 250, 210, 200))
    img4:drawPixel(37, 36, rgba(255, 250, 210, 200))
    img4:drawPixel(36, 35, rgba(255, 250, 210, 200))
    img4:drawPixel(36, 37, rgba(255, 250, 210, 200))
    spr:newCel(layer, f4, img4, Point(0, 0))

    spr:saveAs(src_dir .. "/electric_kettle.aseprite")
    app.command.ExportSpriteSheet{
      ui = false,
      type = SpriteSheetType.HORIZONTAL,
      textureFilename = out_dir .. "/electric_kettle_sheet.png",
      dataFilename = out_dir .. "/electric_kettle_sheet.json",
      splitLayers = false,
    }
    spr:close()
  end
end
