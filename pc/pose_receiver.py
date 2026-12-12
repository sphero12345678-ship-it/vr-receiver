import socket, struct

sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
sock.bind(("0.0.0.0", 5001))
fmt = "<Id7f"
size = struct.calcsize(fmt)   # 40
last = None

while True:
    data, _ = sock.recvfrom(1024)
    if len(data) != size:
        continue
    seq, ts, px, py, pz, qx, qy, qz, qw = struct.unpack(fmt, data)
    hz = ""
    if last is not None and ts > last:
        hz = f"{1/(ts-last):5.1f} Hz"
    last = ts
    print(f"#{seq:6d} {hz}  pos=({px:+.2f},{py:+.2f},{pz:+.2f})  quat=({qx:+.2f},{qy:+.2f},{qz:+.2f},{qw:+.2f})")
