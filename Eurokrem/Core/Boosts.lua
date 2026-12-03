local _, ns = ...
local C, U, Store = ns.C, ns.U, ns.Store

-- Boost runs ("offer"), spots asked for on a run ("ask"), and boost requests from lowbies ("request").
local Boosts = {}
ns.Boosts = Boosts

--- The dungeon row { name, min, max } for a name, or nil.
function Boosts.Dungeon(name)
  for _, d in ipairs(C.DUNGEONS) do
    if d[1] == name then
      return d
    end
  end
  return nil
end

--- Dropdown items for picking a dungeon: the ones that suit a booster of `level` first (their range
--- tops out at or above level - 2 and starts at or below level + 1), then the rest, "Other" last.
--- Each item is { value, text, sub } or a group heading { header = true, text }.
function Boosts.DungeonChoices(level)
  level = tonumber(level) or 60
  local fit, rest, other = {}, {}, nil
  for _, d in ipairs(C.DUNGEONS) do
    local item = { value = d[1], text = d[1], sub = format("%d-%d", d[2], d[3]) }
    if d[1] == "Other" then
      other = item
      item.sub = "anything else"
    elseif d[3] >= level - 2 and d[2] <= level + 1 then
      fit[#fit + 1] = item
    else
      rest[#rest + 1] = item
    end
  end
  local out = {}
  if #fit > 0 then
    out[#out + 1] = { header = true, text = format("Fits level %d", level) }
    for _, i in ipairs(fit) do
      out[#out + 1] = i
    end
    out[#out + 1] = { header = true, text = "Other dungeons" }
  end
  for _, i in ipairs(rest) do
    out[#out + 1] = i
  end
  out[#out + 1] = other
  return out
end

local function int(v)
  v = tonumber(v)
  return v and math.floor(v) or nil
end

--- A new run. f: dungeon, min, max, spots, price (gold), start (stamp), note. cap: the guild's price cap.
--- Returns the record, or nil and why.
function Boosts.NewOffer(by, f, cap, now)
  if not Boosts.Dungeon(f.dungeon) then
    return nil, "Pick a dungeon"
  end
  local lo, hi, spots, price = int(f.min), int(f.max), int(f.spots), int(f.price) or 0
  if not lo or not hi or lo < 1 or hi > 60 or lo > hi then
    return nil, "Levels must be 1-60, low to high"
  end
  if not spots or spots < 1 or spots > 4 then
    return nil, "Spots must be 1 to 4"
  end
  if price < 0 or price > C.MAX_PRICE then
    return nil, "Price must be 0 or more"
  end
  if cap and price > cap then
    return nil, format("Guild price cap is %dg", cap)
  end
  local start = int(f.start) or now
  if start < now - C.HOUR then
    return nil, "Start time is in the past"
  end
  return Store.New("offer", by, {
    dungeon = f.dungeon, min = lo, max = hi, spots = spots, taken = 0, price = price, start = start,
    note = U.Clean(f.note), exp = start + C.TTL.offer,
  }, now)
end

--- The run with `taken` spots filled (clamped to 0..spots).
function Boosts.SetTaken(offer, taken, now)
  taken = math.max(0, math.min(offer.spots, int(taken) or 0))
  return Store.Update(offer, { taken = taken }, now)
end

function Boosts.Free(offer)
  return math.max(0, offer.spots - (offer.taken or 0))
end

--- Ask for a spot on someone's run. The ask lives as long as the run.
function Boosts.NewAsk(by, offer, note, now)
  if offer.by == by then
    return nil, "That is your own run"
  end
  if Boosts.Free(offer) == 0 then
    return nil, "That run is full"
  end
  return Store.New("ask", by, { offer = offer.id, note = U.Clean(note), exp = offer.exp }, now, "ask:" .. offer.id .. ":" .. by)
end

function Boosts.NewRequest(by, want, level, price, now)
  want = U.Clean(want)
  if want == "" then
    return nil, "Say what you want boosted"
  end
  return Store.New("request", by, { want = want, level = int(level) or 0, price = math.max(0, int(price) or 0) }, now)
end

--- Runs to show: optional search text (dungeon or booster) and dungeon filter; soonest first.
function Boosts.Offers(gdb, now, query, dungeon)
  query = U.Trim(query):lower()
  local list = Store.List(gdb, "offer", now, function(r)
    if dungeon and dungeon ~= "" and r.dungeon ~= dungeon then
      return false
    end
    return query == "" or r.dungeon:lower():find(query, 1, true) ~= nil or r.by:lower():find(query, 1, true) ~= nil
  end)
  table.sort(list, function(a, b)
    if a.start ~= b.start then
      return a.start < b.start
    end
    return a.id < b.id
  end)
  return list
end

function Boosts.Requests(gdb, now)
  local list = Store.List(gdb, "request", now)
  table.sort(list, function(a, b)
    return a.t > b.t
  end)
  return list
end

--- Asks on one run, oldest first.
function Boosts.AsksFor(gdb, offerId, now)
  local list = Store.List(gdb, "ask", now, function(r)
    return r.offer == offerId
  end)
  table.sort(list, function(a, b)
    return a.t < b.t
  end)
  return list
end

function Boosts.HasAsked(gdb, offerId, by, now)
  return Store.Get(gdb, "ask:" .. offerId .. ":" .. by, now) ~= nil
end

--- The one line posted to guild chat for a run.
function Boosts.AnnounceText(offer, now)
  local free = Boosts.Free(offer)
  local price = offer.price > 0 and (U.Gold(offer.price) .. " guild price") or "free"
  local when = U.When(offer.start, now)
  return format("[EKR] Boosting %s %d-%d, %d spot%s left, %s. Starts %s. Sign up in /ekr or whisper me.",
    offer.dungeon, offer.min, offer.max, free, free == 1 and "" or "s", price, when)
end

--- Seconds until this player may announce again (0 = now).
function Boosts.AnnounceWait(mine, now)
  local last = mine.lastAnnounce
  if not last then
    return 0
  end
  return math.max(0, C.ANNOUNCE_COOLDOWN - (now - last))
end
