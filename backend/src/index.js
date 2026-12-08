import { config } from './config.js';
import { createDatabase } from './db/database.js';
import { seedDatabase } from './db/seed.js';
import { createAppServer } from './server.js';

const db = createDatabase(config.dbPath);
const seedResult = seedDatabase(db);
console.log(`[db] SQLite ready at ${config.dbPath} (seeded=${seedResult.seeded})`);

const server = createAppServer(db);
server.listen(config.port, () => {
  console.log(`[server] Daily Dairy API listening on http://0.0.0.0:${config.port}`);
});
