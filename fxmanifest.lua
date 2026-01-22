fx_version 'cerulean'

game 'gta5'

lua54 'yes'

version '1.1.25'

name 'qs-textui'
author 'Quasar Store'

ui_page 'html/index.html'

files {
	'html/**/**',
}

shared_scripts {
	'shared/*.lua'
}

client_scripts {
	'client/custom/**/**.lua',
	'client/*.lua'
}

server_scripts {
	'server/*.lua'
}

escrow_ignore {
	'client/custom/**/**.lua',
	'shared/config.lua'
}

dependency '/assetpacks'

dependency '/assetpacks'