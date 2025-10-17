fx_version "cerulean"
game "gta5"
lua54 "yes"         -- habilita Lua 5.4

name 'thegoodlock'
author 'Fefeto'
description 'Sistema de travas de portas usando DoorSystem'
version '1.0.0'

client_scripts {
	'client-side/client.lua'
}

server_scripts {
	"server-side/*"
}