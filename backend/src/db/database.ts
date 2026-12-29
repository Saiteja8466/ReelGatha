import fs from 'node:fs';
import path from 'node:path';
import { DatabaseSync } from 'node:sqlite';
import type { SQLInputValue } from 'node:sqlite';
import { Pool } from 'pg';
import type { AppConfig } from '../config/env.js';
import { SQLITE_SCHEMA_SQL } from './schema.js';

export interface RunResult {
  changes: number;
  lastInsertRowid: number | bigint;
}

export class DatabaseClient {
  private readonly sqlite: DatabaseSync;
  private pgPool: Pool | null = null;
  private txDepth = 0;

  constructor(private readonly config: AppConfig) {
    if (config.sqlitePath !== ':memory:') {
      fs.mkdirSync(path.dirname(config.sqlitePath), { recursive: true });
    }
    this.sqlite = new DatabaseSync(config.sqlitePath);
    this.sqlite.exec(SQLITE_SCHEMA_SQL);

    if (config.dbMode === 'postgres' && config.databaseUrl) {
      this.pgPool = new Pool({
        connectionString: config.databaseUrl,
        ssl: config.isProduction ? { rejectUnauthorized: false } : undefined,
        max: 5,
      });
    }
  }

  get mode(): 'sqlite' | 'postgres' {
    return this.config.dbMode;
  }

  exec(sql: string): void {
    this.sqlite.exec(sql);
  }

  get<T>(sql: string, ...params: unknown[]): T | undefined {
    const stmt = this.sqlite.prepare(sql);
    return stmt.get(...(params as SQLInputValue[])) as T | undefined;
  }

  all<T>(sql: string, ...params: unknown[]): T[] {
    const stmt = this.sqlite.prepare(sql);
    return stmt.all(...(params as SQLInputValue[])) as T[];
  }

  run(sql: string, ...params: unknown[]): RunResult {
    const stmt = this.sqlite.prepare(sql);
    const result = stmt.run(...(params as SQLInputValue[]));
    return {
      changes: Number(result.changes),
      lastInsertRowid: result.lastInsertRowid,
    };
  }

  transaction<T>(fn: () => T): T {
    if (this.txDepth === 0) {
      this.sqlite.exec('BEGIN IMMEDIATE');
      this.txDepth += 1;
      try {
        const result = fn();
        this.sqlite.exec('COMMIT');
        this.txDepth -= 1;
        return result;
      } catch (err) {
        this.txDepth -= 1;
        try {
          this.sqlite.exec('ROLLBACK');
        } catch {
          // ignore rollback error after primary failure
        }
        throw err;
      }
    }

    const sp = `sp_${this.txDepth}`;
    this.sqlite.exec(`SAVEPOINT ${sp}`);
    this.txDepth += 1;
    try {
      const result = fn();
      this.sqlite.exec(`RELEASE SAVEPOINT ${sp}`);
      this.txDepth -= 1;
      return result;
    } catch (err) {
      this.txDepth -= 1;
      try {
        this.sqlite.exec(`ROLLBACK TO SAVEPOINT ${sp}`);
        this.sqlite.exec(`RELEASE SAVEPOINT ${sp}`);
      } catch {
        // ignore savepoint rollback error
      }
      throw err;
    }
  }

  async checkPostgresHealth(): Promise<{
    configured: boolean;
    reachable: boolean;
    error?: string;
  }> {
    if (!this.pgPool) {
      return {
        configured: Boolean(this.config.databaseUrl),
        reachable: false,
        error: this.config.databaseUrl
          ? 'DB_MODE is sqlite; set DB_MODE=postgres to enable pool'
          : 'DATABASE_URL not configured',
      };
    }
    try {
      await this.pgPool.query('SELECT 1');
      return { configured: true, reachable: true };
    } catch (err) {
      return {
        configured: true,
        reachable: false,
        error: err instanceof Error ? err.message : 'Postgres health check failed',
      };
    }
  }

  async close(): Promise<void> {
    this.sqlite.close();
    if (this.pgPool) {
      await this.pgPool.end();
      this.pgPool = null;
    }
  }
}
