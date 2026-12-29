"""Pointer and keyboard for a hidden test session, over KWin's fake_input.

Same methods as vinput.VirtualInput, but the events go to one KWin (the one
at $WAYLAND_DISPLAY) instead of the whole machine, so the person at the
computer keeps their mouse and keyboard. Positions are absolute: nothing can
knock the pointer off course.

A Wayland client in plain Python: it needs four requests of two protocols,
not worth a dependency. KWin only offers fake_input to trusted programs;
hidden.sh starts its KWin with KWIN_WAYLAND_NO_PERMISSION_CHECKS=1.
"""
import os
import pathlib
import socket
import struct
import time

from evdev import ecodes as e

DISPLAY, REGISTRY = 1, 2
BUTTONS = (e.BTN_LEFT, e.BTN_RIGHT, e.BTN_MIDDLE)
NOTCH = 10                      # axis units Qt counts as one wheel notch


def _string(text):
    raw = text.encode() + b"\0"
    return struct.pack("<I", len(raw)) + raw + b"\0" * (-len(raw) % 4)


class FakeInput:
    hidden = True

    def __init__(self):
        name = os.environ["WAYLAND_DISPLAY"]
        self.sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        self.sock.connect(name if name.startswith("/") else str(pathlib.Path(os.environ["XDG_RUNTIME_DIR"]) / name))
        self.sock.settimeout(5)
        self.buffer, self.next_id = b"", 3
        self.pos = (960, 540)
        self._send(DISPLAY, 1, struct.pack("<I", REGISTRY))      # get_registry
        found = {}
        for obj, opcode, body in self._roundtrip():
            if obj == REGISTRY and opcode == 0:                  # global(name, interface, version)
                number, length = struct.unpack_from("<II", body)
                interface = body[8:8 + length - 1].decode()
                found[interface] = (number, struct.unpack_from("<I", body, 8 + (length + 3) // 4 * 4)[0])
        interface = "org_kde_kwin_fake_input"
        if interface not in found:
            raise RuntimeError(f"KWin at {name} does not offer {interface}: not a hidden test session?")
        number, version = found[interface]
        self.fake = self._new_id()
        self._send(REGISTRY, 0, struct.pack("<I", number) + _string(interface) + struct.pack("<II", min(version, 4), self.fake))
        self._send(self.fake, 0, _string("windows-modern-e2e") + _string("live tests"))
        self._roundtrip()

    # ── wire format ──
    def _new_id(self):
        """Object ids count up: KWin refuses one that skips a number."""
        self.next_id += 1
        return self.next_id - 1

    def _send(self, obj, opcode, body=b""):
        self.sock.sendall(struct.pack("<II", obj, (8 + len(body)) << 16 | opcode) + body)

    def _roundtrip(self):
        """Wait until KWin has handled everything sent; return its events."""
        callback = self._new_id()
        self._send(DISPLAY, 0, struct.pack("<I", callback))      # sync
        events = []
        while True:
            while len(self.buffer) >= 8:
                obj, word = struct.unpack_from("<II", self.buffer)
                size = word >> 16
                if len(self.buffer) < size:
                    break
                body, self.buffer = self.buffer[8:size], self.buffer[size:]
                if obj == DISPLAY and word & 0xFFFF == 0:
                    raise RuntimeError(f"Wayland error: {body[12:]!r}")
                events.append((obj, word & 0xFFFF, body))
                if obj == callback:
                    return events
            data = self.sock.recv(65536)
            if not data:
                raise RuntimeError("KWin closed the connection")
            self.buffer += data

    # ── keyboard ──
    def key(self, code, down):
        """A key, or a mouse button (as with uinput, both are key codes)."""
        self._send(self.fake, 2 if code in BUTTONS else 10, struct.pack("<II", code, 1 if down else 0))
        self._roundtrip()

    def tap(self, code, hold=0.02, after=0.1):
        self.key(code, True)
        time.sleep(hold)
        self.key(code, False)
        time.sleep(after)

    def type_text(self, text):
        for ch in text:
            self.tap(e.KEY_SPACE if ch == " " else getattr(e, f"KEY_{ch.upper()}"), hold=0.01, after=0.02)

    # ── pointer ──
    def move_to(self, x, y, steps=4):
        """A few motions on the way, so hover handlers see a moving pointer."""
        steps = min(steps, 4)
        x0, y0 = self.pos
        for i in range(1, steps + 1):
            px, py = x0 + (x - x0) * i / steps, y0 + (y - y0) * i / steps
            self._send(self.fake, 9, struct.pack("<ii", round(px * 256), round(py * 256)))
            self._roundtrip()
            time.sleep(0.008)
        self.pos = (x, y)
        time.sleep(0.04)

    def push_bottom_edge(self, x, screen_height):
        self.move_to(x, screen_height - 1)

    def click(self, button=e.BTN_LEFT):
        self.key(button, True)
        time.sleep(0.03)
        self.key(button, False)
        time.sleep(0.05)

    def right_click(self):
        self.click(e.BTN_RIGHT)

    def scroll(self, notches):
        for _ in range(abs(notches)):
            self.scroll_fine(120 if notches > 0 else -120, 1)

    def scroll_fine(self, units, events):
        for _ in range(events):
            self._send(self.fake, 3, struct.pack("<Ii", 0, round(-units / 120 * NOTCH * 256)))
            self._roundtrip()
            time.sleep(0.02)
        time.sleep(0.1)

    def announce(self, **_):
        """Nobody to warn: no one sees this pointer."""

    def close(self):
        self.sock.close()
