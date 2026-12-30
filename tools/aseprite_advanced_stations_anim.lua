-- Aseprite CLI batch script: authors editable .aseprite files & crisp pixel-art
-- animated spritesheets for the 3 advanced Kiosk stations:
--   1. Electric Deep Fryer Basket (fryer_basket_sheet.png, 96x96 x 4)
--   2. Brick & Cast-Iron Oven Baking Tray (oven_tray_sheet.png, 96x96 x 4)
--   3. Shawarma Rotisserie Spit Cone (shawarma_spit_sheet.png, 96x96 x 4)
local fryer_out = app.params["fryer_out"]
local oven_out = app.params["oven_out"]
local shawarma_out = app.params["shawarma_out"]

local function put_px(img, x, y, c)
  if x >= 0 and y >= 0 and x < img.width and y < img.height then
    img:drawPixel(x, y, c)
  end
end

local function draw_ring(img, cx, cy, r, c)
  for a = 0, 15 do
    local ang = (a / 16.0) * math.pi * 2.0
    put_px(img, math.floor(cx + math.cos(ang) * r + 0.5), math.floor(cy + math.sin(ang) * r + 0.5), c)
  end
end

local function draw_sparkle(img, cx, cy, c)
  put_px(img, cx, cy, c)
  put_px(img, cx - 1, cy, c)
  put_px(img, cx + 1, cy, c)
  put_px(img, cx, cy - 1, c)
  put_px(img, cx, cy + 1, c)
end

-- 1. Electric Deep Fryer Basket (96x96, 4 frames: Idle, Bubble A, Bubble B, Crispy Shimmer)
do
  local src_dir = fryer_out .. "/src"
  local spr = app.open(src_dir .. "/fryer_basket_base.png")
  for f = 2, 4 do
    spr:newFrame()
  end
  local layer = spr.layers[1]
  local oil_bub = Color{r=255, g=236, b=168, a=235}
  local oil_foam = Color{r=255, g=250, b=224, a=245}
  local crisp_glint = Color{r=255, g=222, b=118, a=235}

  -- Frame 2: active oil bubbles A across basket interior (x: 34..78, y: 30..64)
  local img2 = layer:cel(2).image
  draw_ring(img2, 42, 40, 2, oil_bub)
  put_px(img2, 41, 39, oil_foam)
  draw_ring(img2, 66, 54, 3, oil_bub)
  put_px(img2, 65, 52, oil_foam)
  put_px(img2, 54, 35, oil_foam)
  put_px(img2, 74, 42, oil_bub)

  -- Frame 3: active oil bubbles B (alternating)
  local img3 = layer:cel(3).image
  draw_ring(img3, 56, 44, 3, oil_foam)
  draw_ring(img3, 44, 56, 2, oil_bub)
  put_px(img3, 43, 55, oil_foam)
  draw_ring(img3, 72, 38, 2, oil_bub)
  put_px(img3, 50, 34, oil_bub)

  -- Frame 4: golden crispy ready shimmer
  local img4 = layer:cel(4).image
  draw_sparkle(img4, 48, 38, oil_foam)
  draw_sparkle(img4, 68, 50, crisp_glint)
  put_px(img4, 58, 58, oil_foam)

  spr:saveAs(src_dir .. "/fryer_basket.aseprite")
  app.command.ExportSpriteSheet{
    ui=false,
    type=SpriteSheetType.HORIZONTAL,
    textureFilename=fryer_out .. "/fryer_basket_sheet.png",
    dataFilename=fryer_out .. "/fryer_basket_sheet.json",
    dataFormat=SpriteSheetDataFormat.JSON_ARRAY,
  }
  spr:close()
end

-- 2. Oven Baking Tray with 6 Baladi Loaves (96x96, 4 frames: Prep, Bake A, Bake B, Golden Ready)
do
  local src_dir = oven_out .. "/src"
  local spr = app.open(src_dir .. "/oven_tray_base.png")
  for f = 2, 4 do
    spr:newFrame()
  end
  local layer = spr.layers[1]
  local heat_warm = Color{r=255, g=206, b=132, a=215}
  local crust_hi = Color{r=255, g=242, b=196, a=240}

  -- Frame 2: gentle baking heat shimmer A
  local img2 = layer:cel(2).image
  for _, p in ipairs({{26,34},{48,34},{70,34},{26,58},{48,58},{70,58}}) do
    put_px(img2, p[1], p[2], heat_warm)
    put_px(img2, p[1] + 1, p[2], heat_warm)
  end

  -- Frame 3: golden rising crust sheen B
  local img3 = layer:cel(3).image
  for _, p in ipairs({{28,36},{50,36},{72,36},{28,60},{50,60},{72,60}}) do
    put_px(img3, p[1], p[2], crust_hi)
    put_px(img3, p[1], p[2] + 1, heat_warm)
  end

  -- Frame 4: hot bakery ready sparkles
  local img4 = layer:cel(4).image
  draw_sparkle(img4, 28, 35, crust_hi)
  draw_sparkle(img4, 52, 57, crust_hi)
  draw_sparkle(img4, 71, 37, heat_warm)

  spr:saveAs(src_dir .. "/oven_tray.aseprite")
  app.command.ExportSpriteSheet{
    ui=false,
    type=SpriteSheetType.HORIZONTAL,
    textureFilename=oven_out .. "/oven_tray_sheet.png",
    dataFilename=oven_out .. "/oven_tray_sheet.json",
    dataFormat=SpriteSheetDataFormat.JSON_ARRAY,
  }
  spr:close()
end

-- 3. Shawarma Rotisserie Spit Cone (96x96, 4 frames: Idle, Roast A, Roast B, Sizzle Ready)
do
  local src_dir = shawarma_out .. "/src"
  local spr = app.open(src_dir .. "/shawarma_spit_base.png")
  for f = 2, 4 do
    spr:newFrame()
  end
  local layer = spr.layers[1]
  local drip_gold = Color{r=255, g=214, b=118, a=230}
  local roast_glow = Color{r=255, g=154, b=76, a=220}
  local sizzle_hi = Color{r=255, g=244, b=206, a=245}

  -- Frame 2: rotating roast glint A (warm burner glow on top-back edge + oil sheen)
  local img2 = layer:cel(2).image
  for _, p in ipairs({{36,24},{44,22},{52,22},{60,24},{34,42},{62,50}}) do
    put_px(img2, p[1], p[2], roast_glow)
    put_px(img2, p[1] + 1, p[2], drip_gold)
  end
  draw_ring(img2, 34, 56, 2, drip_gold)

  -- Frame 3: rotating roast glint B (alternating sheen & sizzle)
  local img3 = layer:cel(3).image
  for _, p in ipairs({{32,26},{40,22},{48,21},{56,22},{64,26},{58,62}}) do
    put_px(img3, p[1], p[2], drip_gold)
    put_px(img3, p[1], p[2] + 1, roast_glow)
  end
  draw_ring(img3, 62, 38, 2, sizzle_hi)

  -- Frame 4: golden crispy ready to slice sparkle
  local img4 = layer:cel(4).image
  draw_sparkle(img4, 34, 36, sizzle_hi)
  draw_sparkle(img4, 62, 54, drip_gold)
  put_px(img4, 48, 24, sizzle_hi)

  spr:saveAs(src_dir .. "/shawarma_spit.aseprite")
  app.command.ExportSpriteSheet{
    ui=false,
    type=SpriteSheetType.HORIZONTAL,
    textureFilename=shawarma_out .. "/shawarma_spit_sheet.png",
    dataFilename=shawarma_out .. "/shawarma_spit_sheet.json",
    dataFormat=SpriteSheetDataFormat.JSON_ARRAY,
  }
  spr:close()
end
