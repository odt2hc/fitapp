#!/usr/bin/env python3
"""
Máy chủ OTA nội bộ cho FitApp (cổng 8089).
Phục vụ file APK với Content-Type chuẩn 'application/vnd.android.package-archive'
và Content-Length chính xác để tiến trình tải trong app hiển thị % mượt mà.
"""
import http.server
import os
import socketserver

PORT = 8089
OTA_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "ota_releases")


class OtaRequestHandler(http.server.SimpleHTTPRequestHandler):
    extensions_map = {
        **http.server.SimpleHTTPRequestHandler.extensions_map,
        ".apk": "application/vnd.android.package-archive",
    }

    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=OTA_DIR, **kwargs)

    def end_headers(self):
        self.send_header("Cache-Control", "no-cache, no-store, must-revalidate")
        self.send_header("Access-Control-Allow-Origin", "*")
        super().end_headers()


class ThreadingTCPServer(socketserver.ThreadingMixIn, socketserver.TCPServer):
    allow_reuse_address = True


if __name__ == "__main__":
    os.makedirs(OTA_DIR, exist_ok=True)
    with ThreadingTCPServer(("0.0.0.0", PORT), OtaRequestHandler) as httpd:
        print(f"FitApp OTA Server running on http://0.0.0.0:{PORT} (dir: {OTA_DIR})", flush=True)
        httpd.serve_forever()
