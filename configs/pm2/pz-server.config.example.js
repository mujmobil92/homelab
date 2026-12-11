// Started on demand by the web (as the game user):  pm2 start <this file>
// Deliberately NOT in the saved pm2 list, so it does not start at boot.
module.exports = {
  apps: [{
    name: 'pz-server',
    script: '/var/games/<pz-server>/scripts/start-server.sh',
    interpreter: 'bash',
    cwd: '/var/games/<pz-server>',
    autorestart: false,   // a stop from the web (RCON quit) must stay stopped
    treekill: true,
  }],
};
