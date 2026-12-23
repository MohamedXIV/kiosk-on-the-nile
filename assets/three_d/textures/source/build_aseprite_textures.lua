-- Painterly / Noio-inspired Aseprite Lua texture generator for Kiosk on the Nile (#76).
-- Principles:
--   1. ZERO per-pixel confetti noise and ZERO repeating floating blobs.
--   2. Uniform 16 px/m texel density across all world surfaces (64x64 = 4m, 32x32 = 2m).
--   3. 90%+ calm resting base tone; detail lives at structural edges, subtle
--      slab/plank value shifts, longitudinal road wear, and seamless flowing water waves.
--
-- Run:
--   aseprite -b --script assets/three_d/textures/source/build_aseprite_textures.lua

local SRC_DIR = "assets/three_d/textures/source/"
local OUT_DIR = "assets/three_d/textures/"

local function hex(h)
  h = h:gsub("#", "")
  return Color{
    r = tonumber(h:sub(1, 2), 16),
    g = tonumber(h:sub(3, 4), 16),
    b = tonumber(h:sub(5, 6), 16),
    a = 255,
  }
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
  spr:saveAs(SRC_DIR .. base_name .. ".aseprite")
  spr:saveCopyAs(OUT_DIR .. base_name .. ".png")
  print("ASEPRITE_EXPORTED " .. base_name .. " (" .. spr.width .. "x" .. spr.height .. ")")
  spr:close()
end

-- ---------------------------------------------------------------------------
-- 1. Quiet Cairo Limestone Pavement (64x64 = 4m x 4m -> 16 px/m, 2m slabs)
--    Clean flat stone slabs with gentle per-slab tone shift & crisp sunlit bevels.
-- ---------------------------------------------------------------------------
local function build_pavement()
  local spr, L = make_sprite(64, 64, { "Base", "EdgeWear", "Seams" })
  local tones = { hex("#968b76"), hex("#918671"), hex("#8e836e"), hex("#998e79") }
  local seam = hex("#817663")
  local bevel = hex("#a19681")
  local corner_ao = hex("#887d69")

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
          if dy == 0 or dx == 0 then
            L.Seams:drawPixel(px, py, seam)
          elseif (dy == 1 and dx > 1 and dx < 30) or (dx == 1 and dy > 1 and dy < 30) then
            L.Seams:drawPixel(px, py, bevel)
          elseif (dy >= 29 and dx >= 29) or (dy == 31 and dx > 2 and dx < 30) or (dx == 31 and dy > 2 and dy < 30) then
            L.EdgeWear:drawPixel(px, py, corner_ao)
          end
        end
      end
    end
  end
  save_both(spr, "pavement_limestone")
end

-- ---------------------------------------------------------------------------
-- 2. Calm Weathered Asphalt Road (64x64 = 4m x 4m -> 16 px/m)
--    Smooth matte slate with subtle longitudinal tire-wear bands (zero dots).
-- ---------------------------------------------------------------------------
local function build_asphalt()
  local spr, L = make_sprite(64, 64, { "Base", "TireBands" })
  local base = hex("#454a4d")
  local worn = hex("#4a4f52")
  local dark = hex("#404548")
  fill_rect(L.Base, 0, 0, 64, 64, base)

  -- Subtle continuous longitudinal bands running along road axis (+X)
  for y = 0, 63 do
    for x = 0, 63 do
      local wave = math.sin(x * 2 * math.pi / 64.0) * 1.4
      local wy = (y + wave) % 64
      if (wy >= 10 and wy <= 20) or (wy >= 42 and wy <= 52) then
        L.TireBands:drawPixel(x, y, worn)
      elseif (wy >= 28 and wy <= 34) then
        L.TireBands:drawPixel(x, y, dark)
      end
    end
  end
  save_both(spr, "asphalt_road")
end

-- ---------------------------------------------------------------------------
-- 3. Serene Flowing Nile Water (64x64 = 4m x 4m -> 16 px/m)
--    Seamless sinusoidal current ribbons with very low contrast — zero polka-dots!
-- ---------------------------------------------------------------------------
local function build_nile_water()
  local spr, L = make_sprite(64, 64, { "Base", "Currents", "Sheen" })
  local base = hex("#2e5c66")
  local soft_hi = hex("#33646f")
  local soft_lo = hex("#29555f")
  local sheen = hex("#3b6f79")
  fill_rect(L.Base, 0, 0, 64, 64, base)

  local two_pi = 2.0 * math.pi
  for y = 0, 63 do
    for x = 0, 63 do
      local u = x / 64.0
      local v = y / 64.0
      -- Smoothly wrapping dual-harmonic Nile current field
      local f = math.sin(two_pi * (v * 2.0 + 0.12 * math.sin(two_pi * u)))
              + 0.45 * math.sin(two_pi * (v * 3.0 - u + 0.25))
      if f > 0.88 then
        L.Sheen:drawPixel(x, y, sheen)
      elseif f > 0.30 then
        L.Currents:drawPixel(x, y, soft_hi)
      elseif f < -0.55 then
        L.Currents:drawPixel(x, y, soft_lo)
      end
    end
  end
  save_both(spr, "nile_water")
end

-- ---------------------------------------------------------------------------
-- 4. Egyptian Balat Kiosk Floor (32x32 = 2m x 2m -> 16 px/m, 0.5m tiles)
-- ---------------------------------------------------------------------------
local function build_kiosk_floor()
  local spr, L = make_sprite(32, 32, { "Tiles", "Grout" })
  local tile_a = hex("#b3a084")
  local tile_b = hex("#a38f73")
  local grout = hex("#8f7c63")
  local highlight = hex("#baa88c")

  for ty = 0, 3 do
    for tx = 0, 3 do
      local col = ((tx + ty) % 2 == 0) and tile_a or tile_b
      local x0, y0 = tx * 8, ty * 8
      fill_rect(L.Tiles, x0, y0, 8, 8, col)
      for i = 0, 7 do
        L.Grout:drawPixel(x0 + i, y0, grout)
        L.Grout:drawPixel(x0, y0 + i, grout)
      end
      if (tx + ty) % 2 == 0 then
        fill_rect(L.Tiles, x0 + 2, y0 + 2, 3, 2, highlight)
      end
    end
  end
  save_both(spr, "kiosk_floor_tiles")
end

-- ---------------------------------------------------------------------------
-- 5. Smooth Cairo Lime-Plaster Wall (64x64 = 4m x 4m -> 16 px/m)
--    Clean warm cream plaster with subtle horizontal plaster-coat value bands.
-- ---------------------------------------------------------------------------
local function build_wall_plaster()
  local spr, L = make_sprite(64, 64, { "Base", "Coats" })
  local base = hex("#d6cab0")
  local warm = hex("#dcd0b6")
  local cool = hex("#cfc2a7")
  fill_rect(L.Base, 0, 0, 64, 64, base)
  local two_pi = 2.0 * math.pi
  for y = 0, 63 do
    for x = 0, 63 do
      local f = math.sin(two_pi * (y / 64.0 + 0.08 * math.sin(two_pi * x / 64.0)))
      if f > 0.55 then
        L.Coats:drawPixel(x, y, warm)
      elseif f < -0.55 then
        L.Coats:drawPixel(x, y, cool)
      end
    end
  end
  save_both(spr, "kiosk_wall_plaster")
end

-- ---------------------------------------------------------------------------
-- 6. Egyptian Kiosk Painted Teal Paneling (64x64 = 4m x 4m -> 16 px/m)
--    Clean wide vertical planks with alternating subtle plank tones (zero blobs).
-- ---------------------------------------------------------------------------
local function build_wall_teal()
  local spr, L = make_sprite(64, 64, { "Base", "Planks" })
  local plank_a = hex("#2f6864")
  local plank_b = hex("#2c625e")
  local hi = hex("#37736e")
  local groove = hex("#23504d")

  for p = 0, 7 do
    local x0 = p * 8
    local col = (p % 2 == 0) and plank_a or plank_b
    fill_rect(L.Base, x0, 0, 8, 64, col)
    fill_rect(L.Planks, x0, 0, 1, 64, groove)
    fill_rect(L.Planks, x0 + 1, 0, 1, 64, hi)
  end
  save_both(spr, "kiosk_wall_teal")
end

-- ---------------------------------------------------------------------------
-- 7. Corrugated Painted Metal Roof (64x64 = 4m x 4m -> 16 px/m)
-- ---------------------------------------------------------------------------
local function build_roof_corrugated()
  local spr, L = make_sprite(64, 64, { "Base", "Ridges" })
  local mid = hex("#3b6662")
  local hi = hex("#45746f")
  local dark = hex("#2e5350")
  fill_rect(L.Base, 0, 0, 64, 64, mid)
  for x = 0, 63 do
    local m = x % 4
    if m == 0 then
      fill_rect(L.Ridges, x, 0, 1, 64, dark)
    elseif m == 1 then
      fill_rect(L.Ridges, x, 0, 1, 64, hi)
    end
  end
  fill_rect(L.Ridges, 0, 31, 64, 1, dark)
  save_both(spr, "kiosk_roof_corrugated")
end

-- ---------------------------------------------------------------------------
-- 8. Hand-Painted Egyptian Kiosk Signboard "كشك النيل" (128x32)
-- ---------------------------------------------------------------------------
local function build_kiosk_sign_ar()
  local spr, L = make_sprite(128, 32, { "Board", "Border", "Lettering" })
  local bg = hex("#e2d6ba")
  local frame_dark = hex("#4d331f")
  local teal = hex("#245956")
  local accent = hex("#a84630")

  fill_rect(L.Board, 0, 0, 128, 32, bg)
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

  local function bar(x, y, w, h, col)
    fill_rect(L.Lettering, x, y, w, h, col or teal)
  end

  -- Right word: "كشك"
  bar(103, 9, 8, 2)
  bar(101, 11, 4, 2)
  bar(109, 11, 2, 9)
  bar(101, 19, 10, 2)
  bar(88, 19, 13, 2)
  bar(98, 14, 2, 5)
  bar(94, 14, 2, 5)
  bar(90, 14, 2, 5)
  bar(91, 10, 2, 2, accent)
  bar(95, 10, 2, 2, accent)
  bar(93, 8, 2, 2, accent)
  bar(86, 10, 2, 10)
  bar(77, 19, 11, 2)
  bar(77, 15, 2, 5)
  bar(81, 13, 3, 2, accent)

  -- Left word: "النيل"
  bar(64, 9, 2, 12)
  bar(59, 9, 2, 11)
  bar(54, 19, 7, 2)
  bar(52, 15, 2, 5)
  bar(47, 19, 7, 2)
  bar(52, 11, 2, 2, accent)
  bar(45, 15, 2, 5)
  bar(38, 19, 9, 2)
  bar(43, 23, 2, 2, accent)
  bar(47, 23, 2, 2, accent)
  bar(36, 9, 2, 13)
  bar(28, 21, 10, 2)
  bar(28, 16, 2, 6)
  bar(22, 24, 90, 1, accent)

  save_both(spr, "kiosk_sign_ar")
end

build_pavement()
build_asphalt()
build_nile_water()
build_kiosk_floor()
build_wall_plaster()
build_wall_teal()
build_roof_corrugated()
build_kiosk_sign_ar()
print("ALL_ASEPRITE_TEXTURES_V3_DONE")
