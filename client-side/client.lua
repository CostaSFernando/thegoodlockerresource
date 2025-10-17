-- client.lua - TheGoodLock (versão completa com watchdog e sync)

----------------------------------------------------
-- CONFIG E LISTA INICIAL
----------------------------------------------------
local Doors = {
  -- portas padrão (opcional)
}

local NEAR_CHECK = 60.0
local TICK_MS = 100

----------------------------------------------------
-- HELPERS
----------------------------------------------------
local function doorHash(id) return GetHashKey(id) end

local function ensureRegistered(d)
  local hid = doorHash(d.id)
  if not IsDoorRegisteredWithSystem or not IsDoorRegisteredWithSystem(hid) then
      AddDoorToSystem(hid, d.model, d.x, d.y, d.z, false, false, false)
  end
end

local function hardLock(d)
  local hid = doorHash(d.id)
  DoorSystemSetAutomaticDistance(hid, 0.0, false, false)
  DoorSystemSetOpenRatio(hid, 0.0, true, true)
  DoorSystemSetDoorState(hid, 1, true, true)
end

local function softUnlock(d)
  local hid = doorHash(d.id)
  DoorSystemSetAutomaticDistance(hid, d.autoDist or 1.75, false, false)
  DoorSystemSetDoorState(hid, 0, true, true)
end

local function applyState(d)
  ensureRegistered(d)
  if d.locked then hardLock(d) else softUnlock(d) end
end

----------------------------------------------------
-- WATCHDOG (fecha/trava imediatamente ao streamar)
----------------------------------------------------
CreateThread(function()
  Wait(500)
  for _, d in ipairs(Doors) do applyState(d) end

  while true do
      local ped = PlayerPedId()
      local p = GetEntityCoords(ped)

      for _, d in ipairs(Doors) do
          local dist = #(p - vector3(d.x, d.y, d.z))
          if dist <= NEAR_CHECK then
              applyState(d)
          end
      end

      Wait(TICK_MS)
  end
end)

----------------------------------------------------
-- FUNÇÕES DE UTILIDADE
----------------------------------------------------
local function getEntityInFront(dist)
  local ped = PlayerPedId()
  local p = GetEntityCoords(ped)
  local forward = GetEntityForwardVector(ped)
  local dest = p + (forward * (dist or 2.0))
  local ray = StartShapeTestRay(p.x, p.y, p.z + 0.5, dest.x, dest.y, dest.z - 0.5, 16, ped, 0)
  local _, hit, _, _, ent = GetShapeTestResult(ray)
  if hit == 1 and ent ~= 0 and DoesEntityExist(ent) then return ent end
  return 0
end

local function findNearestDoor()
  local ped = PlayerPedId()
  local p = GetEntityCoords(ped)
  local nearest, best = nil, 9e9
  for _, d in ipairs(Doors) do
      local dist = #(p - vector3(d.x, d.y, d.z))
      if dist < ((d.autoDist or 2.0) + 0.8) and dist < best then
          nearest, best = d, dist
      end
  end
  return nearest
end

----------------------------------------------------
-- COMANDOS
----------------------------------------------------
-- /door_toggle  →  alterna tranca da porta mais próxima
RegisterCommand('door_toggle', function()
  local d = findNearestDoor()
  if not d then
      TriggerEvent('chat:addMessage', { args = { '^1Nenhuma porta cadastrada próxima.' } })
      return
  end
  d.locked = not d.locked
  applyState(d)
  TriggerServerEvent('thegoodlock:setState', d.id, d.locked)
  TriggerEvent('chat:addMessage', { args = { ('^2Porta %s.^7'):format(d.locked and 'trancada 🔒' or 'destrancada 🔓') } })
end, false)
RegisterKeyMapping('door_toggle', 'Trancar/Destrancar porta (próxima)', 'keyboard', 'E')

-- /door_add [id] [locked] [autoDist]
RegisterCommand('door_add', function(_, args)
  local ent = getEntityInFront(2.0)
  if ent == 0 then
      TriggerEvent('chat:addMessage', { args = { '^1Chegue mais perto e olhe para a porta.' } })
      return
  end

  local model = GetEntityModel(ent)
  local c = GetEntityCoords(ent)

  local id = args[1] or ('door_' .. math.floor(model + c.x + c.y))
  local locked = true
  if args[2] ~= nil then
      local s = tostring(args[2]):lower()
      locked = (s == 'true' or s == '1' or s == 'on')
  end
  local autoDist = tonumber(args[3]) or (locked and 0.0 or 1.75)

  local def = {
      id = id,
      model = model,
      x = c.x, y = c.y, z = c.z,
      locked = locked,
      autoDist = autoDist
  }

  table.insert(Doors, def)
  applyState(def)
  TriggerServerEvent('thegoodlock:addDoor', def)
  TriggerEvent('chat:addMessage', {
      args = { ('^2Porta adicionada:^7 id=%s model=%d (%.2f, %.2f, %.2f)'):format(id, model, c.x, c.y, c.z) }
  })
end)

----------------------------------------------------
-- SYNC DO SERVIDOR
----------------------------------------------------
RegisterNetEvent('thegoodlock:bootstrap', function(list)
  Doors = list or Doors
  print(list, Doors, 'loading doors')
  for _, d in ipairs(Doors) do applyState(d) end
end)

RegisterNetEvent('thegoodlock:doorAdded', function(def)
  for _, d in ipairs(Doors) do
      if d.id == def.id then return end
  end
  table.insert(Doors, def)
  applyState(def)
end)

RegisterNetEvent('thegoodlock:stateSync', function(id, locked)
  for _, d in ipairs(Doors) do
      if d.id == id then
          d.locked = locked
          applyState(d)
          return
      end
  end
end)
