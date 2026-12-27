import type { MetadataRoute } from 'next';
import { SITE_URL } from '@/lib/seo-catalog';

export default function robots(): MetadataRoute.Robots {
  return {
    rules: [
      {
        userAgent: '*',
        allow: [
          '/',
          '/tim-xe',
          '/ha-noi',
          '/da-nang',
          '/nha-trang',
          '/phu-quoc',
          '/co-tai-xe',
          '/empty-leg',
          '/rfq-su-kien',
          '/thue-xe-dien',
          '/thue-xe/',
          '/dong-xe/',
          '/xe/',
          '/thue-xe-dai-han',
          '/b2b',
        ],
        disallow: ['/admin', '/admin/'],
      },
    ],
    sitemap: `${SITE_URL}/sitemap.xml`,
  };
}
