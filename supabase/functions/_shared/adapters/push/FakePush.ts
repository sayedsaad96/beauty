import type { PushAdapter, PushMessage, PushResult } from "./PushAdapter.ts";

export class FakePush implements PushAdapter {
  readonly sent: PushMessage[] = [];

  constructor(
    private readonly invalidTokens: ReadonlySet<string> = new Set(),
  ) {}

  send(message: PushMessage): Promise<PushResult> {
    this.sent.push(message);
    return Promise.resolve(
      this.invalidTokens.has(message.token) ? "unregistered" : "sent",
    );
  }
}
