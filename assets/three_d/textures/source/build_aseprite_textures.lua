-- Procedural Aseprite Lua texture generator for Kiosk on the Nile (Issue #76).
-- Produces editable multi-layer .aseprite source files and exports crisp pixel-art
-- .png textures designed for low-res 3D (640x315 nearest-filtered GL Compatibility).
--
-- Run:
--   aseprite -b --script assets/three_d/textures/source/build_aseprite_textures.lua

local SRC_DIR = "assets/three_d/textures/source/"
local OUT_DIR = "assets/three_d/textures/"

-- Deterministic PRNG (LCG) so every texture rebuild is 100% reproducible.
local rng_state = 7609
local function seed(s)
  rng_state = s
end
local function rand()
  rng_state = (rng_state * 1103515245 + 12345) % 2147483648
  return rng_state / 2147483648.0
end
local function rand_int(lo, hi)
  return lo + math.floor(rand() * (hi - lo + 1))
end

local function hex(h)
  h = h:gsub("#", "")
  local r = tonumber(h:sub(1, 2), 16)
  local g = tonumber(h:sub(3, 4), 16)
  local b = tonumber(h:sub(5, 6), 16)
  return Color{ r = r, g = g, b = b, a = 255 }
end

local function make_sprite(w, h, layers)
  local spr = Sprite(w, h, ColorMode.RGB)
  spr.layers[1].name = layers[1]
  local imgs = {}
  imgs[layers[1]] = spr.cels[1].image
  for i = 2, #layers do
    local lyr = spr:newLayer()
    lyr.name = layers[i]
    local cel = spr:newCel(lyr, 1)
    imgs[layers[i]] = cel.image
  end
  return spr, imgs
end

local function fill_rect(img, x0, y0, w, h, col)
  local iw, ih = img.width, img.height
  for y = y0, y0 + h - 1 do
    if y >= 0 and y < ih then
      for x = x0, x0 + w - 1 do
        if x >= 0 and x < iw then
          img:drawPixel(x, y, col)
        end
      end
    end
  end
end

local function save_both(spr, base_name)
  local ase_path = SRC_DIR .. base_name .. ".aseprite"
  local png_path = OUT_DIR .. base_name .. ".png"
  spr:saveAs(ase_path)
  spr:saveCopyAs(png_path)
  print("ASEPRITE_EXPORTED " .. base_name .. " (" .. spr.width .. "x" .. spr.height .. ")")
  spr:close()
end

-- ---------------------------------------------------------------------------
-- 1. Warm Cairo Limestone Corniche Pavement (64x64, seamless 2x2 staggered)
-- ---------------------------------------------------------------------------
local function build_pavement()
  seed(1001)
  local spr, L = make_sprite(64, 64, { "Base", "Grain", "Seams" })
  local tones = { hex("#938771"), hex("#8c806b"), hex("#867b66"), hex("#978b75") }
  local speck_hi = hex("#a39780")
  local speck_lo = hex("#7a6f5c")
  local seam = hex("#736957")
  local bevel = hex("#9f937c")

  -- 2x2 staggered limestone slabs (each 32x32 px)
  for row = 0, 1 do
    local y0 = row * 32
    local x_off = (row == 1) and 16 or 0
    for col_i = -1, 2 do
      local x0 = col_i * 32 + x_off
      local tone = tones[((row * 2 + col_i) % #tones) + 1]
      for dy = 0, 31 do
        for dx = 0, 31 do
          local px = (x0 + dx) % 64
          local py = (y0 + dy) % 64
          L.Base:drawPixel(px, py, tone)
          -- Subtle top/left sunlit edge & soft bottom/right mortar (low contrast = zero moire!)
          if dy == 0 or dx == 0 then
            L.Seams:drawPixel(px, py, seam)
          elseif dy == 1 or dx == 1 then
            if (px + py) % 2 == 0 then
              L.Seams:drawPixel(px, py, bevel)
            end
          end
        end
      end
    end
  end

  -- Fine warm sandstone pixel grain
  for y = 0, 63 do
    for x = 0, 63 do
      local r = rand()
      if r < 0.08 then
        L.Grain:drawPixel(x, y, speck_hi)
      elseif r < 0.16 then
        L.Grain:drawPixel(x, y, speck_lo)
      end
    end
  end
  save_both(spr, "pavement_limestone")
end

-- ---------------------------------------------------------------------------
-- 2. Weathered Cairo Asphalt Road (64x64, seamless)
-- ---------------------------------------------------------------------------
local function build_asphalt()
  seed(2002)
  local spr, L = make_sprite(64, 64, { "Base", "Aggregate", "Dust" })
  local base = hex("#3e4346")
  local dark = hex("#34393c")
  local light = hex("#4c5153")
  local dust = hex("#5b5950")
  fill_rect(L.Base, 0, 0, 64, 64, base)
  for y = 0, 63 do
    for x = 0, 63 do
      local r = rand()
      if r < 0.14 then
        L.Aggregate:drawPixel(x, y, dark)
      elseif r < 0.24 then
        L.Aggregate:drawPixel(x, y, light)
      elseif r < 0.28 then
        L.Dust:drawPixel(x, y, dust)
      end
    end
  end
  save_both(spr, "asphalt_road")
end

-- ---------------------------------------------------------------------------
-- 3. Nile River Water (64x64, seamless pixel ripples & golden-hour glints)
-- ---------------------------------------------------------------------------
local function build_nile_water()
  seed(3003)
  local spr, L = make_sprite(64, 64, { "Base", "Ripples", "Glints" })
  local deep = hex("#26505c")
  local mid = hex("#2c5a66")
  local crest = hex("#3b6e78")
  local warm = hex("#6c8e88")
  fill_rect(L.Base, 0, 0, 64, 64, deep)

  -- Soft horizontal current bands
  for y = 0, 63 do
    if (y % 8 == 2) or (y % 8 == 3) then
      for x = 0, 63 do
        if rand() < 0.65 then
          L.Base:drawPixel(x, y, mid)
        end
      end
    end
  end

  -- Staggered hand-crafted pixel wave streaks
  for i = 1, 22 do
    local x0 = rand_int(0, 63)
    local y0 = rand_int(0, 63)
    local len = rand_int(4, 13)
    local is_warm = (i % 4 == 0)
    for dx = 0, len - 1 do
      local px = (x0 + dx) % 64
      if is_warm and dx >= 1 and dx <= len - 2 then
        L.Glints:drawPixel(px, y0, warm)
      else
        L.Ripples:drawPixel(px, y0, crest)
      end
    end
  end
  save_both(spr, "nile_water")
end

-- ---------------------------------------------------------------------------
-- 4. Egyptian Terrazzo / Balat Kiosk Interior Floor (32x32, seamless)
-- ---------------------------------------------------------------------------
local function build_kiosk_floor()
  seed(4004)
  local spr, L = make_sprite(32, 32, { "Tiles", "Speckle", "Grout" })
  local tile_a = hex("#b09c80")
  local tile_b = hex("#968065")
  local grout = hex("#7a6852")
  local chip_hi = hex("#c7b59a")
  local chip_lo = hex("#806c56")

  for ty = 0, 1 do
    for tx = 0, 1 do
      local col = ((tx + ty) % 2 == 0) and tile_a or tile_b
      local x0, y0 = tx * 16, ty * 16
      fill_rect(L.Tiles, x0, y0, 16, 16, col)
      -- Subtle 1px grout border
      for i = 0, 15 do
        L.Grout:drawPixel(x0 + i, y0, grout)
        L.Grout:drawPixel(x0, y0 + i, grout)
      end
    end
  end
  -- Terrazzo mosaic chips
  for y = 0, 31 do
    for x = 0, 31 do
      local r = rand()
      if r < 0.06 then
        L.Speckle:drawPixel(x, y, chip_hi)
      elseif r < 0.12 then
        L.Speckle:drawPixel(x, y, chip_lo)
      end
    end
  end
  save_both(spr, "kiosk_floor_tiles")
end

-- ---------------------------------------------------------------------------
-- 5. Warm Cairo Lime-Plaster Wall (64x64, seamless)
-- ---------------------------------------------------------------------------
local function build_wall_plaster()
  seed(5005)
  local spr, L = make_sprite(64, 64, { "Base", "Stucco", "Patina" })
  local base = hex("#d2c6ab")
  local hi = hex("#ddd2b8")
  local lo = hex("#c2b599")
  local stain = hex("#b5a688")
  fill_rect(L.Base, 0, 0, 64, 64, base)
  for y = 0, 63 do
    for x = 0, 63 do
      local r = rand()
      if r < 0.10 then
        L.Stucco:drawPixel(x, y, hi)
      elseif r < 0.22 then
        L.Stucco:drawPixel(x, y, lo)
      elseif r < 0.25 then
        L.Patina:drawPixel(x, y, stain)
      end
    end
  end
  save_both(spr, "kiosk_wall_plaster")
end

-- ---------------------------------------------------------------------------
-- 6. Egyptian Kiosk Painted Teal Paneling (64x64, seamless vertical planks)
-- ---------------------------------------------------------------------------
local function build_wall_teal()
  seed(6006)
  local spr, L = make_sprite(64, 64, { "Base", "Planks", "Weathering" })
  local base = hex("#2e6662")
  local hi = hex("#397671")
  local groove = hex("#1e4644")
  local wear = hex("#4d695f")
  fill_rect(L.Base, 0, 0, 64, 64, base)

  -- Vertical tongue-and-groove wooden/metal planks every 8 px
  for x = 0, 63 do
    if x % 8 == 0 then
      fill_rect(L.Planks, x, 0, 1, 64, groove)
    elseif x % 8 == 1 then
      fill_rect(L.Planks, x, 0, 1, 64, hi)
    end
  end
  -- Subtle paint grain & weathered lower dust patina
  for y = 0, 63 do
    for x = 0, 63 do
      local r = rand()
      if y > 52 and r < 0.22 then
        L.Weathering:drawPixel(x, y, wear)
      elseif r < 0.06 then
        L.Weathering:drawPixel(x, y, hi)
      elseif r < 0.10 then
        L.Weathering:drawPixel(x, y, groove)
      end
    end
  end
  save_both(spr, "kiosk_wall_teal")
end

-- ---------------------------------------------------------------------------
-- 7. Corrugated Painted Metal Roof (64x64, seamless)
-- ---------------------------------------------------------------------------
local function build_roof_corrugated()
  seed(7007)
  local spr, L = make_sprite(64, 64, { "Base", "Ridges", "Patina" })
  local mid = hex("#3a6561")
  local hi = hex("#4c7b76")
  local dark = hex("#254543")
  local dust = hex("#7d6c56")
  fill_rect(L.Base, 0, 0, 64, 64, mid)
  for x = 0, 63 do
    local m = x % 4
    if m == 0 then
      fill_rect(L.Ridges, x, 0, 1, 64, dark)
    elseif m == 1 then
      fill_rect(L.Ridges, x, 0, 1, 64, hi)
    end
  end
  -- Horizontal lap seam + subtle Cairo roof dust specks
  fill_rect(L.Patina, 0, 31, 64, 1, dark)
  for y = 0, 63 do
    for x = 0, 63 do
      if rand() < 0.04 then
        L.Patina:drawPixel(x, y, dust)
      end
    end
  end
  save_both(spr, "kiosk_roof_corrugated")
end

-- ---------------------------------------------------------------------------
-- 8. Hand-Painted Egyptian Kiosk Signboard "كشك النيل" (128x32)
-- ---------------------------------------------------------------------------
local function build_kiosk_sign_ar()
  seed(8008)
  local spr, L = make_sprite(128, 32, { "Board", "Border", "Lettering" })
  local bg = hex("#e2d6ba")
  local bg_alt = hex("#d8cbb0")
  local frame_dark = hex("#4d331f")
  local teal = hex("#245956")
  local accent = hex("#a84630")

  -- Vintage cream painted board with subtle grain
  fill_rect(L.Board, 0, 0, 128, 32, bg)
  for y = 0, 31 do
    for x = 0, 127 do
      if rand() < 0.08 then
        L.Board:drawPixel(x, y, bg_alt)
      end
    end
  end

  -- Double decorative border + terracotta corner diamonds
  fill_rect(L.Border, 0, 0, 128, 2, frame_dark)
  fill_rect(L.Border, 0, 30, 128, 2, frame_dark)
  fill_rect(L.Border, 0, 0, 2, 32, frame_dark)
  fill_rect(L.Border, 126, 0, 2, 32, frame_dark)
  fill_rect(L.Border, 4, 4, 120, 1, teal)
  fill_rect(L.Border, 4, 27, 120, 1, teal)
  fill_rect(L.Border, 4, 4, 1, 24, teal)
  fill_rect(L.Border, 123, 4, 1, 24, teal)
  for _, p in ipairs({ {6,6}, {118,6}, {6,22}, {118,22} }) do
    fill_rect(L.Border, p[1], p[2], 4, 4, accent)
  end

  -- Crisp pixel-art Arabic calligraphy: "كشك النيل" (right-to-left, 2px strokes)
  local function bar(x, y, w, h, col)
    fill_rect(L.Lettering, x, y, w, h, col or teal)
  end

  -- Right word: "كشك" (x = 76..112, baseline y = 19)
  -- ك (initial kaf: top diagonal stroke + right vertical stem into baseline): x = 101..111
  bar(103, 9, 8, 2)
  bar(101, 11, 4, 2)
  bar(109, 11, 2, 9)
  bar(101, 19, 10, 2)
  -- ش (medial sheen): x = 88..100 + 3 dots above
  bar(88, 19, 13, 2)
  bar(98, 14, 2, 5)
  bar(94, 14, 2, 5)
  bar(90, 14, 2, 5)
  bar(91, 10, 2, 2, accent)
  bar(95, 10, 2, 2, accent)
  bar(93, 8, 2, 2, accent)
  -- ك (final kaf): x = 76..88
  bar(86, 10, 2, 10)
  bar(77, 19, 11, 2)
  bar(77, 15, 2, 5)
  bar(81, 13, 3, 2, accent) -- hamza-like mark inside kaf

  -- Left word: "النيل" (x = 20..68, baseline y = 19)
  -- ا (alef): x = 64..66
  bar(64, 9, 2, 12)
  -- ل (lam): x = 57..61
  bar(59, 9, 2, 11)
  bar(54, 19, 7, 2)
  -- ن (noon) + dot: x = 48..54
  bar(52, 15, 2, 5)
  bar(47, 19, 7, 2)
  bar(52, 11, 2, 2, accent)
  -- ي (ya) + 2 dots below: x = 40..47
  bar(45, 15, 2, 5)
  bar(38, 19, 9, 2)
  bar(43, 23, 2, 2, accent)
  bar(47, 23, 2, 2, accent)
  -- ل (final lam with deep bowl): x = 26..38
  bar(36, 9, 2, 13)
  bar(28, 21, 10, 2)
  bar(28, 16, 2, 6)

  -- Decorative terracotta underline swoosh
  bar(22, 24, 90, 1, accent)

  save_both(spr, "kiosk_sign_ar")
end

-- Execute all texture builders
build_pavement()
build_asphalt()
build_nile_water()
build_kiosk_floor()
build_wall_plaster()
build_wall_teal()
build_roof_corrugated()
build_kiosk_sign_ar()
print("ALL_ASEPRITE_TEXTURES_DONE")
