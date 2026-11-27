"""A slow internet link on one machine, for testing online play without a second house.

UDP proxy: the joiner connects to 127.0.0.1:LISTEN, the proxy forwards to the host on 127.0.0.1:TARGET. Each
direction gets a fixed one-way delay and a bandwidth cap. Packets over the cap wait in a queue and are never
dropped, like a Tailscale DERP relay (it carries the tunnel over TCP, so a flood shows up as delay, not loss).

    python tools/slow_link.py --listen 7778 --target 7777 --delay-ms 25 --kbit 2000 [--seconds 300]

A relay-like link (2026-11-27: the real DERP relay was fine for minutes, then throttled):
    --overhead 170      bytes each packet costs on the wire besides its own (WireGuard, the DERP frame with
                        its 32-byte key, TLS, TCP/IP): a flood of small packets costs bandwidth too
    --burst-kb 4000 --peak-kbit 8000
                        a token bucket: the first 4000 KB go at 8000 kbit/s, then --kbit is the sustained rate

Prints, every 5 s per direction, the bytes and packets carried, the rate and the current queue delay.
"""
import argparse
import heapq
import socket
import threading
import time


class Lane:
    """One direction: packets leave no earlier than `delay` after arriving, and no faster than `rate` bytes/s."""

    def __init__(self, name, delay, rate, overhead=0, burst=0.0, peak=0.0):
        self.name = name
        self.delay = delay
        self.rate = rate
        self.overhead = overhead
        self.peak = peak or rate
        self.tokens = burst      # bytes still allowed at the peak rate; refilled at the sustained rate
        self.burst = burst
        self.refill_at = time.monotonic()
        self.free_at = 0.0  # when the cap lets the next packet start
        self.heap = []
        self.seq = 0
        self.lock = threading.Lock()
        self.bytes = 0
        self.packets = 0
        self.queue_s = 0.0

    def push(self, data, sock, addr):
        now = time.monotonic()
        with self.lock:
            start = max(now, self.free_at)
            cost = len(data) + self.overhead
            if self.burst > 0:   # a token bucket: wait for the tokens, then go at the peak rate
                self.tokens = min(self.burst, self.tokens + (start - self.refill_at) * self.rate)
                if self.tokens < cost:
                    start += (cost - self.tokens) / self.rate
                    self.tokens = cost
                self.tokens -= cost
                self.refill_at = start
                self.free_at = start + cost / self.peak
            else:
                self.free_at = start + cost / self.rate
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
                self.bytes += len(data) + self.overhead
                self.packets += 1
            time.sleep(0.001)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--listen", type=int, default=7778)
    ap.add_argument("--target", type=int, default=7777)
    ap.add_argument("--delay-ms", type=float, default=25.0)
    ap.add_argument("--kbit", type=float, default=2000.0, help="cap per direction, kilobits per second")
    ap.add_argument("--seconds", type=float, default=0.0, help="stop after this long (0: run until killed)")
    ap.add_argument("--overhead", type=int, default=0, help="extra wire bytes per packet (relay ~170)")
    ap.add_argument("--burst-kb", type=float, default=0.0, help="token bucket size, KB at the peak rate")
    ap.add_argument("--peak-kbit", type=float, default=0.0, help="rate while the bucket has tokens")
    a = ap.parse_args()

    rate = a.kbit * 1000.0 / 8.0
    peak = a.peak_kbit * 1000.0 / 8.0
    burst = a.burst_kb * 1024.0
    up = Lane("joiner->host", a.delay_ms / 1000.0, rate, a.overhead, burst, peak)
    down = Lane("host->joiner", a.delay_ms / 1000.0, rate, a.overhead, burst, peak)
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
    print("slow_link %d -> %d: %.0f ms each way, %.0f kbit/s each way, %d B/packet overhead, burst %.0f KB at %.0f kbit/s" % (
        a.listen, a.target, a.delay_ms, a.kbit, a.overhead, a.burst_kb, a.peak_kbit or a.kbit), flush=True)
    t0 = time.monotonic()
    seen = {lane.name: (0, 0) for lane in (down, up)}
    while a.seconds <= 0 or time.monotonic() - t0 < a.seconds:
        time.sleep(5)
        for lane in (down, up):
            b0, p0 = seen[lane.name]
            seen[lane.name] = (lane.bytes, lane.packets)
            print("LINK t=%5.0fs %s %8d KB carried, %6.1f KB/s %4d pkt/s, queue %5.0f ms, bucket %5.0f KB" % (
                time.monotonic() - t0, lane.name, lane.bytes // 1024, (lane.bytes - b0) / 5120.0,
                (lane.packets - p0) // 5, lane.queue_s * 1000, lane.tokens / 1024), flush=True)


if __name__ == "__main__":
    main()
