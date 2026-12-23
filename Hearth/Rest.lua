-- Hearth/Rest.lua — how much rest every character has now, worked out from what it had when it logged out.
-- The game reports rest for the character being played only (GetXPExhaustion), so each character leaves a snapshot
-- (rest, XP of its level, resting or not, the time) and the rest grows from there by the Classic rules:
-- a bubble (5% of a level) per 8 hours in an inn or a city, a quarter of that outside, at most 150% of a level.
-- Not yet measured on Forever: one alt left overnight in an inn tells (24.11.2026).
local ADDON, NS = ...

local R = { BUBBLE = 0.05, PERIOD = 8 * 3600, OUTSIDE = 0.25, CAP = 1.5 }

-- share of a level gained per second
function R.Rate(resting) return R.BUBBLE / R.PERIOD * (resting and 1 or R.OUTSIDE) end

-- rest as a share of the character's level, now; the character being played is read live, nothing to add
function R.Now(c, now)
    local pct = (c.max or 0) > 0 and (c.rested or 0) / c.max or 0
    if not c.live then pct = pct + R.Rate(c.resting) * math.max(0, now - (c.time or now)) end
    return math.min(R.CAP, pct)
end

-- seconds until the rest reaches `target`
function R.Until(pct, target, resting)
    if pct >= target then return 0 end
    return (target - pct) / R.Rate(resting)
end

-- "2d 10h", "20d", "5h", "40 min"
function R.Span(sec)
    sec = math.floor(sec + 0.5) -- 64 h worked out in floats is 63.99999 h
    local d, h = math.floor(sec / 86400), math.floor(sec % 86400 / 3600)
    if d >= 10 then return d .. "d" end
    if d > 0 then return h > 0 and ("%dd %dh"):format(d, h) or d .. "d" end
    if h > 0 then return h .. "h" end
    return math.max(1, math.ceil(sec / 60)) .. " min"
end

-- Kinds: me (the one being played), full, ready, rest (an inn, still filling), out (not resting, still filling),
-- new (no snapshot with XP yet), max (top level, nothing to rest for). A ready or full character outside stays
-- ready or full. The list runs by rest, most first, whatever the kind (player report 24.11.2026: "I just take the top
-- one"); characters not read yet and top level ones go last.
local ORDER = { me = 1, full = 1, ready = 1, rest = 1, out = 1, new = 2, max = 3 }

-- the rows of the Rested tab and its summary line, for the characters of one realm
function R.Rows(chars, meKey, realm, now, o)
    local rows, ready, next = {}, 0, nil
    for key, c in pairs(chars) do
        if c.realm == realm and not (o.hideMax and c.level >= o.maxLevel and key ~= meKey) then
            local r = { key = key, c = c, pct = R.Now(c, now) }
            if c.level >= o.maxLevel then r.kind = "max"
            elseif key == meKey then r.kind = "me"
            elseif (c.max or 0) <= 0 then r.kind = "new"
            elseif r.pct >= R.CAP - 1e-9 then r.kind = "full"
            elseif r.pct >= o.readyAt then r.kind = "ready"
            else r.kind = c.resting and "rest" or "out" end
            if r.kind == "me" then
                r.when = c.resting and (r.pct >= R.CAP - 1e-9 and "full" or "full in " .. R.Span(R.Until(r.pct, R.CAP, true))) or ""
            elseif r.kind == "full" then r.when = "full"
            elseif r.kind == "ready" then r.when = "full in " .. R.Span(R.Until(r.pct, R.CAP, c.resting))
            elseif r.kind == "rest" or r.kind == "out" then
                local s = R.Until(r.pct, o.readyAt, c.resting)
                r.when = "ready in " .. R.Span(s)
                if r.kind == "out" then r.when = r.when .. " (inn: " .. R.Span(R.Until(r.pct, o.readyAt, true)) .. ")" end
                if not next or s < next.s then next = { name = c.name, s = s } end
            end
            if r.kind == "full" or r.kind == "ready" then ready = ready + 1 end
            rows[#rows + 1] = r
        end
    end
    table.sort(rows, function(a, b)
        if ORDER[a.kind] ~= ORDER[b.kind] then return ORDER[a.kind] < ORDER[b.kind] end
        if a.pct ~= b.pct then return a.pct > b.pct end
        return a.key < b.key
    end)
    return rows, { ready = ready, next = next and (next.name .. " in " .. R.Span(next.s)) }
end

NS.Rest = R
