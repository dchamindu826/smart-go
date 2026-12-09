// pm2 process for the admin web. Start from apps/admin:  pm2 start deploy/ecosystem.config.cjs
// Settings (DATABASE_URL, AUTH_SECRET) come from apps/admin/.env, which Next.js reads itself.
module.exports = {
  apps: [
    {
      name: 'smart-go-admin',
      cwd: __dirname + '/..',
      script: 'node_modules/next/dist/bin/next',
      // Only nginx on this server talks to it.
      args: 'start -H 127.0.0.1',
      env: {
        NODE_ENV: 'production',
        // The live tracking server (server.js) uses 3000.
        PORT: 3001,
      },
      max_memory_restart: '600M',
    },
  ],
};
