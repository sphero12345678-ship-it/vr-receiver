import subprocess, sys

ip = sys.argv[1]  # IP del iPhone
cmd = [
    "ffmpeg", "-re",
    "-f", "lavfi", "-i", "testsrc2=size=1280x720:rate=60",
    "-c:v", "libx264", "-preset", "ultrafast", "-tune", "zerolatency",
    "-bf", "0", "-g", "30",
    "-x264-params", "repeat-headers=1",
    "-f", "h264", f"udp://{ip}:5000?pkt_size=1200",
]
subprocess.run(cmd)
