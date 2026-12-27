import { PutObjectCommand, S3Client } from '@aws-sdk/client-s3';
import { getSignedUrl } from '@aws-sdk/s3-request-presigner';
import { BadRequestException, Injectable, OnModuleDestroy } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import { SystemConfigService } from '../system-config/system-config.service';

export interface MediaEvidenceRecord {
  mediaId: string;
  bookingId: string;
  checkpointCode: string;
  bucket: string;
  objectKey: string;
  contentType: string;
  sha256Hash: string;
  isMockedGps: boolean;
  latitude: number | null;
  longitude: number | null;
  wormRetentionEnabled: boolean;
  serverTimestamp: string;
}

@Injectable()
export class MediaService implements OnModuleDestroy {
  private readonly records = new Map<string, MediaEvidenceRecord>();
  private readonly s3Client: S3Client;
  private readonly bucket: string;

  constructor(private readonly systemConfigService: SystemConfigService) {
    const endpoint = process.env.S3_ENDPOINT ?? 'http://localhost:9000';
    const region = process.env.S3_REGION ?? 'ap-southeast-1';
    this.bucket = process.env.S3_WORM_BUCKET ?? 'drivo-evidence-worm';

    this.s3Client = new S3Client({
      endpoint,
      region,
      forcePathStyle: true,
      credentials: {
        accessKeyId: process.env.MINIO_ROOT_USER ?? 'drivo_minio',
        secretAccessKey: process.env.MINIO_ROOT_PASSWORD ?? 'drivo_minio_local_pass',
      },
    });
  }

  async createPresignedUpload(input: {
    bookingId: string;
    checkpointCode: string;
    contentType: string;
    sha256Hash: string;
    isMockedGps: boolean;
    latitude?: number | null;
    longitude?: number | null;
    expiresInSeconds?: number;
  }) {
    if (!/^[a-f0-9]{64}$/i.test(input.sha256Hash.trim())) {
      throw new BadRequestException({
        code: 'INVALID_SHA256_HASH',
        message: 'sha256Hash must be a valid 64-character hexadecimal SHA-256 digest.',
      });
    }

    const hardSecurityCeilingSec = 900;
    const configuredDefaultTtl = this.systemConfigService.getInteger(
      'ttl.storage_presigned_seconds',
    );
    const configuredMaxTtl = this.systemConfigService.getInteger(
      'ttl.storage_presigned_max_seconds',
    );
    const effectiveCeilingSec = Math.min(hardSecurityCeilingSec, Math.max(1, configuredMaxTtl));

    if (
      input.expiresInSeconds !== undefined &&
      (!Number.isFinite(input.expiresInSeconds) ||
        input.expiresInSeconds <= 0 ||
        Math.round(input.expiresInSeconds) > effectiveCeilingSec)
    ) {
      throw new BadRequestException({
        code: 'PRESIGNED_URL_TTL_EXCEEDS_LIMIT',
        message: `Presigned WORM storage URL TTL must be between 1 and ${effectiveCeilingSec} seconds.`,
      });
    }

    if (configuredDefaultTtl > hardSecurityCeilingSec) {
      throw new BadRequestException({
        code: 'PRESIGNED_URL_TTL_EXCEEDS_LIMIT',
        message: `Configured ttl.storage_presigned_seconds (${configuredDefaultTtl}s) exceeds hard security ceiling (${hardSecurityCeilingSec}s).`,
      });
    }

    const presignedExpiresInSeconds = Math.min(
      effectiveCeilingSec,
      Math.max(1, Math.round(input.expiresInSeconds ?? configuredDefaultTtl)),
    );

    const mediaId = randomUUID();
    const serverTimestamp = new Date().toISOString();
    const ext = input.contentType.includes('video') ? 'mp4' : 'jpg';
    const objectKey = `handover/${input.bookingId}/${input.checkpointCode}/${mediaId}.${ext}`;

    const command = new PutObjectCommand({
      Bucket: this.bucket,
      Key: objectKey,
      ContentType: input.contentType,
      Metadata: {
        'drivo-sha256': input.sha256Hash.toLowerCase(),
        'drivo-server-timestamp': serverTimestamp,
        'drivo-mocked-gps': String(Boolean(input.isMockedGps)),
        'drivo-worm': 'true',
      },
    });

    const uploadUrl = await getSignedUrl(this.s3Client, command, {
      expiresIn: presignedExpiresInSeconds,
    });
    const presignedExpiresAt = new Date(
      Date.now() + presignedExpiresInSeconds * 1000,
    ).toISOString();

    const record: MediaEvidenceRecord = {
      mediaId,
      bookingId: input.bookingId,
      checkpointCode: input.checkpointCode,
      bucket: this.bucket,
      objectKey,
      contentType: input.contentType,
      sha256Hash: input.sha256Hash.toLowerCase(),
      isMockedGps: Boolean(input.isMockedGps),
      latitude: input.latitude ?? null,
      longitude: input.longitude ?? null,
      wormRetentionEnabled: true,
      serverTimestamp,
    };

    this.records.set(mediaId, record);

    return {
      ...record,
      uploadUrl,
      presignedExpiresInSeconds,
      presignedExpiresAt,
    };
  }

  async createPresignedVideoUpload(input: {
    bookingId: string;
    handoverType: 'CHECK_IN' | 'CHECK_OUT';
    durationSeconds: number;
    sha256Hash: string;
    isMockedGps: boolean;
    latitude?: number | null;
    longitude?: number | null;
    expiresInSeconds?: number;
  }) {
    const minSec = this.systemConfigService.getInteger('handover.video_min_duration_seconds');
    const maxSec = this.systemConfigService.getInteger('handover.video_max_duration_seconds');
    if (input.durationSeconds < minSec || input.durationSeconds > maxSec) {
      throw new BadRequestException({
        code: 'INVALID_VIDEO_DURATION',
        message: `Handover video duration must be between ${minSec}s and ${maxSec}s.`,
      });
    }

    return this.createPresignedUpload({
      bookingId: input.bookingId,
      checkpointCode: `VIDEO_${input.handoverType}`,
      contentType: 'video/mp4',
      sha256Hash: input.sha256Hash,
      isMockedGps: input.isMockedGps,
      latitude: input.latitude,
      longitude: input.longitude,
      expiresInSeconds: input.expiresInSeconds,
    });
  }

  listByBooking(bookingId: string): MediaEvidenceRecord[] {
    return Array.from(this.records.values()).filter((item) => item.bookingId === bookingId);
  }

  onModuleDestroy(): void {
    this.s3Client.destroy();
  }
}
