import subprocess, sys

ip = sys.argv[1]  # IP del iPhone
cmd = [
    "ffmpeg", "-re",
    "-f", "lavfi", "-i", "testsrc=size=1280x720:rate=30",
    "-pix_fmt", "yuv420p",
    "-c:v", "libx264", "-profile:v", "main",
    "-preset", "ultrafast", "-tune", "zerolatency",
    "-b:v", "4M", "-maxrate", "4M", "-bufsize", "500k",
    "-bf", "0", "-g", "30",
    "-x264-params", "repeat-headers=1:slices=1:sliced-threads=0",
    "-f", "h264", f"udp://{ip}:5000?pkt_size=1200",
]
subprocess.run(cmd)
