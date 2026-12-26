--!nocheck
-- Enum, EnumType ("Enum") and EnumItem built from the API dump.
local Sim = ...
local api = Sim.api
local register = Sim.register
local fmt = string.format

local EnumTypeMT = { __metatable = "The metatable is locked" }
local EnumItemMT = { __metatable = "The metatable is locked" }
local EnumsMT = { __metatable = "The metatable is locked" }

local enumTypes = {}   -- name -> EnumType object
local typeData = setmetatable({}, { __mode = "k" }) -- EnumType -> { name, items(by name), list, byValue }

local function makeItem(et, name, value)
    local item = setmetatable({}, EnumItemMT)
    typeData[item] = { name = name, value = value, enumType = et }
    register(item, "EnumItem")
    return item
end

EnumItemMT.__index = function(self, k)
    local d = typeData[self]
    if k == "Name" then return d.name end
    if k == "Value" then return d.value end
    if k == "EnumType" then return d.enumType end
    if k == "IsA" then
        return function(s, enumName) return typeData[typeData[s].enumType].name == enumName end
    end
    error(fmt("%s is not a valid member of \"%s\"", tostring(k), tostring(self)), 2)
end
EnumItemMT.__newindex = function(self, k) error(fmt("%s cannot be assigned to", tostring(k)), 2) end
EnumItemMT.__tostring = function(self)
    local d = typeData[self]
    return "Enum." .. typeData[d.enumType].name .. "." .. d.name
end
EnumItemMT.__eq = rawequal

local function getType(name)
    local et = enumTypes[name]
    if et then return et end
    local items = api.enums[name]
    if not items then return nil end
    et = setmetatable({}, EnumTypeMT)
    register(et, "Enum")
    local data = { name = name, items = {}, list = {}, byValue = {} }
    typeData[et] = data
    for _, pair in ipairs(items) do
        local item = makeItem(et, pair[1], pair[2])
        data.items[pair[1]] = item
        table.insert(data.list, item)
        if data.byValue[pair[2]] == nil then data.byValue[pair[2]] = item end
    end
    enumTypes[name] = et
    return et
end

EnumTypeMT.__index = function(self, k)
    local d = typeData[self]
    if k == "GetEnumItems" then
        return function(s) return table.clone(typeData[s].list) end
    end
    if k == "FromName" then
        return function(s, n) return typeData[s].items[n] end
    end
    if k == "FromValue" then
        return function(s, v) return typeData[s].byValue[v] end
    end
    local item = d.items[k]
    if item then return item end
    error(fmt("%s is not a valid member of \"Enum.%s\"", tostring(k), d.name), 2)
end
EnumTypeMT.__newindex = function(_, k) error(fmt("%s cannot be assigned to", tostring(k)), 2) end
EnumTypeMT.__tostring = function(self) return typeData[self].name end

local Enum = setmetatable({}, EnumsMT)
register(Enum, "Enums")
EnumsMT.__index = function(_, k)
    if k == "GetEnums" then
        return function()
            local out = {}
            for name in pairs(api.enums) do table.insert(out, getType(name)) end
            return out
        end
    end
    local et = type(k) == "string" and getType(k)
    if et then return et end
    error(fmt("%s is not a valid member of \"Enum\"", tostring(k)), 2)
end
EnumsMT.__newindex = function(_, k) error(fmt("%s cannot be assigned to", tostring(k)), 2) end
EnumsMT.__tostring = function() return "Enums" end

Sim.Enum = Enum
Sim.getEnumType = getType

function Sim.enumItemInfo(item)
    local d = typeData[item]
    if not d then return nil end
    return typeData[d.enumType].name, d.name, d.value
end

-- Accepts an EnumItem of the right type, its Name, or its Value (as Roblox property assignment does).
function Sim.coerceEnum(enumName, v, propName, level)
    local et = getType(enumName)
    if not et then return v end
    local d = typeData[et]
    if Sim.typeof(v) == "EnumItem" then
        local vd = typeData[v]
        if vd.enumType == et then return v end
        error(fmt("Unable to assign property %s. EnumItem of type %s expected, got an EnumItem of type %s", tostring(propName), enumName, typeData[vd.enumType].name), level or 3)
    end
    if type(v) == "number" then
        local item = d.byValue[v]
        if item then return item end
    elseif type(v) == "string" then
        local item = d.items[v]
        if item then return item end
    end
    error(fmt("Invalid value \"%s\" for enum %s", tostring(v), enumName), level or 3)
end

function Sim.enumDefault(enumName)
    local et = getType(enumName)
    if not et then return nil end
    local d = typeData[et]
    return d.byValue[0] or d.list[1]
end

return Enum
