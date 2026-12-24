local invisible = "?multiply=ffffff00"

local state = {
  proxies = {},
  usedKinds = {},
  ambient = {},
  dancers = {},
  ambientTimer = 0,
  ambientKey = nil,
  band = "bh_jam",
  runningKey = nil,
  ended = {},
  waiting = false,
  waitTimer = 0,
  finishedKey = nil,
  pendingBandKey = nil,
  performanceIdle = 0,
  sessionAuthorized = false,
  performanceTransitioning = false,
  wasActive = false,
  observerTimer = 0,
  pausedProxies = {},
  inactiveTime = 0,
  teamKey = nil,
  teamBand = nil,
  teamCaptain = nil,
  teamAssignments = {},
  teamMembers = {},
  teamReservedTracks = {},
  teamReservedKinds = {},
  teamPending = nil,
  teamJoined = nil,
  teamInactive = 0,
  teamCoverInactive = 0,
  teamActiveTimer = 0,
  lastTeamHeldKind = nil,
  lastInstrumentKind = nil,
  teamResumePending = false,
  teamResumeTimer = 0,
  teamResumeCooldowns = {},
  teamCoverTimer = 0,
  lastTeamReportKind = nil,
  teamCheckTimer = 0,
  teamOfferTimer = 0,
  teamMemberLogKey = nil,
  ambientAssignmentsKey = nil,
  ambientAssignments = {},
  captainTrack = nil,
  captainBackup = nil,
  captainTookOver = false,
  captainBackupCooldown = 0,
  captainSongInactiveTime = 0,
  teamCaptainInactive = 0,
  teamUnison = false,
  mutedTargets = {},
  pausedRetryTimer = 0,
  playerLeadWait = 0,
  proxyByTarget = {},
  parked = {}
}

local NOTE_BASE = {C = 0, D = 2, E = 4, F = 5, G = 7, A = 9, B = 11}

local instruments = {
  {item = "piano", kind = "grandpiano"},
  {item = "acousticguitar", kind = "acousticguitar"},
  {item = "bassguitar", kind = "bassguitar"},
  {item = "harp", kind = "harp"},
  {item = "violin", kind = "violin"},
  {item = "flute", kind = "flute"},
  {item = "saxophone", kind = "saxophone"},
  {item = "trumpet", kind = "trumpet"},
  {item = "drumkit", kind = "drumkit"},
  {item = "musicbox", kind = "musicbox"},
  {item = "electricbass", kind = "electricbass"},
  {item = "leadguitar", kind = "leadguitar"},
  {item = "banjo", kind = "banjo"},
  {item = "clarinet", kind = "clarinet"},
  {item = "oboe", kind = "oboe"},
  {item = "ocarina", kind = "ocarina"},
  {item = "steeldrum", kind = "steeldrum"},
  {item = "koto", kind = "koto"},
  {item = "dulcimer", kind = "dulcimer"},
  {item = "brightpiano", kind = "brightpiano"},
  {item = "reedorgan", kind = "reedorgan"},
  {item = "spaceorgan", kind = "spaceorgan"},
  {item = "squarewave", kind = "squarewave"},
  {item = "bones", kind = "bones"},
  {item = "keyboard", kind = "keyboard"},
  {item = "accordion", kind = "accordion"},
  {item = "rockorgan", kind = "rockorgan"},
  {item = "overdriveguitar", kind = "overdriveguitar"},
  {item = "nylonguitar", kind = "nylonguitar"},
  {item = "harmonica", kind = "harmonica"},
  {item = "microphone", kind = "microphone"},
  {item = "microphonefem", kind = "microphonefem"}
}

local SOLO_WEIGHTS = {
  piano = 8, acousticguitar = 8, violin = 8, flute = 8,
  harp = 8, saxophone = 8, clarinet = 8, oboe = 8,
  trumpet = 8, leadguitar = 8, nylonguitar = 8,
  overdriveguitar = 8, banjo = 8, koto = 8, dulcimer = 8,
  brightpiano = 8, musicbox = 8, reedorgan = 8,
  harmonica = 8, ocarina = 8, bones = 8,
  drumkit = 1, steeldrum = 1, keyboard = 1, squarewave = 1
}

local rangeCache = {}

local function parseAbcRange(abc)
  return 21, 108
end

local function tuningRange(kind)
  if rangeCache[kind] ~= nil then return rangeCache[kind] end
  local ok, tuning = pcall(root.assetJson, "/sfx/instruments/" .. kind .. "/tuning.config")
  if not ok or type(tuning) ~= "table" or type(tuning.mapping) ~= "table" then
    rangeCache[kind] = false
    return false
  end
  local lo, hi = 999, -999
  for key in pairs(tuning.mapping) do
    local n = tonumber(key)
    if n then
      if n < lo then lo = n end
      if n > hi then hi = n end
    end
  end
  if lo > hi then
    rangeCache[kind] = false
    return false
  end
  rangeCache[kind] = {lo = lo, hi = hi}
  return rangeCache[kind]
end

local function titleFromAbc(abc)
  return (tostring(abc):match("T:%s*([^\n]+)") or "")
end

local function trackRole(text)
  local t = string.lower(text or "")
  if t:find("percussion", 1, true) or t:find("drum", 1, true) then
    return "rhythm"
  elseif t:find("bass", 1, true) then
    return "bass"
  elseif t:find("piano", 1, true) or t:find("string", 1, true) or t:find("harp", 1, true)
      or t:find("choir", 1, true) or t:find("pad", 1, true) or t:find("organ", 1, true) then
    return "harmony"
  elseif t:find("guitar", 1, true) or t:find("sax", 1, true) or t:find("trumpet", 1, true)
      or t:find("flute", 1, true) or t:find("violin", 1, true) or t:find("lead", 1, true) then
    return "lead"
  end
  return "other"
end

local function preferredInstruments(text)
  local t = string.lower(text or "")

  if t:find("percussion", 1, true) or t:find("drum kit", 1, true)
      or t:find("drumkit", 1, true) or t:find("timpani", 1, true)
      or t:find("taiko", 1, true) or t:find("melodic tom", 1, true)
      or t:find("synth drum", 1, true) or t:find("reverse cymbal", 1, true)
      or t:find("orchestra hit", 1, true) or t:find("applause", 1, true)
      or t:find("gunshot", 1, true) or t:find("seashore", 1, true)
      or t:find("helicopter", 1, true) or t:find("telephone", 1, true)
      or t:find("bird tweet", 1, true) then
    return {{item = "drumkit", kind = "drumkit"}, {item = "steeldrum", kind = "steeldrum"}}
  elseif t:find("bass", 1, true) or t:find("fretless", 1, true) or t:find("slap", 1, true) then
    return {{item = "electricbass", kind = "electricbass"}, {item = "bassguitar", kind = "bassguitar"}}
  elseif t:find("high-pitch", 1, true) or t:find("high pitch", 1, true) then
    return {{item = "microphonefem", kind = "microphonefem"}}
  elseif t:find("low-pitch", 1, true) or t:find("low pitch", 1, true) then
    return {{item = "microphone", kind = "microphone"}}
  elseif t:find("bright piano", 1, true) or t:find("bright acoustic", 1, true) then
    return {{item = "brightpiano", kind = "brightpiano"}, {item = "piano", kind = "grandpiano"}}
  elseif t:find("piano", 1, true) then
    return {{item = "piano", kind = "grandpiano"}, {item = "brightpiano", kind = "brightpiano"}}
  elseif t:find("harpsichord", 1, true) or t:find("clavinet", 1, true) then
    return {{item = "keyboard", kind = "keyboard"}, {item = "brightpiano", kind = "brightpiano"}}
  elseif t:find("music box", 1, true) then
    return {{item = "musicbox", kind = "musicbox"}}
  elseif t:find("glock", 1, true) or t:find("celesta", 1, true)
      or t:find("vibraphone", 1, true) or t:find("marimba", 1, true)
      or t:find("xylophone", 1, true) or t:find("tubular", 1, true)
      or t:find("dulcimer", 1, true) or t:find("hammer", 1, true) then
    return {{item = "dulcimer", kind = "dulcimer"}, {item = "brightpiano", kind = "brightpiano"}}
  elseif t:find("rock organ", 1, true) then
    return {{item = "rockorgan", kind = "rockorgan"}}
  elseif t:find("accordion", 1, true) then
    return {{item = "accordion", kind = "accordion"}}
  elseif t:find("harmonica", 1, true) then
    return {{item = "harmonica", kind = "harmonica"}}
  elseif t:find("organ", 1, true) or t:find("drawbar", 1, true) then
    return {{item = "reedorgan", kind = "reedorgan"}, {item = "spaceorgan", kind = "spaceorgan"}}
  elseif t:find("overdrive", 1, true) or t:find("distortion", 1, true) then
    return {{item = "overdriveguitar", kind = "overdriveguitar"}}
  elseif t:find("nylon", 1, true) then
    return {{item = "nylonguitar", kind = "nylonguitar"}}
  elseif t:find("steel", 1, true) or t:find("acoustic", 1, true) or t:find("clean", 1, true) then
    return {{item = "acousticguitar", kind = "acousticguitar"}, {item = "nylonguitar", kind = "nylonguitar"}}
  elseif t:find("jazz", 1, true) or t:find("muted", 1, true) or t:find("harmonics", 1, true) then
    return {{item = "leadguitar", kind = "leadguitar"}, {item = "nylonguitar", kind = "nylonguitar"}}
  elseif t:find("lead guitar", 1, true) then
    return {{item = "leadguitar", kind = "leadguitar"}}
  elseif t:find("guitar", 1, true) then
    return {{item = "leadguitar", kind = "leadguitar"}, {item = "nylonguitar", kind = "nylonguitar"}}
  elseif t:find("violin", 1, true) or t:find("viola", 1, true)
      or t:find("cello", 1, true) or t:find("contrabass", 1, true)
      or t:find("fiddle", 1, true) then
    return {{item = "violin", kind = "violin"}}
  elseif t:find("string", 1, true) or t:find("ensemble", 1, true)
      or t:find("harp", 1, true) or t:find("tremolo", 1, true)
      or t:find("pizzicato", 1, true) then
    return {{item = "harp", kind = "harp"}}
  elseif t:find("trumpet", 1, true) or t:find("trombone", 1, true)
      or t:find("tuba", 1, true) or t:find("french horn", 1, true)
      or t:find("brass", 1, true) then
    return {{item = "trumpet", kind = "trumpet"}}
  elseif t:find("sax", 1, true) then
    return {{item = "saxophone", kind = "saxophone"}}
  elseif t:find("oboe", 1, true) or t:find("english horn", 1, true)
      or t:find("bassoon", 1, true) then
    return {{item = "oboe", kind = "oboe"}, {item = "clarinet", kind = "clarinet"}}
  elseif t:find("clarinet", 1, true) then
    return {{item = "clarinet", kind = "clarinet"}}
  elseif t:find("flute", 1, true) or t:find("piccolo", 1, true)
      or t:find("recorder", 1, true) or t:find("whistle", 1, true) then
    return {{item = "flute", kind = "flute"}, {item = "ocarina", kind = "ocarina"}}
  elseif t:find("ocarina", 1, true) or t:find("shakuhachi", 1, true)
      or t:find("blown bottle", 1, true) then
    return {{item = "ocarina", kind = "ocarina"}, {item = "flute", kind = "flute"}}
  elseif t:find("space synth", 1, true) then
    return {{item = "spaceorgan", kind = "spaceorgan"}}
  elseif t:find("pad", 1, true) or t:find("new age", 1, true)
      or t:find("polysynth", 1, true) or t:find("bowed", 1, true)
      or t:find("metallic", 1, true) or t:find("halo", 1, true)
      or t:find("sweep", 1, true) or t:find("synth string", 1, true) then
    return {{item = "spaceorgan", kind = "spaceorgan"}, {item = "reedorgan", kind = "reedorgan"}}
  elseif t:find("lead", 1, true) or t:find("saw", 1, true)
      or t:find("square", 1, true) or t:find("synth", 1, true)
      or t:find("fx", 1, true) then
    return {{item = "squarewave", kind = "squarewave"}}
  elseif t:find("choir", 1, true) or t:find("aahs", 1, true)
      or t:find("voice", 1, true) or t:find("vocal", 1, true) then
    return {{item = "reedorgan", kind = "reedorgan"}, {item = "microphone", kind = "microphone"}}
  elseif t:find("sitar", 1, true) or t:find("shamisen", 1, true) or t:find("koto", 1, true) then
    return {{item = "koto", kind = "koto"}}
  elseif t:find("banjo", 1, true) then
    return {{item = "banjo", kind = "banjo"}}
  elseif t:find("kalimba", 1, true) or t:find("tinkle", 1, true) then
    return {{item = "musicbox", kind = "musicbox"}, {item = "dulcimer", kind = "dulcimer"}}
  elseif t:find("bagpipe", 1, true) or t:find("shanai", 1, true) then
    return {{item = "flute", kind = "flute"}, {item = "oboe", kind = "oboe"}}
  elseif t:find("agogo", 1, true) or t:find("steel drum", 1, true)
      or t:find("woodblock", 1, true) then
    return {{item = "steeldrum", kind = "steeldrum"}, {item = "bones", kind = "bones"}}
  elseif t:find("microphone", 1, true) or t:find("mic", 1, true) then
    return {{item = "microphone", kind = "microphone"}}
  elseif t:find("keyboard", 1, true) or t:find("model m", 1, true) then
    return {{item = "keyboard", kind = "keyboard"}}
  end
  return {{item = "piano", kind = "grandpiano"}}
end

local function compatible(entry, songMin, songMax, playerKind)
  if entry.kind == playerKind then return false end
  local range = tuningRange(entry.kind)
  return range and range.lo <= songMin and range.hi >= songMax
end

local function stripTrailingBrackets(text)
  while true do
    local stripped = text:gsub("%s*%b()%s*$", "")
    stripped = stripped:gsub("%s*%b[]%s*$", "")
    if stripped == text then break end
    text = stripped
  end
  return text
end

local SUFFIXES = {
  "piano", "bass", "guitar", "violin", "drum", "drums", "sax",
  "trumpet", "flute", "organ", "pad", "choir", "mix", "inst", "part", "ver"
}

local function stripSuffix(text)
  local changed = true
  while changed do
    changed = false
    local lower = string.lower(text)
    for _, suffix in ipairs(SUFFIXES) do
      local n = #suffix
      if #text > n and string.sub(lower, -n) == string.lower(suffix) then
        text = string.sub(text, 1, #text - n)
        changed = true
        break
      end
    end
    local trimmed = text:gsub("[%s_%-%d]+$", "")
    if trimmed ~= text then
      text = trimmed
      changed = true
    end
  end
  return text
end

local function songKey(path)
  local base = path:match("([^/]+)%.abc$") or ""
  base = stripTrailingBrackets(base)
  base = stripSuffix(base)

  -- Strip one trailing " - instrument" / "_instrument" segment.
  local beforeSep = base:match("^(.*)[%s_%-]+[^%s_%-]+$")
  if beforeSep and #beforeSep >= 2 then
    base = beforeSep
  end

  base = base:gsub("[%s_%-]+", " "):gsub("^%s+", ""):gsub("%s+$", "")
  if #base < 2 then return nil end
  return base
end

local function hasNotes(abc)
  local body = tostring(abc):match("K:[^\n]*\n(.*)") or tostring(abc)
  for line in body:gmatch("[^\n]+") do
    if not line:match("^%s*[A-Za-z]:") and line:match("[A-Ga-g]") then
      return true
    end
  end
  return false
end

local function computeSiblingAssignments(song, playerKind)
  if type(song.resource) ~= "string" then return nil end
  local dir = song.resource:match("^(.*)/[^/]+$")
  if not dir then return nil end

  local ok, paths = pcall(root.assetJson, "/songs/bh_abc_index.json")
  if not ok or type(paths) ~= "table" then return nil end

  local dirPaths = {}
  for _, path in ipairs(paths) do
    if type(path) == "string" and path ~= song.resource
        and path:sub(1, #dir + 1) == dir .. "/" then
      table.insert(dirPaths, path)
    end
  end

  local group = {}
  local currentKey = songKey(song.resource)
  if currentKey then
    for _, path in ipairs(dirPaths) do
      if songKey(path) == currentKey then table.insert(group, path) end
    end
  end

  -- A dedicated track folder is recognized only when the current song is
  -- itself a "Track N" file and every sibling is too. Category folders often
  -- contain one Track N file next to unrelated standalone songs.
  local currentFilename = song.resource:match("([^/]+)$") or song.resource
  local currentHasTrack = currentFilename:lower():match("track%s*%d+") ~= nil
  if currentHasTrack and #group < 4 and #dirPaths > 0 and #dirPaths <= 20 then
    local allTrackFiles = true
    for _, path in ipairs(dirPaths) do
      local filename = path:match("([^/]+)$") or path
      if not filename:lower():match("track%s*%d+") then
        allTrackFiles = false
        break
      end
    end
    if allTrackFiles then group = dirPaths end
  end
  if #group == 0 then return nil end

  local tracks = {}
  for _, path in ipairs(group) do
    if #tracks >= #instruments then break end
    local okAbc, abc = pcall(root.assetData, path)
    if okAbc and type(abc) == "string" and abc ~= "" then
      local minNote, maxNote = parseAbcRange(abc)
      if minNote then
        local title = titleFromAbc(abc)
        local filename = path:match("([^/]+)$") or ""
        local text = title .. " " .. filename
        local fileRole = trackRole(filename)
        local role = fileRole
        if role == "other" then role = trackRole(title) end
        if role == "other" then role = trackRole(text) end
        table.insert(tracks, {
          path = path,
          abc = abc,
          text = text,
          titleText = title,
          filenameText = filename,
          role = role,
          hasNotes = hasNotes(abc),
          minNote = minNote,
          maxNote = maxNote
        })
      end
    end
  end
  sb.logInfo("bh_jam: group " .. tostring(#group) .. " tracks, usable " .. tostring(#tracks))
  if #tracks == 0 then return nil end

  local rng = sb.makeRandomSource()
  for i = #tracks, 2, -1 do
    local j = (rng:randu32() % i) + 1
    tracks[i], tracks[j] = tracks[j], tracks[i]
  end
  table.sort(tracks, function(a, b)
    if a.hasNotes ~= b.hasNotes then return a.hasNotes end
    return false
  end)

  local usedKinds = {}
  local usedTracks = {}
  local assignments = {}

  local function assignTrack(track)
    if not track or usedTracks[track.path] or #assignments >= #instruments then return end
    local chosen = nil
    local preferences = preferredInstruments(track.filenameText)
    if #preferences == 0 then preferences = preferredInstruments(track.titleText) end
    if #preferences == 0 then preferences = preferredInstruments(track.text) end
    for _, entry in ipairs(preferences) do
      if compatible(entry, track.minNote, track.maxNote, playerKind)
          and not usedKinds[entry.kind] then
        chosen = entry
        break
      end
    end
    if not chosen then
      for _, entry in ipairs(instruments) do
        if compatible(entry, track.minNote, track.maxNote, playerKind)
            and not usedKinds[entry.kind] then
          chosen = entry
          break
        end
      end
    end
    if chosen then
      usedTracks[track.path] = true
      usedKinds[chosen.kind] = true
      table.insert(assignments, {
        song = {resource = track.path, abc = track.abc},
        item = chosen.item,
        kind = chosen.kind
      })
    end
  end

  for _, role in ipairs({"bass", "rhythm", "harmony", "lead"}) do
    for _, track in ipairs(tracks) do
      if track.role == role then
        assignTrack(track)
        break
      end
    end
  end

  for _, track in ipairs(tracks) do
    if #assignments >= #instruments then break end
    assignTrack(track)
  end

  sb.logInfo("bh_jam: group " .. tostring(#group) .. " tracks, assignments " .. tostring(#assignments))
  if #assignments == 0 then return nil end
  return assignments
end

local function songPerformanceKey(song)
  if type(song) ~= "table" then return "?" end
  local resource = tostring(song.resource or "")
  local abc = type(song.abc) == "string" and song.abc or ""
  local h = 5381
  for i = 1, #abc do
    h = (h * 33 + string.byte(abc, i)) % 4294967296
  end
  return resource .. "|" .. tostring(#abc) .. "|" .. tostring(h)
end

local assignmentCache = {}

local function siblingAssignments(song, playerKind)
  local key = songPerformanceKey(song) .. "|" .. tostring(playerKind)
  local cached = assignmentCache[key]
  if cached ~= nil then return cached or nil end
  local result = computeSiblingAssignments(song, playerKind)
  assignmentCache[key] = result or false
  return result
end

local function instrumentRole(kind)
  if kind:find("bass", 1, true) then return "bass" end
  if kind:find("drum", 1, true) or kind:find("steel", 1, true) or kind:find("bone", 1, true) then
    return "rhythm"
  end
  if kind:find("piano", 1, true) or kind:find("harp", 1, true) or kind:find("koto", 1, true)
      or kind:find("dulcimer", 1, true) or kind:find("musicbox", 1, true)
      or kind:find("organ", 1, true) or kind:find("accordion", 1, true)
      or kind:find("keyboard", 1, true) then
    return "harmony"
  end
  return "lead"
end

local function pickSoloInstrument(usedKinds, playerKind)
  local pool = {}
  for _, entry in ipairs(instruments) do
    if not usedKinds[entry.kind] and entry.kind ~= playerKind then
      local weight = SOLO_WEIGHTS[entry.item]
      if weight then
        for i = 1, weight do table.insert(pool, entry) end
      end
    end
  end
  if #pool == 0 then return nil end
  local rng = sb.makeRandomSource()
  local entry = pool[(rng:randu32() % #pool) + 1]
  usedKinds[entry.kind] = true
  return entry
end

local function currentPlayerOwnerKey()
  local ok, uid = pcall(world.entityUniqueId, player.id())
  if ok and type(uid) == "string" and uid ~= "" then return uid end
  local okName, name = pcall(world.entityName, player.id())
  if okName and type(name) == "string" and name ~= "" then return "name:" .. name end
  return "entity:" .. tostring(player.id())
end

local function teamLeaderEntity()
  if not team or type(team.isTeamLeader) ~= "function" then return nil end
  local okMembers, members = pcall(player.teamMembers)
  if not okMembers or type(members) ~= "table" then return nil end
  for _, member in ipairs(members) do
    if type(member) == "table" and member.uuid then
      local okLeader, isLeader = pcall(team.isTeamLeader, member.uuid)
      if okLeader and isLeader and member.entity then return member.entity end
    end
  end
  return nil
end

local function targetOwnedByOther(targetId)
  if not targetId then return false end
  local groups = world.getProperty("bh_jam_groups")
  local owners = world.getProperty("bh_jam_target_owners")
  if type(groups) ~= "table" or type(owners) ~= "table" then return false end
  local me = currentPlayerOwnerKey()
  for boxId, ids in pairs(groups) do
    if type(ids) == "table" then
      for _, id in ipairs(ids) do
        if id == targetId then
          local owner = owners[boxId]
          if owner and owner ~= "" and owner ~= me then return true end
        end
      end
    end
  end
  return false
end

local function stopTargetAnimation(targetId)
  if not targetId then return end
  pcall(world.sendEntityMessage, targetId, "bh_jam_play", false)
  pcall(world.sendEntityMessage, targetId, "bh_jam_idle_stop")
  pcall(world.sendEntityMessage, targetId, "bh_jam_wander", false)
end

local function hideTarget(targetId)
  if targetId then pcall(world.sendEntityMessage, targetId, "bh_jam_hide") end
end

local function showTarget(targetId)
  if targetId then pcall(world.sendEntityMessage, targetId, "bh_jam_show") end
end

local function syncProxyMute(proxy)
  if not proxy or not proxy.id then return end
  local muted = proxy.targetId and state.mutedTargets[proxy.targetId] == true or false
  pcall(world.sendEntityMessage, proxy.id, "bh_jam_proxy_mute", {muted = muted})
end

local function rebuildUsedKinds()
  local used = {}
  for _, list in ipairs({state.proxies, state.parked, state.ambient}) do
    for _, proxy in ipairs(list) do
      if proxy and proxy.kind then used[proxy.kind] = true end
    end
  end
  for kind in pairs(state.teamReservedKinds or {}) do
    used[kind] = true
  end
  if state.captainBackup and state.captainBackup.kind then
    used[state.captainBackup.kind] = true
  end
  state.usedKinds = used
end

local function spawnProxyFor(targetId, item, kind, band)
  if targetOwnedByOther(targetId) then return false end
  if state.proxyByTarget[targetId] then return false end
  if not state.sessionAuthorized then return false end
  if not targetId or not item or not kind then return false end
  local okPos, pos = pcall(world.entityPosition, targetId)
  if not okPos or type(pos) ~= "table" then return false end

  local overrides = {
    clientEntityMode = "ClientMasterAllowed",
    scripts = {"/scripts/bh_jam_proxy.lua"},
    initialScriptDelta = 1,
    persistent = false,
    keepAlive = false,
    disableWornArmor = true,
    identity = {
      name = "",
      bodyDirectives = invisible,
      emoteDirectives = invisible,
      hairDirectives = invisible,
      facialHairDirectives = invisible,
      facialMaskDirectives = invisible
    },
    scriptConfig = {
      targetId = targetId,
      instrumentKind = kind,
      band = band,
      ownerId = player.id()
    }
  }

  local ok, proxyId = pcall(world.spawnNpc, pos, "human", "villager", 1, nil, overrides)
  if not ok or not proxyId then return false end
  local proxy = {
    id = proxyId,
    targetId = targetId,
    item = item,
    kind = kind,
    band = band
  }
  table.insert(state.proxies, proxy)
  state.proxyByTarget[targetId] = proxy
  syncProxyMute(proxy)
  state.usedKinds[kind] = true
  return true
end

local function resumePausedProxies()
  local paused = state.pausedProxies
  local failed = {}
  for _, entry in ipairs(paused) do
    if not spawnProxyFor(entry.targetId, entry.item, entry.kind, entry.band or state.band) then
      entry.attempts = (entry.attempts or 0) + 1
      if entry.attempts < 5 then
        table.insert(failed, entry)
      else
        sb.logInfo("bh_jam: dropping paused proxy target=" .. tostring(entry.targetId) .. " after 5 failures")
      end
    end
  end
  state.pausedProxies = failed
  local pos = nil
  if mcontroller then
    local okPos, value = pcall(mcontroller.position)
    if okPos then pos = value end
  end
  if type(pos) == "table" then
    local okBoxes, boxes = pcall(world.objectQuery, pos, 200, {name = "bh_jambox"})
    if okBoxes and type(boxes) == "table" then
      for _, boxId in ipairs(boxes) do
        pcall(world.sendEntityMessage, boxId, "bh_jam_box_resume", {owner = currentPlayerOwnerKey()})
      end
    end
  end
end

local function send(proxy, payload)
  if proxy and proxy.id and world.entityExists(proxy.id) then
    pcall(world.sendEntityMessage, proxy.id, "bh_jam_proxy_song", payload)
  end
end

local function isKnownInstrumentKind(kind)
  if type(kind) ~= "string" then return false end
  for _, entry in ipairs(instruments) do
    if entry.kind == kind then return true end
  end
  return false
end

local function instrumentKindForItemName(name)
  if type(name) ~= "string" then return nil end
  for _, entry in ipairs(instruments) do
    if entry.item == name then return entry.kind end
  end
  return nil
end

local function seenKind(list, kind)
  for _, value in ipairs(list) do
    if value == kind then return true end
  end
  return false
end

local function heldInstrumentKinds()
  local kinds = {}
  local seen = {}
  if not player then return kinds end
  for _, getter in ipairs({player.primaryHandItem, player.altHandItem}) do
    local okItem, item = pcall(getter)
    if okItem and type(item) == "table" then
      local okConfig, itemConfig = pcall(root.itemConfig, item)
      if not okConfig or type(itemConfig) ~= "table" then
        itemConfig = nil
        if type(item.name) == "string" then
          local okName, namedConfig = pcall(root.itemConfig, item.name)
          if okName and type(namedConfig) == "table" then itemConfig = namedConfig end
        end
      end
      local category = itemConfig and itemConfig.category or nil
      local kind = (itemConfig and itemConfig.kind)
          or (item.parameters and item.parameters.kind)
          or instrumentKindForItemName(item.name)
          or (type(item.name) == "string" and item.name or nil)
      if type(kind) == "string" and kind ~= ""
          and (category == "musicalInstrument" or isKnownInstrumentKind(kind))
          and not seen[kind] then
        seen[kind] = true
        table.insert(kinds, kind)
      end
    end
  end
  return kinds
end

local function heldInstrumentKind()
  local kinds = heldInstrumentKinds()
  if #kinds > 0 then return kinds[1] end
  return nil
end

local function activeSongbookInstrument()
  if not songbook then return nil end
  local okActive, activeNow = pcall(songbook.active)
  local okPlaying, playingNow = pcall(songbook.instrumentPlaying)
  if not ((okActive and activeNow == true) or (okPlaying and playingNow == true)) then
    return nil
  end
  local ok, value = pcall(songbook.instrument)
  if ok and type(value) == "string" and value ~= "" and isKnownInstrumentKind(value) then
    return value
  end
  return nil
end

local function effectiveInstrumentKind()
  local kind = heldInstrumentKind()
  if kind then return kind end
  return activeSongbookInstrument()
end

local function isPercussionKind(kind)
  return kind == "drumkit" or kind == "steeldrum" or kind == "bones"
end

local function teamEntryAllowed(entry, heldKind)
  if not entry or not entry.song or not entry.kind then return false end
  local heldPerc = isPercussionKind(heldKind)
  local entryPerc = isPercussionKind(entry.kind)
  if heldPerc ~= entryPerc then return false end
  return true
end

local function findTeamEntry(heldKind)
  if state.teamUnison then
    local source = state.teamAssignments[1]
    if source and source.song then
      return {song = source.song, kind = heldKind, unison = true}
    end
  end
  local exact = nil
  local roleMatch = nil
  local fallback = {}
  local heldRole = instrumentRole(heldKind)
  for _, entry in ipairs(state.teamAssignments) do
    if entry.song and entry.song.resource
        and not state.teamReservedTracks[entry.song.resource]
        and not state.teamReservedKinds[entry.kind]
        and teamEntryAllowed(entry, heldKind) then
      if entry.kind == heldKind and not exact then
        exact = entry
      elseif instrumentRole(entry.kind) == heldRole and not roleMatch then
        roleMatch = entry
      else
        table.insert(fallback, entry)
      end
    end
  end
  if exact then return exact end
  if roleMatch then return roleMatch end
  if #fallback > 0 then
    local rng = sb.makeRandomSource()
    return fallback[(rng:randu32() % #fallback) + 1]
  end
  return nil
end

local function findActiveTeamEntry(kind)
  for i = #state.proxies, 1, -1 do
    local proxy = state.proxies[i]
    if proxy.kind == kind and proxy.trackResource and not proxy.captainBackupActive then
      for _, entry in ipairs(state.teamAssignments) do
        if entry.song and entry.song.resource == proxy.trackResource
            and not state.teamReservedTracks[proxy.trackResource] then
          return entry
        end
      end
    end
  end
  return nil
end

local function parkProxyAt(index)
  local proxy = table.remove(state.proxies, index)
  if not proxy then return end
  if proxy.id and world.entityExists(proxy.id) then
    pcall(world.sendEntityMessage, proxy.id, "bh_jam_proxy_stop")
  end
  if proxy.targetId then
    stopTargetAnimation(proxy.targetId)
    hideTarget(proxy.targetId)
  end
  proxy.trackResource = nil
  table.insert(state.parked, proxy)
end

local function instrumentEntryForKind(kind)
  if type(kind) ~= "string" then return nil end
  for _, entry in ipairs(instruments) do
    if entry.kind == kind then return entry end
  end
  return nil
end

local function parkProxyAsCaptainBackup(proxy)
  if not proxy or not state.captainTrack then return end
  if proxy.id and world.entityExists(proxy.id) then
    pcall(world.sendEntityMessage, proxy.id, "bh_jam_proxy_stop")
  end
  if proxy.targetId then
    stopTargetAnimation(proxy.targetId)
    hideTarget(proxy.targetId)
  end
  local alreadyParked = proxy.captainBackup == true
  proxy.captainBackup = true
  proxy.captainBackupActive = nil
  proxy.trackResource = state.captainTrack.song and state.captainTrack.song.resource
  if not alreadyParked then table.insert(state.parked, proxy) end
  state.captainBackup = proxy
end

local function prepareCaptainBackup(song, playerKind, band, remainingCount)
  local trackSong = song
  local trackKind = playerKind
  for _, entry in ipairs(state.teamAssignments or {}) do
    if entry.song and song and entry.song.resource == song.resource then
      trackSong = entry.song
      trackKind = entry.kind or trackKind
      break
    end
  end
  local choice = instrumentEntryForKind(trackKind) or instrumentEntryForKind(playerKind)
  if not choice then return end
  state.captainTrack = {
    song = trackSong,
    kind = trackKind,
    item = choice.item,
    band = band or state.band
  }
  local backup = state.captainBackup
  if not backup or not backup.id or not world.entityExists(backup.id)
      or not backup.targetId or not world.entityExists(backup.targetId) then
    backup = nil
    if #state.proxies > (remainingCount or 0) then
      backup = table.remove(state.proxies, #state.proxies)
    else
      for i = #state.parked, 1, -1 do
        local candidate = state.parked[i]
        if candidate and not candidate.captainBackup and not candidate.trackResource then
          backup = table.remove(state.parked, i)
          break
        end
      end
    end
  end
  if backup then
    parkProxyAsCaptainBackup(backup)
    sb.logInfo("bh_jam: captain backup ready " .. tostring(state.captainTrack.kind))
  else
    sb.logInfo("bh_jam: no spare npc for captain backup")
  end
end

local function notifyCaptainBackupState(active)
  local pos = nil
  if mcontroller then
    local okPos, value = pcall(mcontroller.position)
    if okPos then pos = value end
  end
  if type(pos) ~= "table" then return end
  local ok, boxes = pcall(world.objectQuery, pos, 200, {name = "bh_jambox"})
  if not ok or type(boxes) ~= "table" then return end
  for _, boxId in ipairs(boxes) do
    pcall(world.sendEntityMessage, boxId, "bh_jam_captain_backup", {active = active == true})
  end
end

local function activateCaptainBackup()
  local proxy = state.captainBackup
  local track = state.captainTrack
  if not proxy or not track or not track.song or not track.item or not track.kind then return false end
  for i = #state.parked, 1, -1 do
    if state.parked[i] == proxy then table.remove(state.parked, i) end
  end
  if not proxy.id or not world.entityExists(proxy.id)
      or not proxy.targetId or not world.entityExists(proxy.targetId) then
    state.captainBackup = nil
    return false
  end
  proxy.captainBackup = nil
  proxy.captainBackupActive = true
  showTarget(proxy.targetId)
  proxy.item = track.item
  proxy.kind = track.kind
  proxy.band = track.band or state.band
  proxy.trackResource = track.song.resource
  table.insert(state.proxies, proxy)
  state.captainBackup = nil
  state.captainTookOver = true
  send(proxy, {
    song = track.song,
    band = track.band or state.band,
    instrument = track.item,
    instrumentKind = track.kind
  })
  syncProxyMute(proxy)
  notifyCaptainBackupState(true)
  sb.logInfo("bh_jam: captain backup took over " .. tostring(track.kind))
  return true
end

local function resumeCaptainTrack(force)
  local track = state.captainTrack
  if not track or not track.song or not track.band then
    sb.logInfo("bh_jam: resume skipped no captain track")
    return
  end
  if not songbook then return end
  local heldKind = heldInstrumentKind()
  if not heldKind then
    sb.logInfo("bh_jam: resume skipped no held instrument")
    return
  end
  if force then
    pcall(songbook.stop)
  else
    local okActive, activeNow = pcall(songbook.active)
    if okActive and activeNow == true then return end
  end
  state.runningKey = songPerformanceKey(track.song)
  state.finishedKey = nil
  state.waiting = false
  local okPlay, playErr = pcall(songbook.play, track.song, track.band)
  sb.logInfo("bh_jam: captain resumed track " .. tostring(track.kind)
      .. " ok=" .. tostring(okPlay) .. " err=" .. tostring(playErr))
end

local function parkActiveCaptainBackup()
  for i = #state.proxies, 1, -1 do
    local proxy = state.proxies[i]
    if proxy.captainBackupActive then
      table.remove(state.proxies, i)
      parkProxyAsCaptainBackup(proxy)
      state.captainTookOver = false
      state.captainBackupCooldown = 1.0
      notifyCaptainBackupState(false)
      sb.logInfo("bh_jam: captain backup parked")
      resumeCaptainTrack(false)
      return
    end
  end
end

local function takeParkedForEntry(entry)
  if not entry or not entry.song then return false end
  local band = state.teamBand or state.band
  for i = #state.parked, 1, -1 do
    local proxy = state.parked[i]
    if proxy.captainBackup then
      -- Captain's dedicated backup must not be consumed by team tracks.
    elseif proxy.id and world.entityExists(proxy.id)
        and proxy.targetId and world.entityExists(proxy.targetId) then
      if state.proxyByTarget[proxy.targetId] and state.proxyByTarget[proxy.targetId] ~= proxy then
        return false
      end
      table.remove(state.parked, i)
      state.proxyByTarget[proxy.targetId] = proxy
      showTarget(proxy.targetId)
      proxy.item = entry.item
      proxy.kind = entry.kind
      proxy.band = band
      proxy.trackResource = entry.song.resource
      table.insert(state.proxies, proxy)
      send(proxy, {
        song = entry.song,
        band = band,
        instrument = entry.item,
        instrumentKind = entry.kind
      })
      syncProxyMute(proxy)
      sb.logInfo("bh_jam: parked npc took " .. tostring(entry.song.resource) .. " as " .. tostring(entry.kind))
      return proxy
    else
      table.remove(state.parked, i)
    end
  end
  return false
end

local function parkTeamCover(info)
  if not info or info.unison then
    if info then info.coverActive = false end
    return
  end
  for i = #state.proxies, 1, -1 do
    local proxy = state.proxies[i]
    if proxy.trackResource == info.resource and not proxy.captainBackup then
      parkProxyAt(i)
    end
  end
  info.coverActive = false
end

local allProxiesEnded

local function captainSongbookActive()
  if not songbook then return false end
  local ok, activeNow = pcall(songbook.active)
  return ok and activeNow == true
end

local function coverTeamMember(memberId)
  local info = state.teamMembers[memberId]
  if not info or info.unison or info.coverActive then return end
  if allProxiesEnded() or not captainSongbookActive() then return end
  local entry = nil
  for _, candidate in ipairs(state.teamAssignments) do
    if candidate.song and candidate.song.resource == info.resource then
      entry = candidate
      break
    end
  end
  if not entry then return end
  local proxy = takeParkedForEntry(entry)
  if proxy then
    proxy.teamCover = true
    info.coverActive = true
    sb.logInfo("bh_jam: team cover member " .. tostring(memberId) .. " resource=" .. tostring(info.resource))
  end
end

local function activateParkedForPerformance(limit)
  local activated = 0
  for i = #state.parked, 1, -1 do
    if limit and #state.proxies >= limit then break end
    local proxy = state.parked[i]
    if not proxy.captainBackup
        and proxy.id and world.entityExists(proxy.id)
        and proxy.targetId and world.entityExists(proxy.targetId) then
      local reserved = proxy.trackResource and state.teamReservedTracks[proxy.trackResource]
      if not reserved then
        table.remove(state.parked, i)
        showTarget(proxy.targetId)
        proxy.trackResource = nil
        table.insert(state.proxies, proxy)
        activated = activated + 1
      end
    end
  end
  if activated > 0 then
    sb.logInfo("bh_jam: activated " .. tostring(activated) .. " parked proxies, active=" .. tostring(#state.proxies))
  end
end

local releaseProxy

local function trimParkedExtras()
  local removed = 0
  for i = #state.parked, 1, -1 do
    local proxy = state.parked[i]
    if not proxy.captainBackup then
      table.remove(state.parked, i)
      releaseProxy(proxy, {despawnTarget = true})
      removed = removed + 1
    end
  end
  if removed > 0 then
    sb.logInfo("bh_jam: trimmed " .. tostring(removed) .. " parked extras")
  end
end

local function reserveTeamTrack(memberId, entry, heldKind)
  if state.teamMembers[memberId] then return end
  local resource = entry.song and entry.song.resource
  if entry.unison then
    state.teamMembers[memberId] = {
      resource = resource,
      kind = heldKind,
      trackKind = heldKind,
      unison = true
    }
    pcall(world.sendEntityMessage, memberId, "bh_team_join", {
      key = state.teamKey,
      band = state.teamBand,
      resource = resource,
      abc = entry.song.abc,
      captain = player.id(),
      kind = heldKind
    })
    sb.logInfo("bh_jam: team unison member " .. tostring(memberId) .. " added")
    return
  end
  if not resource then return end
  local parked = 0
  for i = #state.proxies, 1, -1 do
    if state.proxies[i].trackResource == resource then
      parkProxyAt(i)
      parked = parked + 1
    end
  end
  sb.logInfo("bh_jam: team reserve " .. tostring(resource) .. " parked=" .. tostring(parked))
  state.teamReservedTracks[resource] = true
  if not entry.unison then
    state.teamReservedKinds[entry.kind] = true
  end
  state.teamMembers[memberId] = {
    resource = resource,
    kind = heldKind,
    trackKind = entry.unison and heldKind or entry.kind,
    unison = entry.unison == true
  }
  pcall(world.sendEntityMessage, memberId, "bh_team_join", {
    key = state.teamKey,
    band = state.teamBand,
    resource = resource,
    abc = entry.song.abc,
    captain = player.id(),
    kind = heldKind
  })
  sb.logInfo("bh_jam: team member " .. tostring(memberId) .. " joined " .. tostring(resource) .. " as " .. tostring(heldKind))
end

local function releaseTeamTrack(memberId)
  local info = state.teamMembers[memberId]
  if not info then
    sb.logInfo("bh_jam: team leave without reservation " .. tostring(memberId))
    return
  end
  sb.logInfo("bh_jam: team leave " .. tostring(memberId) .. " resource=" .. tostring(info.resource))
  parkTeamCover(info)
  state.teamMembers[memberId] = nil
  state.teamResumeCooldowns[memberId] = nil
  if info.unison then
    return
  end
  state.teamReservedTracks[info.resource] = nil
  if info.trackKind then state.teamReservedKinds[info.trackKind] = nil end
  if allProxiesEnded() or not captainSongbookActive() then return end
  for _, entry in ipairs(state.teamAssignments) do
    if entry.song and entry.song.resource == info.resource then
      if not takeParkedForEntry(entry) then
        sb.logInfo("bh_jam: no parked npc for " .. tostring(info.resource))
      end
      break
    end
  end
end

local function pruneRemovedTeamMembers()
  if not state.teamKey then return end
  local ok, members = pcall(player.teamMembers)
  if not ok or type(members) ~= "table" then return end
  local present = {}
  for _, member in ipairs(members) do
    if type(member) == "table" and member.entity then present[member.entity] = true end
  end
  for memberId in pairs(state.teamMembers) do
    if not present[memberId] then
      sb.logInfo("bh_jam: member removed from party, releasing track " .. tostring(memberId))
      releaseTeamTrack(memberId)
    end
  end
end

local function sendTeamOffers()
  if not state.teamKey or not state.teamBand then return end
  local ok, members = pcall(player.teamMembers)
  if not ok or type(members) ~= "table" then return end
  local memberCount = #members
  if state.teamMemberLogKey ~= memberCount then
    state.teamMemberLogKey = memberCount
    sb.logInfo("bh_jam: team members " .. tostring(memberCount))
  end
  for _, member in ipairs(members) do
    if type(member) == "table" and member.entity and member.entity ~= player.id()
        and not state.teamMembers[member.entity] then
      pcall(world.sendEntityMessage, member.entity, "bh_team_offer", {
        key = state.teamKey,
        band = state.teamBand,
        captain = player.id()
      })
      sb.logInfo("bh_jam: team offer -> " .. tostring(member.entity))
    end
  end
end

local function stopTeam()
  for memberId in pairs(state.teamMembers) do
    pcall(world.sendEntityMessage, memberId, "bh_team_stop")
  end
  state.teamMembers = {}
  state.teamReservedTracks = {}
  state.teamReservedKinds = {}
  state.teamKey = nil
  state.teamBand = nil
  state.teamCaptain = nil
  state.teamUnison = false
end

local function beginTeamSession(key, band, song, assignments)
  if state.teamKey and state.teamKey ~= key then stopTeam() end
  state.teamKey = tostring(song.resource) .. "|" .. tostring(band)
  state.teamBand = band
  state.teamCaptain = player.id()
  state.teamAssignments = assignments
  state.teamUnison = (#assignments == 1 and not assignments[1].kind)
  state.teamMembers = {}
  state.teamReservedTracks = {}
  if song.resource then state.teamReservedTracks[song.resource] = true end
  state.teamReservedKinds = {}
  sendTeamOffers()
end

local function holdingConductor()
  for _, hand in ipairs({"primary", "alt"}) do
    local ok, item = pcall(hand == "primary" and player.primaryHandItem or player.altHandItem)
    if ok and type(item) == "table" and item.name == "bh_conductor" then
      return true
    end
  end
  return false
end

local function tryTeamInstrument()
  if not state.teamPending then return end
  local kinds = heldInstrumentKinds()
  local primaryName, altName = nil, nil
  if player then
    local okP, primary = pcall(player.primaryHandItem)
    if okP and type(primary) == "table" then primaryName = primary.name end
    local okA, alt = pcall(player.altHandItem)
    if okA and type(alt) == "table" then altName = alt.name end
  end
  local songbookKind = activeSongbookInstrument()
  if type(songbookKind) == "string" and songbookKind ~= ""
      and not seenKind(kinds, songbookKind) then
    table.insert(kinds, songbookKind)
  end
  if #kinds == 0 and holdingConductor() and state.lastInstrumentKind then
    kinds = {state.lastInstrumentKind}
    sb.logInfo("bh_jam: using last instrument " .. tostring(state.lastInstrumentKind) .. " while holding conductor")
  end
  if state.teamJoined and state.teamPending
      and state.teamPending.key == state.teamJoined.key
      and state.teamJoined.kind == kinds[1] then
    state.teamCheckTimer = 2.0
    state.teamPending = nil
    return
  end
  state.teamCheckTimer = 2.0
  if #kinds == 0 then
    sb.logInfo("bh_jam: no held instrument for team offer primary=" .. tostring(primaryName)
        .. " alt=" .. tostring(altName) .. " songbook=" .. tostring(songbookKind))
    return
  end
  sb.logInfo("bh_jam: reporting team instruments " .. table.concat(kinds, ",")
      .. " primary=" .. tostring(primaryName) .. " alt=" .. tostring(altName)
      .. " songbook=" .. tostring(songbookKind))
  pcall(world.sendEntityMessage, state.teamPending.captain, "bh_team_instrument", {
    key = state.teamPending.key,
    kind = kinds[1],
    kinds = kinds,
    member = player.id()
  })
  state.teamPending = nil
end

local function captainStillInParty()
  if not state.teamJoined or not state.teamJoined.captain then return true end
  local ok, members = pcall(player.teamMembers)
  if not ok or type(members) ~= "table" then return true end
  for _, member in ipairs(members) do
    if type(member) == "table" and member.entity == state.teamJoined.captain then
      return true
    end
  end
  return false
end

local function checkTeamLeave(dt)
  if not state.teamJoined then return end
  if not captainStillInParty() then
    if songbook then pcall(songbook.stop) end
    sb.logInfo("bh_jam: captain removed from party, leaving track immediately")
    state.teamJoined = nil
    state.teamInactive = 0
    state.teamResumePending = false
    return
  end
  local active = false
  if songbook then
    local ok, value = pcall(songbook.active)
    active = ok and value == true
  end
  local held = effectiveInstrumentKind()
  if active or held or holdingConductor() then
    state.teamInactive = 0
    return
  end
  state.teamInactive = state.teamInactive + dt
  if state.teamInactive >= 2.0 then
    local joined = state.teamJoined
    state.teamJoined = nil
    state.teamInactive = 0
    if joined and joined.captain then
      pcall(world.sendEntityMessage, joined.captain, "bh_team_leave", {
        key = joined.key,
        resource = joined.resource,
        member = player.id()
      })
    end
  end
end

local function playerInstrumentKind()
  if not songbook then return nil end
  local ok, kind = pcall(songbook.instrument)
  if ok and type(kind) == "string" and kind ~= "" then return kind end
  return nil
end

local function pickUnusedInstrument(playerKind)
  local pool = {}
  for _, entry in ipairs(instruments) do
    if not state.usedKinds[entry.kind] and entry.kind ~= playerKind then
      table.insert(pool, entry)
    end
  end
  if #pool == 0 then return nil end
  local rng = sb.makeRandomSource()
  local entry = pool[(rng:randu32() % #pool) + 1]
  state.usedKinds[entry.kind] = true
  return entry
end

local function cleanupOrphanProxies()
  local okPos, pos = pcall(world.entityPosition, player.id())
  if not okPos or type(pos) ~= "table" then return end

  local known = {}
  for _, proxy in ipairs(state.proxies) do
    if proxy.id then known[proxy.id] = true end
  end
  for _, proxy in ipairs(state.parked) do
    if proxy.id then known[proxy.id] = true end
  end
  for _, entry in ipairs(state.ambient) do
    if entry.proxyId then known[entry.proxyId] = true end
  end

  local ok, ids = pcall(world.npcQuery, pos, 200, {})
  if not ok or type(ids) ~= "table" then return end
  local cleaned = 0
  for _, id in ipairs(ids) do
    if id < 0 and not known[id] then
      local okOwner, ownerId = pcall(world.getNpcScriptParameter, id, "ownerId")
      if okOwner and ownerId == player.id() then
        pcall(world.sendEntityMessage, id, "bh_jam_proxy_despawn")
        cleaned = cleaned + 1
      end
    end
  end
  if cleaned > 0 then
    sb.logInfo("bh_jam: cleaned " .. tostring(cleaned) .. " own orphan proxies")
  end
end

allProxiesEnded = function()
  for _, proxy in ipairs(state.proxies) do
    if not state.ended[proxy.id] then return false end
  end
  return true
end

local function pruneDeadProxies()
  for i = #state.proxies, 1, -1 do
    local proxy = state.proxies[i]
    if not proxy.id or not world.entityExists(proxy.id)
        or not proxy.targetId or not world.entityExists(proxy.targetId) then
      sb.logInfo("bh_jam: prune proxy id=" .. tostring(proxy.id) .. " target=" .. tostring(proxy.targetId) .. " targetAlive=" .. tostring(proxy.targetId and world.entityExists(proxy.targetId)))
      if proxy.kind then state.usedKinds[proxy.kind] = nil end
      if proxy.targetId and state.proxyByTarget[proxy.targetId] == proxy then
        state.proxyByTarget[proxy.targetId] = nil
      end
      if state.captainBackup == proxy then
        state.captainBackup = nil
        state.captainTookOver = false
      end
      table.remove(state.proxies, i)
    end
  end
  for i = #state.parked, 1, -1 do
    local proxy = state.parked[i]
    if not proxy.id or not world.entityExists(proxy.id)
        or not proxy.targetId or not world.entityExists(proxy.targetId) then
      if proxy.targetId and state.proxyByTarget[proxy.targetId] == proxy then
        state.proxyByTarget[proxy.targetId] = nil
      end
      if state.captainBackup == proxy then
        state.captainBackup = nil
        state.captainTookOver = false
      end
      table.remove(state.parked, i)
    end
  end
  rebuildUsedKinds()
end

local function setWander(allow)
  for _, proxy in ipairs(state.proxies) do
    if proxy.targetId then
      pcall(world.sendEntityMessage, proxy.targetId, "bh_jam_wander", allow == true)
    end
  end
end

local function removeProxyFromState(proxy)
  if not proxy then return end
  for _, list in ipairs({state.proxies, state.parked}) do
    for i = #list, 1, -1 do
      if list[i] == proxy then table.remove(list, i) end
    end
  end
end

local function kindStillUsed(kind)
  if not kind then return false end
  for _, list in ipairs({state.proxies, state.parked}) do
    for _, other in ipairs(list) do
      if other.kind == kind then return true end
    end
  end
  for _, entry in ipairs(state.ambient) do
    if entry.kind == kind then return true end
  end
  return false
end

releaseProxy = function(proxy, opts)
  if not proxy or proxy.released then return end
  opts = opts or {}
  proxy.released = true
  if proxy.targetId and state.proxyByTarget[proxy.targetId] == proxy then
    state.proxyByTarget[proxy.targetId] = nil
  end
  removeProxyFromState(proxy)
  if proxy.id and world.entityExists(proxy.id) then
    pcall(world.sendEntityMessage, proxy.id, "bh_jam_proxy_stop")
    pcall(world.sendEntityMessage, proxy.id, "bh_jam_proxy_despawn")
  end
  if proxy.targetId then
    if opts.despawnTarget then
      pcall(world.sendEntityMessage, proxy.targetId, "bh_jam_despawn")
    else
      stopTargetAnimation(proxy.targetId)
      showTarget(proxy.targetId)
    end
  end
  if state.captainBackup == proxy then
    state.captainBackup = nil
    state.captainTookOver = false
  end
  if state.ended[proxy.id] then state.ended[proxy.id] = nil end
  if proxy.kind and opts.releaseKind ~= false and not kindStillUsed(proxy.kind) then
    state.usedKinds[proxy.kind] = nil
  end
end

local function releaseAmbientEntry(entry)
  if not entry then return end
  if entry.proxyId and world.entityExists(entry.proxyId) then
    pcall(world.sendEntityMessage, entry.proxyId, "bh_jam_proxy_stop")
    pcall(world.sendEntityMessage, entry.proxyId, "bh_jam_proxy_despawn")
  end
  if entry.targetId then
    pcall(world.sendEntityMessage, entry.targetId, "bh_npc_react_stop")
  end
  if entry.kind then
    local kind = entry.kind
    entry.kind = nil
    if not kindStillUsed(kind) then state.usedKinds[kind] = nil end
  end
end

local function trimProxies(maxCount)
  sb.logInfo("bh_jam: trim proxies before=" .. tostring(#state.proxies) .. " max=" .. tostring(maxCount))
  for i = #state.proxies, maxCount + 1, -1 do
    local proxy = table.remove(state.proxies, i)
    if proxy then releaseProxy(proxy, {despawnTarget = true}) end
  end
end

local function clearAmbient()
  for _, entry in ipairs(state.ambient) do
    releaseAmbientEntry(entry)
  end
  for _, entry in ipairs(state.dancers) do
    pcall(world.sendEntityMessage, entry.targetId, "bh_npc_react_stop")
  end
  state.ambient = {}
  state.dancers = {}
  state.ambientKey = nil
end

local function pickAmbientAssignment(song, playerKind)
  local cacheKey = tostring(song.abc)
  if state.ambientAssignmentsKey ~= cacheKey then
    state.ambientAssignmentsKey = cacheKey
    local ok, list = pcall(siblingAssignments, song, playerKind)
    state.ambientAssignments = ok and type(list) == "table" and list or {}
  end
  for _, entry in ipairs(state.ambientAssignments) do
    if entry.item and entry.kind and not state.usedKinds[entry.kind]
        and entry.kind ~= playerKind then
      return entry
    end
  end
  return nil
end

local function spawnAmbientJoin(targetId, choice, song, band, playerKind)
  if not state.sessionAuthorized then return false end
  local okPos, pos = pcall(world.entityPosition, targetId)
  if not okPos or type(pos) ~= "table" then return false end

  pcall(world.sendEntityMessage, targetId, "bh_npc_react", {
    mode = "join",
    instrument = choice.item
  })

  local overrides = {
    clientEntityMode = "ClientMasterAllowed",
    scripts = {"/scripts/bh_jam_proxy.lua"},
    initialScriptDelta = 1,
    persistent = false,
    keepAlive = false,
    disableWornArmor = true,
    identity = {
      name = "",
      bodyDirectives = invisible,
      emoteDirectives = invisible,
      hairDirectives = invisible,
      facialHairDirectives = invisible,
      facialMaskDirectives = invisible
    },
    scriptConfig = {
      targetId = targetId,
      instrumentKind = choice.kind,
      band = band,
      ownerId = player.id()
    }
  }
  local ok, proxyId = pcall(world.spawnNpc, pos, "human", "villager", 1, nil, overrides)
  if not ok or not proxyId then return false end

  state.usedKinds[choice.kind] = true
  pcall(world.sendEntityMessage, proxyId, "bh_jam_proxy_song", {
    song = song,
    band = band,
    instrument = choice.item,
    instrumentKind = choice.kind
  })
  sb.logInfo("bh_jam: ambient " .. tostring(targetId) .. " " .. tostring(choice.kind))
  table.insert(state.ambient, {
    proxyId = proxyId,
    targetId = targetId,
    kind = choice.kind,
    stopTimer = math.random(30, 75)
  })
  return true
end

local function ensureTeamSession(song, band, playerKind)
  -- Team session must also work without a jambox/proxy session.
  if not song or not song.resource or not band then return end
  local key = tostring(song.resource) .. "|" .. tostring(band)
  if state.teamKey == key then return end
  local assignments = siblingAssignments(song, playerKind)
  if type(assignments) ~= "table" or #assignments == 0 then
    assignments = {{song = song}}
  end
  beginTeamSession(key, band, song, assignments)
  sb.logInfo("bh_jam: team session ensured " .. tostring(song.resource))
end

local function eachConductorProxy(fn)
  for _, list in ipairs({state.proxies, state.parked, state.ambient}) do
    for _, proxy in ipairs(list) do
      if proxy.targetId then fn(proxy) end
    end
  end
end

local function proxyEntityId(proxy)
  return proxy.id or proxy.proxyId
end

local function resolveConductorTarget(targetId, aim)
  local seen, candidates, owned = {}, {}, {}
  eachConductorProxy(function(proxy)
    if proxy.targetId then owned[proxy.targetId] = true end
  end)
  local function consider(id)
    if not id or seen[id] or not owned[id] then return end
    seen[id] = true
    local okType, typeName = pcall(world.entityTypeName, id)
    if okType and typeName == "bh_jammin" then
      local ok, pos = pcall(world.entityPosition, id)
      if ok and type(pos) == "table" then
        local dist = math.huge
        if type(aim) == "table" then
          local dx, dy = pos[1] - aim[1], pos[2] - aim[2]
          dist = dx * dx + dy * dy
        end
        table.insert(candidates, {id = id, dist = dist})
      end
    end
  end
  eachConductorProxy(function(proxy) consider(proxy.targetId) end)
  if type(aim) == "table" then
    local ok, ids = pcall(world.npcQuery, aim, 8, {})
    if ok and type(ids) == "table" then
      for _, id in ipairs(ids) do consider(id) end
    end
  end
  local best, bestDist = nil, math.huge
  for _, entry in ipairs(candidates) do
    if entry.dist < bestDist and entry.dist <= 64 then
      bestDist = entry.dist
      best = entry.id
    end
  end
  if best then return best end
  if targetId and owned[targetId] then return targetId end
  return nil
end

local function sendToTeamHandler(handler, args)
  if state.teamJoined and state.teamJoined.captain then
    pcall(world.sendEntityMessage, state.teamJoined.captain, handler, args)
    return true
  end
  local ok, members = pcall(player.teamMembers)
  if not ok or type(members) ~= "table" then return false end
  local sent = false
  for _, member in ipairs(members) do
    if type(member) == "table" and member.entity and member.entity ~= player.id() then
      pcall(world.sendEntityMessage, member.entity, handler, args)
      sent = true
    end
  end
  return sent
end

local function applyConductorMute(targetId, muted, aim)
  targetId = resolveConductorTarget(targetId, aim)
  if not targetId then return end
  sb.logInfo("bh_jam conductor mute target=" .. tostring(targetId) .. " muted=" .. tostring(muted == true))
  state.mutedTargets[targetId] = muted == true
  eachConductorProxy(function(proxy)
    if proxy.targetId == targetId then
      local pid = proxyEntityId(proxy)
      if pid and world.entityExists(pid) then
        pcall(world.sendEntityMessage, pid, "bh_jam_proxy_mute", {muted = muted == true})
      end
    end
  end)
end

local function updateAmbient(dt, song, band, playerKind)
  if not state.sessionAuthorized then return end

  if state.ambientKey ~= song.abc then
    clearAmbient()
    state.ambientKey = song.abc
  end

  for i = #state.ambient, 1, -1 do
    local entry = state.ambient[i]
    entry.stopTimer = (entry.stopTimer or 45) - dt
    if entry.stopTimer <= 0 then
      if entry.proxyId and world.entityExists(entry.proxyId) then
        pcall(world.sendEntityMessage, entry.proxyId, "bh_jam_proxy_despawn")
      end
      if entry.targetId then
        pcall(world.sendEntityMessage, entry.targetId, "bh_npc_react_stop")
      end
      if entry.kind then state.usedKinds[entry.kind] = nil end
      table.remove(state.ambient, i)
    end
  end

  for i = #state.dancers, 1, -1 do
    local entry = state.dancers[i]
    entry.stopTimer = (entry.stopTimer or 30) - dt
    if entry.stopTimer <= 0 then
      pcall(world.sendEntityMessage, entry.targetId, "bh_npc_react_stop")
      table.remove(state.dancers, i)
    end
  end

  state.ambientTimer = state.ambientTimer - dt
  if state.ambientTimer > 0 then return end
  state.ambientTimer = 2.5

  if #state.ambient + #state.dancers >= 16 then return end

  local pos = nil
  if mcontroller then
    local okPos, value = pcall(mcontroller.position)
    if okPos then pos = value end
  end
  if type(pos) ~= "table" then return end

  local ok, ids = pcall(world.npcQuery, pos, 20, {})
  if not ok or type(ids) ~= "table" then return end

  local occupied = {}
  for _, proxy in ipairs(state.proxies) do
    occupied[proxy.id] = true
    occupied[proxy.targetId] = true
  end
  for _, entry in ipairs(state.ambient) do
    occupied[entry.proxyId] = true
    occupied[entry.targetId] = true
  end
  for _, entry in ipairs(state.dancers) do occupied[entry.targetId] = true end

  local rng = sb.makeRandomSource()
  for _, id in ipairs(ids) do
    if #state.ambient + #state.dancers >= 16 then break end
    local okType, typeName = pcall(world.entityTypeName, id)
    local isJamNpc = okType and typeName == "bh_jammin"

    if not occupied[id] and id >= 0 and not isJamNpc and world.isNpc(id) then
      local okTeam, team = pcall(world.entityDamageTeam, id)
      if okTeam and type(team) == "table" and team.type ~= "enemy" then
        occupied[id] = true
        if (rng:randu32() % 100) < 25 then
          local species = nil
          local okSpecies, value = pcall(world.entitySpecies, id)
          if okSpecies then species = value end
          local humanoid = species == "human" or species == "apex" or species == "avian"
              or species == "floran" or species == "glitch" or species == "hylotl"
              or species == "novakid"
          local wantJoin = humanoid and (rng:randu32() % 2) == 0

          if wantJoin then
            local assign = pickAmbientAssignment(song, playerKind)
            local choice = assign and {item = assign.item, kind = assign.kind} or nil
            local trackSong = assign and assign.song or song
            if not choice then
              choice = pickSoloInstrument(state.usedKinds, playerKind)
            end
            if choice and spawnAmbientJoin(id, choice, trackSong, band, playerKind) then
              -- joined
            else
              pcall(world.sendEntityMessage, id, "bh_npc_react", {mode = "dance"})
              table.insert(state.dancers, {targetId = id, stopTimer = math.random(15, 45)})
            end
          else
            pcall(world.sendEntityMessage, id, "bh_npc_react", {mode = "dance"})
            table.insert(state.dancers, {targetId = id, stopTimer = math.random(15, 45)})
          end
        end
      end
    end
  end
end

local function broadcastBoxPerforming(active)
  local pos = nil
  if mcontroller then
    local okPos, value = pcall(mcontroller.position)
    if okPos then pos = value end
  end
  if type(pos) ~= "table" then return end
  local ok, boxes = pcall(world.objectQuery, pos, 200, {name = "bh_jambox"})
  if not ok or type(boxes) ~= "table" then return end
  for _, boxId in ipairs(boxes) do
    pcall(world.sendEntityMessage, boxId, "bh_jam_box_performing", {
      owner = currentPlayerOwnerKey(),
      active = active == true
    })
  end
end

local function despawnParkedProxies()
  while #state.parked > 0 do
    releaseProxy(table.remove(state.parked))
  end
  state.captainBackup = nil
end

local function resetSessionState(opts)
  opts = opts or {}
  if opts.releaseProxies then
    while #state.proxies > 0 do releaseProxy(table.remove(state.proxies)) end
  end
  if opts.releaseParked then
    while #state.parked > 0 do releaseProxy(table.remove(state.parked)) end
  end
  if opts.clearAmbient then clearAmbient() end
  state.runningKey = nil
  state.finishedKey = nil
  state.pendingBandKey = nil
  state.usedKinds = {}
  state.mutedTargets = {}
  state.pausedProxies = {}
  state.captainBackup = nil
  state.captainTrack = nil
  state.captainTookOver = false
  state.captainBackupCooldown = 0
  state.captainSongInactiveTime = 0
  state.teamActiveTimer = 0
  state.teamCoverInactive = 0
  state.teamInactive = 0
  state.lastTeamHeldKind = nil
  state.teamResumeCooldowns = {}
  state.teamAssignments = {}
  state.teamMembers = {}
  state.teamReservedTracks = {}
  state.teamReservedKinds = {}
  state.teamKey = nil
  state.teamBand = nil
  state.teamCaptain = nil
  state.teamUnison = false
  state.teamCaptainInactive = 0
  state.ended = {}
  state.waiting = false
  state.pausedRetryTimer = 0
  state.performanceTransitioning = false
  state.playerLeadWait = 0
  if opts.sessionAuthorized ~= nil then
    state.sessionAuthorized = opts.sessionAuthorized == true
  end
end

local function stopAll(reason, keepParked)
  sb.logInfo("bh_jam: stopAll " .. tostring(reason))
  for _, proxy in ipairs(state.proxies) do
    if proxy.id and world.entityExists(proxy.id) then
      pcall(world.sendEntityMessage, proxy.id, "bh_jam_proxy_stop")
    end
    if proxy.targetId then
      stopTargetAnimation(proxy.targetId)
    end
  end
  if keepParked then
    for _, proxy in ipairs(state.parked) do
      if proxy.id and world.entityExists(proxy.id) then
        pcall(world.sendEntityMessage, proxy.id, "bh_jam_proxy_stop")
      end
      if proxy.targetId then
        stopTargetAnimation(proxy.targetId)
      end
    end
  else
    despawnParkedProxies()
  end
  clearAmbient()
  broadcastBoxPerforming(false)
  state.finishedKey = state.runningKey
  state.runningKey = nil
  state.pendingBandKey = nil
  state.ended = {}
  state.waiting = false
  state.waitTimer = 0
  if state.captainTookOver then notifyCaptainBackupState(false) end
  state.captainTrack = nil
  state.captainTookOver = false
  state.mutedTargets = {}
  state.pausedRetryTimer = 0
  stopTeam()
end

local function clearOwnerBoxes()
  local pos = nil
  if mcontroller then
    local okPos, value = pcall(mcontroller.position)
    if okPos then pos = value end
  end
  if type(pos) ~= "table" then return end
  local ok, boxes = pcall(world.objectQuery, pos, 1000, {name = "bh_jambox"})
  if not ok or type(boxes) ~= "table" then return end
  local owner = currentPlayerOwnerKey()
  for _, boxId in ipairs(boxes) do
    pcall(world.sendEntityMessage, boxId, "bh_jam_box_clear_owner", {owner = owner})
  end
end

local function endOwnerPerformance(reason)
  if songbook then pcall(songbook.stop) end
  stopAll(reason)
  clearOwnerBoxes()
  resetSessionState({
    releaseProxies = true,
    releaseParked = true,
    clearAmbient = true,
    sessionAuthorized = false
  })
  sb.logInfo("bh_jam: ended owner performance " .. tostring(reason))
end

function init()
  message.setHandler("bh_jam_leader_query", function(_, _, args)
    if type(args) ~= "table" or not args.boxId then return end
    local leaderId = teamLeaderEntity()
    local teamType = type(team)
    local selfLeader = false
    if team and type(team.isTeamLeader) == "function" then
      local okLeader, value = pcall(team.isTeamLeader)
      selfLeader = okLeader and value == true
    end
    sb.logInfo("bh_jam: leader query teamType=" .. tostring(teamType)
        .. " selfLeader=" .. tostring(selfLeader)
        .. " result=" .. tostring(leaderId))
    local okMembers, members = pcall(player.teamMembers)
    if okMembers and type(members) == "table" then
      for _, member in ipairs(members) do
        local isLeader = false
        if member.uuid and team and type(team.isTeamLeader) == "function" then
          local okL, value = pcall(team.isTeamLeader, member.uuid)
          isLeader = okL and value == true
        end
        sb.logInfo("bh_jam: team member uuid=" .. tostring(member.uuid)
            .. " entity=" .. tostring(member.entity)
            .. " leader=" .. tostring(isLeader))
      end
    end
    leaderId = leaderId or player.id()
    pcall(world.sendEntityMessage, args.boxId, "bh_jam_leader_response", {leader = leaderId})
  end)

  message.setHandler("bh_team_offer", function(_, _, args)
    if type(args) ~= "table" or type(args.key) ~= "string" then return end
    if type(args.band) ~= "string" or type(args.captain) ~= "number" then return end
    sb.logInfo("bh_jam: team offer received from " .. tostring(args.captain))
    state.teamPending = {
      key = args.key,
      band = args.band,
      captain = args.captain
    }
    state.teamCheckTimer = 0
  end)

  message.setHandler("bh_team_instrument", function(_, _, args)
    if type(args) ~= "table" or type(args.kind) ~= "string" then return end
    if args.key ~= state.teamKey then return end
    local kinds = type(args.kinds) == "table" and args.kinds or {args.kind}
    local existing = args.member and state.teamMembers[args.member] or nil
    if existing then
      if args.kind == existing.kind then
        parkTeamCover(existing)
        return
      end
      local hasNewEntry = false
      for _, kind in ipairs(kinds) do
        if type(kind) == "string" and (findTeamEntry(kind) or findActiveTeamEntry(kind)) then
          hasNewEntry = true
          break
        end
      end
      if not hasNewEntry then
        -- Member moved to a kind with no assigned track. Keep the current
        -- cover/registration so the assigned track does not go silent.
        return
      end
      releaseTeamTrack(args.member)
    end
    local entry = nil
    local chosenKind = nil
    for _, kind in ipairs(kinds) do
      if type(kind) == "string" then
        entry = findTeamEntry(kind)
        if entry then chosenKind = kind; break end
      end
    end
    if not entry then
      for _, kind in ipairs(kinds) do
        if type(kind) == "string" then
          entry = findActiveTeamEntry(kind)
          if entry then chosenKind = kind; break end
        end
      end
    end
    if entry and args.member then reserveTeamTrack(args.member, entry, chosenKind or args.kind) end
  end)

  message.setHandler("bh_team_active", function(_, _, args)
    if type(args) ~= "table" or not args.member then return end
    local info = state.teamMembers[args.member]
    if info and info.coverActive then parkTeamCover(info) end
  end)

  message.setHandler("bh_team_cover", function(_, _, args)
    if type(args) ~= "table" or not args.member then return end
    coverTeamMember(args.member)
  end)

  message.setHandler("bh_team_resume", function(_, _, args)
    if type(args) ~= "table" or not args.member then return end
    local info = state.teamMembers[args.member]
    if not info then return end
    local cooldown = state.teamResumeCooldowns[args.member] or 0
    if cooldown > 0 then return end
    state.teamResumeCooldowns[args.member] = 0.5
    parkTeamCover(info)
    local entry = nil
    for _, candidate in ipairs(state.teamAssignments) do
      if candidate.song and candidate.song.resource == info.resource then
        entry = candidate
        break
      end
    end
    if not entry then return end
    pcall(world.sendEntityMessage, args.member, "bh_team_join", {
      key = state.teamKey,
      band = state.teamBand,
      resource = info.resource,
      abc = entry.song.abc,
      captain = player.id(),
      kind = info.kind
    })
    sb.logInfo("bh_jam: team resume member " .. tostring(args.member) .. " resource=" .. tostring(info.resource))
  end)

  message.setHandler("bh_team_join", function(_, _, args)
    if type(args) ~= "table" then return end
    if type(args.band) ~= "string" then return end
    sb.logInfo("bh_jam: team join received abcLen=" .. tostring(type(args.abc) == "string" and #args.abc or -1))
    local abc = args.abc
    if type(abc) ~= "string" or abc == "" then
      if type(args.resource) == "string" then
        local okAsset, assetAbc = pcall(root.assetData, args.resource)
        if okAsset and type(assetAbc) == "string" then abc = assetAbc end
      end
    end
    if type(abc) ~= "string" or abc == "" then
      sb.logInfo("bh_jam: team join has no abc")
      return
    end
    local okPlay, playErr = false, nil
    if songbook then
      pcall(songbook.stop)
      if not holdingConductor() then
        okPlay, playErr = pcall(songbook.play, {abc = abc, resource = args.resource}, args.band)
      end
    end
    sb.logInfo("bh_jam: team join play ok=" .. tostring(okPlay) .. " err=" .. tostring(playErr))
    if songbook then
      local okActive, activeNow = pcall(songbook.active)
      local okPlaying, playingNow = pcall(songbook.instrumentPlaying)
      local okInst, instNow = pcall(songbook.instrument)
      local okHand, handNow = pcall(player.primaryHandItem)
      sb.logInfo("bh_jam: team join active=" .. tostring(okActive and activeNow)
          .. " playing=" .. tostring(okPlaying and playingNow)
          .. " instrument=" .. tostring(okInst and instNow)
          .. " hand=" .. tostring(okHand and type(handNow) == "table" and handNow.name or nil))
    end
    state.teamPending = nil
    state.teamInactive = 0
    state.teamCoverInactive = 0
    state.teamActiveTimer = 0
    state.teamResumePending = false
    state.teamResumeTimer = 0
    state.lastTeamHeldKind = nil
    state.lastTeamReportKind = args.kind
    state.teamJoined = {
      key = args.key,
      band = args.band,
      resource = args.resource,
      abc = abc,
      captain = args.captain,
      kind = args.kind
    }

    -- A team has one jam session: the member's own box/proxies are released.
    -- Notify the old members before dropping our old captain-side state.
    stopTeam()
    local myOwnerKey = currentPlayerOwnerKey()
    resetSessionState({
      releaseProxies = true,
      releaseParked = true,
      clearAmbient = true,
      sessionAuthorized = false
    })
    state.lastTeamHeldKind = heldInstrumentKind()
    local pos = nil
    if mcontroller then
      local okPos, value = pcall(mcontroller.position)
      if okPos then pos = value end
    end
    if type(pos) == "table" then
      local okBoxes, boxes = pcall(world.objectQuery, pos, 200, {name = "bh_jambox"})
      if okBoxes and type(boxes) == "table" then
        for _, boxId in ipairs(boxes) do
          pcall(world.sendEntityMessage, boxId, "bh_jam_box_cleared", {owner = myOwnerKey})
        end
      end
    end
    sb.logInfo("bh_jam: team member released own box/session")
  end)

  message.setHandler("bh_team_leave", function(_, _, args)
    if type(args) ~= "table" then return end
    if args.key == state.teamKey and args.member then releaseTeamTrack(args.member) end
  end)

  message.setHandler("bh_conductor_aim", function(_, _, args)
    if type(args) ~= "table" or type(args.aim) ~= "table" then return end
    local targetId = resolveConductorTarget(nil, args.aim)
    if targetId then
      pcall(world.sendEntityMessage, targetId, "bh_conductor_highlight")
    else
      sendToTeamHandler("bh_team_aim", {aim = args.aim})
    end
  end)

  message.setHandler("bh_team_aim", function(_, _, args)
    if type(args) ~= "table" or type(args.aim) ~= "table" then return end
    local targetId = resolveConductorTarget(nil, args.aim)
    if targetId then
      pcall(world.sendEntityMessage, targetId, "bh_conductor_highlight")
    end
  end)

  message.setHandler("bh_conductor_toggle", function(_, _, args)
    if type(args) ~= "table" then return end
    local aim = args.aim
    local targetId = args.targetId
    if not targetId and type(aim) ~= "table" then return end
    local resolved = resolveConductorTarget(targetId, aim)
    if resolved then targetId = resolved end
    if not targetId then return end
    local hasLocal = false
    eachConductorProxy(function(proxy)
      if proxy.targetId == targetId then hasLocal = true end
    end)
    local muted = not state.mutedTargets[targetId]
    if hasLocal then
      applyConductorMute(targetId, muted, aim)
    elseif sendToTeamHandler("bh_team_mute", {
        targetId = targetId,
        aim = aim,
        muted = muted
      }) then
      state.mutedTargets[targetId] = muted
    else
      state.mutedTargets[targetId] = muted
      applyConductorMute(targetId, muted, aim)
    end
  end)

  message.setHandler("bh_conductor_highlight_request", function(_, _, args)
    if type(args) ~= "table" then return end
    local targetId = resolveConductorTarget(args.targetId, args.aim)
    local localMatch = false
    if targetId then
      for _, proxy in ipairs(state.proxies) do
        if proxy.targetId == targetId then localMatch = true; break end
      end
    end
    if localMatch then
      pcall(world.sendEntityMessage, targetId, "bh_conductor_highlight")
    elseif state.teamJoined and state.teamJoined.captain then
      pcall(world.sendEntityMessage, state.teamJoined.captain, "bh_team_highlight", args)
    elseif targetId and targetId >= 0 then
      pcall(world.sendEntityMessage, targetId, "bh_conductor_highlight")
    end
  end)

  message.setHandler("bh_team_highlight", function(_, _, args)
    if type(args) ~= "table" then return end
    local targetId = resolveConductorTarget(args.targetId, args.aim)
    if targetId then
      pcall(world.sendEntityMessage, targetId, "bh_conductor_highlight")
    end
  end)

  message.setHandler("bh_team_mute", function(_, _, args)
    if type(args) ~= "table" then return end
    applyConductorMute(args.targetId, args.muted == true, args.aim)
  end)

  message.setHandler("bh_team_stop", function()
    if songbook then pcall(songbook.stop) end
    state.teamJoined = nil
    state.teamInactive = 0
    state.teamCoverInactive = 0
    state.teamActiveTimer = 0
    state.teamResumePending = false
    state.teamResumeTimer = 0
    state.lastTeamReportKind = nil
    resetSessionState({
      releaseProxies = true,
      releaseParked = true,
      clearAmbient = true,
      sessionAuthorized = false
    })
  end)

  message.setHandler("bh_captain_reclaim", function()
    if state.captainTookOver then
      parkActiveCaptainBackup()
    end
  end)

  message.setHandler("bh_jam_stop_targets", function(_, _, payload)
    if type(payload) ~= "table" or type(payload.targets) ~= "table" then return end
    local remove = {}
    for _, id in ipairs(payload.targets) do remove[id] = true end

    local kept = {}
    for _, proxy in ipairs(state.proxies) do
      if remove[proxy.targetId] then
        if proxy.id and world.entityExists(proxy.id) then
          pcall(world.sendEntityMessage, proxy.id, "bh_jam_proxy_despawn")
        end
        if proxy.targetId then
          pcall(world.sendEntityMessage, proxy.targetId, "bh_jam_play", false)
        end
        if proxy.kind then state.usedKinds[proxy.kind] = nil end
        if proxy.targetId and state.proxyByTarget[proxy.targetId] == proxy then
          state.proxyByTarget[proxy.targetId] = nil
        end
      else
        table.insert(kept, proxy)
      end
    end
    state.proxies = kept
    local keptParked = {}
    for _, proxy in ipairs(state.parked) do
      if remove[proxy.targetId] then
        if proxy.id and world.entityExists(proxy.id) then
          pcall(world.sendEntityMessage, proxy.id, "bh_jam_proxy_despawn")
        end
        if proxy.targetId then
          pcall(world.sendEntityMessage, proxy.targetId, "bh_jam_play", false)
        end
        if proxy.targetId and state.proxyByTarget[proxy.targetId] == proxy then
          state.proxyByTarget[proxy.targetId] = nil
        end
        if state.captainBackup == proxy then state.captainBackup = nil end
      else
        table.insert(keptParked, proxy)
      end
    end
    state.parked = keptParked
    local keptAmbient = {}
    for _, entry in ipairs(state.ambient) do
      if entry.targetId and remove[entry.targetId] then
        if entry.proxyId and world.entityExists(entry.proxyId) then
          pcall(world.sendEntityMessage, entry.proxyId, "bh_jam_proxy_despawn")
        end
        pcall(world.sendEntityMessage, entry.targetId, "bh_npc_react_stop")
        if entry.kind then state.usedKinds[entry.kind] = nil end
      else
        table.insert(keptAmbient, entry)
      end
    end
    state.ambient = keptAmbient
    local keptPaused = {}
    for _, entry in ipairs(state.pausedProxies) do
      if not entry.targetId or not remove[entry.targetId] then
        table.insert(keptPaused, entry)
      end
    end
    state.pausedProxies = keptPaused
    state.runningKey = nil
    state.finishedKey = nil
    rebuildUsedKinds()
    setWander(#state.proxies <= 4)
  end)

  message.setHandler("bh_jam_proxy_ended", function(_, _, proxyId)
    if state.ended[proxyId] then return end
    local stillActive = false
    for _, proxy in ipairs(state.proxies) do
      if proxy.id == proxyId then stillActive = true; break end
    end
    if not stillActive then
      state.ended[proxyId] = nil
      return
    end
    state.ended[proxyId] = true
    if state.waiting and allProxiesEnded() then
      state.waiting = false
      state.waitTimer = 0
      endOwnerPerformance("all proxies ended")
    end
  end)


  message.setHandler("bh_jam_stop_keep", function()
    state.pausedProxies = {}
    for _, proxy in ipairs(state.proxies) do
      if proxy.targetId and proxy.item and proxy.kind then
        table.insert(state.pausedProxies, {
          targetId = proxy.targetId,
          item = proxy.item,
          kind = proxy.kind,
          band = proxy.band or state.band
        })
      end
    end
    pcall(songbook.stop)
    stopAll("command stop keep", true)
    while #state.proxies > 0 do
      releaseProxy(table.remove(state.proxies), {releaseKind = false})
    end
    rebuildUsedKinds()
    state.finishedKey = nil
    state.pendingBandKey = nil
    local pos = nil
    if mcontroller then
      local okPos, value = pcall(mcontroller.position)
      if okPos then pos = value end
    end
    if type(pos) == "table" then
      local okBoxes, boxes = pcall(world.objectQuery, pos, 200, {name = "bh_jambox"})
      if okBoxes and type(boxes) == "table" then
        for _, boxId in ipairs(boxes) do
          pcall(world.sendEntityMessage, boxId, "bh_jam_box_pause")
        end
      end
    end
  end)

  message.setHandler("bh_jam_stop_replicated", function()
    state.sessionAuthorized = false
    local stopped = 0
    while #state.proxies > 0 do
      local proxy = table.remove(state.proxies)
      if proxy.id then stopped = stopped + 1 end
      releaseProxy(proxy)
    end
    while #state.parked > 0 do
      local proxy = table.remove(state.parked)
      if proxy.id then stopped = stopped + 1 end
      releaseProxy(proxy)
    end
    clearAmbient()
    state.pausedProxies = {}
    state.usedKinds = {}
    state.runningKey = nil
    state.finishedKey = nil
    state.pendingBandKey = nil
    state.mutedTargets = {}
    state.ended = {}
    sb.logInfo("bh_jam: stop replicated proxies " .. tostring(stopped))
  end)

  message.setHandler("bh_jam_stop_all_boxes", function()
    state.pausedProxies = {}
    state.sessionAuthorized = false
    stopAll("all boxes stopped")
    while #state.proxies > 0 do
      releaseProxy(table.remove(state.proxies), {despawnTarget = true})
    end
    state.usedKinds = {}
    state.finishedKey = nil
    state.pendingBandKey = nil
    state.mutedTargets = {}
  end)

  message.setHandler("bh_jam_spawn_proxies", function(_, _, payload)
    if type(payload) ~= "table" or type(payload.targets) ~= "table" then return end
    if type(payload.ownerKey) == "string" and payload.ownerKey ~= ""
        and payload.ownerKey ~= currentPlayerOwnerKey() then
      sb.logInfo("bh_jam: reject spawn for non-owner")
      return
    end
    state.sessionAuthorized = true

    local joinSong, joinBand, joinActive = nil, nil, false
    if songbook then
      local okActive, activeNow = pcall(songbook.active)
      joinActive = okActive and activeNow == true
      if joinActive then
        local okSong, currentSong = pcall(songbook.song)
        if okSong and type(currentSong) == "table" and type(currentSong.abc) == "string" then
          joinSong = currentSong
        end
        local okBand, currentBand = pcall(songbook.band)
        if okBand and type(currentBand) == "string" and currentBand ~= "" then
          joinBand = currentBand
        end
      end
    end
    local joiningCurrent = joinActive and joinSong ~= nil and joinBand ~= nil

    if joiningCurrent then
      -- Join the already-running player performance: no stopTeam, no new band.
      state.band = joinBand
      state.pendingBandKey = songPerformanceKey(joinSong)
      state.runningKey = nil
      state.finishedKey = nil
      state.ended = {}
      state.waiting = false
      state.performanceTransitioning = false
      state.playerLeadWait = 0
      sb.logInfo("bh_jam: joining current player band " .. tostring(joinBand))
    else
      state.pausedProxies = {}
      if state.captainBackup then
        releaseProxy(state.captainBackup)
      end
      state.captainBackup = nil
      state.captainTrack = nil
      state.captainTookOver = false
      cleanupOrphanProxies()
      state.band = payload.band or state.band
      rebuildUsedKinds()
    end
    local spawnBand = joiningCurrent and joinBand or (payload.band or state.band)
    local playerKind = playerInstrumentKind()

    for _, target in ipairs(payload.targets) do
      if target.id and target.x and target.y and not targetOwnedByOther(target.id) then
        local targetKnown = state.proxyByTarget[target.id] ~= nil
        for _, proxy in ipairs(state.proxies) do
          if proxy.targetId == target.id then targetKnown = true; break end
        end
        if not targetKnown then
          for _, proxy in ipairs(state.parked) do
            if proxy.targetId == target.id then targetKnown = true; break end
          end
        end
        if targetKnown then
          -- This box's target already belongs to the same owner session.
        else
        local choice = pickUnusedInstrument(playerKind)
        if not choice then
          local pool = {}
          for _, entry in ipairs(instruments) do
            if entry.kind ~= playerKind and not state.usedKinds[entry.kind] then
              table.insert(pool, entry)
            end
          end
          if #pool > 0 then
            choice = pool[(sb.makeRandomSource():randu32() % #pool) + 1]
          end
        end
        if choice then
          local overrides = {
            clientEntityMode = "ClientMasterAllowed",
            scripts = {"/scripts/bh_jam_proxy.lua"},
            initialScriptDelta = 1,
            persistent = false,
            keepAlive = false,
            disableWornArmor = true,
            identity = {
              name = "",
              bodyDirectives = invisible,
              emoteDirectives = invisible,
              hairDirectives = invisible,
              facialHairDirectives = invisible,
              facialMaskDirectives = invisible
            },
            scriptConfig = {
              targetId = target.id,
              instrumentKind = choice.kind,
              band = spawnBand,
              ownerId = player.id()
            }
          }
          local ok, proxyId = false, nil
          if state.sessionAuthorized then
            ok, proxyId = pcall(world.spawnNpc, {target.x, target.y}, "human", "villager", 1, nil, overrides)
          end
          if ok and proxyId then
            sb.logInfo("bh_jam: proxy " .. tostring(proxyId) .. " kind " .. tostring(choice.kind))
            local proxy = {
              id = proxyId,
              targetId = target.id,
              item = choice.item,
              kind = choice.kind,
              band = spawnBand
            }
            local isBackup = target.backup == true and not state.captainBackup
            if isBackup then
              pcall(world.sendEntityMessage, proxyId, "bh_jam_proxy_stop")
              pcall(world.sendEntityMessage, target.id, "bh_jam_play", false)
              proxy.captainBackup = true
              table.insert(state.parked, proxy)
              state.captainBackup = proxy
              sb.logInfo("bh_jam: captain backup npc spawned")
            else
              table.insert(state.proxies, proxy)
            end
            state.proxyByTarget[target.id] = proxy
            syncProxyMute(proxy)
          end
        end
        end
      end
    end

    if not joiningCurrent then
      stopTeam()
      state.pendingBandKey = nil
      state.performanceTransitioning = false
    end
    if state.runningKey then broadcastBoxPerforming(true) end
    state.runningKey = nil
    state.finishedKey = nil
    state.waiting = false
    state.ended = {}
    setWander(#state.proxies <= 4)
  end)
end

local function updatePrePerformance(dt)
  pruneDeadProxies()
  if (state.pausedRetryTimer or 0) > 0 then
    state.pausedRetryTimer = state.pausedRetryTimer - dt
  end
  if state.captainBackupCooldown > 0 then
    state.captainBackupCooldown = state.captainBackupCooldown - dt
  end

  if state.captainTookOver and songbook then
    local heldNow = heldInstrumentKind()
    if heldNow and state.captainTrack and heldNow == state.captainTrack.kind then
      parkActiveCaptainBackup()
    end
  end

  local heldNow = heldInstrumentKind()
  if heldNow then state.lastInstrumentKind = heldNow end
  if state.teamJoined and not holdingConductor() and heldNow and heldNow ~= state.teamJoined.kind then
    if state.lastTeamReportKind ~= heldNow then
      state.lastTeamReportKind = heldNow
      pcall(world.sendEntityMessage, state.teamJoined.captain, "bh_team_instrument", {
        key = state.teamJoined.key,
        kind = heldNow,
        kinds = {heldNow},
        member = player.id()
      })
      sb.logInfo("bh_jam: team instrument changed -> " .. tostring(heldNow))
    end
  else
    state.lastTeamReportKind = nil
  end
  if state.teamPending then
    state.teamCheckTimer = state.teamCheckTimer - dt
    if state.teamCheckTimer <= 0 then
      tryTeamInstrument()
    end
  end
  if state.teamKey then
    state.teamOfferTimer = state.teamOfferTimer - dt
    if state.teamOfferTimer <= 0 then
      state.teamOfferTimer = 2.0
      sendTeamOffers()
    end
  end
  if state.teamJoined and holdingConductor() and state.teamJoined.captain then
    state.teamResumePending = false
    state.teamCoverTimer = state.teamCoverTimer - dt
    if state.teamCoverTimer <= 0 then
      state.teamCoverTimer = 1.0
      pcall(world.sendEntityMessage, state.teamJoined.captain, "bh_team_cover", {
        key = state.teamJoined.key,
        member = player.id()
      })
    end
  else
    state.teamCoverTimer = 0
  end

  if state.teamJoined and not holdingConductor() then
    -- Do not auto-resume from songbook.active: rests make active false and
    -- would restart the member track every few seconds.
    state.teamResumeTimer = 0
    state.teamResumePending = false
  end
  for memberId, cooldown in pairs(state.teamResumeCooldowns) do
    if cooldown > 0 then
      state.teamResumeCooldowns[memberId] = cooldown - dt
    end
  end
  pruneRemovedTeamMembers()
  checkTeamLeave(dt)
  if state.waiting then
    if holdingConductor() or state.captainTookOver then
      state.waiting = false
      state.waitTimer = 0
    else
      state.waitTimer = state.waitTimer - dt
      if state.waitTimer <= 0 then
        stopAll("wait timeout")
      end
    end
  end

end

local function readSongState()
  local active = false
  local song = nil
  local band = state.band
  local playerKind = nil

  if songbook then
    local okActive, activeValue = pcall(songbook.active)
    active = okActive and activeValue == true

    if active then
      local okSong, current = pcall(songbook.song)
      if okSong and type(current) == "table" and type(current.abc) == "string" and current.abc ~= "" then
        song = current
        local okBand, currentBand = pcall(songbook.band)
        if okBand and type(currentBand) == "string" and currentBand ~= "" then
          band = currentBand
        end
      end
    end

    local okKind, kind = pcall(songbook.instrument)
    if okKind and type(kind) == "string" and kind ~= "" then
      playerKind = kind
    end
  end

  return active, song, band, playerKind
end

local function updateInactiveSession(dt)
    local heldInactive = heldInstrumentKind()
    local holdingTrack = state.captainTrack and heldInactive == state.captainTrack.kind
    local songInactiveElapsed = holdingTrack and 0 or (state.captainSongInactiveTime or 0)
    if state.runningKey and state.captainBackup and state.captainTrack
        and not state.captainTookOver and state.captainBackupCooldown <= 0
        and not allProxiesEnded() and songInactiveElapsed < 0.75 then
      local canActivate = false
      if not heldInactive then
        -- The outer handoff window already protects against a post-song
        -- restart. A long intro/rest must not require songbook.active() here.
        canActivate = true
      else
        canActivate = heldInactive ~= state.captainTrack.kind
      end
      if canActivate then
        activateCaptainBackup()
      end
    end
    if not state.captainTrack then
      state.captainSongInactiveTime = 0
    else
      state.captainSongInactiveTime = holdingTrack and 0 or (songInactiveElapsed + dt)
    end
    local holdingBaton = holdingConductor() or state.captainTookOver
    if holdingBaton then
      state.waiting = false
      state.waitTimer = 0
      state.inactiveTime = 0
      if not allProxiesEnded() then
        state.performanceIdle = 0
      end
      state.teamCaptainInactive = 0
    end
    if state.teamKey and not state.captainTookOver and not holdingBaton then
      state.teamCaptainInactive = state.teamCaptainInactive + dt
      if state.teamCaptainInactive >= 2.0 then
        if #state.proxies > 0 or #state.parked > 0 then
          -- NPC sessions keep the band alive; players may rejoin later.
          state.teamCaptainInactive = 0
        else
          sb.logInfo("bh_jam: captain inactive without proxies, stopping team session")
          stopTeam()
        end
      end
    end
    clearAmbient()
    state.performanceIdle = state.performanceIdle + dt
    if state.runningKey and state.performanceIdle >= 5.0 and allProxiesEnded() then
      sb.logInfo("bh_jam: captain idle 5s, stopping all")
      endOwnerPerformance("captain idle 5s")
      return
    end
    state.inactiveTime = state.inactiveTime + dt
    if state.runningKey and not holdingBaton and not state.waiting and state.inactiveTime >= 2.0 then
      state.waiting = true
      state.waitTimer = 300
      if allProxiesEnded() then endOwnerPerformance("all proxies already ended") end
    end
    return
end

local function updateTeamMemberSession(dt)
  if state.teamJoined then
    local heldNow = heldInstrumentKind()
    if not holdingConductor() and songbook
        and heldNow and heldNow == state.teamJoined.kind
        and state.lastTeamHeldKind ~= heldNow
        and state.teamJoined.abc then
      local okActive, activeNow = pcall(songbook.active)
      if not (okActive and activeNow == true) then
        pcall(world.sendEntityMessage, state.teamJoined.captain, "bh_team_resume", {
          key = state.teamJoined.key,
          member = player.id(),
          kind = heldNow
        })
        state.teamActiveTimer = 0
        sb.logInfo("bh_jam: member requested resume on equip kind=" .. tostring(heldNow))
      end
    end
    state.lastTeamHeldKind = heldNow
    if not holdingConductor() and songbook then
      local okActive, activeNow = pcall(songbook.active)
      if okActive and activeNow == true then
        state.teamInactive = 0
        state.teamCoverInactive = 0
        state.teamActiveTimer = (state.teamActiveTimer or 0) - dt
        if state.teamActiveTimer <= 0 then
          state.teamActiveTimer = 1.0
          pcall(world.sendEntityMessage, state.teamJoined.captain, "bh_team_active", {
            key = state.teamJoined.key,
            member = player.id(),
            kind = heldInstrumentKind()
          })
        end
      else
        state.teamActiveTimer = 0
        state.teamCoverInactive = (state.teamCoverInactive or 0) + dt
        if state.teamCoverInactive >= 5.0 then
          state.teamCoverInactive = 0
          pcall(world.sendEntityMessage, state.teamJoined.captain, "bh_team_cover", {
            key = state.teamJoined.key,
            member = player.id()
          })
        end
      end
    end
    if songbook and not holdingConductor() then
      local okActive, activeNow = pcall(songbook.active)
      if okActive and activeNow == true then
        local okBand, currentBand = pcall(songbook.band)
        if okBand and currentBand ~= state.teamJoined.band and state.teamJoined.abc then
          pcall(songbook.stop)
          pcall(songbook.play, {abc = state.teamJoined.abc, resource = state.teamJoined.resource}, state.teamJoined.band)
          sb.logInfo("bh_jam: member rejoined team band " .. tostring(state.teamJoined.band))
        end
      end
    end
    state.teamBoxClearTimer = (state.teamBoxClearTimer or 0) - dt
    if state.teamBoxClearTimer <= 0 then
      state.teamBoxClearTimer = 1.0
      local pos = nil
      if mcontroller then
        local okPos, value = pcall(mcontroller.position)
        if okPos then pos = value end
      end
      if type(pos) == "table" then
        local okBoxes, boxes = pcall(world.objectQuery, pos, 200, {name = "bh_jambox"})
        if okBoxes and type(boxes) == "table" then
          for _, boxId in ipairs(boxes) do
            pcall(world.sendEntityMessage, boxId, "bh_jam_box_cleared", {owner = currentPlayerOwnerKey()})
          end
        end
      end
    end
    return
  end
end

local function beginPerformance(song, active, band)
  if not state.sessionAuthorized then
    return nil
  end

  state.teamCaptainInactive = 0

  if active and not state.wasActive then
    state.finishedKey = nil
  end
  state.wasActive = active
  state.performanceIdle = 0
  state.inactiveTime = 0
  if state.waiting then
    state.waiting = false
  end

  local performanceKey = songPerformanceKey(song)
  if state.runningKey ~= performanceKey and state.pendingBandKey ~= performanceKey then
    state.pendingBandKey = performanceKey
    if state.captainTookOver then parkActiveCaptainBackup() end
    state.performanceTransitioning = true
    band = "bh_jam_perf_" .. currentPlayerOwnerKey() .. "_" .. tostring(sb.makeRandomSource():randu32())
    state.band = band
    state.finishedKey = nil
    state.mutedTargets = {}
    if songbook then
      pcall(songbook.stop)
      pcall(songbook.play, {abc = song.abc, resource = song.resource}, band)
    end
    state.playerLeadWait = 0.01
    state.captainSongInactiveTime = 0
    for _, proxy in ipairs(state.proxies) do
      if proxy.id and world.entityExists(proxy.id) then
        pcall(world.sendEntityMessage, proxy.id, "bh_jam_proxy_stop")
      end
      if proxy.targetId then
        pcall(world.sendEntityMessage, proxy.targetId, "bh_jam_play", false)
      end
    end
    for _, proxy in ipairs(state.parked) do
      if proxy.id and world.entityExists(proxy.id) then
        pcall(world.sendEntityMessage, proxy.id, "bh_jam_proxy_stop")
      end
      if proxy.targetId then
        pcall(world.sendEntityMessage, proxy.targetId, "bh_jam_play", false)
      end
    end
    local okPos, pos = pcall(mcontroller.position)
    if okPos and type(pos) == "table" then
      local okIds, ids = pcall(world.npcQuery, pos, 150, {})
      if okIds and type(ids) == "table" then
        for _, id in ipairs(ids) do
          if id < 0 then
            pcall(world.sendEntityMessage, id, "bh_jam_proxy_stop")
          end
        end
      end
    end
    clearAmbient()
    broadcastBoxPerforming(true)
    state.ended = {}
    sb.logInfo("bh_jam: new performance band " .. tostring(band) .. " key=" .. tostring(performanceKey))
  end
  return performanceKey, band
end

local function rebuildPerformanceProxies(band)
  local specs = {}
  local backup = state.captainBackup
  if backup and backup.targetId and backup.item and backup.kind
      and backup.id and world.entityExists(backup.id)
      and world.entityExists(backup.targetId) then
    table.insert(specs, {
      targetId = backup.targetId,
      item = backup.item,
      kind = backup.kind
    })
    releaseProxy(backup, {despawnTarget = false})
  end
  state.captainBackup = nil
  state.captainTrack = nil
  state.captainTookOver = false
  for i = #state.proxies, 1, -1 do
    local proxy = state.proxies[i]
    if proxy.targetId and proxy.item and proxy.kind
        and proxy.id and world.entityExists(proxy.id)
        and world.entityExists(proxy.targetId) then
      table.insert(specs, {
        targetId = proxy.targetId,
        item = proxy.item,
        kind = proxy.kind
      })
    end
    releaseProxy(proxy, {despawnTarget = false})
  end
  for _, spec in ipairs(specs) do
    spawnProxyFor(spec.targetId, spec.item, spec.kind, band)
  end
  sb.logInfo("bh_jam: rebuilt " .. tostring(#specs) .. " proxies for new abc")
end

local function updatePerformance(dt, song, band, playerKind, performanceKey)
  state.captainSongInactiveTime = 0
  local heldCaptain = heldInstrumentKind()
  if state.runningKey and state.captainBackup and state.captainTrack
      and not state.captainTookOver and not state.performanceTransitioning and heldCaptain
      and heldCaptain ~= state.captainTrack.kind and not allProxiesEnded() then
    activateCaptainBackup()
  end

  updateAmbient(dt, song, band, playerKind)
  ensureTeamSession(song, band, playerKind)

  if #state.proxies == 0 and #state.pausedProxies > 0
      and (state.pausedRetryTimer or 0) <= 0 then
    state.pausedRetryTimer = 0.5
    resumePausedProxies()
  end

  if #state.proxies == 0 and #state.parked == 0 then
    state.observerTimer = state.observerTimer - dt
    if state.observerTimer <= 0 then
      state.observerTimer = 2.0
      local pos = nil
      if mcontroller then
        local okPos, value = pcall(mcontroller.position)
        if okPos then pos = value end
      end
      if type(pos) == "table" then
        local okObs, ids = pcall(world.npcQuery, pos, 150, {})
        if okObs and type(ids) == "table" then
          for _, id in ipairs(ids) do
            if id < 0 then
              pcall(world.sendEntityMessage, id, "bh_jam_proxy_refresh")
            end
          end
        end
      end
    end
    state.performanceTransitioning = false
    return
  end

  local key = performanceKey
  local previousKey = state.runningKey
  if state.finishedKey == key and not state.runningKey then return end

  local assignments = siblingAssignments(song, playerKind)
  if not assignments then
    assignments = {{song = song}}
  end

  if not state.runningKey then
    state.runningKey = key
    state.ended = {}
    if state.teamKey ~= tostring(song.resource) .. "|" .. tostring(band) then
      beginTeamSession(key, band, song, assignments)
    end
  elseif key ~= state.runningKey then
    state.runningKey = key
    state.ended = {}
    if state.teamKey ~= tostring(song.resource) .. "|" .. tostring(band) then
      beginTeamSession(key, band, song, assignments)
    end
  else
    return
  end

  if previousKey and previousKey ~= key then
    rebuildPerformanceProxies(band)
  end
  local singleFallback = (#assignments == 1 and not assignments[1].kind)
  local remaining = {}
  if singleFallback then
    remaining = assignments
  else
    for _, entry in ipairs(assignments) do
      local resource = entry.song and entry.song.resource
      if not resource or not state.teamReservedTracks[resource] then
        table.insert(remaining, entry)
      end
    end
  end

  local unison = (#remaining == 1 and remaining[1] and not remaining[1].kind)
  cleanupOrphanProxies()
  if not unison then
    prepareCaptainBackup(song, playerKind, band, #remaining)
  end
  state.performanceTransitioning = false
  activateParkedForPerformance(unison and 4 or #remaining)
  trimProxies(unison and 4 or #remaining)
  trimParkedExtras()
  sb.logInfo("bh_jam: performance proxies " .. tostring(#state.proxies) .. " assignments " .. tostring(#remaining) .. " unison=" .. tostring(unison))
  setWander(#state.proxies <= 4)

  local reservedKinds = {}
  for _, entry in ipairs(remaining) do
    if entry.kind then reservedKinds[entry.kind] = true end
  end

  -- Band tracks have priority over ambient joiners.
  for i = #state.ambient, 1, -1 do
    local ambientEntry = state.ambient[i]
    if ambientEntry.kind and reservedKinds[ambientEntry.kind] then
      if ambientEntry.proxyId and world.entityExists(ambientEntry.proxyId) then
        pcall(world.sendEntityMessage, ambientEntry.proxyId, "bh_jam_proxy_despawn")
      end
      if ambientEntry.targetId then
        pcall(world.sendEntityMessage, ambientEntry.targetId, "bh_npc_react_stop")
      end
      state.usedKinds[ambientEntry.kind] = nil
      table.remove(state.ambient, i)
    end
  end

  local usedSongKinds = {}
  for i = #state.proxies, 1, -1 do
    local proxy = state.proxies[i]
    local entry = unison and remaining[1] or remaining[i]
    if not entry then
      parkProxyAt(i)
    else
      local picked = nil
      if not entry.kind then
        picked = pickSoloInstrument(usedSongKinds, playerKind)
      else
        picked = {item = entry.item, kind = entry.kind}
      end
      if picked then
        sb.logInfo("bh_jam: perform " .. tostring(proxy.targetId) .. " " .. tostring(picked.kind)
            .. " track=" .. tostring(entry.song and entry.song.resource))
        usedSongKinds[picked.kind] = true
        proxy.item = picked.item
        proxy.kind = picked.kind
        proxy.trackResource = entry.song and entry.song.resource
        send(proxy, {
          song = entry.song,
          band = band,
          instrument = picked.item,
          instrumentKind = picked.kind
        })
        syncProxyMute(proxy)
      else
        parkProxyAt(i)
      end
    end
  end
  for _, ambientEntry in ipairs(state.ambient) do
    if ambientEntry.kind then usedSongKinds[ambientEntry.kind] = true end
  end
  for kind in pairs(state.teamReservedKinds) do usedSongKinds[kind] = true end
  rebuildUsedKinds()
end

function update(dt)
  updatePrePerformance(dt)
  local active, song, band, playerKind = readSongState()
  if state.teamJoined then
    updateTeamMemberSession(dt)
    return
  end
  if not active or not song then
    updateInactiveSession(dt)
    return
  end
  if not state.sessionAuthorized then
    ensureTeamSession(song, band, playerKind)
    return
  end
  if state.runningKey and type(song) == "table" and type(state.band) == "string" then
    local rejoinKey = songPerformanceKey(song)
    if rejoinKey == state.runningKey then
      local okBand, currentBand = pcall(songbook.band)
      if not okBand or currentBand ~= state.band then
        pcall(songbook.stop)
        pcall(songbook.play, {abc = song.abc, resource = song.resource}, state.band)
        state.playerLeadWait = 0
        sb.logInfo("bh_jam: player rejoined current band " .. tostring(state.band))
      end
    end
  end
  local performanceKey, performanceBand = beginPerformance(song, active, band)
  if not performanceKey then return end
  if state.playerLeadWait > 0 then
    state.playerLeadWait = state.playerLeadWait - dt
    return
  end
  updatePerformance(dt, song, performanceBand, playerKind, performanceKey)
end
