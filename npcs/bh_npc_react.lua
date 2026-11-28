local proxyGuardLogged = false

local function isClientMasterProxyError(err)
  local text = tostring(err or "")
  return string.find(text, "does not exist or is not a local master scripted entity", 1, true) ~= nil
    and string.find(text, "Entity -", 1, true) ~= nil
end

local guardsInstalled = false
local function installProxyGuards()
  if guardsInstalled then return end
  guardsInstalled = true

  pcall(require, "/scripts/actions/notification.lua")
  pcall(require, "/scripts/actions/reaction.lua")

  local vanillaSendNotification = sendNotification
  if type(vanillaSendNotification) == "function" then
    function sendNotification(args, board)
      local ok, a, b, c = pcall(vanillaSendNotification, args, board)
      if ok then return a, b, c end
      if isClientMasterProxyError(a) then
        if not proxyGuardLogged then
          proxyGuardLogged = true
          sb.logWarn("%s", "[BHJam] handled NPC call to client audio proxy")
        end
        return true
      end
      error(a, 0)
    end
  end

  local vanillaChooseReaction = chooseReaction
  if type(vanillaChooseReaction) == "function" then
    function chooseReaction(args, board)
      local ok, a, b, c = pcall(vanillaChooseReaction, args, board)
      if ok then return a, b, c end
      if isClientMasterProxyError(a) then return false end
      error(a, 0)
    end
  end
end

local oldInit = init
local oldUpdate = update
local oldUninit = uninit

local s = {
  mode = nil,
  originalPrimary = nil,
  originalAlt = nil,
  originalSheathedPrimary = nil,
  originalSheathedAlt = nil,
  activeDescriptor = nil,
  instrument = nil,
  angle = 0,
  playTime = 0,
  notePlaying = false,
  noteGrace = 0,
  strumFreq = 8,
  strumPhase = 0,
  strumAmp = 0.12,
  strumPhase2 = 0
}

local function position()
  if not mcontroller then return nil end
  local ok, pos = pcall(mcontroller.position)
  if ok and type(pos) == "table" then return pos end
  return nil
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
  if type(npc.setAimPosition) == "function" then
    pcall(npc.setAimPosition, {pos[1] + dx, pos[2] + dy})
  end
end

local function aimAtPlayAngle()
  local t = s.playTime or 0
  local wobble = math.sin(t * s.strumFreq + s.strumPhase) * s.strumAmp
  wobble = wobble + math.sin(t * s.strumFreq * 0.37 + s.strumPhase2) * s.strumAmp * 0.25
  aimAtAngle(s.angle + wobble)
end

local function activeDescriptor(itemName)
  local descriptor = {name = itemName, count = 1, parameters = {}}
  local angle = 0
  local ok, itemConfig = pcall(root.itemConfig, descriptor)
  if ok and type(itemConfig) == "table" then
    local parameters = type(itemConfig.parameters) == "table" and itemConfig.parameters or {}
    local config = type(itemConfig.config) == "table" and itemConfig.config or {}
    local image = parameters.activeImage or config.activeImage or parameters.image or config.image
    local hand = parameters.activeHandPosition or config.activeHandPosition
        or parameters.handPosition or config.handPosition
    angle = tonumber(parameters.activeAngle or config.activeAngle or 0) or 0
    if image then
      descriptor.parameters.image = image
      descriptor.parameters.activeImage = image
    end
    if hand then
      descriptor.parameters.handPosition = hand
      descriptor.parameters.activeHandPosition = hand
    end
  end
  return descriptor, math.rad(angle)
end

local function stopReaction()
  if s.mode == "join" then
    pcall(npc.setItemSlot, "primary", s.originalPrimary)
    pcall(npc.setItemSlot, "alt", s.originalAlt)
    pcall(npc.setItemSlot, "sheathedprimary", s.originalSheathedPrimary)
    pcall(npc.setItemSlot, "sheathedalt", s.originalSheathedAlt)
  elseif s.mode == "dance" then
    pcall(npc.dance, nil)
  end
  s.mode = nil
  s.originalPrimary = nil
  s.originalAlt = nil
  s.originalSheathedPrimary = nil
  s.originalSheathedAlt = nil
  s.instrument = nil
  s.activeDescriptor = nil
  s.notePlaying = false
  s.noteGrace = 0
end

local function installHandlers()
  message.setHandler("bh_npc_react", function(_, _, args)
    if type(args) ~= "table" then return end
    stopReaction()

    if args.mode == "dance" then
      s.mode = "dance"
      pcall(npc.dance, "wiggledance")
    elseif args.mode == "join" and type(args.instrument) == "string" then
      local descriptor, angle = activeDescriptor(args.instrument)
      s.mode = "join"
      s.instrument = args.instrument
      s.activeDescriptor = descriptor
      s.angle = angle
      s.playTime = 0
      s.notePlaying = false
      s.noteGrace = 0
      local rng = sb.makeRandomSource()
      s.strumFreq = 6.5 + (rng:randu32() % 300) / 100.0
      s.strumPhase = (rng:randu32() % 628) / 100.0
      s.strumAmp = 0.08 + (rng:randu32() % 80) / 1000.0
      s.strumPhase2 = (rng:randu32() % 628) / 100.0
      s.originalPrimary = npc.getItemSlot("primary")
      s.originalAlt = npc.getItemSlot("alt")
      s.originalSheathedPrimary = npc.getItemSlot("sheathedprimary")
      s.originalSheathedAlt = npc.getItemSlot("sheathedalt")
      pcall(npc.setItemSlot, "primary", descriptor)
      pcall(npc.setItemSlot, "alt", nil)
      pcall(npc.setItemSlot, "sheathedprimary", nil)
      pcall(npc.setItemSlot, "sheathedalt", nil)
      aimAtAngle(s.angle)
    end
  end)

  message.setHandler("bh_npc_instrument", function(_, _, args)
    if s.mode ~= "join" or type(args) ~= "table" or type(args.item) ~= "string" then return end
    s.instrument = args.item
    local descriptor, angle = activeDescriptor(args.item)
    s.activeDescriptor = descriptor
    s.angle = angle
    pcall(npc.setItemSlot, "primary", descriptor)
    pcall(npc.setItemSlot, "alt", nil)
    pcall(npc.setItemSlot, "sheathedprimary", nil)
    pcall(npc.setItemSlot, "sheathedalt", nil)
  end)

  message.setHandler("bh_npc_react_stop", function()
    stopReaction()
  end)

  message.setHandler("bh_jam_note", function(_, _, playing)
    if s.mode ~= "join" then return end
    if playing == true then
      s.notePlaying = true
      s.noteGrace = 0
    else
      s.noteGrace = 0.15
    end
  end)
end

function init()
  installProxyGuards()
  installHandlers()
  if type(oldInit) == "function" then oldInit() end
end

function update(dt)
  if type(oldUpdate) == "function" then oldUpdate(dt) end

  if s.mode == "join" then
    if s.activeDescriptor then
      pcall(npc.setItemSlot, "primary", s.activeDescriptor)
      pcall(npc.setItemSlot, "alt", nil)
      pcall(npc.setItemSlot, "sheathedprimary", nil)
      pcall(npc.setItemSlot, "sheathedalt", nil)
    end
    if mcontroller then
      pcall(mcontroller.clearControls)
      pcall(mcontroller.controlApproachXVelocity, 0, 1000)
    end
    s.playTime = (s.playTime or 0) + dt
    if s.noteGrace > 0 then
      s.noteGrace = s.noteGrace - dt
      if s.noteGrace <= 0 then s.notePlaying = false end
    end
    if s.notePlaying then aimAtPlayAngle() else aimAtAngle(s.angle) end
  end
end

function uninit()
  stopReaction()
  if type(oldUninit) == "function" then oldUninit() end
end
