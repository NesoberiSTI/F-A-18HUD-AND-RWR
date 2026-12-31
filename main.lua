-- FA18HUD 4: AIM-120 (2AAM/4AAM/6AAM), AIM-9X (QAAM) and AIM-9M (MSL) symbology plus Mach, AoA and G. F6 toggles.
-- Built inside the game's HUD with the ALT readout's font, colour and glow.
-- Data methods follow 09ball's Flight HUD Additions and AC8 Enhanced HUD.
local CFG = {
  cockpitScale = 1.0, firstPersonScale = 1.6,   -- size per view
  offsetX = 0, offsetY = 0,                      -- move everything (HUD units, + = right / down)
  circleScale = 0.75,                            -- AIM-120 size, to clear SPEED / ALT
  -- AIM-120 behaviour (tune to taste; these are not read from the game)
  scaleNm = 10,          -- one full turn of the circle
  rMaxNm = 8, rMinNm = 0.3,
  missileSpeed = 1000,   -- m/s, for TTG / ACT
  activeNm = 5,          -- ACT counts down to this distance
  offNoseDeg = 15,       -- steering dot hides beyond this
  lookDeg = 20,          -- arrow shows when you look further than this from the target
  visualScale = 2.2,     -- size of the dashed VISUAL circle (1 = radar circle)
  -- AIM-9X (QAAM) range markers, in nautical miles (not read from the game)
  qaamScaleNm = 6, qaamRMaxNm = 5, qaamRMinNm = 0.2,
  -- only used if the game's own lock list cannot be read
  lockNm = 3, lockDeg = 30, lockTime = 0.6,      -- range, angle off the nose, seconds
  diamondBox = true,     -- hide the game's box on the selected target; set false if the game crashes
  trackScale = 1.0,      -- raise/lower if the diamond drifts further from the target near screen edges
  showData = true,                               -- Mach / AoA / G
  gScale = 0.25,                                 -- tames the arcade turn G (1 = raw)
}
local weapons = { ["2AAM"] = true, ["4AAM"] = true, ["6AAM"] = true, ["QAAM"] = true, ["MSL"] = true }

local function valid(o) return o ~= nil and o:IsValid() end
local function try(f) local ok, r = pcall(f); if ok then return r end end
local function log(m) print("[FA18HUD] " .. m .. "\n") end

local ui, style, serial, frame = nil, {}, 0, 0
local pc, hidden = nil, false
local panel = { scan = -1000 }

local function playerPlane()
  if not valid(pc) then
    pc = nil
    if frame % 60 ~= 1 then return end
    for _, c in ipairs(FindAllOf("PlayerController") or {}) do
      if valid(c) and not c:GetFullName():find("Default__", 1, true) then pc = c break end
    end
  end
  local pawn = pc and try(function() return pc.Pawn end)
  if valid(pawn) and pawn:GetFullName():find("PlayerPlane", 1, true) then return pawn end
end

-- F/A-18C / E / F (and variants such as f18f_ms01) and the EA-18G only
local function isHornet(className)
  local n = (className or ""):lower()
  return (n:find("_f18[cefg]") or n:find("_ea?18g")) ~= nil
end

-- F/A-18 RWR tones (FA18RWR replacements, conditional=1), selected only in those jets
local rwr = {
  { "missile_caution", "fa18_caution" },
  { "missile_warning", "fa18_warning" },
  { "missile_danger", "fa18_danger" },
}
local audio, rwrState
local function selectRwr(on)
  if rwrState == on then return end
  if audio == nil then
    local ok, client = pcall(function() return require("AC8AudioHandler").forMod("FA18RWR") end)
    audio = ok and client or false
  end
  if not audio then return end
  local done = true
  for _, r in ipairs(rwr) do
    local ok, result = pcall(audio.selectReplacement, r[1], on and r[2] or nil)
    if not (ok and result) then done = false end
  end
  -- not ready yet: try again on a later frame
  if done then rwrState = on; log("F/A-18 RWR " .. (on and "on" or "off")) end
end

local function viewMode(pawn)
  local class = StaticFindObject("/Script/Live.LiveCameraViewComponent")
  local view = valid(class) and try(function() return pawn:GetComponentByClass(class) end)
  if not valid(view) then return end
  local function on(f) return try(function() return view[f]:IsValid() and view[f].bIsActive end) end
  if on("CachedCockpitCamera") then return "cockpit" end
  if on("CachedFirstPersonCamera") then return "hud" end
end

-- widgets ------------------------------------------------------------------
local function new(class, outer)
  serial = serial + 1
  return StaticConstructObject(StaticFindObject("/Script/UMG." .. class), outer,
    FName("FA18_" .. serial .. "_" .. os.time()))
end
local function add(parent, class)
  local w = new(class, ui.outer)
  return w, parent:AddChildToCanvas(w)
end
local function group(parent)
  local g, s = add(parent, "CanvasPanel")
  s:SetPosition({ X = 0, Y = 0 }); s:SetSize({ X = 1, Y = 1 })
  return g, s
end
-- coordinates below are pixels of the reference image, centred on (378, 260)
local function newLine(parent)
  local w, s = add(parent, "Image")
  w:SetColorAndOpacity(style.color)
  w:SetRenderTransformPivot({ X = 0, Y = 0.5 })
  return { w = w, s = s }
end
local function setLine(l, x1, y1, x2, y2)
  local dx, dy = x2 - x1, y2 - y1
  l.s:SetPosition({ X = x1 - 378, Y = y1 - 261 })
  l.s:SetSize({ X = math.sqrt(dx * dx + dy * dy), Y = 3.4 })
  l.w:SetRenderTransformAngle(math.deg(math.atan(dy, dx)))
end
local function poly(parent, p)
  for i = 1, #p - 3, 2 do setLine(newLine(parent), p[i], p[i+1], p[i+2], p[i+3]) end
end
local function circle(parent, x, y, r, n)
  local p = {}
  for i = 0, n do
    local a = 2 * math.pi * i / n
    p[#p+1] = x + r * math.cos(a); p[#p+1] = y + r * math.sin(a)
  end
  poly(parent, p)
end
local function label(parent, x, y, str)
  local t, s = add(parent, "TextBlock")
  pcall(function() t:SetFont(style.font) end)
  pcall(function() local f = t.Font; f.Size = 26; t:SetFont(f) end)
  t:SetColorAndOpacity({ SpecifiedColor = style.color, ColorUseRule = 0 })
  if style.shadow then t:SetShadowOffset(style.offset); t:SetShadowColorAndOpacity(style.shadow) end
  s:SetAutoSize(true); s:SetPosition({ X = x - 378, Y = y - 260 })
  t:SetText(FText(str))
  return { w = t, s = s, str = str }
end
local function set(t, str)
  if t.str ~= str then t.str = str; t.w:SetText(FText(str)) end
end

local function findAlt()
  for _, t in ipairs(FindAllOf("TextBlock") or {}) do
    if valid(t) and t:GetFName():ToString() == "AltitudeText" then
      local n = t:GetFullName()
      if n:find("WBP_ChroniclePersistent", 1, true) and not n:find("Default__", 1, true) then return t end
    end
  end
end

local function build()
  local alt = findAlt()
  if not alt then return end
  local root, center
  for _, c in ipairs(FindAllOf("LivePersistentUserWidget") or {}) do
    local full = valid(c) and c:GetFullName() or ""
    if full:find("WBP_ChroniclePersistent", 1, true) and not full:find("Default__", 1, true) then
      local panelRoot = try(function() return c.RootPanel end)
      if valid(panelRoot) then root, center = panelRoot, c break end
    end
  end
  if not root then return end
  style = { font = alt.Font, color = { R = 0.08, G = 1, B = 0.05, A = 1 } }
  pcall(function() local c = alt.ColorAndOpacity.SpecifiedColor; style.color = { R = c.R, G = c.G, B = c.B, A = c.A } end)
  pcall(function()
    local o, c = alt.ShadowOffset, alt.ShadowColorAndOpacity
    style.offset, style.shadow = { X = o.X, Y = o.Y }, { R = c.R, G = c.G, B = c.B, A = c.A }
  end)

  ui = { alt = alt, outer = center.WidgetTree }
  local slot
  ui.holder, slot = group(root)
  slot:SetAnchors({ Minimum = { X = 0.5, Y = 0.5 }, Maximum = { X = 0.5, Y = 0.5 } })
  ui.slot = slot
  ui.data, ui.aim = group(ui.holder), group(ui.holder)

  local d = ui.data
  -- flight data, in the same text size as VISUAL (which is scaled with the circle)
  -- shrink the same way VISUAL is shrunk (by render scale), from the top-left corner
  local function data(x, y, str)
    local t = label(d, x, y, str)
    t.w:SetRenderTransformPivot({ X = 0, Y = 0 })
    t.w:SetRenderScale({ X = CFG.circleScale, Y = CFG.circleScale })
    return t
  end
  data(178, 385, "α"); ui.aoa = data(206, 385, "0.0")
  data(178, 417, "M"); ui.mach = data(206, 417, "0.00")
  data(178, 449, "G"); ui.g = data(206, 449, "1.0")

  local a = group(ui.aim)
  ui.radar = a
  ui.ring = group(ui.aim)
  circle(ui.ring, 378, 238, 106, 48)
  poly(ui.ring, { 371,139, 378,123, 385,139, 371,139 })
  local function ring(draw)
    local g, gs = group(a)
    gs:SetPosition({ X = 0, Y = -22 })   -- circle centre
    draw(g)
    return g
  end
  ui.rcar = ring(function(g) poly(g, { 372,142, 378,153, 384,142, 372,142 }) end)
  ui.rmax = ring(function(g) poly(g, { 378,149, 378,161 }) end)
  ui.rmin = ring(function(g) poly(g, { 378,149, 378,161 }) end)
  ui.arrow = ring(function(g)
    poly(g, { 378,261, 378,183 }); poly(g, { 370,197, 378,183, 386,197 })
  end)
  ui.off = label(a, 396, 290, "")
  ui.shoot = label(a, 344, 168, "SHOOT")
  ui.msl = label(ui.aim, 378 + 110 / CFG.circleScale, 260 + (353 - 260) / CFG.circleScale, "")
  -- right-hand column on the same rows as α / M / G (ui.aim is scaled about the centre)
  local function row(y) return 260 + (y - 260) / CFG.circleScale end
  local column = 378 + 110 / CFG.circleScale
  ui.rdr = label(a, column, row(385), "RDR")
  ui.vc = label(a, column, row(417), "")
  ui.rng = label(a, column, row(449), "")
  ui.ac = label(ui.aim, 345, 440, "AC")
  -- steering dot and release arrow move with the selected target
  ui.dot = group(a)
  circle(ui.dot, 378, 261, 3, 8); circle(ui.dot, 378, 261, 1.2, 6)
  -- VISUAL mode: large dashed circle, shown when there is no air target
  ui.visual = group(ui.aim)
  local r = 106 * CFG.visualScale
  for i = 0, 15 do
    local p = {}
    for j = 0, 4 do
      local th = 2 * math.pi * (i + 0.65 * j / 4) / 16
      p[#p+1] = 378 + r * math.cos(th); p[#p+1] = 238 + r * math.sin(th)
    end
    poly(ui.visual, p)
  end
  ui.visualText = label(ui.visual, 341, 238 + r + 32, "VISUAL")
  -- AIM-9X: seeker circle while searching; diamond and seeker on the target
  ui.idle = group(ui.aim)
  circle(ui.idle, 378, 239, 34, 24)
  ui.track = group(ui.holder)   -- not affected by circleScale
  poly(ui.track, { 378,221, 418,261, 378,301, 338,261, 378,221 })
  ui.lock = group(ui.track)
  circle(ui.lock, 378, 261, 24, 20)
  ui.feet = group(a)   -- double caret under the circle
  poly(ui.feet, { 364,352, 371,343, 378,352, 364,352 })
  poly(ui.feet, { 378,352, 385,343, 392,352, 378,352 })
  log("built in the game HUD")
end

-- weapon panel -------------------------------------------------------------
local panelNames = {
  NormalWeaponSel = { "sel", 1 }, SpecialWeaponSel = { "sel", 2 }, SpecialWeaponSel2 = { "sel", 3 },
  MainWeaponTextBP = { "name", 1 }, SpecialWeaponTextBP = { "name", 2 }, SpecialWeaponTextBP2 = { "name", 3 },
  MainWeaponCountTextBP = { "count", 1 }, SpecialWeaponCountTextBP = { "count", 2 },
  SpecialWeaponCountTextBP2 = { "count", 3 },
}
local function scanPanel()
  panel = { scan = frame, sel = {}, name = {}, count = {} }
  for _, t in ipairs(FindAllOf("TextBlock") or {}) do
    pcall(function()
      local key = panelNames[t:GetFName():ToString()]
      local full = key and t:GetFullName()
      if full and full:find("/Engine/Transient", 1, true) and full:find("WBP_HUD_Chronicle_MainFlight", 1, true) then
        panel[key[1]][key[2]] = t
      end
    end)
  end
end
local function shown(w)
  local v = w:GetVisibility()
  return v ~= 1 and v ~= 2 and w:GetRenderOpacity() > 0
end
local function selectedWeapon()
  if not (panel.sel and valid(panel.sel[1])) then
    if frame - panel.scan >= 120 then scanPanel() end
    return
  end
  for i = 1, 3 do
    local s, n = panel.sel[i], panel.name[i]
    if valid(s) and valid(n) and shown(s) and shown(n) then
      local name = n:GetText():ToString():upper()
      local c = panel.count[i]
      -- slot 1 is always the standard missile
      return i == 1 and "MSL" or name:match("[246Q]AAM"), valid(c) and c:GetText():ToString() or "", i
    end
  end
end

-- per frame ----------------------------------------------------------------
local state = { g = 0, aoa = 0 }
local function show(w, on) w:SetVisibility(on and 3 or 1) end
local function dot3(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end
local function flightData(pawn)
  local v, f, up = pawn:GetVelocity(), pawn:GetActorForwardVector(), pawn:GetActorUpVector()
  local t = pawn:GetGameTimeSinceCreation()
  local vel = { X = v.X, Y = v.Y, Z = v.Z }
  local dt = state.t and t - state.t or 0
  if dt > 0 and dt <= 0.25 then
    local acc = { X = (vel.X - state.v.X) / dt, Y = (vel.Y - state.v.Y) / dt, Z = (vel.Z - state.v.Z) / dt }
    state.g = state.g + (dot3(acc, up) / 980.665 - state.g) * math.min(1, dt / 0.25)
    local along = dot3(vel, f)
    if along > 100 then
      local raw = math.deg(math.atan(-dot3(vel, up), along))
      state.aoa = state.aoa + (raw - state.aoa) * math.min(1, dt / 0.2)
    end
  elseif dt > 0.25 or dt < 0 then state.g = 0 end
  state.t, state.v = t, vel
  local alt = math.max(0, math.min(pawn:K2_GetActorLocation().Z / 100, 11000))
  local sound = math.sqrt(1.4 * 287.05 * (288.15 - 0.0065 * alt))
  set(ui.aoa, string.format("%.1f", state.aoa))
  set(ui.mach, string.format("%.2f", math.sqrt(dot3(vel, vel)) / 100 / sound))
  local g = up.Z + state.g * CFG.gScale
  set(ui.g, string.format("%.1f", math.max(-3, math.min(10, g))))
end

local shootPanel, shootScan = nil, -1000
local function shootCue()
  if not valid(shootPanel) then
    shootPanel = nil
    if frame - shootScan < 120 then return false end
    shootScan = frame
    for _, m in ipairs(FindAllOf("LiveHUDMessageWidget") or {}) do
      if valid(m) and not m:GetFullName():find("Default__", 1, true) then
        for _, key in ipairs({ "ShootPromptWidget", "ShootPromptPanel" }) do
          local w = try(function() return m[key] end)
          if w and try(function() return w:IsValid() end) then shootPanel = w end
        end
      end
    end
    if not shootPanel then return false end
  end
  local w = shootPanel
  for _ = 1, 4 do   -- visibility only: Enhanced HUD hides this prompt with opacity
    local v = try(function() return w:GetVisibility() end)
    if v == 1 or v == 2 then return false end
    w = try(function() return w.Slot.Parent end)
    if not valid(w) then break end
  end
  return true
end

-- launch = the selected weapon's count going down
local counts, shot, lostUntil = {}, nil, 0
local function missileStatus(pawn, name, count, target, range)
  local t = pawn:GetGameTimeSinceCreation()
  local address = pawn:GetAddress()
  if state.owner ~= address then state.owner, counts, shot, lostUntil = address, {}, nil, 0 end
  local n = tonumber(count)
  if n then
    if counts[name] and n < counts[name] and target then
      shot = { t = t, target = target:GetAddress() }
    end
    counts[name] = n
  end
  if shot then
    if not target or target:GetAddress() ~= shot.target then
      shot, lostUntil = nil, t + 3
    else
      local left = range / 100 - CFG.missileSpeed * (t - shot.t)   -- metres
      local active = CFG.activeNm * 1852
      if left <= 0 then shot = nil
      elseif left > active then return string.format("ACT %.0f", math.ceil((left - active) / CFG.missileSpeed))
      else return string.format("%.0f TTG", math.ceil(left / CFG.missileSpeed)) end
    end
  end
  return t < lostUntil and "LOST" or ""
end

-- where the target is relative to the camera (the pilot's head):
-- degrees off the centre of view, and clock direction on screen
local function fromView(target)
  return try(function()
    local cam = pc.PlayerCameraManager
    local rot, a, b = cam:GetCameraRotation(), cam:GetCameraLocation(), target:K2_GetActorLocation()
    local p, y, r = math.rad(rot.Pitch or rot.pitch), math.rad(rot.Yaw or rot.yaw), math.rad(rot.Roll or rot.roll or 0)
    local cp, sp, cy, sy, cr, sr = math.cos(p), math.sin(p), math.cos(y), math.sin(y), math.cos(r), math.sin(r)
    local d = { X = b.X - a.X, Y = b.Y - a.Y, Z = b.Z - a.Z }
    local forward = { X = cp * cy, Y = cp * sy, Z = sp }
    local right = { X = sr * sp * cy - cr * sy, Y = sr * sp * sy + cr * cy, Z = -sr * cp }
    local up = { X = -(cr * sp * cy + sr * sy), Y = cy * sr - cr * sp * sy, Z = cr * cp }
    local c = dot3(d, forward) / math.sqrt(dot3(d, d))
    return { off = math.deg(math.acos(math.max(-1, math.min(1, c)))),
             clock = math.deg(math.atan(dot3(d, right), dot3(d, up))) }
  end)
end

-- the selected target, only if it is an airborne one
local function airTarget(pawn)
  local target = try(function() return pawn:GetSelectedTarget() end)
  if not (target and try(function() return target:IsValid() end)) then return end
  local air = try(function()
    local class = StaticFindObject("/Script/Live.LiveAIGameObject")
    if valid(class) and target:IsA(class) then return target:IsAir() == true end
    return true
  end)
  if air ~= false then return target end
end

local function targetData(pawn)
  local target = try(function() return pawn:GetSelectedTarget() end)
  local x, y = 0, 0
  local live, dist, off, clock = nil, 0, 0, 0
  if target and try(function() return target:IsValid() end) then
    local a, b = pawn:K2_GetActorLocation(), target:K2_GetActorLocation()
    local d = { X = b.X - a.X, Y = b.Y - a.Y, Z = b.Z - a.Z }
    local range = math.sqrt(dot3(d, d))
    live, dist = target, range
    if range > 0 then
      off = math.deg(math.acos(math.max(-1, math.min(1, dot3(d, pawn:GetActorForwardVector()) / range))))
    end
    clock = math.deg(math.atan(dot3(d, pawn:GetActorRightVector()), dot3(d, pawn:GetActorUpVector())))
    local t = pawn:GetGameTimeSinceCreation()
    local address = target:GetAddress()
    if state.target ~= address then state.target, state.rt, state.vc = address, nil, 0 end
    if not state.rt or t - state.rt >= 0.2 then
      if state.rt then state.vc = (state.range - range) / (t - state.rt) * 0.0194384 end
      state.rt, state.range = t, range
    end
    set(ui.vc, string.format("%.0f Vc", state.vc))
    set(ui.rng, string.format("%.1f RNG", range / 185200))
    local fwd = dot3(d, pawn:GetActorForwardVector())
    local az = math.atan(dot3(d, pawn:GetActorRightVector()), fwd)
    local el = math.atan(dot3(d, pawn:GetActorUpVector()), fwd)
    x, y = math.deg(az) * 4, -math.deg(el) * 4
    local len = math.sqrt(x * x + y * y)
    if len > 95 then x, y = x * 95 / len, y * 95 / len end
    y = y + (len > 0 and -22 or 0)   -- circle centre sits above the screen centre
  else
    state.target = nil
    set(ui.vc, ""); set(ui.rng, "")
  end
  ui.dot:SetRenderTranslation({ X = x, Y = y })

  local nm = dist / 185200
  show(ui.rcar, live ~= nil); show(ui.rmax, live ~= nil); show(ui.rmin, live ~= nil)
  local full, rmax, rmin = CFG.scaleNm, CFG.rMaxNm, CFG.rMinNm
  if state.is9x then full, rmax, rmin = CFG.qaamScaleNm, CFG.qaamRMaxNm, CFG.qaamRMinNm end
  if state.rangeNm then rmax, full = state.rangeNm, state.rangeNm * 1.25 end
  local function turn9(w, miles) w:SetRenderTransformAngle(math.min(1, miles / full) * 359) end
  turn9(ui.rcar, nm); turn9(ui.rmax, rmax); turn9(ui.rmin, rmin)
  local away = live ~= nil and off > CFG.offNoseDeg
  local seen = live and fromView(live)
  if seen then
    -- 3 degrees of slack stops the arrow flickering at the edge
    state.looking = seen.off < CFG.lookDeg + (state.looking and 3 or 0)
  end
  local pointer = seen ~= nil and not state.looking
  show(ui.arrow, pointer); show(ui.off.w, pointer); show(ui.dot, not away and not state.is9x)
  if pointer then
    ui.arrow:SetRenderTransformAngle(seen.clock)
    set(ui.off, string.format("%.0f", seen.off))
  end
  return live, dist
end

-- diamond sits on the selected target; the circle joins it once locked
local trackWarned
-- Hide the game's box on the selected target so the diamond replaces it.
-- The game's update list links each target object to its box.
local boxFields = { "ContainerBoxImageSize", "SelectTargetAddContainerBoxSize" }
local box, boxLogged = {}, {}
local function sameObject(o, address)
  return try(function() return o:IsValid() and o:GetAddress() == address end) == true
end
local function boxImage(actor, on)
  pcall(function()
    local image = actor.ContainerBox
    if image:IsValid() then image:SetVisibility(on, false) end
  end)
end
local function restoreBox()
  local actor, saved = box.actor, box.saved
  box = {}
  if actor then
    pcall(function()
      if not actor:IsValid() then return end
      for f, v in pairs(saved) do
        if actor[f] == 0 then actor[f] = v end
      end
      boxImage(actor, true)
    end)
  end
end
-- several ways to find it; a short report is logged when none works
local reports = 0
local function findBox(target)
  local address = target:GetAddress()
  local at = target:K2_GetActorLocation()
  local eye = try(function() return pc.PlayerCameraManager:GetCameraLocation() end)
  local note = { params = 0, withTarget = 0, boxes = 0, key = "?", angle = 999, dist = 9e9, compAngle = 999, compDist = 9e9 }
  -- distance (cm) from the target and angle (degrees) between them seen from the camera
  local function offset(p)
    local dist = math.sqrt((p.X - at.X)^2 + (p.Y - at.Y)^2 + (p.Z - at.Z)^2)
    if not eye then return dist, 180 end
    local ax, ay, az = p.X - eye.X, p.Y - eye.Y, p.Z - eye.Z
    local bx, by, bz = at.X - eye.X, at.Y - eye.Y, at.Z - eye.Z
    local n = math.sqrt(ax*ax + ay*ay + az*az) * math.sqrt(bx*bx + by*by + bz*bz)
    if n == 0 then return dist, 180 end
    return dist, math.deg(math.acos(math.max(-1, math.min(1, (ax*bx + ay*by + az*bz) / n))))
  end
  local manager = try(function() return pc:GetHUD().TargetContainerManager end)
  local found, how, byPlace, placeScore = nil, nil, nil, 0.6
  local function usable(actor) return actor and try(function() return actor:IsValid() end) == true end

  -- 1: the game's update list
  pcall(function()
    manager.AsyncUpdateParams:ForEach(function(_, element)
      note.params = note.params + 1
      pcall(function()
        local entry = element:get()
        if entry.TargetObject:IsValid() then note.withTarget = note.withTarget + 1 end
        local actor = entry.TargetContainerActor
        if not found and usable(actor) then
          if sameObject(entry.TargetObject, address) then found, how = actor, "update list"
          else
            local dist = offset(entry.ActorLocation)
            if dist < 10000 then found, how = actor, "update list position" end
          end
        end
      end)
    end)
  end)
  if found then return found, how end

  -- 2: the key of the box map, 3: where the box or its image sits
  pcall(function()
    manager.TargetContainers:ForEach(function(key, value)
      local actor = try(function() return value:get() end)
      if not usable(actor) then return end
      note.boxes = note.boxes + 1
      local k = try(function() return key:get() end)
      if note.boxes == 1 then
        note.key = try(function() return k:GetClass():GetFName():ToString() end) or type(k)
      end
      if not found and sameObject(k, address) then found, how = actor, "map key" end
      for index, place in ipairs({
        try(function() return actor:K2_GetActorLocation() end) or false,
        try(function() return actor.ContainerBox:K2_GetComponentLocation() end) or false }) do
        if place then
          pcall(function()
            local dist, angle = offset(place)
            local field = index == 1 and "" or "comp"
            local angleKey, distKey = field == "" and "angle" or "compAngle", field == "" and "dist" or "compDist"
            note[angleKey] = math.min(note[angleKey], angle)
            note[distKey] = math.min(note[distKey], dist)
            local score = dist < 10000 and 0 or angle
            if score < placeScore then byPlace, placeScore = actor, score end
          end)
        end
      end
    end)
  end)
  if not found and byPlace then found, how = byPlace, "position" end
  if not found and reports < 6 then
    reports = reports + 1
    log(string.format("no box: list %d (%d with target), map %d, key %s, nearest box %.1f deg %.0f m, image %.1f deg %.0f m",
      note.params, note.withTarget, note.boxes, note.key, note.angle, note.dist / 100, note.compAngle, note.compDist / 100))
  end
  return found, how
end
local function foundBox(target)
  local actor, how = findBox(target)
  if how and not boxLogged[how] then boxLogged[how] = true; log("target box found by " .. how) end
  return actor
end
local function hideBox(target)
  if not CFG.diamondBox then return end
  local address = target:GetAddress()
  local alive = box.actor and try(function() return box.actor:IsValid() end)
  -- look again several times a second: the game reuses its boxes
  if box.target ~= address or not box.scan or frame - box.scan >= 10 then
    local found = foundBox(target)
    if found and alive and box.target == address and found:GetAddress() == box.actor:GetAddress() then
      box.scan = frame
    else
      restoreBox()
      box = { target = address, scan = frame, actor = found, saved = {} }
    end
  end
  local actor = box.actor
  if not actor then return end
  pcall(function()
    for _, f in ipairs(boxFields) do
      local v = actor[f]
      if type(v) == "number" and v ~= 0 then box.saved[f] = v; actor[f] = 0 end
    end
  end)
  boxImage(actor, false)
end

-- true / false from the game's locked-target list, nil if it cannot be read
local lockLogged = false
local function gameLock(pawn, target)
  local address, locked = target:GetAddress(), nil
  local ok, err = pcall(function()
    local selection = pawn.TargetSelectionComponent
    if not selection:IsValid() then return end
    local found = false
    selection.LockedTargets:ForEach(function(_, element)
      if sameObject(element:get(), address) then found = true end
    end)
    locked = found
  end)
  if not lockLogged and (locked or not ok) then
    lockLogged = true
    log(ok and "game lock read" or "game lock: " .. tostring(err))
  end
  return locked
end

-- the selected weapon's lock range in metres (slot 1 = MSL, 2 and 3 = special weapons)
local ranges = {}
local function weaponRange(pawn, slot)
  local key = pawn:GetAddress() .. ":" .. slot
  local cached = ranges[key]
  if cached and (cached.metres or frame - cached.at < 120) then return cached.metres end
  local metres, raw
  local ok, err = pcall(function()
    local activator = pawn.PlayerWeaponActivator
    local class
    if slot == 1 then class = activator.MainWeaponClass
    else
      local i = 0
      activator.SpecialWeaponConfigs:ForEach(function(_, element)
        i = i + 1
        if i == slot - 1 then class = element:get().WeaponClass end
      end)
    end
    raw = class:GetCDO().LockonRange
    -- Unreal distances are usually centimetres
    local m = raw > 50000 and raw / 100 or raw
    if m >= 100 and m <= 100000 then metres = m end
  end)
  ranges[key] = { metres = metres, at = frame }
  if not cached then log("slot " .. slot .. " lock range: " .. (ok and tostring(raw) or tostring(err))) end
  return metres
end

local function trackTarget(pawn, target, k, cone)
  if not target then
    state.lockSince = nil
    show(ui.track, false)
    return
  end
  local x, y
  local ok, err = pcall(function()
    local out = {}
    if not pc:ProjectWorldLocationToScreen(target:K2_GetActorLocation(), out, false) then return end
    local layout = StaticFindObject("/Script/UMG.Default__WidgetLayoutLibrary")
    local size = layout:GetViewportSize(pc)
    local w, h = size.X or size.x, size.Y or size.y
    -- the game HUD is laid out for 3840 x 2160 and scaled to fit the screen
    local unit = math.min(w / 3840, h / 2160) * CFG.trackScale
    x = ((out.X or out.x) - w / 2) / unit
    y = ((out.Y or out.y) - h / 2) / unit
  end)
  if not ok and not trackWarned then trackWarned = true; log("Error: tracking: " .. tostring(err)) end
  show(ui.track, x ~= nil)
  if x then ui.track:SetRenderTranslation({ X = (x - CFG.offsetX) / k, Y = (y - CFG.offsetY) / k }) end

  local a, b = pawn:K2_GetActorLocation(), target:K2_GetActorLocation()
  local d = { X = b.X - a.X, Y = b.Y - a.Y, Z = b.Z - a.Z }
  local range = math.sqrt(dot3(d, d))
  local off = math.deg(math.acos(math.max(-1, math.min(1, dot3(d, pawn:GetActorForwardVector()) / math.max(range, 1)))))
  local locked = gameLock(pawn, target)
  if locked ~= nil then
    state.lockSince = nil
    show(ui.lock, locked)
    return x ~= nil
  end
  local t = pawn:GetGameTimeSinceCreation()
  if cone and range / 185200 <= CFG.lockNm and off <= cone then
    if state.lockTarget ~= target:GetAddress() or not state.lockSince then
      state.lockTarget, state.lockSince = target:GetAddress(), t
    end
  else
    state.lockSince = nil
  end
  show(ui.lock, state.lockSince ~= nil and t - state.lockSince >= CFG.lockTime)
  return x ~= nil
end

local function tick()
  frame = frame + 1
  local pawn = playerPlane()
  local className = pawn and try(function() return pawn:GetFullName():match("^(%S+)") end)
  local hornet = isHornet(className)
  if frame % 30 == 0 then selectRwr(hornet) end
  local view = hornet and viewMode(pawn) or nil
  if ui and not (valid(ui.alt) and valid(ui.holder)) then ui, panel = nil, { scan = -1000 } end
  if not ui then
    if view and frame % 60 == 0 then build() end
    return
  end
  show(ui.holder, view ~= nil and not hidden)
  if not view or hidden then restoreBox(); return end
  local k = view == "cockpit" and CFG.cockpitScale or CFG.firstPersonScale
  ui.holder:SetRenderScale({ X = k, Y = k })
  ui.slot:SetPosition({ X = CFG.offsetX, Y = CFG.offsetY })
  show(ui.data, CFG.showData)
  if CFG.showData then flightData(pawn) end
  local name, count, slot = selectedWeapon()
  local air = weapons[name] and airTarget(pawn) or nil
  -- the AIM-9M only comes on with an air target selected
  local active = weapons[name] == true and (name ~= "MSL" or air ~= nil)
  show(ui.aim, active)
  ui.aim:SetRenderScale({ X = CFG.circleScale, Y = CFG.circleScale })
  local cone = (name == "QAAM" or name == "MSL") and CFG.lockDeg or nil
  if trackTarget(pawn, air, k, cone) then hideBox(air) else restoreBox() end
  if active then
    local is9x = name == "QAAM" or name == "MSL"
    state.is9x = is9x
    local metres = weaponRange(pawn, slot)
    state.rangeNm = metres and metres / 1852
    set(ui.ac, (name == "MSL" and "9M " or is9x and "9X " or "AC ") .. count)
    set(ui.rdr, is9x and "RADAR" or "RDR")
    local searching = airTarget(pawn) == nil
    -- AIM-9X stays on the solid circle when searching; AIM-120 goes to VISUAL
    local visual = searching and not is9x
    show(ui.radar, not searching); show(ui.visual, visual)
    show(ui.idle, searching and is9x); show(ui.ring, not visual)
    show(ui.feet, is9x)
    -- missile count sits under whichever circle is showing
    ui.ac.s:SetPosition({ X = -33, Y = visual and (106 * CFG.visualScale - 16) or 180 })
    local target, range = nil, 0
    if searching then
      state.target, state.looking = nil, false
    else
      target, range = targetData(pawn)
    end
    -- the heatseeker has no ACT / TTG / LOST cues
    set(ui.msl, is9x and "" or missileStatus(pawn, name, count, target, range))
    show(ui.shoot.w, not searching and shootCue() and math.floor(os.clock() * 6) % 4 ~= 0)
  end
end

local lastError
LoopInGameThreadWithDelay(16, function()
  local ok, err = pcall(tick)
  if not ok and tostring(err) ~= lastError then lastError = tostring(err); log("Error: " .. lastError) end
end)
RegisterKeyBind(Key.F6, function() hidden = not hidden end)
log("loaded 4.18")
