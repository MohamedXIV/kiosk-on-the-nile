-- Aseprite CLI batch script: authors editable .aseprite files & crisp pixel-art
-- animated spritesheets for Gas Burner cookware (Frying Pan + Egyptian Ful Pot).
local out_dir = app.params["out_dir"]
local src_dir = app.params["src_dir"]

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

-- 1. Cast-Iron Frying Pan (96x96, 4 frames: Idle, Oiled, Sizzle A, Sizzle B)
do
  local spr = app.open(src_dir .. "/frying_pan_base.png")
  spr:setPalette(spr.palettes[1])
  for f = 2, 4 do
    spr:newFrame()
  end
  local layer = spr.layers[1]
  local oil_glint = Color{r=238, g=196, b=106, a=210}
  local sizzle_hi = Color{r=255, g=240, b=182, a=235}
  local sizzle_sp = Color{r=255, g=192, b=96, a=210}

  -- Frame 2: subtle golden oil shimmer inside pan center (~43, 44)
  local img2 = layer:cel(2).image
  for _, p in ipairs({{36,36},{42,34},{48,40},{38,48},{46,50}}) do
    put_px(img2, p[1], p[2], oil_glint)
    put_px(img2, p[1] + 1, p[2], oil_glint)
  end

  -- Frame 3: active sizzle rings A
  local img3 = layer:cel(3).image
  draw_ring(img3, 37, 40, 3, oil_glint)
  draw_ring(img3, 49, 46, 2, sizzle_hi)
  put_px(img3, 43, 35, sizzle_sp)
  put_px(img3, 44, 52, sizzle_hi)

  -- Frame 4: active sizzle rings B (alternating bubbles)
  local img4 = layer:cel(4).image
  draw_ring(img4, 46, 38, 3, sizzle_hi)
  draw_ring(img4, 38, 49, 2, oil_glint)
  put_px(img4, 50, 48, sizzle_sp)
  put_px(img4, 35, 39, sizzle_hi)

  spr:saveAs(src_dir .. "/frying_pan.aseprite")
  app.command.ExportSpriteSheet{
    ui=false,
    type=SpriteSheetType.HORIZONTAL,
    textureFilename=out_dir .. "/frying_pan_sheet.png",
    dataFilename=out_dir .. "/frying_pan_sheet.json",
    dataFormat=SpriteSheetDataFormat.JSON_ARRAY,
  }
  spr:close()
end

-- 2. Egyptian Copper & Brass Ful Pot (96x96, 4 frames: Idle, Simmer A, Simmer B, Hot Shimmer)
do
  local spr = app.open(src_dir .. "/ful_pot_base.png")
  for f = 2, 4 do
    spr:newFrame()
  end
  local layer = spr.layers[1]
  local bub_ring = Color{r=234, g=186, b=114, a=225}
  local bub_hi = Color{r=255, g=238, b=196, a=245}
  local copper_glint = Color{r=255, g=228, b=168, a=230}

  -- Frame 2: gentle simmer bubbles A inside pot mouth (~48, 48)
  local img2 = layer:cel(2).image
  draw_ring(img2, 43, 44, 2, bub_ring)
  put_px(img2, 42, 43, bub_hi)
  put_px(img2, 53, 51, bub_ring)

  -- Frame 3: rolling simmer bubbles B
  local img3 = layer:cel(3).image
  draw_ring(img3, 52, 45, 2, bub_ring)
  put_px(img3, 51, 44, bub_hi)
  draw_ring(img3, 45, 53, 2, bub_ring)
  put_px(img3, 44, 52, bub_hi)

  -- Frame 4: hot ready shimmer + brass rim sparkle
  local img4 = layer:cel(4).image
  draw_ring(img4, 48, 47, 3, bub_ring)
  put_px(img4, 47, 45, bub_hi)
  for _, p in ipairs({{31,32},{32,31},{32,32},{33,32},{32,33}}) do
    put_px(img4, p[1], p[2], copper_glint)
  end

  spr:saveAs(src_dir .. "/ful_pot.aseprite")
  app.command.ExportSpriteSheet{
    ui=false,
    type=SpriteSheetType.HORIZONTAL,
    textureFilename=out_dir .. "/ful_pot_sheet.png",
    dataFilename=out_dir .. "/ful_pot_sheet.json",
    dataFormat=SpriteSheetDataFormat.JSON_ARRAY,
  }
  spr:close()
end
