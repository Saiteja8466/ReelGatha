export const API_BASE_URL = (
  process.env.NEXT_PUBLIC_API_URL || 'http://localhost:4000'
).replace(/\/+$/, '');

const ACCESS_TOKEN_KEY = 'rg_admin_access_token';
const REFRESH_TOKEN_KEY = 'rg_admin_refresh_token';

export function getStoredAccessToken(): string | null {
  if (typeof window === 'undefined') return null;
  return window.localStorage.getItem(ACCESS_TOKEN_KEY);
}

export function setStoredTokens(access: string, refresh?: string): void {
  if (typeof window === 'undefined') return;
  window.localStorage.setItem(ACCESS_TOKEN_KEY, access);
  if (refresh) {
    window.localStorage.setItem(REFRESH_TOKEN_KEY, refresh);
  }
}

export function clearStoredTokens(): void {
  if (typeof window === 'undefined') return;
  window.localStorage.removeItem(ACCESS_TOKEN_KEY);
  window.localStorage.removeItem(REFRESH_TOKEN_KEY);
}

export class ApiClientError extends Error {
  constructor(
    public readonly status: number,
    public readonly code: string,
    message: string,
  ) {
    super(message);
  }
}

async function refreshAccessToken(): Promise<string | null> {
  if (typeof window === 'undefined') return null;
  const refreshToken = window.localStorage.getItem(REFRESH_TOKEN_KEY);
  if (!refreshToken) return null;

  const res = await fetch(`${API_BASE_URL}/api/v1/auth/refresh`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ refreshToken }),
  });
  if (!res.ok) {
    clearStoredTokens();
    return null;
  }
  const data = (await res.json()) as { accessToken?: string; refreshToken?: string };
  if (data.accessToken) {
    setStoredTokens(data.accessToken, data.refreshToken);
    return data.accessToken;
  }
  return null;
}

export async function apiFetch<T = any>(
  path: string,
  options: RequestInit = {},
  retryOnUnauthorized = true,
): Promise<T> {
  const token = getStoredAccessToken();
  const headers: Record<string, string> = {
    ...(options.headers as Record<string, string> | undefined),
  };
  if (token) {
    headers.Authorization = `Bearer ${token}`;
  }
  if (options.body && !(options.body instanceof FormData) && !headers['Content-Type']) {
    headers['Content-Type'] = 'application/json';
  }

  const res = await fetch(`${API_BASE_URL}${path}`, {
    ...options,
    headers,
  });

  if (res.status === 401 && retryOnUnauthorized) {
    const renewed = await refreshAccessToken();
    if (renewed) {
      return apiFetch<T>(path, options, false);
    }
  }

  const text = await res.text();
  let payload: any = {};
  try {
    payload = text ? JSON.parse(text) : {};
  } catch {
    payload = { message: text };
  }

  if (!res.ok) {
    const errObj = payload?.error;
    throw new ApiClientError(
      res.status,
      errObj?.code || `HTTP_${res.status}`,
      errObj?.message || payload?.message || `Request failed with status ${res.status}`,
    );
  }

  return payload as T;
}

export function uploadWithProgress(
  path: string,
  formData: FormData,
  onProgress?: (percent: number) => void,
): Promise<any> {
  return new Promise((resolve, reject) => {
    const xhr = new XMLHttpRequest();
    xhr.open('POST', `${API_BASE_URL}${path}`);
    const token = getStoredAccessToken();
    if (token) {
      xhr.setRequestHeader('Authorization', `Bearer ${token}`);
    }
    xhr.upload.onprogress = (ev) => {
      if (ev.lengthComputable && onProgress) {
        onProgress(Math.round((ev.loaded / ev.total) * 100));
      }
    };
    xhr.onload = () => {
      let data: any = {};
      try {
        data = xhr.responseText ? JSON.parse(xhr.responseText) : {};
      } catch {
        data = {};
      }
      if (xhr.status >= 200 && xhr.status < 300) {
        resolve(data);
      } else {
        reject(
          new ApiClientError(
            xhr.status,
            data?.error?.code || 'UPLOAD_FAILED',
            data?.error?.message || `Upload failed (${xhr.status})`,
          ),
        );
      }
    };
    xhr.onerror = () => {
      reject(new ApiClientError(0, 'NETWORK_ERROR', 'Network error during file upload.'));
    };
    xhr.send(formData);
  });
}

export const adminApi = {
  async login(email: string, password: string) {
    const data = await apiFetch<{
      accessToken: string;
      refreshToken: string;
      user: { id: string; email: string; fullName: string; adminRole: string | null };
    }>('/api/v1/auth/login', {
      method: 'POST',
      body: JSON.stringify({ email, password }),
    });
    if (!data.user.adminRole) {
      throw new ApiClientError(
        403,
        'ADMIN_REQUIRED',
        'This account does not have administrator privileges.',
      );
    }
    setStoredTokens(data.accessToken, data.refreshToken);
    return data;
  },
  me: () => apiFetch<{ user: any }>('/api/v1/auth/me'),
  overview: () => apiFetch<any>('/api/v1/admin/overview'),
  listSeries: () => apiFetch<{ items: any[] }>('/api/v1/admin/series'),
  getSeriesDetail: (seriesId: string) =>
    apiFetch<{ series: any; seasons: any[]; episodes: any[] }>(
      `/api/v1/admin/series/${seriesId}`,
    ),
  createSeries: (payload: any) =>
    apiFetch<{ series: any; defaultSeasonId: string }>('/api/v1/admin/series', {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  updateSeries: (seriesId: string, payload: any) =>
    apiFetch<{ series: any }>(`/api/v1/admin/series/${seriesId}`, {
      method: 'PATCH',
      body: JSON.stringify(payload),
    }),
  deleteSeries: (seriesId: string) =>
    apiFetch<{ deleted: boolean; archived?: boolean; message?: string }>(
      `/api/v1/admin/series/${seriesId}?confirm=true`,
      { method: 'DELETE' },
    ),
  uploadPoster: (seriesId: string, file: File) => {
    const form = new FormData();
    form.append('file', file);
    return uploadWithProgress(`/api/v1/admin/series/${seriesId}/poster`, form);
  },
  uploadBanner: (seriesId: string, file: File) => {
    const form = new FormData();
    form.append('file', file);
    return uploadWithProgress(`/api/v1/admin/series/${seriesId}/banner`, form);
  },
  createSeason: (seriesId: string, payload: any) =>
    apiFetch(`/api/v1/admin/series/${seriesId}/seasons`, {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  createEpisode: (seriesId: string, payload: any) =>
    apiFetch(`/api/v1/admin/series/${seriesId}/episodes`, {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  updateEpisode: (episodeId: string, payload: any) =>
    apiFetch(`/api/v1/admin/episodes/${episodeId}`, {
      method: 'PATCH',
      body: JSON.stringify(payload),
    }),
  deleteEpisode: (episodeId: string) =>
    apiFetch(`/api/v1/admin/episodes/${episodeId}?confirm=true`, {
      method: 'DELETE',
    }),
  uploadEpisodeThumbnail: (episodeId: string, file: File) => {
    const form = new FormData();
    form.append('file', file);
    return uploadWithProgress(`/api/v1/admin/episodes/${episodeId}/thumbnail`, form);
  },
  uploadEpisodeVideo: (
    episodeId: string,
    file: File,
    durationSeconds: number,
    onProgress?: (pct: number) => void,
  ) => {
    const form = new FormData();
    form.append('file', file);
    form.append('durationSeconds', String(durationSeconds));
    return uploadWithProgress(
      `/api/v1/admin/episodes/${episodeId}/video`,
      form,
      onProgress,
    );
  },
  attachExternalVideo: (
    episodeId: string,
    hlsManifestUrl: string,
    durationSeconds: number,
  ) =>
    apiFetch(`/api/v1/admin/episodes/${episodeId}/external-video`, {
      method: 'POST',
      body: JSON.stringify({ hlsManifestUrl, durationSeconds }),
    }),
  createPlaybackSession: (episodeId: string) =>
    apiFetch<any>(`/api/v1/episodes/${episodeId}/playback-session`, {
      method: 'POST',
    }),
  listGenres: () => apiFetch<{ genres: any[] }>('/api/v1/admin/genres'),
  createGenre: (payload: any) =>
    apiFetch('/api/v1/admin/genres', {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  listPlans: () => apiFetch<{ plans: any[] }>('/api/v1/admin/plans'),
  updatePlan: (planId: string, payload: any) =>
    apiFetch(`/api/v1/admin/plans/${planId}`, {
      method: 'PATCH',
      body: JSON.stringify(payload),
    }),
  listUsers: () => apiFetch<{ users: any[] }>('/api/v1/admin/users'),
  updateUser: (userId: string, payload: any) =>
    apiFetch(`/api/v1/admin/users/${userId}`, {
      method: 'PATCH',
      body: JSON.stringify(payload),
    }),
  listTransactions: () =>
    apiFetch<{ transactions: any[] }>('/api/v1/admin/transactions'),
  refundTransaction: (
    txId: string,
    action: 'refunded' | 'chargeback',
    reason: string,
  ) =>
    apiFetch(`/api/v1/admin/transactions/${txId}/refund`, {
      method: 'POST',
      body: JSON.stringify({ action, reason }),
    }),
  reconcileTransaction: (txId: string) =>
    apiFetch<{ transactionId: string; reconciled: boolean; status: string; message: string }>(
      `/api/v1/admin/transactions/${txId}/reconcile`,
      { method: 'POST' },
    ),
  listSubscriptions: () =>
    apiFetch<{ subscriptions: any[] }>('/api/v1/admin/subscriptions'),
  listSupportTickets: () =>
    apiFetch<{ tickets: any[] }>('/api/v1/admin/support-tickets'),
  updateSupportTicket: (ticketId: string, payload: any) =>
    apiFetch(`/api/v1/admin/support-tickets/${ticketId}`, {
      method: 'PATCH',
      body: JSON.stringify(payload),
    }),
  getRewardsAnalytics: () => apiFetch<any>('/api/v1/admin/rewards-analytics'),
};
