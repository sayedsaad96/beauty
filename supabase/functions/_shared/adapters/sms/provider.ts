export interface SmsProvider {
  allowsRecipient?(phone: string): boolean;
  send(phone: string, message: string): Promise<void>;
}
