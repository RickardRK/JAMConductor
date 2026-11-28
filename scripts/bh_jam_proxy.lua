local targetId
local instrumentKind
local band = "bh_jam"
local started = false
local targetLostTime = 0
local lastNote = nil
local pendingAbc = nil
local pendingDelay = 0
local ownerId = nil
local currentAbc = nil
local muted = false

local function sendNote(playing)
  if targetId then
    pcall(world.sendEntityMessage, targetId, "bh_jam_note", playing == true)
  end
  lastNote = playing == true
end

local function followTarget()
  if not targetId then return false end
  local ok, pos = pcall(world.entityPosition, targetId)
  if not ok or type(pos) ~= "table" then return false end
  pcall(mcontroller.setPosition, pos)
  pcall(mcontroller.setVelocity, {0, 0})
  return true
end

local FALLBACK_ITEMS = {
  grandpiano = "piano",
  acousticguitar = "acousticguitar",
  musicbox = "musicbox"
}

local function setInstrument(kind)
  if type(kind) ~= "string" or kind == "" then kind = "acousticguitar" end
  instrumentKind = kind
  local itemName = FALLBACK_ITEMS[kind] or kind
  sb.logInfo("bh_jam proxy set kind=" .. tostring(kind) .. " item=" .. tostring(itemName))
  pcall(npc.setItemSlot, "primary", {
    name = itemName,
    count = 1,
    parameters = {
      image = "/items/instruments/bh_jamaudioproxy/transparent.png",
      activeImage = "/items/instruments/bh_jamaudioproxy/transparent.png"
    }
  })
end

local function notifyInstrument(kind)
  if not targetId then return end
  local item = FALLBACK_ITEMS[kind] or kind
  pcall(world.sendEntityMessage, targetId, "bh_npc_instrument", {
    item = item,
    kind = kind
  })
end

local function playAbc(abc)
  if type(abc) ~= "string" or abc == "" then return false end
  if muted then return false end
  pcall(songbook.stop)
  sb.logInfo("bh_jam proxy play target=" .. tostring(targetId) .. " kind=" .. tostring(instrumentKind)
      .. " abcLen=" .. tostring(#abc) .. " band=" .. tostring(band))
  local ok, ret = pcall(songbook.play, {abc = abc}, band)
  if ok and ret ~= false then
    currentAbc = abc
    started = true
    if targetId then
      local item = FALLBACK_ITEMS[instrumentKind] or instrumentKind
      pcall(world.sendEntityMessage, targetId, "bh_jam_set", {instrument = item})
      pcall(world.sendEntityMessage, targetId, "bh_jam_play", true)
    end
    return true
  end
  started = false
  sb.logWarn("%s", "bh_jam proxy: play failed, instrument stays locked")
  return false
end

function init()
  script.setUpdateDelta(1)
  pcall(npc.setDeathParticleBurst, nil)

  targetId = config.getParameter("targetId")
  instrumentKind = config.getParameter("instrumentKind", "acousticguitar")
  if type(instrumentKind) ~= "string" or instrumentKind == "" then instrumentKind = "acousticguitar" end
  band = config.getParameter("band", "bh_jam")
  ownerId = config.getParameter("ownerId")

  pcall(npc.setInteractive, false)
  pcall(npc.setDisplayNametag, false)
  pcall(npc.disableWornArmor, true)
  pcall(npc.setKeepAlive, true)
  pcall(npc.setDropPools, {})
  for _, slot in ipairs({"head", "chest", "legs", "back"}) do
    pcall(npc.setItemSlot, slot, nil)
  end

  setInstrument(instrumentKind)

  message.setHandler("bh_jam_proxy_song", function(_, _, payload)
    if type(payload) ~= "table" then return end
    if type(payload.instrumentKind) == "string" and payload.instrumentKind ~= "" then
      setInstrument(payload.instrumentKind)
      notifyInstrument(payload.instrumentKind)
    end
    if type(payload.band) == "string" and payload.band ~= "" then
      band = payload.band
    end
    local song = payload.song
    if type(song) == "table" and type(song.abc) == "string" then
      pcall(songbook.stop)
      started = false
      targetLostTime = 0
      lastNote = nil
      pendingAbc = song.abc
      currentAbc = nil
      pendingDelay = 0.01
      if targetId then
        pcall(world.sendEntityMessage, targetId, "bh_jam_play", false)
        pcall(world.sendEntityMessage, targetId, "bh_jam_idle_stop")
        if muted then
          pcall(world.sendEntityMessage, targetId, "bh_jam_wander", false)
        end
      end
    end
  end)

  message.setHandler("bh_jam_proxy_refresh", function()
    setInstrument(instrumentKind)
    notifyInstrument(instrumentKind)
  end)

  message.setHandler("bh_jam_proxy_mute", function(_, _, args)
    muted = type(args) == "table" and args.muted == true
    if muted then
      pcall(songbook.stop)
      started = false
      if targetId then
        pcall(world.sendEntityMessage, targetId, "bh_jam_play", false)
        pcall(world.sendEntityMessage, targetId, "bh_jam_idle")
      end
    else
      if pendingAbc then
        pendingDelay = math.max(pendingDelay, 0.01)
      else
        local abc = currentAbc
        if abc then
          started = playAbc(abc)
          if not started then
            pendingAbc = abc
            pendingDelay = 0.5
          end
        end
      end
      if targetId and not pendingAbc then
        if started then
          local item = FALLBACK_ITEMS[instrumentKind] or instrumentKind
          pcall(world.sendEntityMessage, targetId, "bh_jam_set", {instrument = item})
          pcall(world.sendEntityMessage, targetId, "bh_jam_play", true)
        else
          pcall(world.sendEntityMessage, targetId, "bh_jam_play", false)
        end
      end
    end
  end)

  message.setHandler("bh_jam_proxy_stop", function()
    pcall(songbook.stop)
    started = false
    targetLostTime = 0
    pendingAbc = nil
    currentAbc = nil
    muted = false
    sendNote(false)
    if targetId then
      pcall(world.sendEntityMessage, targetId, "bh_jam_play", false)
      pcall(world.sendEntityMessage, targetId, "bh_jam_idle_stop")
      pcall(world.sendEntityMessage, targetId, "bh_jam_wander", false)
    end
    if ownerId then
      pcall(world.sendEntityMessage, ownerId, "bh_jam_proxy_ended", entity.id())
    end
  end)

  message.setHandler("bh_jam_proxy_despawn", function()
    pcall(songbook.stop)
    started = false
    pendingAbc = nil
    currentAbc = nil
    sendNote(false)
    if targetId then
      pcall(world.sendEntityMessage, targetId, "bh_jam_play", false)
      pcall(world.sendEntityMessage, targetId, "bh_jam_idle_stop")
      pcall(world.sendEntityMessage, targetId, "bh_jam_wander", false)
    end
    pcall(npc.setDeathParticleBurst, nil)
    pcall(status.setResource, "health", 0)
  end)

  followTarget()
end

function update(dt)
  if not followTarget() then
    targetLostTime = targetLostTime + dt
    if targetLostTime >= 2.0 then
      pcall(songbook.stop)
      started = false
      if ownerId then
        pcall(world.sendEntityMessage, ownerId, "bh_jam_proxy_ended", entity.id())
      end
      pcall(status.setResource, "health", 0)
    end
    return
  end
  targetLostTime = 0

  if pendingAbc and not muted then
    pendingDelay = pendingDelay - dt
    if pendingDelay <= 0 then
      local okCurrent, current = pcall(songbook.instrument)
      if okCurrent and type(current) == "string" and current ~= "" then
        local okPlay = playAbc(pendingAbc)
        if okPlay then
          pendingAbc = nil
        else
          pendingDelay = 0.5
        end
      else
        setInstrument(instrumentKind)
        pendingDelay = 0.5
      end
    end
  end

  if started then
    local okActive, isActive = pcall(songbook.active)
    if okActive and not isActive then
      started = false
      sb.logInfo("bh_jam proxy natural end owner=" .. tostring(ownerId) .. " target=" .. tostring(targetId) .. " entity=" .. tostring(entity.id()))
      sendNote(false)
      if targetId then
        pcall(world.sendEntityMessage, targetId, "bh_jam_play", false)
        pcall(world.sendEntityMessage, targetId, "bh_jam_idle")
      end
      if ownerId then
        pcall(world.sendEntityMessage, ownerId, "bh_jam_proxy_ended", entity.id())
      end
    else
      local ok, playing = pcall(songbook.instrumentPlaying)
      if ok and playing ~= lastNote then
        sendNote(playing)
      end
    end
  end
end
