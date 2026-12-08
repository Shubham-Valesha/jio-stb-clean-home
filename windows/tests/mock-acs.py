#!/usr/bin/env python3
"""Tiny GenieACS NBI stand-in for the Windows queue test.

Serves just enough of the API for Wait-ForDevice, Clear-Tasks and Queue-Adb,
and appends every request to the log file given as argv[1].

    python mock-acs.py <logfile> [port]
"""

import json
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, HTTPServer

log_path = sys.argv[1] if len(sys.argv) > 1 else "mock-acs.log"
port = int(sys.argv[2]) if len(sys.argv) > 2 else 7557
started = time.time()
lock = threading.Lock()

DEVICES = [
    {"_id": "old-device", "_lastInform": "2025-01-01T00:00:00Z"},
    {"_id": "dev-1", "_lastInform": "2026-06-01T00:00:00Z"},
    {"_id": "mid-device", "_lastInform": "2026-01-01T00:00:00Z"},
]
TASKS = [{"_id": "task-1"}, {"_id": "task-2"}]


def log(line):
    with lock:
        with open(log_path, "a", encoding="utf-8") as handle:
            handle.write(line + "\n")


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def _send(self, payload, code=200):
        body = json.dumps(payload).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        log("GET " + self.path)
        if self.path.startswith("/devices/"):
            # Empty for the first second so the poll loop is exercised.
            time.sleep(0.2)
            self._send([] if time.time() - started < 1.0 else DEVICES)
        elif self.path.startswith("/tasks/"):
            self._send(TASKS)
        else:
            self._send({}, 404)

    def do_DELETE(self):
        log("DELETE " + self.path)
        self._send({})

    def do_POST(self):
        length = int(self.headers.get("Content-Length", 0))
        body = self.rfile.read(length).decode()
        log("POST " + self.path + " " + body)
        self._send({}, 201)

    def do_PUT(self):
        self.do_POST()


def main():
    open(log_path, "w", encoding="utf-8").close()
    server = HTTPServer(("127.0.0.1", port), Handler)
    print("mock ACS on http://127.0.0.1:%d" % port, flush=True)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    try:
        while True:
            time.sleep(1)
    except KeyboardInterrupt:
        server.shutdown()


if __name__ == "__main__":
    main()
