from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path
import hmac
import sys

root = Path(sys.argv[1])
key = (root / "oem" / "result-key").read_text().strip()


class ReceiveReport(BaseHTTPRequestHandler):
    def do_PUT(self):
        if self.path != "/report" or not hmac.compare_digest(
            self.headers.get("Authorization", ""), "Bearer " + key
        ):
            self.send_error(403)
            return
        size = int(self.headers.get("Content-Length", "0"))
        if not 0 < size <= 18_000_000:
            self.send_error(400)
            return
        payload = self.rfile.read(size)
        if len(payload) != size:
            self.send_error(400)
            return
        partial = root / "result.pending"
        partial.write_bytes(payload)
        partial.rename(root / "result.zip")
        self.send_response(204)
        self.end_headers()


HTTPServer(("172.27.41.1", 9902), ReceiveReport).serve_forever()
