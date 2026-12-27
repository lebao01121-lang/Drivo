import type { MetadataRoute } from 'next';
import {
  FALLBACK_SEO_DISTRICTS,
  FALLBACK_SEO_MODELS,
  FALLBACK_SEO_VEHICLES,
  SITE_URL,
} from '@/lib/seo-catalog';

export default function sitemap(): MetadataRoute.Sitemap {
  const now = new Date();

  const staticRoutes: MetadataRoute.Sitemap = [
    { url: `${SITE_URL}/`, lastModified: now, changeFrequency: 'daily', priority: 1.0 },
    { url: `${SITE_URL}/tim-xe`, lastModified: now, changeFrequency: 'hourly', priority: 0.95 },
    { url: `${SITE_URL}/ha-noi`, lastModified: now, changeFrequency: 'daily', priority: 0.9 },
    { url: `${SITE_URL}/da-nang`, lastModified: now, changeFrequency: 'daily', priority: 0.9 },
    { url: `${SITE_URL}/nha-trang`, lastModified: now, changeFrequency: 'daily', priority: 0.9 },
    { url: `${SITE_URL}/phu-quoc`, lastModified: now, changeFrequency: 'daily', priority: 0.9 },
    { url: `${SITE_URL}/co-tai-xe`, lastModified: now, changeFrequency: 'daily', priority: 0.92 },
    { url: `${SITE_URL}/empty-leg`, lastModified: now, changeFrequency: 'hourly', priority: 0.9 },
    { url: `${SITE_URL}/rfq-su-kien`, lastModified: now, changeFrequency: 'daily', priority: 0.88 },
    { url: `${SITE_URL}/thue-xe-dien`, lastModified: now, changeFrequency: 'daily', priority: 0.9 },
    { url: `${SITE_URL}/thue-xe-dai-han`, lastModified: now, changeFrequency: 'weekly', priority: 0.82 },
    { url: `${SITE_URL}/b2b`, lastModified: now, changeFrequency: 'weekly', priority: 0.85 },
  ];

  const districtRoutes: MetadataRoute.Sitemap = FALLBACK_SEO_DISTRICTS.map((d) => ({
    url: `${SITE_URL}/thue-xe/${d.slug}`,
    lastModified: now,
    changeFrequency: 'daily',
    priority: 0.85,
  }));

  const modelRoutes: MetadataRoute.Sitemap = FALLBACK_SEO_MODELS.map((m) => ({
    url: `${SITE_URL}/dong-xe/${m.slug}`,
    lastModified: now,
    changeFrequency: 'daily',
    priority: 0.85,
  }));

  const vehicleRoutes: MetadataRoute.Sitemap = FALLBACK_SEO_VEHICLES.map((v) => ({
    url: `${SITE_URL}/xe/${v.vehicleId}`,
    lastModified: now,
    changeFrequency: 'hourly',
    priority: 0.8,
  }));

  return [...staticRoutes, ...districtRoutes, ...modelRoutes, ...vehicleRoutes];
}
