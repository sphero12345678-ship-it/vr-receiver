import socket
s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
s.bind(("0.0.0.0", 5002))
while True:
    d, _ = s.recvfrom(2048)
    print(d.decode(errors="replace"))
