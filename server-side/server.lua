-- server.lua - persistência das portas em doors.json

local RESOURCE = GetCurrentResourceName()
local FILE = 'doors.json'
local Doors = {}

-- carregar do arquivo
local function loadDoors()
    local raw = LoadResourceFile(RESOURCE, FILE)
    if raw and raw ~= '' then
        local ok, data = pcall(json.decode, raw)
        if ok and type(data) == 'table' then
            Doors = data
            print(('[thegoodlock] %d portas carregadas.'):format(#Doors))
            return
        end
    end
    Doors = {}
    SaveResourceFile(RESOURCE, FILE, json.encode(Doors), -1)
    print('[thegoodlock] Nenhum doors.json encontrado, criado vazio.')
end

-- salvar arquivo
local function saveDoors()
    SaveResourceFile(RESOURCE, FILE, json.encode(Doors, { indent = true }), -1)
end

-- garantir ID único
local function ensureUniqueId(id)
    local ids = {}
    for _, d in ipairs(Doors) do ids[d.id] = true end
    local base, i = id, 1
    while ids[id] do
        i = i + 1
        id = base .. '_' .. i
    end
    return id
end

----------------------------------------------------
-- EVENTOS
----------------------------------------------------
RegisterNetEvent('thegoodlock:addDoor', function(def)
    if not def or not def.model then return end
    def.id = ensureUniqueId(def.id or ('door_' .. #Doors + 1))
    table.insert(Doors, def)
    saveDoors()
    TriggerClientEvent('thegoodlock:doorAdded', -1, def)
    print(('[thegoodlock] Porta adicionada: %s (%.2f, %.2f, %.2f)'):format(def.id, def.x, def.y, def.z))
end)

RegisterNetEvent('thegoodlock:setState', function(id, locked)
    for _, d in ipairs(Doors) do
        if d.id == id then
            d.locked = locked
            saveDoors()
            TriggerClientEvent('thegoodlock:stateSync', -1, id, locked)
            print(('[thegoodlock] Porta %s -> %s'):format(id, locked and 'LOCKED' or 'UNLOCKED'))
            return
        end
    end
end)

AddEventHandler('onResourceStart', function(res)
    if res == RESOURCE then 
		loadDoors()
		Wait(500)
		for _, id in ipairs(GetPlayers()) do
			TriggerClientEvent('thegoodlock:bootstrap', tonumber(id), Doors)
		end
	end
end)

AddEventHandler('playerJoining', function()
	print('Called playerJoin')
    local src = source
    SetTimeout(1500, function()
        TriggerClientEvent('thegoodlock:bootstrap', src, Doors)
    end)
end)
