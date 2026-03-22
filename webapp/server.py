#!/usr/bin/env python3
"""Transcribe webapp backend — serves the UI and calls Claude CLI for analysis."""

import json
import os
import subprocess
import webbrowser
from http.server import HTTPServer, SimpleHTTPRequestHandler
from pathlib import Path
from urllib.parse import parse_qs

PORT = 8800
CLAUDE_PATH = str(Path.home() / "Library/Application Support/Claude/claude-code/2.1.72/claude")

class Handler(SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=str(Path(__file__).parent), **kwargs)

    def do_POST(self):
        if self.path == "/api/analyze":
            self._handle_analyze()
        else:
            self.send_error(404)

    def _handle_analyze(self):
        length = int(self.headers.get("Content-Length", 0))
        body = json.loads(self.rfile.read(length))
        transcript = body.get("transcript", "")

        prompt = f"""Return ONLY valid JSON, no markdown fences, no explanation.

Analyze this voice message and create a concept map. Use "they/them" pronouns.
Focus on RELATIONSHIPS between concepts — edge labels should be specific and descriptive.

For each node, include a "quotes" field: an array of 1-2 direct quotes from the transcript
that are most relevant to that concept. Use the EXACT words from the transcript.

Rules:
- 10-15 nodes max
- Categories: "feeling", "realization", "conflict", "reflection", "lesson"
- Edge labels: specific, meaningful (not generic like "leads to")
- Follow the logical flow of the message
- Quotes must be exact substrings from the transcript

Format:
{{"nodes":[{{"id":"1","label":"Title","description":"1-2 sentence context.","category":"feeling","quotes":["exact quote from transcript"]}}],"edges":[{{"source":"1","target":"2","label":"specific relationship"}}]}}

Transcript:
{transcript}"""

        try:
            env = dict(os.environ)
            env.pop("CLAUDECODE", None)
            result = subprocess.run(
                [CLAUDE_PATH, "--print", "-"],
                input=prompt, capture_output=True, text=True, timeout=120, env=env
            )
            output = result.stdout.strip()
            # Extract JSON from output
            start = output.find("{")
            end = output.rfind("}") + 1
            if start >= 0 and end > start:
                json_str = output[start:end]
                data = json.loads(json_str)  # validate
                self._json_response(data)
            else:
                self._json_response({"error": "No JSON in Claude response"}, 500)
        except subprocess.TimeoutExpired:
            self._json_response({"error": "Claude timed out"}, 500)
        except json.JSONDecodeError as e:
            self._json_response({"error": f"Invalid JSON: {e}"}, 500)
        except Exception as e:
            self._json_response({"error": str(e)}, 500)

    def _json_response(self, data, code=200):
        body = json.dumps(data).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", len(body))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, format, *args):
        try:
            msg = str(args[0]) if args else ""
            if "/api/" in msg or "POST" in msg:
                super().log_message(format, *args)
        except Exception:
            pass


if __name__ == "__main__":
    print(f"Starting Transcribe webapp at http://localhost:{PORT}")
    webbrowser.open(f"http://localhost:{PORT}")
    HTTPServer(("", PORT), Handler).serve_forever()
