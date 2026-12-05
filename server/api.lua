-- Client HTTP vers le cœur Java (clé RPPAPI- en en-tête Authorization)
RppApi = { online = false, lastError = nil }

local apiKey = GetConvar('rpp_api_key', '')
if apiKey == '' then apiKey = Config.ApiKey end
local apiUrl = GetConvar('rpp_api_url', '')
if apiUrl == '' then apiUrl = Config.ApiUrl end
apiUrl = apiUrl:gsub('/+$', '')

function RppApi.keyIsValid()
    return type(apiKey) == 'string' and apiKey:match('^RPPAPI%-[%w]+$') ~= nil and #apiKey == 32
end

function RppDebug(...)
    if Config.Debug then print('^5[rppanel_link]^7', ...) end
end

local function decode(raw)
    if type(raw) ~= 'string' or raw == '' then return nil end
    local ok, data = pcall(json.decode, raw)
    if ok and type(data) == 'table' then return data end
    local inner = raw:match('(%b{})')
    if inner then
        ok, data = pcall(json.decode, inner)
        if ok and type(data) == 'table' then return data end
    end
    return nil
end

--- Requête asynchrone : cb(ok, data | error, status)
function RppApi.request(method, path, body, cb)
    if not RppApi.keyIsValid() then
        if cb then cb(false, { code = 'RPP-KEY-FORMAT', message = 'Clé API absente ou invalide (Config.ApiKey / set rpp_api_key)' }, 0) end
        return
    end
    local headers = {
        ['Content-Type'] = 'application/json',
        ['Accept'] = 'application/json',
        ['Authorization'] = 'Bearer ' .. apiKey,
    }
    local payload = body ~= nil and json.encode(body) or ''
    PerformHttpRequest(apiUrl .. path, function(status, text, _, errorData)
        local data = decode(text) or decode(errorData)
        if status == 200 and data and data.ok then
            RppApi.online = true
            RppApi.lastError = nil
            if cb then cb(true, data.data, status) end
        else
            local err = (data and data.error) or { code = 'RPP-NET', message = 'Cœur injoignable (HTTP ' .. tostring(status) .. ')' }
            if status == 0 or status == nil then RppApi.online = false end
            RppApi.lastError = err
            RppDebug(method, path, '->', status, err.code, err.message)
            if cb then cb(false, err, status) end
        end
    end, method, payload, headers)
end

function RppApi.get(path, cb) RppApi.request('GET', path, nil, cb) end
function RppApi.post(path, body, cb) RppApi.request('POST', path, body, cb) end

--- Version bloquante (à appeler dans un thread) avec délai maximum.
function RppApi.await(method, path, body, timeoutMs)
    local p = promise.new()
    local done = false
    RppApi.request(method, path, body, function(ok, data, status)
        if done then return end
        done = true
        p:resolve({ ok, data, status })
    end)
    SetTimeout(timeoutMs or 8000, function()
        if done then return end
        done = true
        p:resolve({ false, { code = 'RPP-TIMEOUT', message = 'Délai dépassé' }, 0 })
    end)
    local r = Citizen.Await(p)
    return r[1], r[2], r[3]
end
