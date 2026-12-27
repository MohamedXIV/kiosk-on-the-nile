-- Reproducible Aseprite True Pixel Art UI Kit generator for Kiosk on the Nile.
-- Generates .aseprite source files, crisp .png atlases (intended for TEXTURE_FILTER_NEAREST),
-- and pixel_atlas_manifest.json with exact regions for all 72 items/dishes + HUD + 9-slice frames
-- + 8 cooking stations + Nile loading animation.
--
-- Run from repo root:
--   "F:\Program Files\Aseprite\Aseprite.exe" -b --script assets/ui/pixel/source/build_ui_pixel_art.lua

local SRC_DIR = "assets/ui/pixel/source/"
local OUT_DIR = "assets/ui/pixel/"

local function mkdir_p(path)
  if app and app.fs and app.fs.makeAllDirectories then
    app.fs.makeAllDirectories(path)
  end
end

mkdir_p(SRC_DIR)
mkdir_p(OUT_DIR)

-- Warm Cairo 2000s Palette
local function hex(h, a)
  h = h:gsub("#", "")
  return Color{
    r = tonumber(h:sub(1, 2), 16),
    g = tonumber(h:sub(3, 4), 16),
    b = tonumber(h:sub(5, 6), 16),
    a = a or 255,
  }
end

local P = {
  clear     = Color{ r = 0, g = 0, b = 0, a = 0 },
  outline   = hex("#3d291c"),
  ink       = hex("#543c2b"),
  ink_soft  = hex("#79634e"),
  shadow    = hex("#2a1c12", 110),
  cream     = hex("#f5e8ce"),
  cream_hi  = hex("#fff6e3"),
  sand      = hex("#e4c99f"),
  sand_lo   = hex("#caa877"),
  caramel   = hex("#b48a5d"),
  wood      = hex("#8f6239"),
  wood_dk   = hex("#634124"),
  wood_hi   = hex("#b98755"),
  olive     = hex("#6c8a43"),
  olive_hi  = hex("#8fae5e"),
  olive_dk  = hex("#455c27"),
  nile      = hex("#37818a"),
  nile_hi   = hex("#5baab2"),
  nile_dk   = hex("#20525a"),
  terra     = hex("#c45d36"),
  terra_hi  = hex("#e08256"),
  terra_dk  = hex("#87371d"),
  brass     = hex("#e5b94e"),
  brass_hi  = hex("#ffe28a"),
  brass_dk  = hex("#a87b22"),
  steel     = hex("#9ea8a9"),
  steel_hi  = hex("#ced8d9"),
  steel_dk  = hex("#646f72"),
  iron      = hex("#48494c"),
  iron_hi   = hex("#6b6d72"),
  iron_dk   = hex("#2b2c2f"),
  white     = hex("#f8f4ea"),
  sky_lt    = hex("#d7edf0"),
  liver     = hex("#8c302b"),
  liver_hi  = hex("#b84b40"),
  liver_dk  = hex("#591c1a"),
  sausage   = hex("#b55033"),
  sausage_hi= hex("#d9734f"),
  chicken   = hex("#e6b67d"),
  chicken_hi= hex("#f7d7a6"),
  chicken_dk= hex("#b07f47"),
  tea       = hex("#b5581d"),
  tea_hi    = hex("#de8535"),
  tea_dk    = hex("#692a0c"),
  coffee    = hex("#5e3c28"),
  coffee_hi = hex("#8a5d42"),
  bread     = hex("#d9ad71"),
  bread_hi  = hex("#f0cfa0"),
  bread_dk  = hex("#a87b44"),
  potato    = hex("#d4a44e"),
  potato_hi = hex("#f0cd7d"),
  potato_dk = hex("#9c7129"),
  pepper    = hex("#559142"),
  pepper_hi = hex("#7ebf60"),
  pepper_dk = hex("#325e26"),
  onion     = hex("#d69eb0"),
  onion_hi  = hex("#f0cad6"),
  onion_dk  = hex("#965b70"),
  oil       = hex("#e8c547"),
  oil_hi    = hex("#fff09c"),
  oil_dk    = hex("#b5901d"),
  milk      = hex("#f5f2ea"),
  milk_dk   = hex("#c9c5b9"),
  soda      = hex("#c93c34"),
  soda_hi   = hex("#ec695e"),
  water     = hex("#62b8d6"),
  water_hi  = hex("#b0e7fa"),
  chili     = hex("#c93028"),
  chili_hi  = hex("#f05d4f"),
  cheese    = hex("#f2cf5c"),
  cheese_hi = hex("#ffe999"),
  ful       = hex("#6e4c2e"),
  ful_hi    = hex("#996e43"),
  ful_dk    = hex("#422a17"),
  flame_1   = hex("#e85d22"),
  flame_2   = hex("#f5a623"),
  flame_3   = hex("#fff2a6"),
  blue_flm  = hex("#4aa8e8"),
  blue_hi   = hex("#a8e2ff"),
  copper    = hex("#c47539"),
  copper_hi = hex("#e69e63"),
  copper_dk = hex("#7f431a"),
  mint      = hex("#6ec28e"),
  red_soft  = hex("#d45d4a"),
  grey      = hex("#c9c0b1"),
  grey_dk   = hex("#918778"),
}

-- Safe drawing helpers operating on an Image inside cell (ox, oy)
local function raw_put(img, x, y, col)
  local ix, iy = math.floor(x), math.floor(y)
  if ix >= 0 and iy >= 0 and ix < img.width and iy < img.height then
    img:drawPixel(ix, iy, col)
  end
end

local function put(img, x, y, col)
  raw_put(img, x, y, col)
end

local function rect(img, ox, oy, x, y, w, h, col)
  for dy = 0, h - 1 do
    for dx = 0, w - 1 do
      raw_put(img, ox + x + dx, oy + y + dy, col)
    end
  end
end

local function rrect(img, ox, oy, x, y, w, h, r, fill, border)
  for dy = 0, h - 1 do
    for dx = 0, w - 1 do
      local cx = (dx < r and (r - dx)) or (dx >= w - r and (dx - (w - r - 1))) or 0
      local cy = (dy < r and (r - dy)) or (dy >= h - r and (dy - (h - r - 1))) or 0
      if cx == 0 or cy == 0 or (cx * cx + cy * cy <= r * r + r * 0.4) then
        local on_edge = (dx == 0 or dy == 0 or dx == w - 1 or dy == h - 1)
        if not on_edge and border then
          local inside = (cx == 0 or cy == 0 or ((cx) * (cx) + (cy) * (cy) <= (r - 1) * (r - 1) + (r - 1) * 0.5))
          if (dx == 1 and dy < r) or (dy == 1 and dx < r) or (dx == w - 2 and dy < r) or (dy == 1 and dx >= w - r)
            or (dx == 1 and dy >= h - r) or (dy == h - 2 and dx < r) or (dx == w - 2 and dy >= h - r) or (dy == h - 2 and dx >= w - r) then
            if cx > 0 and cy > 0 and (cx * cx + cy * cy > (r - 1) * (r - 1) + 0.6) then
              on_edge = true
            end
          end
        end
        if on_edge and border then
          raw_put(img, ox + x + dx, oy + y + dy, border)
        else
          raw_put(img, ox + x + dx, oy + y + dy, fill)
        end
      end
    end
  end
end

local function ellipse(img, ox, oy, cx, cy, rx, ry, fill, border)
  local x0, x1 = math.floor(cx - rx - 1), math.ceil(cx + rx + 1)
  local y0, y1 = math.floor(cy - ry - 1), math.ceil(cy + ry + 1)
  for y = y0, y1 do
    for x = x0, x1 do
      local nx = (x - cx) / rx
      local ny = (y - cy) / ry
      local d = nx * nx + ny * ny
      if d <= 1.0 then
        local is_border = false
        if border then
          for _, nb in ipairs({ {1,0}, {-1,0}, {0,1}, {0,-1} }) do
            local nnx = (x + nb[1] - cx) / rx
            local nny = (y + nb[2] - cy) / ry
            if nnx * nnx + nny * nny > 1.0 then is_border = true; break end
          end
        end
        raw_put(img, ox + x, oy + y, is_border and border or fill)
      end
    end
  end
end

local function line(img, ox, oy, x0, y0, x1, y1, col)
  local dx = math.abs(x1 - x0)
  local dy = -math.abs(y1 - y0)
  local sx = x0 < x1 and 1 or -1
  local sy = y0 < y1 and 1 or -1
  local err = dx + dy
  local cx, cy = math.floor(x0), math.floor(y0)
  local tx, ty = math.floor(x1), math.floor(y1)
  while true do
    raw_put(img, ox + cx, oy + cy, col)
    if cx == tx and cy == ty then break end
    local e2 = 2 * err
    if e2 >= dy then err = err + dy; cx = cx + sx end
    if e2 <= dx then err = err + dx; cy = cy + sy end
  end
end

local function auto_outline(img, ox, oy, w, h, col)
  local to_mark = {}
  for y = 0, h - 1 do
    for x = 0, w - 1 do
      local c = img:getPixel(ox + x, oy + y)
      if app.pixelColor.rgbaA(c) == 0 then
        local touch = false
        for _, nb in ipairs({ {1,0}, {-1,0}, {0,1}, {0,-1} }) do
          local nx, ny = x + nb[1], y + nb[2]
          if nx >= 0 and ny >= 0 and nx < w and ny < h then
            local nc = img:getPixel(ox + nx, oy + ny)
            if app.pixelColor.rgbaA(nc) > 0 then touch = true; break end
          end
        end
        if touch then to_mark[#to_mark + 1] = { ox + x, oy + y } end
      end
    end
  end
  for _, pt in ipairs(to_mark) do
    img:drawPixel(pt[1], pt[2], col)
  end
end

local function save_atlas(spr, name)
  spr:saveAs(SRC_DIR .. name .. ".aseprite")
  spr:saveCopyAs(OUT_DIR .. name .. ".png")
  print("ASEPRITE_UI_EXPORTED " .. name .. " (" .. spr.width .. "x" .. spr.height .. ")")
  spr:close()
end

-- Simple JSON encoder for manifest
local function json_escape(s)
  return (s:gsub("\\", "\\\\"):gsub('"', '\\"'))
end

-- ---------------------------------------------------------------------------
-- 1. 9-SLICE PIXEL FRAMES (frames_9slice_pixel.png: 5 cols x 6 rows of 48x48)
-- ---------------------------------------------------------------------------
local FRAME_CELL = 48
local FRAME_COLS = 5
local FRAME_ROWS = 6

local function draw_frame_cell(img, index, draw_fn)
  local ox = (index % FRAME_COLS) * FRAME_CELL
  local oy = math.floor(index / FRAME_COLS) * FRAME_CELL
  draw_fn(img, ox, oy)
end

local function pixel_panel(img, ox, oy, fill, border, hi, lo, shadow_col, corner_pin, dashed)
  -- Soft pixel drop shadow along bottom
  if shadow_col then
    rrect(img, ox, oy, 2, 4, 44, 42, 4, shadow_col, nil)
  end
  -- Main body
  rrect(img, ox, oy, 1, 1, 46, 44, 4, fill, border)
  -- Crisp top-left bevel highlight
  if hi then
    for x = 6, 41 do put(img, ox + x, oy + 2, hi) end
    for y = 6, 38 do put(img, ox + 2, oy + y, hi) end
  end
  -- Bottom inner shade
  if lo then
    for x = 5, 42 do put(img, ox + x, oy + 43, lo) end
    for x = 5, 42 do put(img, ox + x, oy + 42, lo) end
  end
  -- Decorative corner brass pins for sheets/cards
  if corner_pin then
    local pts = { {5,5}, {41,5}, {5,39}, {41,39} }
    for _, pt in ipairs(pts) do
      rect(img, ox, oy, pt[1], pt[2], 2, 2, corner_pin)
      put(img, ox + pt[1], oy + pt[2], P.brass_hi)
    end
  end
  -- Dashed inner guide for drop targets
  if dashed then
    for x = 5, 42 do
      if (math.floor(x / 3) % 2) == 0 then
        put(img, ox + x, oy + 4, dashed)
        put(img, ox + x, oy + 41, dashed)
      end
    end
    for y = 5, 41 do
      if (math.floor(y / 3) % 2) == 0 then
        put(img, ox + 4, oy + y, dashed)
        put(img, ox + 43, oy + y, dashed)
      end
    end
  end
end

local function build_frames()
  local spr = Sprite(FRAME_COLS * FRAME_CELL, FRAME_ROWS * FRAME_CELL, ColorMode.RGB)
  local img = spr.cels[1].image
  -- 0: Sheet (warm parchment + brass corner pins)
  draw_frame_cell(img, 0, function(i, ox, oy)
    pixel_panel(i, ox, oy, P.cream, P.outline, P.cream_hi, P.sand, P.shadow, P.brass)
    -- Subtle inner gold trim line
    for x = 9, 38 do put(i, ox + x, oy + 4, P.sand_lo); put(i, ox + x, oy + 40, P.sand_lo) end
  end)
  -- 1: Card
  draw_frame_cell(img, 1, function(i, ox, oy)
    pixel_panel(i, ox, oy, hex("#f9efd9"), P.caramel, P.cream_hi, P.sand, hex("#543c2b", 60), nil)
  end)
  -- 2: Inset
  draw_frame_cell(img, 2, function(i, ox, oy)
    rrect(i, ox, oy, 1, 1, 46, 46, 4, hex("#e8d4b0"), P.sand_lo)
    for x = 5, 42 do put(i, ox + x, oy + 2, P.caramel) end
    for y = 5, 42 do put(i, ox + 2, oy + y, P.caramel) end
    for x = 5, 42 do put(i, ox + x, oy + 45, P.cream_hi) end
  end)
  -- 3: HudPill
  draw_frame_cell(img, 3, function(i, ox, oy)
    pixel_panel(i, ox, oy, hex("#f5e8ce", 242), P.ink, P.cream_hi, P.sand, hex("#2a1c12", 90), nil)
  end)
  -- 4..7: Sand Button (normal, hover, pressed, disabled)
  draw_frame_cell(img, 4, function(i, ox, oy) pixel_panel(i, ox, oy, hex("#edd6ae"), P.outline, P.cream_hi, P.sand_lo, P.shadow) end)
  draw_frame_cell(img, 5, function(i, ox, oy) pixel_panel(i, ox, oy, hex("#f7e5c3"), P.outline, P.white, P.caramel, P.shadow) end)
  draw_frame_cell(img, 6, function(i, ox, oy) rrect(i, ox, oy, 1, 3, 46, 43, 4, hex("#d4b483"), P.outline); for x = 5, 42 do put(i, ox + x, oy + 4, P.sand_lo) end end)
  draw_frame_cell(img, 7, function(i, ox, oy) pixel_panel(i, ox, oy, hex("#dad0c0"), hex("#9e9383"), hex("#ece5d8"), hex("#c0b5a4"), nil) end)
  -- 8..11: Primary Olive Button
  draw_frame_cell(img, 8,  function(i, ox, oy) pixel_panel(i, ox, oy, P.olive, P.outline, P.olive_hi, P.olive_dk, P.shadow) end)
  draw_frame_cell(img, 9,  function(i, ox, oy) pixel_panel(i, ox, oy, hex("#7c9c50"), P.outline, hex("#a8c775"), P.olive_dk, P.shadow) end)
  draw_frame_cell(img, 10, function(i, ox, oy) rrect(i, ox, oy, 1, 3, 46, 43, 4, P.olive_dk, P.outline) end)
  draw_frame_cell(img, 11, function(i, ox, oy) pixel_panel(i, ox, oy, hex("#b8bda8"), hex("#878c7a"), hex("#d2d6c6"), hex("#a0a691"), nil) end)
  -- 12..15: Nile Teal Button
  draw_frame_cell(img, 12, function(i, ox, oy) pixel_panel(i, ox, oy, P.nile, P.outline, P.nile_hi, P.nile_dk, P.shadow) end)
  draw_frame_cell(img, 13, function(i, ox, oy) pixel_panel(i, ox, oy, hex("#43959e"), P.outline, hex("#76c5cc"), P.nile_dk, P.shadow) end)
  draw_frame_cell(img, 14, function(i, ox, oy) rrect(i, ox, oy, 1, 3, 46, 43, 4, P.nile_dk, P.outline) end)
  draw_frame_cell(img, 15, function(i, ox, oy) pixel_panel(i, ox, oy, hex("#a9bcbe"), hex("#788a8c"), hex("#c7d8da"), hex("#8da0a2"), nil) end)
  -- 16..19: Terracotta Danger Button
  draw_frame_cell(img, 16, function(i, ox, oy) pixel_panel(i, ox, oy, P.terra, P.outline, P.terra_hi, P.terra_dk, P.shadow) end)
  draw_frame_cell(img, 17, function(i, ox, oy) pixel_panel(i, ox, oy, hex("#d66f45"), P.outline, hex("#f09b72"), P.terra_dk, P.shadow) end)
  draw_frame_cell(img, 18, function(i, ox, oy) rrect(i, ox, oy, 1, 3, 46, 43, 4, P.terra_dk, P.outline) end)
  draw_frame_cell(img, 19, function(i, ox, oy) pixel_panel(i, ox, oy, hex("#cab0a6"), hex("#947c73"), hex("#e2ccc3"), hex("#b09489"), nil) end)
  -- 20: ItemSlot Normal
  draw_frame_cell(img, 20, function(i, ox, oy)
    rrect(i, ox, oy, 1, 1, 46, 46, 3, hex("#ebd6b3"), P.caramel)
    for x = 4, 43 do put(i, ox + x, oy + 2, P.sand_lo) end
    for y = 4, 43 do put(i, ox + 2, oy + y, P.sand_lo) end
    for x = 4, 43 do put(i, ox + x, oy + 45, P.cream_hi) end
  end)
  -- 21: ItemSlot Selected (brass glow)
  draw_frame_cell(img, 21, function(i, ox, oy)
    rrect(i, ox, oy, 0, 0, 48, 48, 4, P.brass_hi, P.brass_dk)
    rrect(i, ox, oy, 2, 2, 44, 44, 3, hex("#fff2cf"), P.brass)
  end)
  -- 22: DropTargetSlot (emerald dashed glow)
  draw_frame_cell(img, 22, function(i, ox, oy)
    pixel_panel(i, ox, oy, hex("#dcefe4"), P.nile, P.white, hex("#a8d6c2"), nil, nil, P.nile)
  end)
  -- 23: OrderTicket / RecipePaper (clean uniform terracotta top stripe, no stretching pin)
  draw_frame_cell(img, 23, function(i, ox, oy)
    rrect(i, ox, oy, 2, 2, 44, 43, 2, hex("#fff8e8"), P.caramel)
    -- Subtle inner paper shadow along bottom
    for x = 4, 43 do put(i, ox + x, oy + 43, P.sand) end
    -- Uniform terracotta header stripe across full width (9-slice safe!)
    rect(i, ox, oy, 3, 3, 42, 3, P.terra)
    rect(i, ox, oy, 3, 3, 42, 1, P.terra_hi)
  end)
  -- 24: ToastPill (warm dark espresso pill with brass rim)
  draw_frame_cell(img, 24, function(i, ox, oy)
    pixel_panel(i, ox, oy, hex("#3f2c1f", 242), P.brass, hex("#6b4f3a"), hex("#291b12"), P.shadow)
  end)
  -- 25: InteractionPill (crisp cream pill with Nile teal accent rim)
  draw_frame_cell(img, 25, function(i, ox, oy)
    pixel_panel(i, ox, oy, hex("#fff5e0", 245), P.nile_dk, P.white, P.sand, P.shadow)
  end)
  -- 26: MiniStatusChip
  draw_frame_cell(img, 26, function(i, ox, oy)
    pixel_panel(i, ox, oy, hex("#f3e4c8", 238), P.nile, P.cream_hi, P.sand, nil)
  end)
  -- 27: MasteryBadge (golden brass badge)
  draw_frame_cell(img, 27, function(i, ox, oy)
    pixel_panel(i, ox, oy, P.brass, P.outline, P.brass_hi, P.brass_dk, nil)
  end)
  -- 28: StationTabActive
  draw_frame_cell(img, 28, function(i, ox, oy)
    pixel_panel(i, ox, oy, P.nile, P.outline, P.nile_hi, P.nile_dk, nil, P.brass)
  end)
  -- 29: StationTabIdle
  draw_frame_cell(img, 29, function(i, ox, oy)
    pixel_panel(i, ox, oy, hex("#d9c29c"), P.ink_soft, hex("#eddab8"), hex("#b59b72"), nil)
  end)
  save_atlas(spr, "frames_9slice_pixel")
end

-- ---------------------------------------------------------------------------
-- 2. HUD & UI PIXEL ICONS (hud_ui_pixel_atlas.png: 8 cols x 5 rows of 24x24)
-- ---------------------------------------------------------------------------
local HUD_KEYS = {
  "bag","notebook","outings","settings","actions","money","hunger","rest",
  "mood","pause","play","save","close","check","mute","sound",
  "dawn","morning","noon","evening","night","flame_off","flame_low","flame_med",
  "flame_high","cut","stir","pour","sparkle","warn","info","walls",
  "floor","decor","camera","cat_all","cat_ingredient","cat_prepared","cat_equipment","arrow_swap",
}

local function draw_hud_icon(img, ox, oy, key)
  local o, k = P.outline, key
  if k == "bag" then
    rrect(img, ox, oy, 5, 8, 14, 13, 3, P.terra, o)
    rect(img, ox, oy, 7, 11, 10, 2, P.terra_hi)
    rrect(img, ox, oy, 8, 4, 8, 5, 2, P.clear, o)
    rect(img, ox, oy, 10, 14, 4, 3, P.brass)
  elseif k == "notebook" then
    rrect(img, ox, oy, 5, 3, 14, 18, 2, P.nile, o)
    rect(img, ox, oy, 6, 4, 3, 16, P.nile_dk)
    rect(img, ox, oy, 11, 7, 6, 5, P.cream)
    rect(img, ox, oy, 12, 8, 4, 1, P.ink_soft)
    rect(img, ox, oy, 12, 10, 3, 1, P.ink_soft)
    rect(img, ox, oy, 11, 14, 5, 2, P.brass)
  elseif k == "outings" then
    ellipse(img, ox, oy, 12, 12, 8, 8, P.cream, o)
    line(img, ox, oy, 12, 6, 15, 12, P.terra)
    line(img, ox, oy, 12, 6, 9, 12, P.terra_hi)
    line(img, ox, oy, 12, 18, 9, 12, P.nile)
    line(img, ox, oy, 12, 18, 15, 12, P.nile_hi)
    rect(img, ox, oy, 11, 11, 2, 2, P.brass)
  elseif k == "settings" then
    ellipse(img, ox, oy, 12, 12, 6, 6, P.steel, o)
    for _, t in ipairs({{10,3,4,3},{10,18,4,3},{3,10,3,4},{18,10,3,4},{5,5,3,3},{16,5,3,3},{5,16,3,3},{16,16,3,3}}) do
      rect(img, ox, oy, t[1], t[2], t[3], t[4], P.steel_hi)
    end
    ellipse(img, ox, oy, 12, 12, 2.6, 2.6, P.cream, o)
    auto_outline(img, ox, oy, 24, 24, o)
  elseif k == "actions" then
    for _, y in ipairs({6, 11, 16}) do
      rrect(img, ox, oy, 4, y, 16, 3, 1, P.wood, o)
      rect(img, ox, oy, 5, y, 14, 1, P.wood_hi)
    end
  elseif k == "money" then
    ellipse(img, ox, oy, 12, 12, 8, 8, P.brass, o)
    ellipse(img, ox, oy, 12, 12, 5.8, 5.8, P.brass_hi, P.brass_dk)
    rect(img, ox, oy, 11, 8, 2, 8, P.brass_dk)
    rect(img, ox, oy, 10, 9, 4, 2, P.brass_dk)
    rect(img, ox, oy, 10, 13, 4, 2, P.brass_dk)
  elseif k == "hunger" then
    -- Warm baladi loaf / plate symbol
    ellipse(img, ox, oy, 12, 14, 8, 5, P.bread, o)
    ellipse(img, ox, oy, 11, 12, 6, 3, P.bread_hi, nil)
    line(img, ox, oy, 9, 11, 11, 14, P.bread_dk)
    line(img, ox, oy, 13, 10, 15, 13, P.bread_dk)
    rect(img, ox, oy, 10, 6, 1, 3, P.cream_hi)
    rect(img, ox, oy, 14, 5, 1, 3, P.cream_hi)
  elseif k == "rest" then
    -- Cozy crescent moon + star
    ellipse(img, ox, oy, 11, 12, 7, 7, P.nile_hi, o)
    ellipse(img, ox, oy, 14, 10, 5.5, 5.5, P.clear, nil)
    auto_outline(img, ox, oy, 24, 24, o)
    rect(img, ox, oy, 16, 6, 2, 2, P.brass_hi)
    put(img, ox+17, oy+5, P.brass_hi); put(img, ox+17, oy+8, P.brass_hi)
  elseif k == "mood" then
    ellipse(img, ox, oy, 12, 12, 8, 8, P.brass_hi, o)
    rect(img, ox, oy, 8, 9, 2, 2, o)
    rect(img, ox, oy, 14, 9, 2, 2, o)
    line(img, ox, oy, 8, 14, 10, 16, o)
    line(img, ox, oy, 10, 16, 14, 16, o)
    line(img, ox, oy, 14, 16, 16, 14, o)
    rect(img, ox, oy, 6, 12, 2, 1, P.terra_hi)
    rect(img, ox, oy, 16, 12, 2, 1, P.terra_hi)
  elseif k == "pause" then
    rrect(img, ox, oy, 6, 5, 4, 14, 1, P.ink, o)
    rrect(img, ox, oy, 14, 5, 4, 14, 1, P.ink, o)
    rect(img, ox, oy, 7, 6, 1, 12, P.cream)
    rect(img, ox, oy, 15, 6, 1, 12, P.cream)
  elseif k == "play" then
    for i = 0, 6 do
      rect(img, ox, oy, 7 + i * 1.5, 5 + i, 2, 14 - i * 2, P.olive)
    end
    auto_outline(img, ox, oy, 24, 24, o)
  elseif k == "save" then
    rrect(img, ox, oy, 4, 4, 16, 16, 2, P.nile, o)
    rect(img, ox, oy, 7, 4, 10, 6, P.cream)
    rect(img, ox, oy, 13, 5, 2, 4, P.ink)
    rect(img, ox, oy, 7, 13, 10, 6, P.cream_hi)
    rect(img, ox, oy, 8, 15, 8, 1, P.nile_hi)
  elseif k == "close" then
    for i = 0, 10 do
      rect(img, ox, oy, 6 + i, 6 + i, 2, 2, P.terra)
      rect(img, ox, oy, 16 - i, 6 + i, 2, 2, P.terra)
    end
    auto_outline(img, ox, oy, 24, 24, o)
  elseif k == "check" then
    line(img, ox, oy, 5, 12, 9, 17, P.olive)
    line(img, ox, oy, 6, 12, 10, 17, P.olive_hi)
    line(img, ox, oy, 10, 17, 19, 7, P.olive)
    line(img, ox, oy, 10, 16, 18, 6, P.olive_hi)
    auto_outline(img, ox, oy, 24, 24, o)
  elseif k == "mute" or k == "sound" then
    rect(img, ox, oy, 4, 9, 4, 6, P.steel)
    for i = 0, 4 do rect(img, ox, oy, 8 + i, 9 - i, 2, 6 + i * 2, P.steel_hi) end
    auto_outline(img, ox, oy, 24, 24, o)
    if k == "sound" then
      line(img, ox, oy, 16, 8, 18, 12, P.nile)
      line(img, ox, oy, 18, 12, 16, 16, P.nile)
      line(img, ox, oy, 19, 6, 21, 12, P.nile_hi)
      line(img, ox, oy, 21, 12, 19, 18, P.nile_hi)
    else
      line(img, ox, oy, 16, 9, 21, 15, P.terra)
      line(img, ox, oy, 21, 9, 16, 15, P.terra)
    end
  elseif k == "dawn" or k == "morning" or k == "noon" or k == "evening" then
    local col = (k == "dawn") and P.terra_hi or (k == "morning") and P.brass_hi or (k == "noon") and P.brass or P.terra
    local cy = (k == "dawn" or k == "evening") and 15 or 12
    ellipse(img, ox, oy, 12, cy, 5, 5, col, o)
    for _, r in ipairs({{12,4,12,6},{12,18,12,20},{4,12,6,12},{18,12,20,12}}) do
      if not (k == "dawn" and r[2] > 15) and not (k == "evening" and r[2] > 15) then
        line(img, ox, oy, r[1], r[2], r[3], r[4], col)
      end
    end
    if k == "dawn" or k == "evening" then
      rect(img, ox, oy, 3, 17, 18, 2, P.nile)
      rect(img, ox, oy, 6, 19, 12, 1, P.brass_hi)
    end
  elseif k == "night" then
    ellipse(img, ox, oy, 11, 12, 7, 7, P.brass_hi, o)
    ellipse(img, ox, oy, 14, 9, 5, 5, P.clear, nil)
    auto_outline(img, ox, oy, 24, 24, o)
    rect(img, ox, oy, 17, 6, 2, 2, P.white)
    put(img, ox+19, oy+13, P.brass_hi)
  elseif k == "flame_off" then
    ellipse(img, ox, oy, 12, 14, 5, 6, P.grey_dk, o)
    ellipse(img, ox, oy, 12, 15, 3, 3, P.grey, nil)
  elseif k == "flame_low" or k == "flame_med" or k == "flame_high" then
    local h = (k == "flame_low") and 4 or (k == "flame_med") and 6 or 8
    ellipse(img, ox, oy, 12, 17 - h * 0.5, 4 + (h * 0.35), h, P.flame_1, o)
    ellipse(img, ox, oy, 12, 18 - h * 0.35, 3 + (h * 0.15), h * 0.65, P.flame_2, nil)
    ellipse(img, ox, oy, 12, 19 - h * 0.2, 2, h * 0.35, P.flame_3, nil)
    if k == "flame_high" then
      rect(img, ox, oy, 11, 4, 2, 3, P.flame_1)
      put(img, ox+12, oy+3, P.flame_2)
    end
  elseif k == "cut" then
    line(img, ox, oy, 5, 19, 10, 14, P.wood)
    line(img, ox, oy, 6, 19, 11, 14, P.wood_hi)
    for i = 0, 8 do rect(img, ox, oy, 10 + i, 13 - i, 3, 3, P.steel_hi) end
    auto_outline(img, ox, oy, 24, 24, o)
  elseif k == "stir" then
    ellipse(img, ox, oy, 12, 15, 7, 4, P.clear, P.nile)
    line(img, ox, oy, 12, 14, 17, 5, P.wood_hi)
    ellipse(img, ox, oy, 11, 15, 2.5, 1.5, P.steel_hi, o)
  elseif k == "pour" then
    rrect(img, ox, oy, 5, 6, 10, 8, 2, P.copper, o)
    line(img, ox, oy, 15, 9, 19, 12, P.tea)
    line(img, ox, oy, 18, 12, 18, 19, P.tea_hi)
    ellipse(img, ox, oy, 18, 20, 3, 1.5, P.tea, o)
  elseif k == "sparkle" then
    -- Golden chef's award ribbon medallion (cozy mastery emblem, no 4-point star)
    rect(img, ox, oy, 7, 13, 4, 8, P.terra)
    rect(img, ox, oy, 13, 13, 4, 8, P.terra_hi)
    put(img, ox+8, oy+20, P.clear); put(img, ox+9, oy+20, P.clear)
    put(img, ox+14, oy+20, P.clear); put(img, ox+15, oy+20, P.clear)
    ellipse(img, ox, oy, 12, 9, 6, 6, P.brass, P.brass_dk)
    ellipse(img, ox, oy, 12, 9, 4, 4, P.brass_hi, nil)
    put(img, ox+11, oy+8, P.terra); put(img, ox+13, oy+8, P.terra)
    put(img, ox+10, oy+9, P.terra); put(img, ox+11, oy+9, P.terra); put(img, ox+12, oy+9, P.terra); put(img, ox+13, oy+9, P.terra); put(img, ox+14, oy+9, P.terra)
    put(img, ox+11, oy+10, P.terra); put(img, ox+12, oy+10, P.terra); put(img, ox+13, oy+10, P.terra)
    put(img, ox+12, oy+11, P.terra)
    auto_outline(img, ox, oy, 24, 24, o)
  elseif k == "warn" then
    for r = 0, 13 do
      local w = math.floor(r * 1.15) + 2
      rect(img, ox, oy, 12 - math.floor(w / 2), 5 + r, w, 1, P.brass)
    end
    auto_outline(img, ox, oy, 24, 24, o)
    rect(img, ox, oy, 11, 9, 2, 5, o)
    rect(img, ox, oy, 11, 15, 2, 2, o)
  elseif k == "info" then
    ellipse(img, ox, oy, 12, 12, 8, 8, P.nile, o)
    rect(img, ox, oy, 11, 7, 2, 2, P.cream_hi)
    rect(img, ox, oy, 11, 11, 2, 6, P.cream_hi)
  elseif k == "walls" then
    rect(img, ox, oy, 4, 5, 16, 14, P.sand)
    rect(img, ox, oy, 4, 5, 16, 4, P.terra)
    line(img, ox, oy, 4, 12, 19, 12, P.caramel)
    line(img, ox, oy, 12, 9, 12, 12, P.caramel)
    line(img, ox, oy, 8, 12, 8, 19, P.caramel)
    auto_outline(img, ox, oy, 24, 24, o)
  elseif k == "floor" then
    for r = 0, 2 do
      for c = 0, 2 do
        rect(img, ox, oy, 4 + c * 5, 5 + r * 5, 5, 5, ((r + c) % 2 == 0) and P.nile_hi or P.cream)
      end
    end
    auto_outline(img, ox, oy, 24, 24, o)
  elseif k == "decor" then
    rrect(img, ox, oy, 5, 10, 14, 7, 2, P.wood, o)
    rrect(img, ox, oy, 7, 6, 10, 5, 2, P.nile, o)
    rect(img, ox, oy, 6, 17, 2, 3, o)
    rect(img, ox, oy, 16, 17, 2, 3, o)
  elseif k == "camera" then
    rrect(img, ox, oy, 4, 7, 16, 12, 2, P.iron, o)
    rect(img, ox, oy, 8, 5, 8, 3, P.iron_hi)
    ellipse(img, ox, oy, 12, 13, 4, 4, P.nile_hi, o)
    put(img, ox+10, oy+11, P.white)
  elseif k == "cat_all" then
    for _, pos in ipairs({{5,5},{13,5},{5,13},{13,13}}) do
      rrect(img, ox, oy, pos[1], pos[2], 6, 6, 1, P.brass, o)
    end
  elseif k == "cat_ingredient" then
    ellipse(img, ox, oy, 12, 13, 6, 6, P.pepper, o)
    rect(img, ox, oy, 11, 5, 2, 3, P.olive_dk)
    ellipse(img, ox, oy, 14, 6, 2, 1, P.pepper_hi, nil)
  elseif k == "cat_prepared" then
    ellipse(img, ox, oy, 12, 15, 8, 4, P.cream, o)
    ellipse(img, ox, oy, 12, 12, 6, 4, P.bread, o)
    rect(img, ox, oy, 9, 5, 1, 3, P.cream_hi)
    rect(img, ox, oy, 14, 4, 1, 4, P.cream_hi)
  elseif k == "cat_equipment" then
    ellipse(img, ox, oy, 11, 14, 6, 4, P.iron, o)
    line(img, ox, oy, 16, 13, 21, 9, P.wood)
    ellipse(img, ox, oy, 11, 14, 4, 2, P.iron_hi, nil)
  elseif k == "arrow_swap" then
    line(img, ox, oy, 5, 9, 18, 9, P.nile)
    line(img, ox, oy, 15, 6, 18, 9, P.nile)
    line(img, ox, oy, 15, 12, 18, 9, P.nile)
    line(img, ox, oy, 6, 15, 19, 15, P.terra)
    line(img, ox, oy, 6, 15, 9, 12, P.terra)
    line(img, ox, oy, 6, 15, 9, 18, P.terra)
  end
end

local function build_hud_icons()
  local cols, rows, cell = 8, 5, 24
  local spr = Sprite(cols * cell, rows * cell, ColorMode.RGB)
  local img = spr.cels[1].image
  for i, key in ipairs(HUD_KEYS) do
    local idx = i - 1
    draw_hud_icon(img, (idx % cols) * cell, math.floor(idx / cols) * cell, key)
  end
  save_atlas(spr, "hud_ui_pixel_atlas")
end

-- ---------------------------------------------------------------------------
-- 3. ITEMS & PREPARED DISHES ATLAS (items_pixel_atlas.png)
--    Row band 0..7: 64 non-prepared items at 32x32 (8 cols x 8 rows = 256x256)
--    Row band y=256..288: 8 prepared dishes at 32x32 (8 cols x 1 row = 256x32)
--    Total atlas size: 256x288
-- ---------------------------------------------------------------------------
local ITEM_IDS = {
  "tea_portion","kebda_portion","fan","counter","kettle","griddle","bed","desk",
  "fridge","chair","table","chicken","marinade","oil","bread","garlic_sauce",
  "potato","rotisserie","fryer","oven","radio","marinating_bowl","shawarma_filling","tea_portion_good",
  "tea_portion_premium","kebda_portion_good","potato_good","frying_pan","cooking_vessel","onion","green_pepper","breadcrumbs",
  "fava_beans","flour","eggs","liver_seasoning","paper_cup","paper_plate","takeaway_wrap","chili_sauce",
  "cheese","sugar","coffee","coffee_premium","milk","gas_burner","electric_hotplate","gas_oven",
  "baladi_oven","stovetop_tea_pot","ful_pot","gas_range","bread_fino","tahini","pickles","sausage",
  "microwave","retail_chips","retail_biscuits","retail_cake","retail_water","retail_soda","snack_shelf","display_cooler",
}
local FOOD_IDS = {
  "tea","kebda","shawarma","potato_fried","potato_baked","kebda_pane","ful","sausage",
}

local function draw_sack(img, ox, oy, body, hi, dk, band, badge_col)
  rrect(img, ox, oy, 5, 7, 14, 14, 3, body, P.outline)
  rect(img, ox, oy, 6, 8, 5, 11, hi)
  rect(img, ox, oy, 15, 9, 3, 10, dk)
  rrect(img, ox, oy, 8, 3, 8, 5, 1, body, P.outline)
  rect(img, ox, oy, 7, 7, 10, 2, band)
  if badge_col then
    rrect(img, ox, oy, 9, 12, 6, 5, 1, badge_col, P.outline)
  end
end

local function draw_bottle(img, ox, oy, liquid, hi, dk, label_col, cap_col)
  rrect(img, ox, oy, 8, 9, 8, 12, 2, liquid, P.outline)
  rect(img, ox, oy, 9, 10, 2, 9, hi)
  rect(img, ox, oy, 13, 10, 2, 9, dk)
  rect(img, ox, oy, 10, 5, 4, 5, P.sky_lt)
  rect(img, ox, oy, 9, 3, 6, 3, cap_col)
  if label_col then
    rect(img, ox, oy, 8, 13, 8, 4, label_col)
    rect(img, ox, oy, 9, 14, 6, 1, P.cream_hi)
  end
  auto_outline(img, ox, oy, 24, 24, P.outline)
end

local function draw_jar(img, ox, oy, body, hi, lid_col, label_col)
  rrect(img, ox, oy, 6, 8, 12, 13, 3, body, P.outline)
  rect(img, ox, oy, 7, 9, 3, 10, hi)
  rrect(img, ox, oy, 7, 4, 10, 5, 1, lid_col, P.outline)
  rect(img, ox, oy, 7, 13, 10, 4, label_col)
end

local function draw_item_24(img, ox, oy, id)
  local o = P.outline
  if id == "tea_portion" then
    rrect(img, ox, oy, 5, 4, 14, 17, 2, P.terra, o)
    rect(img, ox, oy, 7, 7, 10, 8, P.cream)
    ellipse(img, ox, oy, 12, 11, 3, 2, P.olive, nil)
    rect(img, ox, oy, 6, 17, 12, 2, P.brass)
  elseif id == "tea_portion_good" then
    draw_sack(img, ox, oy, P.olive, P.olive_hi, P.olive_dk, P.brass, P.cream)
  elseif id == "tea_portion_premium" then
    rrect(img, ox, oy, 5, 4, 14, 17, 2, P.nile_dk, o)
    rect(img, ox, oy, 7, 7, 10, 8, P.brass_hi)
    rect(img, ox, oy, 9, 9, 6, 4, P.nile)
    rect(img, ox, oy, 6, 3, 12, 2, P.brass)
  elseif id == "coffee" then
    rrect(img, ox, oy, 5, 4, 14, 17, 2, P.coffee, o)
    rect(img, ox, oy, 7, 7, 10, 8, P.sand)
    ellipse(img, ox, oy, 12, 11, 3, 2, P.coffee, nil)
  elseif id == "coffee_premium" then
    rrect(img, ox, oy, 5, 4, 14, 17, 2, P.wood_dk, o)
    rect(img, ox, oy, 7, 7, 10, 8, P.brass)
    ellipse(img, ox, oy, 12, 11, 3, 2, P.brass_hi, o)
  elseif id == "sugar" then
    draw_sack(img, ox, oy, P.cream, P.white, P.sand, P.nile, P.nile_hi)
  elseif id == "milk" then
    rrect(img, ox, oy, 6, 6, 12, 15, 2, P.milk, o)
    rect(img, ox, oy, 7, 10, 10, 5, P.nile_hi)
    rect(img, ox, oy, 6, 3, 12, 4, P.nile)
    rect(img, ox, oy, 9, 2, 6, 2, P.cream_hi)
  elseif id == "oil" then
    draw_bottle(img, ox, oy, P.oil, P.oil_hi, P.oil_dk, P.cream, P.terra)
  elseif id == "marinade" then
    draw_bottle(img, ox, oy, P.terra, P.terra_hi, P.terra_dk, P.brass_hi, P.olive)
  elseif id == "chili_sauce" then
    draw_bottle(img, ox, oy, P.chili, P.chili_hi, P.liver_dk, P.cream, P.brass)
  elseif id == "garlic_sauce" then
    draw_jar(img, ox, oy, P.cream, P.white, P.nile, P.brass_hi)
  elseif id == "tahini" then
    draw_jar(img, ox, oy, P.sand, P.cream, P.terra, P.olive)
  elseif id == "pickles" then
    draw_jar(img, ox, oy, P.olive_hi, P.mint, P.brass, P.terra_hi)
    rect(img, ox, oy, 8, 10, 3, 3, P.pepper_dk)
    rect(img, ox, oy, 13, 11, 3, 2, P.terra)
  elseif id == "kebda_portion" or id == "kebda_portion_good" then
    ellipse(img, ox, oy, 12, 13, 8, 6, P.liver, o)
    ellipse(img, ox, oy, 10, 11, 5, 3, P.liver_hi, nil)
    ellipse(img, ox, oy, 15, 14, 3, 2, P.liver_dk, nil)
    if id == "kebda_portion_good" then
      rect(img, ox, oy, 16, 4, 3, 3, P.brass_hi)
      put(img, ox+17, oy+3, P.white)
    end
  elseif id == "chicken" then
    ellipse(img, ox, oy, 11, 13, 7, 5, P.chicken, o)
    ellipse(img, ox, oy, 9, 11, 4, 2, P.chicken_hi, nil)
    rect(img, ox, oy, 16, 13, 4, 3, P.white)
    rect(img, ox, oy, 19, 12, 2, 5, P.cream)
    auto_outline(img, ox, oy, 24, 24, o)
  elseif id == "sausage" then
    for _, y in ipairs({8, 13, 17}) do
      line(img, ox, oy, 6, y, 17, y - 3, P.sausage)
      line(img, ox, oy, 6, y - 1, 17, y - 4, P.sausage_hi)
    end
    auto_outline(img, ox, oy, 24, 24, o)
  elseif id == "bread" then
    ellipse(img, ox, oy, 12, 13, 9, 6, P.bread, o)
    ellipse(img, ox, oy, 11, 11, 6, 3, P.bread_hi, nil)
    line(img, ox, oy, 8, 12, 11, 15, P.bread_dk)
    line(img, ox, oy, 13, 10, 16, 13, P.bread_dk)
  elseif id == "bread_fino" then
    rrect(img, ox, oy, 3, 9, 18, 8, 4, P.bread, o)
    rect(img, ox, oy, 5, 10, 14, 2, P.bread_hi)
    line(img, ox, oy, 8, 10, 9, 13, P.bread_dk)
    line(img, ox, oy, 13, 10, 14, 13, P.bread_dk)
  elseif id == "potato" or id == "potato_good" then
    ellipse(img, ox, oy, 11, 14, 7, 5, P.potato, o)
    ellipse(img, ox, oy, 15, 10, 5, 4, P.potato_hi, o)
    put(img, ox+9, oy+13, P.potato_dk); put(img, ox+13, oy+15, P.potato_dk)
    if id == "potato_good" then rect(img, ox, oy, 4, 4, 3, 3, P.brass_hi) end
  elseif id == "onion" then
    ellipse(img, ox, oy, 12, 14, 7, 6, P.onion, o)
    ellipse(img, ox, oy, 10, 12, 3, 4, P.onion_hi, nil)
    rect(img, ox, oy, 11, 5, 2, 4, P.onion_dk)
  elseif id == "green_pepper" then
    ellipse(img, ox, oy, 12, 13, 6, 6, P.pepper, o)
    ellipse(img, ox, oy, 10, 12, 2, 4, P.pepper_hi, nil)
    rect(img, ox, oy, 11, 4, 2, 4, P.olive_dk)
  elseif id == "breadcrumbs" then
    draw_sack(img, ox, oy, P.bread, P.bread_hi, P.bread_dk, P.terra, P.cream)
  elseif id == "flour" then
    draw_sack(img, ox, oy, P.white, P.cream_hi, P.milk_dk, P.brass, P.sand)
  elseif id == "liver_seasoning" then
    draw_sack(img, ox, oy, P.brass, P.brass_hi, P.brass_dk, P.terra, P.liver)
  elseif id == "fava_beans" then
    draw_sack(img, ox, oy, P.ful_hi, P.sand, P.ful_dk, P.olive, P.ful)
  elseif id == "eggs" then
    rrect(img, ox, oy, 3, 12, 18, 8, 2, P.sand, o)
    ellipse(img, ox, oy, 8, 11, 3, 4, P.cream_hi, o)
    ellipse(img, ox, oy, 12, 10, 3, 4, P.white, o)
    ellipse(img, ox, oy, 16, 11, 3, 4, P.cream_hi, o)
  elseif id == "paper_cup" then
    rrect(img, ox, oy, 6, 7, 12, 13, 2, P.cream_hi, o)
    rect(img, ox, oy, 6, 11, 12, 4, P.nile)
    rect(img, ox, oy, 5, 5, 14, 3, P.terra)
  elseif id == "paper_plate" then
    ellipse(img, ox, oy, 12, 13, 9, 6, P.cream_hi, o)
    ellipse(img, ox, oy, 12, 13, 6, 3.5, P.sand, P.caramel)
  elseif id == "takeaway_wrap" then
    rrect(img, ox, oy, 5, 6, 14, 13, 2, P.cream, o)
    line(img, ox, oy, 5, 12, 18, 12, P.terra)
    line(img, ox, oy, 12, 6, 12, 18, P.nile)
  elseif id == "cheese" then
    rrect(img, ox, oy, 4, 10, 16, 9, 1, P.cheese, o)
    rect(img, ox, oy, 5, 11, 14, 2, P.cheese_hi)
    ellipse(img, ox, oy, 9, 15, 1.5, 1.5, P.brass_dk, nil)
    ellipse(img, ox, oy, 15, 14, 2, 1.5, P.brass_dk, nil)
  elseif id == "retail_chips" then
    rrect(img, ox, oy, 5, 3, 14, 18, 2, P.brass, o)
    rect(img, ox, oy, 6, 4, 4, 16, P.brass_hi)
    ellipse(img, ox, oy, 12, 12, 4, 3, P.terra, nil)
    rect(img, ox, oy, 5, 2, 14, 2, P.terra)
  elseif id == "retail_biscuits" then
    rrect(img, ox, oy, 3, 7, 18, 10, 2, P.nile, o)
    rect(img, ox, oy, 4, 8, 16, 2, P.nile_hi)
    ellipse(img, ox, oy, 12, 12, 3, 3, P.bread, o)
  elseif id == "retail_cake" then
    rrect(img, ox, oy, 4, 7, 16, 11, 3, P.terra_hi, o)
    rect(img, ox, oy, 4, 11, 16, 3, P.cream_hi)
    rect(img, ox, oy, 6, 8, 12, 2, P.brass_hi)
  elseif id == "retail_water" then
    draw_bottle(img, ox, oy, P.water, P.water_hi, P.nile, P.white, P.nile_dk)
  elseif id == "retail_soda" then
    rrect(img, ox, oy, 7, 5, 10, 15, 2, P.soda, o)
    rect(img, ox, oy, 8, 6, 3, 13, P.soda_hi)
    rect(img, ox, oy, 7, 10, 10, 3, P.white)
    rect(img, ox, oy, 7, 4, 10, 2, P.steel_hi)
  elseif id == "shawarma_filling" then
    rrect(img, ox, oy, 5, 11, 14, 8, 2, P.steel_hi, o)
    ellipse(img, ox, oy, 12, 10, 6, 4, P.chicken, o)
    rect(img, ox, oy, 9, 8, 2, 2, P.chicken_dk)
    rect(img, ox, oy, 14, 9, 2, 2, P.pepper)
  elseif id == "marinating_bowl" then
    rrect(img, ox, oy, 4, 10, 16, 9, 4, P.nile, o)
    ellipse(img, ox, oy, 12, 10, 7, 3, P.terra_hi, o)
  elseif id == "cooking_vessel" then
    rrect(img, ox, oy, 4, 9, 16, 10, 3, P.steel, o)
    rect(img, ox, oy, 5, 10, 4, 7, P.steel_hi)
    rect(img, ox, oy, 2, 11, 2, 3, o)
    rect(img, ox, oy, 20, 11, 2, 3, o)
  elseif id == "frying_pan" then
    ellipse(img, ox, oy, 10, 13, 7, 5, P.iron, o)
    ellipse(img, ox, oy, 10, 12, 5, 3, P.iron_hi, nil)
    line(img, ox, oy, 15, 12, 22, 8, P.wood)
    line(img, ox, oy, 15, 11, 22, 7, P.wood_hi)
    auto_outline(img, ox, oy, 24, 24, o)
  elseif id == "stovetop_tea_pot" then
    ellipse(img, ox, oy, 11, 14, 6, 6, P.steel, o)
    rect(img, ox, oy, 10, 6, 3, 3, o)
    line(img, ox, oy, 5, 14, 2, 10, P.steel_hi)
    rrect(img, ox, oy, 16, 10, 4, 7, 1, P.clear, o)
    rect(img, ox, oy, 8, 10, 3, 6, P.steel_hi)
    auto_outline(img, ox, oy, 24, 24, o)
  elseif id == "kettle" then
    ellipse(img, ox, oy, 11, 14, 6, 6, P.copper, o)
    rect(img, ox, oy, 9, 10, 3, 7, P.copper_hi)
    rect(img, ox, oy, 9, 7, 4, 2, P.brass)
    line(img, ox, oy, 5, 14, 2, 10, P.copper_hi)
    rrect(img, ox, oy, 16, 10, 4, 7, 1, P.clear, o)
    auto_outline(img, ox, oy, 24, 24, o)
  elseif id == "ful_pot" then
    ellipse(img, ox, oy, 12, 14, 7, 6, P.copper, o)
    ellipse(img, ox, oy, 12, 9, 5, 2.5, P.copper_hi, o)
    rect(img, ox, oy, 10, 6, 4, 2, P.brass)
    ellipse(img, ox, oy, 10, 14, 2, 4, P.copper_hi, nil)
  elseif id == "griddle" then
    rrect(img, ox, oy, 3, 9, 18, 9, 2, P.iron, o)
    rect(img, ox, oy, 4, 10, 16, 2, P.iron_hi)
    for _, x in ipairs({7, 11, 15}) do line(img, ox, oy, x, 11, x, 15, P.iron_dk) end
  elseif id == "gas_burner" or id == "electric_hotplate" then
    rrect(img, ox, oy, 3, 9, 18, 10, 2, (id == "gas_burner") and P.steel or P.cream, o)
    ellipse(img, ox, oy, 12, 12, 5, 3, (id == "gas_burner") and P.iron or P.terra_dk, o)
    if id == "gas_burner" then rect(img, ox, oy, 11, 11, 2, 2, P.blue_flm) end
    rect(img, ox, oy, 17, 15, 2, 2, P.brass)
  elseif id == "gas_range" then
    rrect(img, ox, oy, 3, 4, 18, 17, 2, P.steel, o)
    ellipse(img, ox, oy, 8, 6, 3, 2, P.iron, o)
    ellipse(img, ox, oy, 16, 6, 3, 2, P.iron, o)
    rrect(img, ox, oy, 6, 12, 12, 7, 1, P.iron, o)
    rect(img, ox, oy, 7, 13, 10, 1, P.cream_hi)
  elseif id == "oven" or id == "gas_oven" or id == "baladi_oven" then
    local body = (id == "baladi_oven") and P.caramel or (id == "gas_oven") and P.steel or P.steel_hi
    rrect(img, ox, oy, 3, 5, 18, 15, 2, body, o)
    rrect(img, ox, oy, 6, 10, 12, 7, 1, (id == "baladi_oven") and P.flame_1 or P.iron, o)
    rect(img, ox, oy, 7, 11, 10, 2, P.flame_2)
    for _, x in ipairs({7, 11, 15}) do rect(img, ox, oy, x, 7, 2, 2, o) end
  elseif id == "microwave" then
    rrect(img, ox, oy, 2, 7, 20, 12, 2, P.steel_hi, o)
    rrect(img, ox, oy, 4, 9, 11, 8, 1, P.iron, o)
    rect(img, ox, oy, 17, 9, 3, 2, P.nile_hi)
    rect(img, ox, oy, 17, 13, 3, 3, P.brass)
  elseif id == "fryer" then
    rrect(img, ox, oy, 4, 8, 16, 12, 2, P.steel, o)
    rect(img, ox, oy, 6, 9, 12, 4, P.oil)
    rect(img, ox, oy, 7, 7, 10, 3, P.steel_dk)
    line(img, ox, oy, 17, 9, 21, 5, P.iron)
  elseif id == "rotisserie" then
    rrect(img, ox, oy, 4, 17, 16, 4, 1, P.steel_dk, o)
    rect(img, ox, oy, 11, 3, 2, 16, P.steel_hi)
    ellipse(img, ox, oy, 12, 10, 5, 5, P.chicken, o)
    ellipse(img, ox, oy, 12, 11, 3, 4, P.chicken_hi, nil)
    rect(img, ox, oy, 18, 6, 2, 10, P.flame_1)
  elseif id == "fridge" or id == "display_cooler" then
    local col = (id == "display_cooler") and P.water_hi or P.cream
    rrect(img, ox, oy, 6, 2, 12, 20, 2, col, o)
    if id == "display_cooler" then
      rect(img, ox, oy, 8, 5, 8, 14, P.nile_hi)
      rect(img, ox, oy, 9, 7, 2, 4, P.soda)
      rect(img, ox, oy, 13, 7, 2, 4, P.water)
      rect(img, ox, oy, 9, 13, 6, 3, P.brass)
    else
      line(img, ox, oy, 6, 10, 17, 10, o)
      rect(img, ox, oy, 8, 6, 1, 3, P.steel_dk)
      rect(img, ox, oy, 8, 12, 1, 5, P.steel_dk)
    end
  elseif id == "fan" then
    ellipse(img, ox, oy, 12, 9, 6, 6, P.sky_lt, o)
    ellipse(img, ox, oy, 12, 9, 2, 2, P.nile, o)
    rect(img, ox, oy, 11, 4, 2, 3, P.nile_dk)
    rect(img, ox, oy, 8, 11, 3, 2, P.nile_dk)
    rect(img, ox, oy, 13, 11, 3, 2, P.nile_dk)
    rect(img, ox, oy, 11, 15, 2, 5, P.steel_dk)
    rect(img, ox, oy, 7, 19, 10, 2, P.steel)
  elseif id == "radio" then
    rrect(img, ox, oy, 3, 8, 18, 11, 2, P.wood, o)
    line(img, ox, oy, 15, 8, 20, 3, P.steel_hi)
    ellipse(img, ox, oy, 9, 14, 3.5, 3.5, P.wood_dk, P.brass)
    rect(img, ox, oy, 14, 11, 5, 2, P.brass_hi)
    rect(img, ox, oy, 15, 15, 2, 2, P.brass)
  elseif id == "counter" or id == "desk" or id == "table" then
    local top = (id == "table") and P.nile or P.wood_hi
    local leg = (id == "table") and P.nile_dk or P.wood_dk
    rrect(img, ox, oy, 2, 7, 20, 6, 1, top, o)
    if id == "counter" then
      rrect(img, ox, oy, 3, 13, 18, 7, 1, P.wood, o)
    else
      rect(img, ox, oy, 4, 13, 3, 8, leg)
      rect(img, ox, oy, 17, 13, 3, 8, leg)
    end
  elseif id == "snack_shelf" then
    rrect(img, ox, oy, 4, 3, 16, 18, 1, P.wood, o)
    for _, y in ipairs({7, 12, 17}) do rect(img, ox, oy, 5, y, 14, 2, P.wood_dk) end
    rect(img, ox, oy, 6, 4, 3, 3, P.brass)
    rect(img, ox, oy, 11, 4, 3, 3, P.terra)
    rect(img, ox, oy, 15, 9, 3, 3, P.nile_hi)
    rect(img, ox, oy, 7, 9, 3, 3, P.olive_hi)
  elseif id == "chair" then
    rrect(img, ox, oy, 6, 5, 12, 7, 2, P.wood_hi, o)
    rrect(img, ox, oy, 5, 12, 14, 4, 1, P.wood, o)
    rect(img, ox, oy, 6, 16, 2, 5, P.wood_dk)
    rect(img, ox, oy, 16, 16, 2, 5, P.wood_dk)
  elseif id == "bed" then
    rrect(img, ox, oy, 2, 10, 20, 8, 2, P.nile, o)
    rrect(img, ox, oy, 4, 7, 6, 4, 1, P.cream_hi, o)
    rect(img, ox, oy, 2, 17, 2, 4, P.wood_dk)
    rect(img, ox, oy, 20, 17, 2, 4, P.wood_dk)
    rect(img, ox, oy, 11, 10, 9, 7, P.nile_hi)
  end
end

local function draw_dish_32(img, ox, oy, id)
  local o = P.outline
  if id == "tea" then
    -- Classic Egyptian glass cup of amber tea with saucer + steam
    ellipse(img, ox, oy, 16, 26, 11, 3.5, P.cream, o)
    rrect(img, ox, oy, 9, 10, 14, 16, 2, P.sky_lt, o)
    rect(img, ox, oy, 10, 14, 12, 11, P.tea)
    rect(img, ox, oy, 11, 14, 3, 10, P.tea_hi)
    rect(img, ox, oy, 10, 12, 12, 2, P.tea_hi)
    rect(img, ox, oy, 10, 10, 12, 2, P.white)
    -- Little tea spoon
    line(img, ox, oy, 19, 17, 24, 6, P.steel_hi)
    -- Steam wisps
    line(img, ox, oy, 13, 8, 12, 4, P.cream_hi)
    line(img, ox, oy, 18, 8, 19, 3, P.cream_hi)
  elseif id == "kebda" then
    -- Alexandrian liver sandwich in baladi bread with green pepper & lime
    rrect(img, ox, oy, 4, 14, 24, 12, 5, P.bread, o)
    rect(img, ox, oy, 6, 15, 20, 3, P.bread_hi)
    ellipse(img, ox, oy, 16, 15, 10, 4, P.liver, o)
    rect(img, ox, oy, 9, 13, 4, 3, P.liver_hi)
    rect(img, ox, oy, 15, 12, 4, 3, P.pepper_hi)
    rect(img, ox, oy, 20, 13, 3, 2, P.brass_hi)
    line(img, ox, oy, 12, 9, 11, 5, P.cream_hi)
    line(img, ox, oy, 19, 8, 20, 4, P.cream_hi)
  elseif id == "shawarma" then
    -- Golden wrapped chicken shawarma sandwich with garlic sauce swirl
    ellipse(img, ox, oy, 16, 25, 11, 3.5, P.cream, o)
    rrect(img, ox, oy, 6, 11, 20, 13, 5, P.bread_hi, o)
    ellipse(img, ox, oy, 15, 14, 8, 4, P.chicken, o)
    rect(img, ox, oy, 10, 13, 4, 2, P.white)
    rect(img, ox, oy, 16, 12, 3, 2, P.terra_hi)
    rect(img, ox, oy, 20, 14, 3, 2, P.pepper)
    rrect(img, ox, oy, 5, 17, 13, 7, 2, P.cream_hi, P.caramel)
  elseif id == "potato_fried" then
    -- Crispy golden fries on a paper plate
    ellipse(img, ox, oy, 16, 24, 12, 5, P.cream_hi, o)
    for _, f in ipairs({{9,11,3,12},{13,9,3,14},{17,10,3,13},{21,12,3,11},{11,13,3,11},{19,14,3,10}}) do
      rrect(img, ox, oy, f[1], f[2], f[3], f[4], 1, P.potato_hi, o)
      rect(img, ox, oy, f[1] + 1, f[2] + 3, 1, f[4] - 4, P.potato)
    end
  elseif id == "potato_baked" then
    -- Baked potato wedges in warm terracotta tray
    rrect(img, ox, oy, 4, 14, 24, 12, 3, P.terra, o)
    ellipse(img, ox, oy, 12, 15, 6, 4, P.potato, o)
    ellipse(img, ox, oy, 20, 15, 6, 4, P.potato_hi, o)
    rect(img, ox, oy, 14, 13, 2, 2, P.olive_hi)
    rect(img, ox, oy, 19, 13, 2, 2, P.brass_hi)
    line(img, ox, oy, 13, 10, 14, 6, P.cream_hi)
    line(img, ox, oy, 19, 9, 18, 5, P.cream_hi)
  elseif id == "kebda_pane" then
    -- Crispy breaded liver sandwich with golden crust
    rrect(img, ox, oy, 4, 14, 24, 12, 5, P.bread, o)
    rrect(img, ox, oy, 7, 10, 18, 8, 3, P.brass, o)
    rect(img, ox, oy, 9, 11, 14, 2, P.brass_hi)
    rect(img, ox, oy, 10, 15, 12, 2, P.pepper_hi)
    rect(img, ox, oy, 12, 12, 3, 2, P.liver)
  elseif id == "ful" then
    -- Classic Egyptian ful plate with olive oil pool & lemon
    ellipse(img, ox, oy, 16, 20, 12, 7, P.cream_hi, o)
    ellipse(img, ox, oy, 16, 18, 9, 5, P.ful, o)
    ellipse(img, ox, oy, 14, 17, 4, 2, P.oil_hi, nil)
    ellipse(img, ox, oy, 21, 16, 3, 2.5, P.brass_hi, o)
    put(img, ox+12, oy+19, P.olive_hi); put(img, ox+18, oy+19, P.terra_hi)
    line(img, ox, oy, 13, 11, 12, 7, P.cream_hi)
  elseif id == "sausage" then
    -- Spicy sausage sandwich in baladi bread with tomato/pepper
    rrect(img, ox, oy, 4, 14, 24, 12, 5, P.bread_hi, o)
    for _, x in ipairs({7, 12, 17}) do
      rrect(img, ox, oy, x, 11, 6, 7, 3, P.sausage, o)
      rect(img, ox, oy, x + 1, 12, 3, 2, P.sausage_hi)
    end
    rect(img, ox, oy, 10, 15, 3, 2, P.pepper_hi)
    rect(img, ox, oy, 18, 15, 3, 2, P.chili_hi)
  end
end

local function build_items_atlas()
  local spr = Sprite(256, 288, ColorMode.RGB)
  local img = spr.cels[1].image
  -- Render each 24-unit item recipe natively onto a crisp 32x32 cell by
  -- scaling vector-rasterized helper coordinates by 4/3 (clean 1px outlines,
  -- no blocky nearest-neighbor resize artifacts).
  local s = 32.0 / 24.0
  local orig_put, orig_rect, orig_rrect, orig_ellipse, orig_line, orig_outline =
    put, rect, rrect, ellipse, line, auto_outline
  local cur_ox, cur_oy = 0, 0
  local function sx(v) return math.floor(v * s + 0.5) end
  local function sw(v) return math.max(1, math.ceil(v * s)) end
  put = function(i, x, y, col)
    orig_put(i, cur_ox + sx(x - cur_ox), cur_oy + sx(y - cur_oy), col)
  end
  rect = function(i, ox, oy, x, y, w, h, col)
    local x0, y0 = sx(x), sx(y)
    local x1, y1 = sx(x + w), sx(y + h)
    orig_rect(i, ox, oy, x0, y0, math.max(1, x1 - x0), math.max(1, y1 - y0), col)
  end
  rrect = function(i, ox, oy, x, y, w, h, r, fill, border)
    local x0, y0 = sx(x), sx(y)
    local x1, y1 = sx(x + w), sx(y + h)
    orig_rrect(i, ox, oy, x0, y0, math.max(1, x1 - x0), math.max(1, y1 - y0), math.max(1, math.floor(r * s + 0.5)), fill, border)
  end
  ellipse = function(i, ox, oy, cx, cy, rx, ry, fill, border)
    orig_ellipse(i, ox, oy, cx * s, cy * s, rx * s, ry * s, fill, border)
  end
  line = function(i, ox, oy, x0, y0, x1, y1, col)
    orig_line(i, ox, oy, sx(x0), sx(y0), sx(x1), sx(y1), col)
  end
  auto_outline = function(i, ox, oy, _w, _h, col)
    orig_outline(i, ox, oy, 32, 32, col)
  end
  for i, id in ipairs(ITEM_IDS) do
    local idx = i - 1
    cur_ox = (idx % 8) * 32
    cur_oy = math.floor(idx / 8) * 32
    draw_item_24(img, cur_ox, cur_oy, id)
  end
  put, rect, rrect, ellipse, line, auto_outline =
    orig_put, orig_rect, orig_rrect, orig_ellipse, orig_line, orig_outline
  for i, id in ipairs(FOOD_IDS) do
    local idx = i - 1
    draw_dish_32(img, idx * 32, 256, id)
  end
  save_atlas(spr, "items_pixel_atlas")
end

-- ---------------------------------------------------------------------------
-- 4. COOKING STATIONS & PROPS (cooking_stations_pixel.png: 8x4 of 64x64)
-- ---------------------------------------------------------------------------
local STATION_KEYS = {
  "chopping_board","knife","pan_empty","pan_hot",
  "flame_low_0","flame_low_1","flame_med_0","flame_med_1",
  "flame_high_0","flame_high_1","kettle","tea_glass_empty",
  "tea_glass_full","spoon","fryer_basket","fryer_oil",
  "oven_body","oven_glow","ful_pot","shawarma_spit",
  "shawarma_knife","baladi_open","fino_open","plate",
  "steam_0","steam_1","sparkle_0","sparkle_1",
  "burner_off","burner_on","bowl_raw","bowl_marinated",
}

local function draw_station_64(img, ox, oy, key)
  local o = P.outline
  if key == "chopping_board" then
    rrect(img, ox, oy, 6, 14, 52, 38, 4, P.wood_hi, o)
    rrect(img, ox, oy, 8, 16, 48, 32, 3, P.sand, P.wood)
    for y = 20, 44, 6 do line(img, ox, oy, 10, y, 54, y, hex("#d4b483")) end
    ellipse(img, ox, oy, 52, 33, 3, 3, P.cream, o)
  elseif key == "knife" then
    rrect(img, ox, oy, 8, 28, 16, 9, 3, P.wood_dk, o)
    rect(img, ox, oy, 10, 30, 12, 2, P.wood_hi)
    rrect(img, ox, oy, 23, 25, 34, 12, 2, P.steel_hi, o)
    rect(img, ox, oy, 24, 33, 32, 3, P.steel)
    rect(img, ox, oy, 52, 27, 4, 8, P.white)
  elseif key == "pan_empty" or key == "pan_hot" then
    ellipse(img, ox, oy, 28, 34, 21, 16, P.iron, o)
    ellipse(img, ox, oy, 28, 33, 17, 12, (key == "pan_hot") and hex("#5b4133") or P.iron_hi, P.iron_dk)
    line(img, ox, oy, 46, 33, 62, 24, P.wood_dk)
    line(img, ox, oy, 46, 31, 62, 22, P.wood_hi)
    if key == "pan_hot" then
      ellipse(img, ox, oy, 28, 33, 12, 8, hex("#e8c547", 150), nil)
      rect(img, ox, oy, 24, 31, 2, 2, P.oil_hi)
      rect(img, ox, oy, 33, 35, 2, 2, P.oil_hi)
    end
  elseif key:sub(1, 5) == "flame" then
    local tall = key:find("high") and 22 or key:find("med") and 15 or 9
    local wobble = key:find("_1") and 2 or -2
    for i = 0, 2 do
      local cx = 18 + i * 14
      ellipse(img, ox, oy, cx + wobble * 0.5, 48 - tall * 0.5, 7, tall * 0.65, P.flame_1, nil)
      ellipse(img, ox, oy, cx, 49 - tall * 0.35, 4.5, tall * 0.45, P.flame_2, nil)
      ellipse(img, ox, oy, cx - wobble * 0.3, 50 - tall * 0.2, 2.5, tall * 0.25, P.flame_3, nil)
    end
  elseif key == "kettle" then
    ellipse(img, ox, oy, 30, 36, 17, 15, P.copper, o)
    ellipse(img, ox, oy, 25, 34, 6, 10, P.copper_hi, nil)
    rrect(img, ox, oy, 22, 16, 16, 6, 2, P.brass, o)
    line(img, ox, oy, 14, 36, 6, 22, P.copper_hi)
    line(img, ox, oy, 14, 38, 6, 24, P.copper)
    rrect(img, ox, oy, 45, 24, 10, 18, 3, P.clear, o)
    auto_outline(img, ox, oy, 64, 64, o)
  elseif key == "tea_glass_empty" or key == "tea_glass_full" then
    rrect(img, ox, oy, 18, 16, 28, 36, 3, P.sky_lt, o)
    if key == "tea_glass_full" then
      rect(img, ox, oy, 20, 25, 24, 25, P.tea)
      rect(img, ox, oy, 22, 25, 5, 23, P.tea_hi)
      rect(img, ox, oy, 20, 22, 24, 4, P.tea_hi)
    end
    rect(img, ox, oy, 20, 18, 3, 30, P.white)
    ellipse(img, ox, oy, 32, 53, 18, 4, P.cream, o)
  elseif key == "spoon" then
    line(img, ox, oy, 14, 48, 48, 14, P.steel_hi)
    ellipse(img, ox, oy, 16, 46, 7, 4, P.steel, o)
  elseif key == "fryer_basket" then
    rrect(img, ox, oy, 12, 20, 40, 28, 3, P.steel_dk, o)
    for y = 26, 42, 6 do line(img, ox, oy, 14, y, 50, y, P.steel_hi) end
    for x = 18, 46, 7 do line(img, ox, oy, x, 22, x, 46, P.steel_hi) end
    line(img, ox, oy, 50, 22, 60, 12, P.iron)
  elseif key == "fryer_oil" then
    rrect(img, ox, oy, 8, 14, 48, 38, 4, P.oil_dk, o)
    rrect(img, ox, oy, 10, 16, 44, 34, 3, P.oil, nil)
    for _, b in ipairs({{20,24,3},{34,28,4},{42,22,2},{26,38,3},{40,40,3}}) do
      ellipse(img, ox, oy, b[1], b[2], b[3], b[3], P.oil_hi, P.brass)
    end
  elseif key == "oven_body" or key == "oven_glow" then
    rrect(img, ox, oy, 8, 10, 48, 44, 4, P.steel, o)
    rrect(img, ox, oy, 14, 22, 36, 26, 3, (key == "oven_glow") and P.flame_1 or P.iron, o)
    if key == "oven_glow" then
      rrect(img, ox, oy, 16, 24, 32, 22, 2, P.flame_2, nil)
      rect(img, ox, oy, 18, 40, 28, 3, P.flame_3)
    end
    rect(img, ox, oy, 18, 15, 6, 4, P.brass)
    rect(img, ox, oy, 29, 15, 6, 4, P.brass)
    rect(img, ox, oy, 40, 15, 6, 4, P.brass)
  elseif key == "ful_pot" then
    ellipse(img, ox, oy, 32, 36, 19, 18, P.copper, o)
    ellipse(img, ox, oy, 26, 35, 6, 12, P.copper_hi, nil)
    ellipse(img, ox, oy, 32, 20, 12, 5, P.brass, o)
    rect(img, ox, oy, 24, 18, 16, 3, P.brass_hi)
  elseif key == "shawarma_spit" then
    rrect(img, ox, oy, 14, 52, 36, 8, 2, P.steel_dk, o)
    rect(img, ox, oy, 30, 6, 4, 48, P.steel_hi)
    ellipse(img, ox, oy, 32, 30, 14, 16, P.chicken, o)
    ellipse(img, ox, oy, 30, 26, 10, 12, P.chicken_hi, nil)
    rect(img, ox, oy, 22, 28, 18, 2, P.chicken_dk)
    rect(img, ox, oy, 24, 34, 16, 2, P.chicken_dk)
  elseif key == "shawarma_knife" then
    rrect(img, ox, oy, 8, 28, 14, 8, 2, P.wood, o)
    rrect(img, ox, oy, 21, 26, 36, 11, 1, P.steel_hi, o)
  elseif key == "baladi_open" then
    ellipse(img, ox, oy, 32, 34, 24, 14, P.bread, o)
    ellipse(img, ox, oy, 32, 32, 18, 9, P.bread_hi, P.bread_dk)
  elseif key == "fino_open" then
    rrect(img, ox, oy, 6, 22, 52, 22, 9, P.bread, o)
    rrect(img, ox, oy, 10, 25, 44, 16, 6, P.bread_hi, P.bread_dk)
  elseif key == "plate" then
    ellipse(img, ox, oy, 32, 36, 24, 12, P.cream_hi, o)
    ellipse(img, ox, oy, 32, 36, 17, 8, P.cream, P.caramel)
  elseif key == "steam_0" or key == "steam_1" then
    local shift = (key == "steam_1") and 4 or -4
    for _, x in ipairs({22, 32, 42}) do
      line(img, ox, oy, x, 46, x + shift, 34, P.cream_hi)
      line(img, ox, oy, x + shift, 34, x - shift, 22, P.white)
    end
  elseif key == "sparkle_0" or key == "sparkle_1" then
    -- Warm golden chef heart + soft aroma dots (no 4-point star)
    local lift = (key == "sparkle_1") and -3 or 0
    local r = (key == "sparkle_1") and 8 or 6
    local cx_l = 32 - r + 2
    local cx_r = 32 + r - 2
    local cy_t = 27 + lift
    ellipse(img, ox, oy, cx_l, cy_t, r + 1, r + 1, P.brass_dk, nil)
    ellipse(img, ox, oy, cx_r, cy_t, r + 1, r + 1, P.brass_dk, nil)
    for row = 0, r * 2 - 2 do
      local w = math.max(1, math.floor((r * 2 - 2 - row) * 0.92))
      rect(img, ox, oy, 32 - w - 1, cy_t + 3 + row, (w + 1) * 2, 1, P.brass_dk)
    end
    ellipse(img, ox, oy, cx_l, cy_t, r, r, P.brass_hi, nil)
    ellipse(img, ox, oy, cx_r, cy_t, r, r, P.brass_hi, nil)
    for row = 0, r * 2 - 3 do
      local w = math.max(1, math.floor((r * 2 - 3 - row) * 0.92))
      rect(img, ox, oy, 32 - w, cy_t + 2 + row, w * 2, 1, (row < 4) and P.brass_hi or P.brass)
    end
    ellipse(img, ox, oy, 32 - 4, cy_t - 1, 2, 2, P.cream_hi, nil)
    if key == "sparkle_1" then
      ellipse(img, ox, oy, 15, 19, 3, 3, P.brass_hi, nil)
      ellipse(img, ox, oy, 49, 20, 3, 3, P.cream_hi, nil)
      ellipse(img, ox, oy, 46, 44, 2, 2, P.brass, nil)
    else
      ellipse(img, ox, oy, 19, 22, 2, 2, P.cream_hi, nil)
      ellipse(img, ox, oy, 45, 24, 2, 2, P.brass_hi, nil)
    end
  elseif key == "burner_off" or key == "burner_on" then
    ellipse(img, ox, oy, 32, 36, 22, 14, P.iron, o)
    ellipse(img, ox, oy, 32, 36, 14, 9, (key == "burner_on") and P.blue_flm or P.iron_dk, P.steel)
    if key == "burner_on" then
      for a = 0, 7 do
        local ang = a * math.pi / 4
        ellipse(img, ox, oy, 32 + math.cos(ang) * 14, 36 + math.sin(ang) * 9, 2.5, 2.5, P.blue_hi, nil)
      end
    end
  elseif key == "bowl_raw" or key == "bowl_marinated" then
    ellipse(img, ox, oy, 32, 38, 20, 12, P.nile, o)
    ellipse(img, ox, oy, 32, 31, 16, 7, (key == "bowl_marinated") and P.terra_hi or P.chicken, o)
  end
end

local function build_stations_atlas()
  local cols, rows, cell = 8, 4, 64
  local spr = Sprite(cols * cell, rows * cell, ColorMode.RGB)
  local img = spr.cels[1].image
  for i, key in ipairs(STATION_KEYS) do
    local idx = i - 1
    draw_station_64(img, (idx % cols) * cell, math.floor(idx / cols) * cell, key)
  end
  save_atlas(spr, "cooking_stations_pixel")
end

-- ---------------------------------------------------------------------------
-- 5. LOADING SCREEN NILE ANIMATION (loading_nile_anim.png: 8 frames of 64x64)
-- ---------------------------------------------------------------------------
local function build_loading_anim()
  local frames, cell = 8, 64
  local spr = Sprite(frames * cell, cell, ColorMode.RGB)
  local img = spr.cels[1].image
  for f = 0, frames - 1 do
    local ox = f * cell
    local t = f / frames * math.pi * 2
    -- Warm twilight Nile sky backdrop inside soft circle frame
    rrect(img, ox, 0, 2, 2, 60, 60, 8, hex("#233b4a"), P.brass)
    -- Distant soft golden moon
    ellipse(img, ox, 0, 46, 16, 6, 6, P.brass_hi, nil)
    -- Subtle Nile horizon water band
    rect(img, ox, 0, 3, 30, 58, 12, P.nile_dk)
    rect(img, ox, 0, 3, 30, 58, 2, P.nile_hi)
    -- Animated golden shimmer ripples
    for r = 0, 3 do
      local rx = 8 + ((r * 13 + f * 3) % 44)
      rect(img, ox, 0, rx, 33 + r * 2, 6, 1, P.brass_hi)
    end
    -- Stone Nile balustrade ledge
    rect(img, ox, 0, 3, 42, 58, 19, P.sand_lo)
    rect(img, ox, 0, 3, 42, 58, 3, P.cream)
    rect(img, ox, 0, 3, 45, 58, 2, P.caramel)
    -- Classic Egyptian tea glass resting on balustrade
    ellipse(img, ox, 0, 28, 49, 13, 3.5, P.cream, P.outline)
    rrect(img, ox, 0, 20, 27, 16, 21, 2, P.sky_lt, P.outline)
    rect(img, ox, 0, 22, 33, 12, 13, P.tea)
    rect(img, ox, 0, 23, 33, 3, 12, P.tea_hi)
    rect(img, ox, 0, 22, 31, 12, 2, P.tea_hi)
    rect(img, ox, 0, 22, 29, 2, 16, P.white)
    -- Little brass spoon peeking out
    line(img, ox, 0, 31, 35, 35, 22, P.brass_hi)
    -- Smooth rising steam animation
    for s = 0, 2 do
      local sp = ((f / frames) + s * 0.33) % 1.0
      local sy = math.floor(25 - sp * 16)
      local sx = math.floor(24 + s * 4 + math.sin(sp * math.pi * 2 + t) * 2.0)
      local alpha = math.floor(math.sin(sp * math.pi) * 220)
      if alpha > 20 then
        rect(img, ox, 0, sx, sy, 2, 2, Color{ r = 255, g = 248, b = 230, a = alpha })
      end
    end
  end
  save_atlas(spr, "loading_nile_anim")
end

-- ---------------------------------------------------------------------------
-- 6. MANIFEST EXPORT
-- ---------------------------------------------------------------------------
local function write_manifest()
  local lines = {}
  local function push(s) lines[#lines + 1] = s end
  push("{")
  push('  "version": 1,')
  push('  "items_atlas": "res://assets/ui/pixel/items_pixel_atlas.png",')
  push('  "frames_atlas": "res://assets/ui/pixel/frames_9slice_pixel.png",')
  push('  "hud_atlas": "res://assets/ui/pixel/hud_ui_pixel_atlas.png",')
  push('  "stations_atlas": "res://assets/ui/pixel/cooking_stations_pixel.png",')
  push('  "loading_anim": "res://assets/ui/pixel/loading_nile_anim.png",')
  push('  "loading_frames": 8,')
  push('  "loading_frame_size": [64, 64],')
  push('  "frame_cell": [48, 48],')
  push('  "frame_columns": 5,')
  push('  "items": {')
  for i, id in ipairs(ITEM_IDS) do
    local idx = i - 1
    local comma = (i < #ITEM_IDS) and "," or ""
    push(string.format('    "%s": [%d, %d, 32, 32]%s', json_escape(id), (idx % 8) * 32, math.floor(idx / 8) * 32, comma))
  end
  push('  },')
  push('  "foods": {')
  for i, id in ipairs(FOOD_IDS) do
    local idx = i - 1
    local comma = (i < #FOOD_IDS) and "," or ""
    push(string.format('    "%s": [%d, 256, 32, 32]%s', json_escape(id), idx * 32, comma))
  end
  push('  },')
  push('  "hud": {')
  for i, key in ipairs(HUD_KEYS) do
    local idx = i - 1
    local comma = (i < #HUD_KEYS) and "," or ""
    push(string.format('    "%s": [%d, %d, 24, 24]%s', json_escape(key), (idx % 8) * 24, math.floor(idx / 8) * 24, comma))
  end
  push('  },')
  push('  "stations": {')
  for i, key in ipairs(STATION_KEYS) do
    local idx = i - 1
    local comma = (i < #STATION_KEYS) and "," or ""
    push(string.format('    "%s": [%d, %d, 64, 64]%s', json_escape(key), (idx % 8) * 64, math.floor(idx / 8) * 64, comma))
  end
  push('  }')
  push("}")
  local f = assert(io.open(OUT_DIR .. "pixel_atlas_manifest.json", "w"))
  f:write(table.concat(lines, "\n") .. "\n")
  f:close()
  print("MANIFEST_EXPORTED " .. OUT_DIR .. "pixel_atlas_manifest.json")
end

build_frames()
build_hud_icons()
build_items_atlas()
build_stations_atlas()
build_loading_anim()
write_manifest()
