import type { NextFunction, Request, Response } from 'express';
import type { AppConfig } from '../config/env.js';
import type { DatabaseClient } from '../db/database.js';
import { verifyJwt } from '../utils/crypto.js';
import { AppError } from './errorHandler.js';

export type AdminRole =
  | 'super_admin'
  | 'content_manager'
  | 'finance_analyst'
  | 'support_agent';

export interface AuthUser {
  id: string;
  email: string;
  fullName: string;
  preferredLanguage: 'en' | 'te' | 'hi';
  adminRole: AdminRole | null;
}

declare global {
  namespace Express {
    interface Request {
      authUser: AuthUser | null;
    }
  }
}

interface ProfileRow {
  id: string;
  email: string;
  full_name: string;
  preferred_language: 'en' | 'te' | 'hi';
  is_active: number;
}

interface AdminRow {
  role: AdminRole;
  is_active: number;
}

function extractBearerToken(req: Request): string | null {
  const header = req.headers.authorization;
  if (!header) return null;
  const match = /^Bearer\s+(.+)$/i.exec(header.trim());
  return match ? match[1].trim() : null;
}

export function createAuthMiddleware(db: DatabaseClient, config: AppConfig) {
  function resolveUserFromToken(token: string): AuthUser | null {
    const claims = verifyJwt(token, config.jwtSecret);
    if (!claims || claims.type !== 'access') {
      return null;
    }

    const profile = db.get<ProfileRow>(
      'SELECT id, email, full_name, preferred_language, is_active FROM profiles WHERE id = ?',
      claims.sub,
    );
    if (!profile || profile.is_active !== 1) {
      return null;
    }

    const admin = db.get<AdminRow>(
      'SELECT role, is_active FROM admin_users WHERE user_id = ? AND is_active = 1',
      profile.id,
    );

    return {
      id: profile.id,
      email: profile.email,
      fullName: profile.full_name,
      preferredLanguage: profile.preferred_language,
      adminRole: admin ? admin.role : null,
    };
  }

  function optionalAuth(req: Request, _res: Response, next: NextFunction): void {
    const token = extractBearerToken(req);
    req.authUser = token ? resolveUserFromToken(token) : null;
    next();
  }

  function requireAuth(req: Request, _res: Response, next: NextFunction): void {
    const token = extractBearerToken(req);
    if (!token) {
      next(new AppError(401, 'UNAUTHORIZED', 'Authentication is required.'));
      return;
    }

    const claims = verifyJwt(token, config.jwtSecret);
    if (!claims || claims.type !== 'access') {
      next(new AppError(401, 'INVALID_TOKEN', 'Access token is invalid or expired.'));
      return;
    }

    const profile = db.get<ProfileRow>(
      'SELECT id, email, full_name, preferred_language, is_active FROM profiles WHERE id = ?',
      claims.sub,
    );
    if (!profile) {
      next(new AppError(401, 'ACCOUNT_NOT_FOUND', 'User account no longer exists.'));
      return;
    }
    if (profile.is_active !== 1) {
      next(new AppError(403, 'ACCOUNT_DISABLED', 'Your account has been suspended.'));
      return;
    }

    const admin = db.get<AdminRow>(
      'SELECT role, is_active FROM admin_users WHERE user_id = ? AND is_active = 1',
      profile.id,
    );

    req.authUser = {
      id: profile.id,
      email: profile.email,
      fullName: profile.full_name,
      preferredLanguage: profile.preferred_language,
      adminRole: admin ? admin.role : null,
    };
    next();
  }

  function requireAdmin(allowedRoles?: AdminRole[]) {
    return (req: Request, res: Response, next: NextFunction): void => {
      requireAuth(req, res, (authErr?: unknown) => {
        if (authErr) {
          next(authErr);
          return;
        }
        const user = req.authUser;
        if (!user || !user.adminRole) {
          next(
            new AppError(
              403,
              'ADMIN_REQUIRED',
              'Administrator permissions are required for this action.',
            ),
          );
          return;
        }
        if (allowedRoles && !allowedRoles.includes(user.adminRole)) {
          next(
            new AppError(
              403,
              'INSUFFICIENT_ADMIN_ROLE',
              `Required admin role: ${allowedRoles.join(', ')}`,
            ),
          );
          return;
        }
        next();
      });
    };
  }

  return { optionalAuth, requireAuth, requireAdmin };
}
