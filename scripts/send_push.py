"""Программная отправка push-уведомления на Python (firebase-admin).

Берёт все токены из Realtime DB (fcm_tokens/*) и шлёт им сообщение.

Переменные окружения:
  FIREBASE_SERVICE_ACCOUNT — JSON сервисного аккаунта
  FIREBASE_DATABASE_URL    — адрес Realtime DB
  PUSH_TITLE, PUSH_BODY, PUSH_LINK — текст и ссылка (необязательно)

Запуск: pip install firebase-admin && python scripts/send_push.py
"""
import json
import os
from datetime import datetime

import firebase_admin
from firebase_admin import credentials, db, messaging

key = json.loads(os.environ["FIREBASE_SERVICE_ACCOUNT"])
firebase_admin.initialize_app(
    credentials.Certificate(key),
    {"databaseURL": os.environ["FIREBASE_DATABASE_URL"]},
)

tokens = [t.get("token") for t in (db.reference("fcm_tokens").get() or {}).values() if t.get("token")]
print(f"Найдено токенов: {len(tokens)}")

if tokens:
    title = os.environ.get("PUSH_TITLE") or "Привет из Python"
    body = os.environ.get("PUSH_BODY") or f"Отправлено {datetime.now():%d.%m.%Y %H:%M:%S}"
    link = os.environ.get("PUSH_LINK") or "https://ktrn73.github.io/flutter_auth_app/"

    message = messaging.MulticastMessage(
        tokens=tokens,
        notification=messaging.Notification(title=title, body=body),
        webpush=messaging.WebpushConfig(
            fcm_options=messaging.WebpushFCMOptions(link=link),
            notification=messaging.WebpushNotification(icon=link + "icons/Icon-192.png"),
        ),
    )
    res = messaging.send_each_for_multicast(message)
    print(f"Успешно: {res.success_count}, ошибок: {res.failure_count}")
    for i, r in enumerate(res.responses):
        if not r.success:
            print(f"  токен #{i}: {r.exception}")
