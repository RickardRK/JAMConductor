local songs = {}
local seen = {}
for _, song in ipairs(assets.byExtension("abc")) do
  if type(song) == "string" and not seen[song] then
    seen[song] = true
    table.insert(songs, song)
  end
end
table.sort(songs)
assets.add("/songs/bh_abc_index.json", sb.printJson(songs, 0))
sb.logInfo("BH ABC index: %s tracks", #songs)

local species = {}
local seenSpecies = {}
for _, path in ipairs(assets.byExtension("species")) do
  local name = tostring(path):match("^/species/([^/]+)%.species$")
  if name and not seenSpecies[name] then
    seenSpecies[name] = true
    table.insert(species, name)
  end
end
table.sort(species)
assets.add("/bh_jam_species.json", sb.printJson(species, 0))
sb.logInfo("BH species index: %s species", #species)
