-- Run PassWall2's actual outbound generators with isolated fixture state.
local module_dir, sing_version, xray_version = unpack(arg)
arg = {}
local function copy(source)
    local target = {}
    for k, v in pairs(source) do target[k] = type(v) == "table" and copy(v) or v end
    return target
end

local function version_value(s)
    local a, b, c = s:match("(%d+)%.(%d+)%.(%d+)")
    return tonumber(a) * 1000000 + tonumber(b) * 1000 + tonumber(c)
end

package.preload["luci.passwall2.api"] = function()
    return {
        sys = { call = function() error("Unexpected command from generator") end },
        fs = {}, jsonc = {}, CACHE_PATH = "/tmp",
        datatypes = { hostname = function(s) return s:find("%a") ~= nil end },
        uci_get_s = function() return nil end,
        clone = copy,
        cleanEmptyTables = function(t) return next(t) and t or nil end,
        get_app_version = function(name) return name == "sing-box" and sing_version or xray_version end,
        compare_versions = function(a, op, b)
            a, b = version_value(a), version_value(b)
            if op == ">=" then return a >= b end
            if op == ">" then return a > b end
            if op == "<=" then return a <= b end
            if op == "<" then return a < b end
            if op == "=" or op == "==" then return a == b end
            error("Unexpected version comparison: " .. op)
        end,
    }
end

local function json(v)
    local kind = type(v)
    if kind == "string" then return '"' .. v:gsub('\\', '\\\\'):gsub('"', '\\"') .. '"' end
    if kind == "boolean" or kind == "number" then return tostring(v) end
    assert(kind == "table")
    local items = {}
    if #v > 0 then
        for i, value in ipairs(v) do items[i] = json(value) end
        return "[" .. table.concat(items, ",") .. "]"
    end
    for k, value in pairs(v) do
        if type(k) == "string" and not k:match("^_") then
            items[#items + 1] = json(k) .. ":" .. json(value)
        end
    end
    table.sort(items)
    return "{" .. table.concat(items, ",") .. "}"
end

dofile(module_dir .. "/util_sing-box.lua")
dofile(module_dir .. "/util_xray.lua")
local sing = require("luci.passwall2.util_sing-box")
local xray = require("luci.passwall2.util_xray")

local function generate(name, protocol, core, extra)
    local node = {
        [".name"] = name, protocol = protocol, address = "192.0.2.1", port = "443",
        type = core == sing and "sing-box" or "Xray",
        tls = "1", tls_serverName = "example.invalid",
        uuid = "00000000-0000-4000-8000-000000000001",
        password = "fixture-only", transport = "raw",
    }
    if core == sing then node.transport = nil end
    for k, v in pairs(extra or {}) do node[k] = v end
    local outbound = assert(core.gen_outbound(nil, node, name))
    assert((outbound.type or outbound.protocol) == protocol, "Unexpected outbound protocol for " .. name)
    if name == "reality-vision" then
        assert(outbound.streamSettings.security == "reality")
        assert(outbound.streamSettings.realitySettings.shortId == node.reality_shortId)
        assert(outbound.settings.flow == node.flow)
    elseif name == "hysteria2" then
        assert(outbound.obfs.type == "salamander" and outbound.tls.enabled)
    elseif name == "anytls" then
        assert(outbound.password == node.password and outbound.tls.enabled)
    elseif name == "xhttp" then
        local transport_key = version_value(xray_version) < version_value("26.7.11") and "network" or "method"
        assert(outbound.streamSettings[transport_key] == "xhttp")
    end
    local config = { outbounds = { outbound } }
    if core == sing then
        config.dns = { servers = { { type = "local", tag = "local" } } }
    else
        config.version = { min = "26.3.27" }
    end
    local file = assert(io.open(name .. ".json", "w"))
    file:write(json(config), "\n")
    file:close()
end

generate("anytls", "anytls", sing)
generate("hysteria2", "hysteria2", sing, {
    hysteria2_auth_password = "fixture-only",
    hysteria2_obfs_type = "salamander",
    hysteria2_obfs_password = "fixture-only",
})
generate("tuic", "tuic", sing)
generate("reality-vision", "vless", xray, {
    reality = "1", reality_publicKey = string.rep("A", 43),
    reality_shortId = "a1b2c3d4", flow = "xtls-rprx-vision", encryption = "none",
})
generate("xhttp", "vless", xray, {
    transport = "xhttp", xhttp_mode = "auto", xhttp_path = "/fixture", encryption = "none",
})
generate("shadowsocks", "shadowsocks", xray, {
    ss_method = "aes-128-gcm", tls = "0",
})
generate("trojan", "trojan", xray)
generate("vmess", "vmess", xray, { security = "auto" })
