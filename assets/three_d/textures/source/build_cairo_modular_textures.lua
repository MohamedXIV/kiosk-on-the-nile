-- Cairo Modular Room & Building Kit — Aseprite Lua Texture Generator (v2)
-- Fixes per owner visual review:
--   1. Aged off-white baladi tiles upgraded to 128x128 (8m x 8m) with softer contrast,
--      muted aged warmth (never brand-new bright white), and multi-tile tonal drift
--      so repetition disappears across the terrace.
--   2. Interior & exterior Cairo lime plaster upgraded to 128x128 seamless hand-troweled
--      stucco with ZERO vertical/grid seams.
--   3. Added transparent cairo_imperfections_decal.png (2x2 alpha decal atlas) for
--      organic terrace dust/water stains and aged interior plaster patina.
--
-- Run:
--   aseprite -b --script assets/three_d/textures/source/build_cairo_modular_textures.lua

local SRC_DIR = "assets/three_d/textures/source/"
local OUT_DIR = "assets/three_d/textures/"

local function hex(h, a)
  h = h:gsub("#", "")
  return Color{
    r = tonumber(h:sub(1, 2), 16),
    g = tonumber(h:sub(3, 4), 16),
    b = tonumber(h:sub(5, 6), 16),
    a = a or 255,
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

local function clamp(v, lo, hi)
  if v < lo then return lo end
  if v > hi then return hi end
  return v
end

local function rgb_col(r, g, b, a)
  return Color{
    r = math.floor(clamp(r, 0, 255)),
    g = math.floor(clamp(g, 0, 255)),
    b = math.floor(clamp(b, 0, 255)),
    a = math.floor(clamp(a or 255, 0, 255)),
  }
end

local function tile_hash(x, y)
  local n = (x * 374761393 + y * 668265263) % 2147483647
  n = ((n * 1274126177) % 2147483647)
  return (n % 1000) / 1000.0
end

local function save_both(spr, base_name)
  spr:saveAs(SRC_DIR .. base_name .. ".aseprite")
  spr:saveCopyAs(OUT_DIR .. base_name .. ".png")
  print("ASEPRITE_EXPORTED " .. base_name .. " (" .. spr.width .. "x" .. spr.height .. ")")
  spr:close()
end

-- ---------------------------------------------------------------------------
-- 1. Aged Off-White Baladi Floor Tiles (128x128 = 8m x 8m -> 16x16 tiles of 0.5m)
--    Muted weathered limestone/ivory cement tiles with organic multi-tile drift,
--    soft low-contrast grout (no jarring grid), and subtle age/wear patches.
-- ---------------------------------------------------------------------------
local function build_baladi_tile_white()
  local spr, L = make_sprite(128, 128, { "Base", "AgeDrift", "SoftGrout" })
  local tile_px = 8
  local grout_base_r, grout_base_g, grout_base_b = 166, 157, 143

  for ty = 0, 15 do
    for tx = 0, 15 do
      local h1 = tile_hash(tx, ty)
      local h2 = tile_hash(tx + 31, ty + 17)
      -- Smooth low-frequency sun/dust drift across the 8m span so no 0.5m grid repeats
      local drift = math.sin(tx * 2 * math.pi / 16.0) * 5.0
                  + math.cos(ty * 2 * math.pi / 16.0) * 4.5
                  + math.sin((tx + ty) * 2 * math.pi / 16.0) * 3.5
      local tile_var = (h1 - 0.5) * 10.0
      local warm_shift = (h2 - 0.5) * 4.0

      local br = 205 + drift + tile_var + warm_shift
      local bg = 198 + drift + tile_var
      local bb = 184 + drift + tile_var - warm_shift

      local base_col = rgb_col(br, bg, bb)
      local worn_col = rgb_col(br - 9, bg - 9, bb - 10)
      local hi_col = rgb_col(br + 5, bg + 5, bb + 4)
      local grout_col = rgb_col(grout_base_r + drift * 0.6, grout_base_g + drift * 0.6, grout_base_b + drift * 0.6)

      local x0 = tx * tile_px
      local y0 = ty * tile_px
      for dy = 0, tile_px - 1 do
        for dx = 0, tile_px - 1 do
          local px = x0 + dx
          local py = y0 + dy
          L.Base:drawPixel(px, py, base_col)

          -- Soft aged grout on top/left edge (breaks subtly on worn tiles)
          if dx == 0 or dy == 0 then
            if not (h2 > 0.72 and ((dx == 0 and dy == 4) or (dy == 0 and dx == 4))) then
              L.SoftGrout:drawPixel(px, py, grout_col)
            end
          elseif (dx == 1 and dy == 1) then
            L.SoftGrout:drawPixel(px, py, hi_col)
          end
        end
      end

      -- Occasional gentle worn corner / dust smudge on ~25% of tiles
      if h1 < 0.24 then
        local cx = x0 + 2 + math.floor(h2 * 4)
        local cy = y0 + 2 + math.floor(h1 * 12) % 4
        L.AgeDrift:drawPixel(cx, cy, worn_col)
        L.AgeDrift:drawPixel(cx + 1, cy, worn_col)
        L.AgeDrift:drawPixel(cx, cy + 1, worn_col)
      end
    end
  end
  save_both(spr, "baladi_tile_white")
end

-- ---------------------------------------------------------------------------
-- 2. Seamless Aged Cairo Interior Lime Plaster (128x128 = 8m x 8m)
--    Warm aged off-white / sunlit cream plaster with gentle hand-trowel clouds,
--    ZERO vertical seams and ZERO repeating grid artifacts.
-- ---------------------------------------------------------------------------
local function build_cairo_plaster_interior()
  local spr, L = make_sprite(128, 128, { "Base", "TrowelClouds", "SubtlePatina" })

  for y = 0, 127 do
    for x = 0, 127 do
      local u = x * 2 * math.pi / 128.0
      local v = y * 2 * math.pi / 128.0
      local cloud = math.sin(u * 2.0 + math.cos(v * 2.0) * 1.1) * 4.5
                  + math.cos(v * 3.0 - math.sin(u * 2.0) * 0.9) * 3.5
                  + math.sin((u - v) * 4.0) * 2.0
      local br = 212 + cloud
      local bg = 202 + cloud * 0.95
      local bb = 183 + cloud * 0.85
      L.Base:drawPixel(x, y, rgb_col(br, bg, bb))

      -- Subtle trowel brush stroke highlight/shadow (seamless periodic)
      local stroke = math.sin(u * 5.0 + v * 2.0) * math.cos(v * 6.0 - u)
      if stroke > 0.62 then
        L.TrowelClouds:drawPixel(x, y, rgb_col(br + 5, bg + 4, bb + 3))
      elseif stroke < -0.65 then
        L.SubtlePatina:drawPixel(x, y, rgb_col(br - 7, bg - 7, bb - 6))
      end
    end
  end
  save_both(spr, "cairo_plaster_interior")
end

-- ---------------------------------------------------------------------------
-- 3. Seamless Beautified Cairo Exterior Building Plaster (128x128 = 8m x 8m)
--    Warm heritage Zamalek/Heliopolis sun-baked sandstone-cream lime plaster
--    with gentle stucco variation and ZERO harsh course seams or red brick.
-- ---------------------------------------------------------------------------
local function build_cairo_plaster_exterior()
  local spr, L = make_sprite(128, 128, { "Base", "SunWarmth", "SoftWeather" })

  for y = 0, 127 do
    for x = 0, 127 do
      local u = x * 2 * math.pi / 128.0
      local v = y * 2 * math.pi / 128.0
      local stucco = math.sin(u * 2.0 + math.sin(v * 3.0)) * 5.0
                   + math.cos(v * 2.0 + math.cos(u * 3.0)) * 4.0
                   + math.sin((u + v) * 5.0) * 2.0
      local br = 198 + stucco
      local bg = 178 + stucco * 0.9
      local bb = 148 + stucco * 0.8
      L.Base:drawPixel(x, y, rgb_col(br, bg, bb))

      -- Gentle sun-weathered vertical rainwater warmth (very soft, zero sharp lines)
      local streak = math.sin(u * 6.0) * math.sin(v * 2.0 + 0.8)
      if streak < -0.62 then
        L.SoftWeather:drawPixel(x, y, rgb_col(br - 8, bg - 8, bb - 8))
      elseif streak > 0.68 then
        L.SunWarmth:drawPixel(x, y, rgb_col(br + 5, bg + 4, bb + 3))
      end
    end
  end
  save_both(spr, "cairo_plaster_exterior")
end

-- ---------------------------------------------------------------------------
-- 4. Heritage Egyptian Wooden Shish Louvers (32x32 = 2m x 2m)
-- ---------------------------------------------------------------------------
local function build_cairo_shish_wood()
  local spr, L = make_sprite(32, 32, { "Base", "Louvers", "FrameEdge" })
  local wood_base = hex("#2e5d54")
  local slat_hi = hex("#3d7268")
  local slat_shadow = hex("#1f433c")
  local stile = hex("#285149")

  fill_rect(L.Base, 0, 0, 32, 32, wood_base)
  for y = 0, 31 do
    local m = y % 4
    for x = 0, 31 do
      if m == 0 then
        L.Louvers:drawPixel(x, y, slat_shadow)
      elseif m == 1 then
        L.Louvers:drawPixel(x, y, slat_hi)
      end
    end
  end
  fill_rect(L.FrameEdge, 0, 0, 2, 32, stile)
  fill_rect(L.FrameEdge, 30, 0, 2, 32, stile)
  save_both(spr, "cairo_shish_wood")
end

-- ---------------------------------------------------------------------------
-- 5. Surface Imperfections Decal Atlas (64x64 RGBA, 2x2 quadrants of 32x32)
--    Soft alpha-blended weathering decals for mobile GL Compatibility quads:
--      Q0 (0,0): Soft rooftop dust/sand drift stain
--      Q1 (1,0): Subtle damp/water-ring patina (for near tank/planters/walls)
--      Q2 (0,1): Aged plaster hairline crack & subtle peel
--      Q3 (1,1): Soft corner/baseboard grime & shadow smudge
-- ---------------------------------------------------------------------------
local function build_imperfections_decal()
  local spr, L = make_sprite(64, 64, { "Decals" })
  local img = L.Decals

  local function draw_blob(qx, qy, cx, cy, rx, ry, r, g, b, max_a, seed)
    local ox = qx * 32
    local oy = qy * 32
    for dy = 0, 31 do
      for dx = 0, 31 do
        local nx = (dx - cx) / rx
        local ny = (dy - cy) / ry
        local wobble = math.sin(dx * 0.45 + seed) * 0.18 + math.cos(dy * 0.5 - seed) * 0.18
        local d = math.sqrt(nx * nx + ny * ny) + wobble
        if d < 1.0 then
          local falloff = (1.0 - d)
          local a = math.floor(falloff * falloff * max_a)
          if a > 6 then
            img:drawPixel(ox + dx, oy + dy, rgb_col(r, g, b, a))
          end
        end
      end
    end
  end

  -- Q0 (0,0): Warm dusty rooftop sand/grime smudge
  draw_blob(0, 0, 15, 16, 13, 10, 138, 124, 102, 95, 1.2)
  draw_blob(0, 0, 20, 13, 8, 7, 124, 110, 90, 75, 2.7)

  -- Q1 (1,0): Soft damp water-stain patina (near water tank / plants / wall base)
  draw_blob(1, 0, 16, 16, 12, 12, 110, 106, 94, 105, 0.6)
  draw_blob(1, 0, 13, 18, 8, 6, 96, 93, 82, 85, 3.1)

  -- Q2 (0,1): Aged interior plaster wear & subtle peel patch + fine hairline crack
  draw_blob(0, 1, 16, 17, 11, 9, 154, 141, 120, 95, 4.1)
  local crack_pts = {{12,8},{13,9},{13,10},{14,11},{14,12},{15,13},{16,14},{16,15},{17,16},{18,17},{18,18},{17,19},{17,20},{18,21}}
  for _, pt in ipairs(crack_pts) do
    img:drawPixel(pt[1], 32 + pt[2], rgb_col(116, 104, 88, 130))
  end

  -- Q3 (1,1): Soft lower-wall / floor-edge aged smudge
  for dy = 0, 31 do
    for dx = 0, 31 do
      local edge_x = 1.0 - math.abs((dx - 15.5) / 15.5)
      local edge_y = clamp((dy - 8) / 23.0, 0.0, 1.0)
      local wave = 0.78 + 0.22 * math.sin(dx * 0.42)
      local a = math.floor(edge_x * edge_y * wave * 115)
      if a > 8 then
        img:drawPixel(32 + dx, 32 + dy, rgb_col(112, 100, 84, a))
      end
    end
  end

  save_both(spr, "cairo_imperfections_decal")
end

build_baladi_tile_white()
build_cairo_plaster_interior()
build_cairo_plaster_exterior()
build_cairo_shish_wood()
build_imperfections_decal()

-- ---------------------------------------------------------------------------
-- 6. Aged Cairo Rooftop Reinforced Concrete / Cement Screed (256x256 seamless)
--    True periodic multi-octave value noise (fBm) + fine sandy aggregate grain
--    + subtle organic hairline shrinkage micro-cracks (ZERO mechanical dots!).
-- ---------------------------------------------------------------------------
local function build_rooftop_concrete_cement()
  local W = 256
  local spr, L = make_sprite(W, W, { "Base", "AggregateGrain", "HairlineCracks" })

  local function hash2(ix, iy, p)
    local x = ix % p
    local y = iy % p
    local n = math.sin(x * 127.1 + y * 311.7 + p * 19.3) * 43758.5453123
    return n - math.floor(n)
  end

  local function smooth(t)
    return t * t * (3.0 - 2.0 * t)
  end

  local function vnoise(x, y, period)
    local gx = (x / W) * period
    local gy = (y / W) * period
    local ix = math.floor(gx)
    local iy = math.floor(gy)
    local fx = smooth(gx - ix)
    local fy = smooth(gy - iy)
    local a = hash2(ix, iy, period)
    local b = hash2(ix + 1, iy, period)
    local c = hash2(ix, iy + 1, period)
    local d = hash2(ix + 1, iy + 1, period)
    local ab = a + (b - a) * fx
    local cd = c + (d - c) * fx
    return ab + (cd - ab) * fy
  end

  for y = 0, W - 1 do
    for x = 0, W - 1 do
      -- 4-octave periodic fBm for natural poured-concrete tonal drift
      local n1 = vnoise(x, y, 4) * 0.48
      local n2 = vnoise(x, y, 8) * 0.27
      local n3 = vnoise(x, y, 16) * 0.15
      local n4 = vnoise(x, y, 32) * 0.10
      local fbm = (n1 + n2 + n3 + n4 - 0.5) * 24.0

      -- Subtle directional trowel sweep (very soft, broken up by fBm)
      local sweep = (vnoise(x * 0.5 + y * 0.18, y * 1.4, 6) - 0.5) * 7.0
      local base = 152 + fbm + sweep
      local br = base + 1.5
      local bg = base - 4.0
      local bb = base - 13.0
      L.Base:drawPixel(x, y, rgb_col(br, bg, bb))

      -- Fine sandy cement aggregate speckles (organic high-frequency micro-grain)
      local speck = hash2(x, y, W)
      if speck > 0.91 then
        L.AggregateGrain:drawPixel(x, y, rgb_col(br + 9, bg + 8, bb + 7))
      elseif speck < 0.085 then
        L.AggregateGrain:drawPixel(x, y, rgb_col(br - 11, bg - 11, bb - 10))
      end
    end
  end

  -- Two short, organic hairline shrinkage micro-cracks (hand-weathered rooftop feel)
  local function draw_crack(sx, sy, steps, dx_bias, dy_bias, seed)
    local cx, cy = sx, sy
    for s = 1, steps do
      local j = hash2(s, seed, 97)
      cx = (cx + dx_bias + (j > 0.66 and 1 or (j < 0.33 and -1 or 0))) % W
      cy = (cy + dy_bias + (hash2(seed, s, 89) > 0.65 and 1 or 0)) % W
      L.HairlineCracks:drawPixel(math.floor(cx), math.floor(cy), rgb_col(116, 111, 102, 135))
    end
  end
  draw_crack(42, 68, 34, 1, 0, 11)
  draw_crack(176, 152, 28, 0, 1, 29)
  draw_crack(118, 210, 22, 1, 1, 47)

  save_both(spr, "rooftop_concrete_cement")
end

build_rooftop_concrete_cement()
