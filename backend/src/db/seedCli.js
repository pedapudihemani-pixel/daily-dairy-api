import { config } from '../config.js';
import { createDatabase } from './database.js';
import { seedDatabase } from './seed.js';

const db = createDatabase(config.dbPath);
const result = seedDatabase(db);
console.log('Seed result:', result);
