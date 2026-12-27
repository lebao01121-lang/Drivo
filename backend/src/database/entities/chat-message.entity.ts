import { Column, CreateDateColumn, Entity, PrimaryGeneratedColumn } from 'typeorm';

@Entity('chat_messages')
export class ChatMessageEntity {
  @PrimaryGeneratedColumn('uuid')
  id!: string;

  @Column({ name: 'booking_id', type: 'uuid' })
  bookingId!: string;

  @Column({ name: 'sender_id', type: 'uuid' })
  senderId!: string;

  @Column({ name: 'message_type', type: 'varchar', length: 32, default: 'TEXT' })
  messageType!: string;

  @Column({ name: 'content', type: 'text' })
  content!: string;

  @Column({ name: 'blocked', type: 'boolean', default: false })
  blocked!: boolean;

  @Column({ name: 'moderation_reason', type: 'varchar', length: 255, nullable: true })
  moderationReason!: string | null;

  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt!: Date;
}
