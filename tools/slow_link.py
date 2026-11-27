"""A slow internet link on one machine, for testing online play without a second house.

UDP proxy: the joiner connects to 127.0.0.1:LISTEN, the proxy forwards to the host on 127.0.0.1:TARGET. Each
direction gets a fixed one-way delay and a bandwidth cap. Packets over the cap wait in a queue and are never
dropped, like a Tailscale DERP relay (it carries the tunnel over TCP, so a flood shows up as delay, not loss).

    python tools/slow_link.py --listen 7778 --target 7777 --delay-ms 25 --kbit 2000 [--seconds 300]

Prints, every 5 s per direction, the bytes carried and the current queue delay.
"""
import argparse
import heapq
import socket
import threading
import time


class Lane:
    """One direction: packets leave no earlier than `delay` after arriving, and no faster than `rate` bytes/s."""

    def __init__(self, name, delay, rate):
        self.name = name
        self.delay = delay
        self.rate = rate
        self.free_at = 0.0  # when the cap lets the next packet start
        self.heap = []
        self.seq = 0
        self.lock = threading.Lock()
        self.bytes = 0
        self.queue_s = 0.0

    def push(self, data, sock, addr):
        now = time.monotonic()
        with self.lock:
            start = max(now, self.free_at)
            self.free_at = start + len(data) / self.rate
            self.queue_s = start - now
            self.seq += 1
            heapq.heappush(self.heap, (self.free_at + self.delay, self.seq, data, sock, addr))

    def pump(self):
        while True:
            now = time.monotonic()
            with self.lock:
                due = []
                while self.heap and self.heap[0][0] <= now:
                    due.append(heapq.heappop(self.heap))
            for _, _, data, sock, addr in due:
                try:
                    sock.sendto(data, addr)
                except OSError:
                    pass
                self.bytes += len(data)
            time.sleep(0.001)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--listen", type=int, default=7778)
    ap.add_argument("--target", type=int, default=7777)
    ap.add_argument("--delay-ms", type=float, default=25.0)
    ap.add_argument("--kbit", type=float, default=2000.0, help="cap per direction, kilobits per second")
    ap.add_argument("--seconds", type=float, default=0.0, help="stop after this long (0: run until killed)")
    a = ap.parse_args()

    rate = a.kbit * 1000.0 / 8.0
    up = Lane("joiner->host", a.delay_ms / 1000.0, rate)
    down = Lane("host->joiner", a.delay_ms / 1000.0, rate)
    front = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    front.bind(("127.0.0.1", a.listen))
    back = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    back.bind(("127.0.0.1", 0))
    target = ("127.0.0.1", a.target)
    joiner = [None]

    def from_joiner():
        while True:
            try:   # Windows reports a closed far end (ICMP port unreachable) as an error on the next read
                data, addr = front.recvfrom(65535)
            except OSError:
                continue
            joiner[0] = addr
            up.push(data, back, target)

    def from_host():
        while True:
            try:
                data, _ = back.recvfrom(65535)
            except OSError:
                continue
            if joiner[0]:
                down.push(data, front, joiner[0])

    for f in (from_joiner, from_host, up.pump, down.pump):
        threading.Thread(target=f, daemon=True).start()
    print("slow_link %d -> %d: %.0f ms each way, %.0f kbit/s each way" % (a.listen, a.target, a.delay_ms, a.kbit), flush=True)
    t0 = time.monotonic()
    while a.seconds <= 0 or time.monotonic() - t0 < a.seconds:
        time.sleep(5)
        for lane in (down, up):
            print("LINK t=%5.0fs %s %8d KB carried, queue %5.0f ms" % (
                time.monotonic() - t0, lane.name, lane.bytes // 1024, lane.queue_s * 1000), flush=True)


if __name__ == "__main__":
    main()
