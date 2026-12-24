export interface PushMessage {
  token: string;
  title: string;
  body: string;
  notificationId: string;
}

export type PushResult = "sent" | "unregistered";

export interface PushAdapter {
  send(message: PushMessage): Promise<PushResult>;
}
