local oldInit = init
local oldUpdate = update

local s = {
  idle = nil,
  active = nil,
  angle = 0,
  playTime = 0,
  notePlaying = false,
  noteGrace = 0,
  strumFreq = 8,
  strumPhase = 0,
  strumAmp = 0.12,
  strumPhase2 = 0,
  playing = false,
  emoteTimer = 5,
  allowWander = true,
  idleMode = nil,
  idleTimer = 0,
  idleDance = nil,
  danceActive = false,
  highlightUntil = 0,
  idleClearTimer = 0.0,
  slotLogTimer = 0
}

local function clone(value)
  if type(value) ~= "table" then return value end
  local out = {}
  for k, v in pairs(value) do out[clone(k)] = clone(v) end
  return out
end

local function field(itemConfig, key, fallback)
  if type(itemConfig) ~= "table" then return fallback end
  local parameters = type(itemConfig.parameters) == "table" and itemConfig.parameters or {}
  local config = type(itemConfig.config) == "table" and itemConfig.config or {}
  if parameters[key] ~= nil then return parameters[key] end
  if config[key] ~= nil then return config[key] end
  return fallback
end

local function buildDescriptors(itemName)
  local idle = {name = itemName, count = 1, parameters = {}}
  local ok, itemConfig = pcall(root.itemConfig, idle)
  if not ok or type(itemConfig) ~= "table" then
    return idle, clone(idle), 0
  end

  local image = field(itemConfig, "image", nil)
  local handPosition = field(itemConfig, "handPosition", {0, 0})
  local activeImage = field(itemConfig, "activeImage", image)
  local activeHandPosition = field(itemConfig, "activeHandPosition", handPosition)
  local activeAngle = tonumber(field(itemConfig, "activeAngle", 0)) or 0

  local active = clone(idle)
  active.parameters = type(active.parameters) == "table" and active.parameters or {}
  if activeImage ~= nil then
    active.parameters.image = activeImage
    active.parameters.activeImage = activeImage
  end
  if activeHandPosition ~= nil then
    active.parameters.handPosition = clone(activeHandPosition)
    active.parameters.activeHandPosition = clone(activeHandPosition)
  end

  return idle, active, math.rad(activeAngle)
end

local function position()
  if not mcontroller then return nil end
  local ok, pos = pcall(mcontroller.position)
  if ok and type(pos) == "table" then return pos end
  return nil
end

local function aimAt(target)
  if type(npc.setAimPosition) == "function" and target then
    pcall(npc.setAimPosition, target)
  end
end

local function aimAtAngle(angle)
  local pos = position()
  if not pos then return end

  local dx = math.cos(angle) * 8
  local dy = math.sin(angle) * 8
  local facing = 1
  if mcontroller and type(mcontroller.facingDirection) == "function" then
    local ok, value = pcall(mcontroller.facingDirection)
    if ok and value == -1 then facing = -1 end
  end
  if facing == -1 then dx = -dx end
  aimAt({pos[1] + dx, pos[2] + dy})
end

local function aimAtPlayAngle()
  local t = s.playTime or 0
  local wobble = math.sin(t * s.strumFreq + s.strumPhase) * s.strumAmp
  wobble = wobble + math.sin(t * s.strumFreq * 0.37 + s.strumPhase2) * s.strumAmp * 0.25
  aimAtAngle(s.angle + wobble)
end

local function aimAtHoldAngle()
  aimAtAngle(s.angle)
end

local function facePlayer()
  local pos = position()
  if not pos then return end
  local ok, players = pcall(world.playerQuery, pos, 30, {})
  if not ok or type(players) ~= "table" or #players == 0 then return end
  local okPos, target = pcall(world.entityPosition, players[1])
  if okPos and type(target) == "table" then
    local dx = target[1] - pos[1]
    if mcontroller and type(mcontroller.controlFace) == "function" then
      pcall(mcontroller.controlFace, dx >= 0 and 1 or -1)
    end
    aimAt(target)
  end
end

local function pickIdleDance()
  local dances = {}
  local okSpecies, species = pcall(npc.species)
  if okSpecies and type(species) == "string" and species ~= "" then
    table.insert(dances, species .. "dance")
  end
  table.insert(dances, "hylotldance")
  for _, name in ipairs({"armswingdance", "wiggledance", "posedance", "titanic"}) do
    table.insert(dances, name)
  end
  return dances[(sb.makeRandomSource():randu32() % #dances) + 1]
end

local function beginIdleDance()
  local okDance = pcall(npc.dance, s.idleDance)
  if not okDance then
    s.idleDance = "armswingdance"
    okDance = pcall(npc.dance, s.idleDance)
  end
  if not okDance then
    s.idleMode = "emote"
    s.idleTimer = math.random(3, 5)
    pcall(npc.emote, "happy")
    return false
  end
  return true
end

local function slotSummary()
  local parts = {}
  for _, slot in ipairs({"primary", "alt", "sheathedprimary", "sheathedalt"}) do
    local ok, item = pcall(npc.getItemSlot, slot)
    if ok and type(item) == "table" and item.name then
      table.insert(parts, slot .. "=" .. tostring(item.name))
    end
  end
  return table.concat(parts, ",")
end

local function clearHandSlots()
  for _, slot in ipairs({"primary", "alt", "sheathedprimary", "sheathedalt"}) do
    pcall(npc.setItemSlot, slot, nil)
  end
  if storage then storage.itemSlots = {} end
  local ok, item = pcall(npc.getItemSlot, "primary")
  if ok and type(item) == "table" and item.name then
    pcall(npc.setItemSlot, "primary", {
      name = "bh_jamaudioproxy",
      count = 1,
      parameters = {
        image = "/items/instruments/bh_jamaudioproxy/transparent.png",
        activeImage = "/items/instruments/bh_jamaudioproxy/transparent.png"
      }
    })
  end
end

local function setPlaying(playing)
  if s.playing ~= (playing == true) then
    sb.logInfo("bh_jammin setPlaying entity=" .. tostring(entity.id()) .. " playing=" .. tostring(playing == true))
  end
  s.playing = playing == true
  if s.playing then
    s.idleMode = nil
    s.idleTimer = 0
    s.danceActive = false
    pcall(npc.dance, nil)
    pcall(npc.emote, nil)
    if s.active then
      s.notePlaying = false
      s.playTime = 0
      pcall(npc.setItemSlot, "primary", s.active)
      pcall(npc.setItemSlot, "alt", nil)
      pcall(npc.setItemSlot, "sheathedprimary", nil)
      pcall(npc.setItemSlot, "sheathedalt", nil)
      aimAtHoldAngle()
    end
  else
    pcall(npc.emote, nil)
    clearHandSlots()
  end
end

function init()
  if type(oldInit) == "function" then oldInit() end
  npc.setInteractive(false)
  npc.setPersistent(false)
  pcall(npc.setDropPools, {})
  pcall(status.addEphemeralEffect, "beamin")

  local idle, active, angle = buildDescriptors("acousticguitar")
  s.idle = idle
  s.active = active
  s.angle = angle
  local rng = sb.makeRandomSource()
  s.strumFreq = 6.5 + (rng:randu32() % 300) / 100.0
  s.strumPhase = (rng:randu32() % 628) / 100.0
  s.strumAmp = 0.08 + (rng:randu32() % 80) / 1000.0
  s.strumPhase2 = (rng:randu32() % 628) / 100.0
  clearHandSlots()
  sb.logInfo("bh_jammin init entity=" .. tostring(entity.id()) .. " slots=" .. slotSummary())

  message.setHandler("bh_jam_set", function(_, _, args)
    if type(args) == "table" and type(args.instrument) == "string" then
      s.idle, s.active, s.angle = buildDescriptors(args.instrument)
      if s.playing then
        pcall(npc.setItemSlot, "primary", s.active)
      end
      pcall(npc.setItemSlot, "alt", nil)
    end
  end)

  message.setHandler("bh_jam_play", function(_, _, playing)
    setPlaying(playing == true)
  end)

  message.setHandler("bh_jam_note", function(_, _, playing)
    if playing == true then
      s.notePlaying = true
      s.noteGrace = 0
      if s.playing then aimAtPlayAngle() end
    else
      s.noteGrace = 0.15
    end
  end)

  message.setHandler("bh_npc_instrument", function(_, _, args)
    if type(args) ~= "table" or type(args.item) ~= "string" then return end
    s.idle, s.active, s.angle = buildDescriptors(args.item)
    if s.playing then
      pcall(npc.setItemSlot, "primary", s.active)
      pcall(npc.setItemSlot, "alt", nil)
      pcall(npc.setItemSlot, "sheathedprimary", nil)
      pcall(npc.setItemSlot, "sheathedalt", nil)
    end
  end)

  message.setHandler("bh_jam_idle", function()
    sb.logInfo("bh_jammin idle request entity=" .. tostring(entity.id()) .. " playing=" .. tostring(s.playing))
    if s.playing then return end
    s.allowWander = false
    if mcontroller then
      pcall(mcontroller.clearControls)
      pcall(mcontroller.controlApproachXVelocity, 0, 1000)
    end
    local roll = sb.makeRandomSource():randu32() % 100
    pcall(npc.dance, nil)
    pcall(npc.emote, nil)
    if roll < 60 then
      s.idleMode = "dance"
      s.danceActive = true
      s.idleDance = pickIdleDance()
      s.idleTimer = math.random(6, 10)
      local okDance = beginIdleDance()
      sb.logInfo("bh_jam npc idle dance=" .. tostring(s.idleDance) .. " ok=" .. tostring(okDance))
    else
      s.idleMode = "emote"
      s.idleTimer = math.random(3, 5)
      pcall(npc.emote, "happy")
      sb.logInfo("bh_jam npc idle emote")
    end
  end)

  message.setHandler("bh_jam_hide", function()
    pcall(status.addEphemeralEffect, "invisible", 3600)
    pcall(npc.setInteractive, false)
    s.allowWander = false
    s.playing = false
    pcall(npc.dance, nil)
    pcall(npc.emote, nil)
    for _, slot in ipairs({"primary", "alt", "sheathedprimary", "sheathedalt"}) do
      pcall(npc.setItemSlot, slot, nil)
    end
  end)

  message.setHandler("bh_jam_show", function()
    pcall(status.removeEphemeralEffect, "invisible")
  end)

  message.setHandler("bh_jam_idle_stop", function()
    s.idleMode = nil
    s.idleTimer = 0
    s.danceActive = false
    pcall(npc.dance, nil)
    pcall(npc.emote, nil)
    s.allowWander = true
  end)

  message.setHandler("bh_jam_wander", function(_, _, allow)
    s.allowWander = allow == true
    if (not s.allowWander or s.playing) and mcontroller then
      pcall(mcontroller.clearControls)
      pcall(mcontroller.controlApproachXVelocity, 0, 1000)
    end
  end)

  message.setHandler("bh_conductor_highlight", function()
    s.highlightUntil = 0.35
  end)

  message.setHandler("bh_jam_despawn", function()
    pcall(npc.setDropPools, {})
    pcall(npc.setDeathParticleBurst, nil)
    pcall(npc.setPersistent, false)
    pcall(status.addEphemeralEffect, "beamoutanddie", 2.0)
  end)
end

function update(dt)
  if type(oldUpdate) == "function" then oldUpdate(dt) end
  if not s.playing then
    s.idleClearTimer = (s.idleClearTimer or 0) - dt
    if s.idleClearTimer <= 0 then
      s.idleClearTimer = 0.5
      for _, slot in ipairs({"primary", "alt", "sheathedprimary", "sheathedalt"}) do
        pcall(npc.setItemSlot, slot, nil)
      end
    end
  end
  if s.highlightUntil > 0 then
    s.highlightUntil = math.max(0, s.highlightUntil - dt)
    pcall(npc.setInteractive, true)
  else
    pcall(npc.setInteractive, false)
  end
  if (not s.allowWander or s.playing) and mcontroller then
    pcall(mcontroller.clearControls)
    pcall(mcontroller.controlApproachXVelocity, 0, 1000)
  end
  if s.playing then
    if s.danceActive then
      s.danceActive = false
      pcall(npc.dance, nil)
    end
    pcall(npc.setItemSlot, "primary", s.active)
    pcall(npc.setItemSlot, "alt", nil)
    pcall(npc.setItemSlot, "sheathedprimary", nil)
    pcall(npc.setItemSlot, "sheathedalt", nil)
    s.playTime = (s.playTime or 0) + dt
    if s.noteGrace > 0 then
      s.noteGrace = s.noteGrace - dt
      if s.noteGrace <= 0 then s.notePlaying = false end
    end
    facePlayer()
    if s.notePlaying then aimAtPlayAngle() else aimAtHoldAngle() end
  elseif s.idleMode == "dance" then
    s.idleTimer = s.idleTimer - dt
    s.idleRefresh = (s.idleRefresh or 0) - dt
    if s.idleRefresh <= 0 then
      s.idleRefresh = 0.5
      beginIdleDance()
    end
    if s.idleTimer <= 0 then
      s.idleDance = pickIdleDance()
      s.idleTimer = math.random(6, 10)
      beginIdleDance()
    end
  elseif s.idleMode == "emote" then
    s.idleTimer = s.idleTimer - dt
    s.idleRefresh = (s.idleRefresh or 0) - dt
    if s.idleRefresh <= 0 then
      s.idleRefresh = 0.5
      pcall(npc.emote, "happy")
    end
    if s.idleTimer <= 0 then
      s.idleMode = nil
      s.idleTimer = 0
      pcall(npc.emote, nil)
      s.emoteTimer = math.random(8, 15)
    end
  end

  s.emoteTimer = s.emoteTimer - dt
  if s.emoteTimer <= 0 then
    s.emoteTimer = math.random(8, 15)
    local ok, players = pcall(world.playerQuery, position() or {0, 0}, 20, {})
    if ok and type(players) == "table" and #players > 0 then
      pcall(npc.emote, "happy")
    end
  end
end

