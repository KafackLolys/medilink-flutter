# Notifications and optimistic UX

MediLink Flutter must not call Novu or Firebase Admin directly. Provider credentials stay on the API.

## Message flow

1. The screen inserts a local message with `deliveryStatus: sending` immediately.
2. It sends the authenticated message request with a stable `clientMessageId`.
3. NestJS validates the conversation, persists the message, and enqueues its notification in the Firestore outbox.
4. The API returns the persisted message without waiting for Novu/FCM delivery.
5. Socket.IO emits the authoritative `message:new` event; the client reconciles it with the optimistic item using `clientMessageId`.
6. The outbox worker delivers Novu/FCM after the business write has committed.

A failed HTTP response is reconciled against the conversation before the item is marked failed. Retrying uses the same client message identifier.

## Important

- Do not send a push before the API confirms the business event.
- Do not add a second push trigger in Flutter; it would duplicate the API-owned notification.
- Keep the existing data-only Android FCM payload so category-specific local icons and chat actions continue to work.
- Socket.IO is the real-time in-app channel; FCM/Novu is the background push channel.
