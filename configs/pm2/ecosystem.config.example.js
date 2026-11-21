// pm2 process definition of one web app (runs under its own Linux user).
// Start:  pm2 start ecosystem.config.js && pm2 save
module.exports = {
  apps: [{
    name: 'app3',
    script: 'src/server.js',
    cwd: __dirname,
    instances: 1,
    exec_mode: 'fork',
    autorestart: true,
    max_restarts: 20,          // stop crash loops instead of restarting forever
    restart_delay: 1000,
    kill_timeout: 8000,
    max_memory_restart: '400M',
    env: { NODE_ENV: 'production' },
  }],
};
