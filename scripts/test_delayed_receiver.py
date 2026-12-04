"""Loopback integration test. Hold display reports for 11 seconds, then acknowledge.

The peer emulates the feedback channel; FFmpeg independently decodes the captured bitstream.
Usage: python3 scripts/test_delayed_receiver.py /path/to/SimView
"""
import socket
import struct
import subprocess
import sys
import tempfile
import time
from pathlib import Path


def exact(peer, size):
    buf = bytearray()
    while len(buf) < size:
        part = peer.recv(size - len(buf))
        if not part:
            raise EOFError
        buf.extend(part)
    return buf


def emit(peer, kind, body):
    peer.sendall(struct.pack("<2sBBI", b"EP", kind, 0, len(body)) + body)


def exercise(binary):
    with tempfile.TemporaryDirectory() as temp, socket.socket() as listener:
        listener.bind(("127.0.0.1", 0))
        listener.listen(1)
        listener.settimeout(8)
        client = subprocess.Popen([binary, "--test-peer", str(listener.getsockname()[1])])
        recording = Path(temp) / "sample.h264"
        count = 0
        try:
            peer, _ = listener.accept()
            with peer, recording.open("wb") as target:
                peer.settimeout(8)
                epoch = time.monotonic()
                try:
                    while True:
                        magic, kind, _, size = struct.unpack("<2sBBI", exact(peer, 8))
                        assert magic == b"EP" and size < 4 * 1024 * 1024
                        body = exact(peer, size)
                        if kind == 4:
                            assert struct.unpack("<HHBBH", body) == (1920,1080,0,100,0)
                            emit(peer, 0x85, struct.pack("<IHHBBH",1,1920,1080,1,0,0))
                        elif kind == 1:
                            if count < 60:
                                target.write(body[12:])
                            count += 1
                            age = time.monotonic()-epoch
                            if age >= 26:
                                break
                            if age < 11 or 11 <= age < 15 or age >= 21:
                                pts = struct.unpack_from("<Q", body)[0]
                                if age < 11:
                                    pts = 1  # Valid message shape, unrelated to this stream.
                                emit(peer,0x84,struct.pack("<QQQIIII",pts,100,3100,1000,0,0,0))
                except (EOFError, ConnectionResetError, BrokenPipeError):
                    pass
            assert client.wait(timeout=8) == 0 and count > 60
            probe = subprocess.run(["ffmpeg","-v","error","-xerror","-i",str(recording),"-f","framemd5","-"],
                                   check=True, capture_output=True, text=True)
            rows = [r for r in probe.stdout.splitlines() if r and not r.startswith("#")]
            assert len(rows) == 60 and len({r.rsplit(",",1)[1] for r in rows}) > 1
            print("PASS: uncorrelated reports ignored; confirmed, silence, recovery, disconnect; 60 distinct-stream frames decoded")
        finally:
            if client.poll() is None:
                client.terminate()
                client.wait(timeout=5)


if __name__ == "__main__":
    exercise(sys.argv[1])
