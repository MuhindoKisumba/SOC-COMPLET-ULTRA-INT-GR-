import psycopg2
import select
import json
import requests
from elasticsearch import Elasticsearch

# CONFIG
SPLUNK_URL = "https://splunk:8088/services/collector/event"
SPLUNK_TOKEN = "TOKEN"
TELEGRAM_URL = "https://api.telegram.org/botTOKEN/sendMessage"
CHAT_ID = "123456"

es = Elasticsearch(["http://localhost:9200"])

def send_telegram(msg):
    requests.post(TELEGRAM_URL, data={"chat_id": CHAT_ID, "text": msg})

def send_splunk(event):
    requests.post(
        SPLUNK_URL,
        headers={"Authorization": f"Splunk {SPLUNK_TOKEN}"},
        json={"event": event},
        verify=False
    )

def send_elk(event):
    es.index(index="security-events", document=event)

conn = psycopg2.connect("dbname=gestion_ecole user=postgres password=mot_de_passe")
conn.set_isolation_level(0)

cur = conn.cursor()
cur.execute("LISTEN alert_channel;")

print(" SOC Listener actif...")

while True:
    if select.select([conn], [], [], 5) == ([], [], []):
        continue

    conn.poll()

    while conn.notifies:
        notify = conn.notifies.pop(0)
        event = json.loads(notify.payload)

        msg = f" UEBA ALERT\nUser:{event['user']} IP:{event['ip']} Score:{event['score']}"
        print(msg)

        send_telegram(msg)
        send_splunk(event)
        send_elk(event)
